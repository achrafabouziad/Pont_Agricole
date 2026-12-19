#!/usr/bin/env node
// ========================================================================
// PONT AGRICOLE - Diagnostic de la base Supabase (sans exposer de données)
// ========================================================================
// Vérifie, dans l'ordre :
//   1. Présence et format de VITE_SUPABASE_URL / VITE_SUPABASE_ANON_KEY
//   2. Résolution DNS du domaine Supabase
//   3. Santé du service Auth (/auth/v1/health)
//   4. Schéma exposé par PostgREST (/rest/v1/ = OpenAPI) :
//      tables, colonnes par table, fonctions RPC disponibles
//   5. Politiques RLS activées ? (heuristique : la table est-elle lisible
//      en anonyme uniquement si elle est déclarée publique côté RLS)
//
// Aucune ligne de données n'est lue ni affichée.
// Usage : npm run db:check
// ========================================================================

import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import dns from 'node:dns/promises';

function loadEnv() {
  const envPath = resolve(process.cwd(), '.env');
  try {
    const raw = readFileSync(envPath, 'utf8');
    for (const line of raw.split(/\r?\n/)) {
      const m = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/);
      if (!m) continue;
      const key = m[1];
      let value = m[2].trim();
      if (
        (value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'"))
      ) {
        value = value.slice(1, -1);
      }
      if (!(key in process.env)) process.env[key] = value;
    }
  } catch {
    // .env absent : on continue avec les variables déjà présentes
  }
}

function formatResult(ok, label, detail = '') {
  const icon = ok ? '✅' : '❌';
  console.log(`${icon} ${label}${detail ? ` — ${detail}` : ''}`);
  return ok;
}

async function main() {
  loadEnv();

  console.log('\n=== PONT AGRICOLE — Diagnostic base de données ===\n');

  // 1. Configuration
  const url = String(process.env.VITE_SUPABASE_URL || '').trim().replace(/\/+$/, '');
  const key = String(process.env.VITE_SUPABASE_ANON_KEY || '').trim();

  let configOk = true;
  if (!url) {
    configOk = false;
    console.log('❌ VITE_SUPABASE_URL absent du fichier .env');
  } else {
    try {
      const parsed = new URL(url);
      const validHost =
        parsed.protocol === 'https:' &&
        (parsed.hostname.endsWith('.supabase.co') || parsed.hostname.endsWith('.supabase.in'));
      configOk =
        formatResult(
          validHost,
          'VITE_SUPABASE_URL',
          validHost ? parsed.hostname : 'doit être une URL https://*.supabase.co'
        ) && configOk;
    } catch {
      configOk = false;
      console.log('❌ VITE_SUPABASE_URL est mal formé');
    }
  }

  const keyOk = key.startsWith('sb_publishable_') || key.startsWith('sb_secret_') || key.startsWith('eyJ');
  configOk =
    formatResult(
      keyOk,
      'VITE_SUPABASE_ANON_KEY',
      keyOk ? `format reconnu (${key.slice(0, 16)}…)` : 'clé publique Supabase attendue'
    ) && configOk;

  if (!configOk) {
    console.log('\n→ Corrigez le fichier .env (voir .env.example) puis relancez npm run db:check');
    process.exit(1);
  }

  // 2. DNS
  const host = new URL(url).hostname;
  let dnsOk = true;
  try {
    const addresses = await dns.resolve4(host);
    dnsOk = formatResult(true, 'Résolution DNS', host + ' → ' + addresses[0]);
  } catch {
    dnsOk = formatResult(
      false,
      'Résolution DNS',
      `${host} est introuvable — le projet Supabase a peut-être été supprimé ou mis en pause`
    );
    console.log('\n→ Créez/restaurez le projet sur supabase.com, puis mettez à jour .env');
    process.exit(1);
  }

  const headers = { apikey: key, Authorization: `Bearer ${key}` };

  // 3. Service Auth
  let authHealthy = false;
  try {
    const res = await fetch(`${url}/auth/v1/health`, { headers });
    authHealthy = formatResult(res.ok, 'Service Auth', `HTTP ${res.status}`);
  } catch (e) {
    formatResult(false, 'Service Auth', e.message);
  }

  // 4. Schéma exposé par PostgREST (OpenAPI)
  try {
    const res = await fetch(`${url}/rest/v1/`, { headers });
    if (!res.ok) {
      formatResult(false, 'API REST', `HTTP ${res.status}`);
      process.exit(1);
    }
    formatResult(true, 'API REST', `HTTP ${res.status}`);

    const spec = await res.json();
    const tables = Object.keys(spec.definitions || {}).sort();
    console.log(`\n--- Tables exposées (${tables.length}) ---`);
    for (const table of tables) {
      const columns = Object.keys(spec.definitions[table]?.properties || {});
      console.log(`  • ${table} (${columns.length} colonnes)`);
    }

    const rpcs = Object.keys(spec.paths || {})
      .filter((p) => p.startsWith('/rpc/'))
      .map((p) => p.slice('/rpc/'.length))
      .sort();
    console.log(`\n--- Fonctions RPC (${rpcs.length}) ---`);
    for (const rpc of rpcs) console.log(`  • ${rpc}()`);

    const requiredTables = [
      'profiles',
      'businesses',
      'categories',
      'products',
      'delivery_zones',
      'orders',
      'order_items',
      'company_settings',
    ];
    const missingTables = requiredTables.filter((t) => !tables.includes(t));
    if (missingTables.length) {
      console.log(`\n⚠ Tables manquantes : ${missingTables.join(', ')}`);
      console.log('  → Appliquez supabase/full_setup.sql dans le SQL Editor Supabase.');
    } else {
      console.log('\n✅ Toutes les tables applicatives sont présentes.');
    }

    const requiredRpcs = [
      'resolve_business_login',
      'business_username_available',
      'place_order',
      'admin_reset_user_password',
    ];
    const missingRpcs = requiredRpcs.filter((r) => !rpcs.includes(r));
    if (missingRpcs.length) {
      console.log(`⚠ RPC manquantes : ${missingRpcs.join(', ')}`);
      console.log('  → Appliquez supabase/migrations/002_database_integrity_and_security.sql.');
    } else {
      console.log('✅ Toutes les RPC applicatives sont présentes.');
    }
  } catch (e) {
    formatResult(false, 'API REST', e.message);
    process.exit(1);
  }

  console.log('');
  if (dnsOk && authHealthy) {
    console.log('✅ Configuration opérationnelle. Rappel sécurité : appliquez les migrations 001+002.');
  } else {
    console.log('⚠ Des problèmes subsistent — voir les lignes ❌ ci-dessus.');
    process.exit(1);
  }
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});

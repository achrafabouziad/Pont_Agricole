#!/usr/bin/env bash
# ========================================================================
# PONT AGRICOLE - Régénération de supabase/full_setup.sql
# ========================================================================
# full_setup.sql est la concaténation des migrations ordonnées.
# Ne jamais l'éditer directement : modifier les migrations puis relancer
#   npm run db:build-setup
# ========================================================================
set -euo pipefail
cd "$(dirname "$0")/.."

{
  echo '-- ========================================================================'
  echo '-- PONT AGRICOLE - SETUP COMPLET (GÉNÉRÉ)'
  echo '-- Ce fichier est généré automatiquement depuis :'
  echo '--   supabase/migrations/001_initial_schema.sql'
  echo '--   supabase/migrations/002_database_integrity_and_security.sql'
  echo '-- NE PAS ÉDITER À LA MAIN : modifier les migrations puis régénérer avec :'
  echo '--   npm run db:build-setup'
  echo '-- Exécution : Supabase Dashboard > SQL Editor (script idempotent).'
  echo '-- ========================================================================'
  echo ''
  cat supabase/migrations/001_initial_schema.sql
  echo ''
  cat supabase/migrations/002_database_integrity_and_security.sql
} > supabase/full_setup.sql

echo "full_setup.sql régénéré ($(wc -l < supabase/full_setup.sql | tr -d ' ') lignes)."

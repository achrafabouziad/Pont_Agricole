#!/usr/bin/env bash
# ========================================================================
# PONT AGRICOLE - Validation locale des migrations SQL
# ========================================================================
set -euo pipefail

cd "$(dirname "$0")/.."

CONTAINER="pont-agricole-mig-check"
PGPORT="${PGPORT:-55432}"

if ! docker info >/dev/null 2>&1; then
  echo "ERREUR: le daemon Docker n'est pas disponible." >&2
  exit 1
fi

cleanup() {
  docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
}
trap cleanup EXIT

cleanup
echo ">> Démarrage de PostgreSQL jetable (port ${PGPORT})..."
docker run -d --name "$CONTAINER" \
  -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=pontagricole \
  -p "${PGPORT}:5432" \
  postgres:16-alpine >/dev/null

echo ">> Attente de PostgreSQL..."
READY=0
for i in $(seq 1 60); do
  if docker exec "$CONTAINER" psql -v ON_ERROR_STOP=1 -U postgres -d pontagricole -c 'SELECT 1' >/dev/null 2>&1; then
    READY=1
    break
  fi
  sleep 1
done
if [ "$READY" -ne 1 ]; then
  echo "ERREUR: PostgreSQL n'a pas démarré à temps." >&2
  exit 1
fi

PSQL="docker exec -i $CONTAINER psql -v ON_ERROR_STOP=1 -U postgres -d pontagricole -q"

echo "echo ">> [0/4] Initialisation du schéma auth minimal..."
$PSQL <<'EOSQL'
CREATE SCHEMA IF NOT EXISTS auth;
CREATE TABLE IF NOT EXISTS auth.users (
  id UUID PRIMARY KEY, email TEXT UNIQUE, encrypted_password TEXT,
  email_confirmed_at TIMESTAMPTZ, confirmed_at TIMESTAMPTZ,
  raw_user_meta_data JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), updated_at TIMESTAMPTZ
);
CREATE TABLE IF NOT EXISTS auth.sessions ( id UUID PRIMARY KEY DEFAULT gen_random_uuid(), user_id UUID, created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), updated_at TIMESTAMPTZ, not_after TIMESTAMPTZ, refreshed_at TIMESTAMPTZ );
CREATE TABLE IF NOT EXISTS auth.refresh_tokens ( id BIGSERIAL PRIMARY KEY, user_id UUID, session_id UUID, token TEXT );
CREATE OR REPLACE FUNCTION auth.uid()
RETURNS UUID
LANGUAGE sql
STABLE
AS $$  SELECT NULLIF(current_setting('request.jwt.claim.sub', true), '')::UUID
$$;
DO \$\$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN CREATE ROLE anon NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
END \$\$;
GRANT USAGE ON SCHEMA auth TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA auth TO anon, authenticated;
EOSQL'
CREATE SCHEMA IF NOT EXISTS auth;
CREATE TABLE IF NOT EXISTS auth.users (
  id UUID PRIMARY KEY, email TEXT UNIQUE, encrypted_password TEXT,
  email_confirmed_at TIMESTAMPTZ, confirmed_at TIMESTAMPTZ,
  raw_user_meta_data JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), updated_at TIMESTAMPTZ
);
CREATE TABLE IF NOT EXISTS auth.sessions ( id UUID PRIMARY KEY DEFAULT gen_random_uuid(), user_id UUID, created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), updated_at TIMESTAMPTZ, not_after TIMESTAMPTZ, refreshed_at TIMESTAMPTZ );
CREATE TABLE IF NOT EXISTS auth.refresh_tokens ( id BIGSERIAL PRIMARY KEY, user_id UUID, session_id UUID, token TEXT );
CREATE OR REPLACE FUNCTION auth.uid()
RETURNS UUID
LANGUAGE sql
STABLE
AS $$  SELECT NULLIF(current_setting('request.jwt.claim.sub', true), '')::UUID
$$;
GRANT USAGE ON SCHEMA auth TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA auth TO anon, authenticated;
DO $do$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
    CREATE ROLE anon NOLOGIN;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
    CREATE ROLE authenticated NOLOGIN;
  END IF;
END $do$;GRANT anon TO public;
EOSQL

echo ">> [1/4] Application de la migration 001..."
$PSQL < supabase/migrations/001_initial_schema.sql

echo ">> [2/4] Application de la migration 002..."
$PSQL < supabase/migrations/002_database_integrity_and_security.sql

echo ">> [3/4] Vérification de l'idempotence (exécution 2e fois 002)..."
$PSQL < supabase/migrations/002_database_integrity_and_security.sql

echo ">> [4/4] Lancement des tests de sécurité..."
$PSQL < supabase/test/mock_auth_and_smoke_test.sql

echo ""
echo "✅ Toutes les migrations ont été appliquées et validées avec succès."

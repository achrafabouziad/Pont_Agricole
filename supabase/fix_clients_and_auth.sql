-- ========================================================================
-- CE SCRIPT EST OBSOLÈTE ET NE DOIT PLUS ÊTRE EXÉCUTÉ.
-- ========================================================================
-- Son ancien contenu ouvrait les tables businesses / orders / order_items
-- en lecture-écriture-suppression à TOUS les utilisateurs anonymes
-- (« insertable/updatable/deletable by all ») et y stockait des mots de
-- passe en clair dans la colonne google_maps_url.
--
-- Toutes ces failles sont corrigées par la migration idempotente :
--   supabase/migrations/002_database_integrity_and_security.sql
--
-- Ce garde-fou provoque une erreur immédiate si le script est lancé,
-- afin qu'aucune politique dangereuse ne puisse être recréée par erreur.
-- ========================================================================

DO $$
BEGIN
  RAISE EXCEPTION USING
    MESSAGE = 'fix_clients_and_auth.sql est obsolète et dangereux.',
    HINT    = 'Exécutez supabase/migrations/002_database_integrity_and_security.sql à la place.';
END
$$;

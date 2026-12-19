-- ========================================================================
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
-- PONT AGRICOLE - HARNAIS DE VALIDATION LOCALE (NE JAMAIS EXÉCUTER EN PROD)
-- ========================================================================
-- Ce fichier :
--   1. Simule un schéma `auth` minimal (users, sessions, refresh_tokens,
--      uid()) comme celui de Supabase ;
--   2. Crée les rôles anon/authenticated avec les mêmes privilèges de
--      schéma que Supabase ;
--   3. Exécute une suite de tests de sécurité et d'intégrité.
--
-- Utilisation (voir scripts/validate-migrations.sh) :
--   psql ... -f supabase/test/mock_auth_and_smoke_test.sql
--
-- Chaque échec lève une EXCEPTION : lancer psql avec ON_ERROR_STOP=1.
-- ========================================================================

-- ------------------------------------------------------------------------
-- 1. RÔLES
-- ------------------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
    CREATE ROLE anon NOLOGIN NOINHERIT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
    CREATE ROLE authenticated NOLOGIN NOINHERIT;
  END IF;
END $$;

-- ------------------------------------------------------------------------
-- 2. SCHÉMA AUTH SIMULÉ
-- ------------------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS auth;

CREATE TABLE IF NOT EXISTS auth.users (
  id UUID PRIMARY KEY,
  email TEXT UNIQUE,
  encrypted_password TEXT,
  email_confirmed_at TIMESTAMPTZ,
  confirmed_at TIMESTAMPTZ,
  raw_user_meta_data JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS auth.sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ,
  not_after TIMESTAMPTZ,
  refreshed_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS auth.refresh_tokens (
  id BIGSERIAL PRIMARY KEY,
  user_id UUID,
  session_id UUID,
  token TEXT
);

CREATE OR REPLACE FUNCTION auth.uid()
RETURNS UUID
LANGUAGE sql
STABLE
AS $$
  SELECT NULLIF(current_setting('request.jwt.claim.sub', true), '')::UUID
$$;

-- Privilèges équivalents à Supabase (RLS filtre ensuite les lignes)
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT USAGE ON SCHEMA auth TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO anon, authenticated;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO anon, authenticated;

-- ------------------------------------------------------------------------
-- 3. FONCTION DE TEST
-- ------------------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS test;

CREATE OR REPLACE FUNCTION test.pass(msg TEXT)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE NOTICE 'PASS: %', msg;
END;
$$;

-- ------------------------------------------------------------------------
-- 4. DONNÉES DE TEST
-- ------------------------------------------------------------------------
DO $$
DECLARE
  cust1 UUID := '11111111-1111-4111-8111-111111111111';
  cust2 UUID := '22222222-2222-4222-8222-222222222222';
  admin UUID := '33333333-3333-4333-8333-333333333333';
BEGIN
  -- (l'inscription passe par le trigger on_auth_user_created)
  INSERT INTO auth.users (id, email, raw_user_meta_data) VALUES
    (cust1, 'client1@pontagricole.ma', '{"full_name":"Client Un","phone":"0612345678","username":"client1"}'),
    (cust2, 'client2@pontagricole.ma', '{"full_name":"Client Deux","phone":"0698765432","username":"client2"}'),
    (admin, 'admin@pontagricole.ma',   '{"full_name":"Direction","phone":"0707296123"}');
END $$;

-- Vérifier la création automatique des profils
DO $$
DECLARE
  n INT;
BEGIN
  SELECT COUNT(*) INTO n FROM public.profiles WHERE role = 'customer';
  IF n < 2 THEN
    RAISE EXCEPTION 'ÉCHEC: trigger handle_new_user inactif (% profils clients)', n;
  END IF;
  PERFORM test.pass('trigger handle_new_user crée les profils');
END $$;

-- Vérifier l'auto-confirmation
DO $$
DECLARE
  n INT;
BEGIN
  SELECT COUNT(*) INTO n FROM auth.users WHERE email_confirmed_at IS NULL;
  IF n > 0 THEN
    RAISE EXCEPTION 'ÉCHEC: auto-confirmation inactive (% comptes non confirmés)', n;
  END IF;
  PERFORM test.pass('auto-confirmation des comptes');
END $$;

-- ------------------------------------------------------------------------
-- 5. RLS BUSINESSES
-- ------------------------------------------------------------------------
DO $$
DECLARE
  cust1 UUID := '11111111-1111-4111-8111-111111111111';
  cust2 UUID := '22222222-2222-4222-8222-222222222222';
  biz1 UUID := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  biz2 UUID := 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
BEGIN
  -- Le client peut créer son établissement en « pending »
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', cust1::TEXT, true);
  INSERT INTO public.businesses (id, owner_id, business_name, city, delivery_address, username, phone, email, approval_status)
  VALUES (biz1, cust1, 'Restaurant Al Firdaous', 'Casablanca', 'Maarif', 'alfirdaous', '0612345678', 'client1@pontagricole.ma', 'pending');
  PERFORM test.pass('insertion établissement pending par le propriétaire');

  -- Auto-approbation interdite
  BEGIN
    INSERT INTO public.businesses (id, owner_id, business_name, city, delivery_address, username, approval_status)
    VALUES (biz2, cust2, 'Fraud Cafe', 'Casablanca', 'Centre', 'fraudcafe', 'approved');
    RAISE EXCEPTION 'ÉCHEC: auto-approbation autorisée !';
  EXCEPTION WHEN insufficient_privilege THEN
    PERFORM test.pass('auto-approbation refusée (approval_status doit être pending)');
  END;

  -- Un client ne voit que SES établissements
  PERFORM set_config('request.jwt.claim.sub', cust2::TEXT, true);
  INSERT INTO public.businesses (id, owner_id, business_name, city, delivery_address, username, phone, email, approval_status)
  VALUES (biz2, cust2, 'Cafe Riad', 'Rabat', 'Agdal', 'cAFERIAD', '0698765432', 'client2@pontagricole.ma', 'pending');
  IF EXISTS (SELECT 1 FROM public.businesses WHERE id = biz1) THEN
    RAISE EXCEPTION 'ÉCHEC: un client voit les établissements des autres';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.businesses WHERE id = biz2) THEN
    RAISE EXCEPTION 'ÉCHEC: le propriétaire ne voit pas son établissement';
  END IF;
  PERFORM test.pass('visibilité businesses limitée au propriétaire');

  -- Modification du statut par un non-admin : refusée (trigger de garde)
  PERFORM set_config('request.jwt.claim.sub', cust2::TEXT, true);
  BEGIN
    UPDATE public.businesses SET approval_status = 'approved' WHERE id = biz2;
    RAISE EXCEPTION 'ÉCHEC: un client a modifié approval_status !';
  EXCEPTION WHEN insufficient_privilege THEN
    PERFORM test.pass('changement de approval_status refusé pour un client');
  END;

  -- Anonyme : aucun accès
  RESET ROLE;
  IF EXISTS (SELECT 1 FROM public.businesses) THEN
    RAISE EXCEPTION 'ÉCHEC: anon lit businesses';
  END IF;
  PERFORM test.pass('anon ne lit pas businesses');
END $$;

-- ------------------------------------------------------------------------
-- 6. PLACE_ORDER (RPC ATOMIQUE)
-- ------------------------------------------------------------------------
DO $$
DECLARE
  cust1 UUID := '11111111-1111-4111-8111-111111111111';
  cust2 UUID := '22222222-2222-4222-8222-222222222222';
  biz1 UUID := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  order_id UUID;
  qty NUMERIC;
  total NUMERIC;
BEGIN
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', cust1::TEXT, true);

  -- Commande avec quantité décimale (vente au kilo)
  order_id := public.place_order(
    jsonb_build_object(
      'order_number', 'PA-TEST-0001',
      'customer_id', cust1,
      'business_id', biz1,
      'status', 'pending',
      'delivery_address', 'Maarif',
      'delivery_city', 'Casablanca',
      'requested_delivery_date', TO_CHAR(CURRENT_DATE + 1, 'YYYY-MM-DD'),
      'delivery_fee', 35,
      'customer_notes', 'Test atomique'
    ),
    jsonb_build_array(
      jsonb_build_object(
        'product_id', 'prod-carottes',
        'product_name_snapshot', 'Carottes',
        'unit_snapshot', 'kg',
        'unit_price_snapshot', 6.50,
        'quantity', 2.5
      ),
      jsonb_build_object(
        'product_name_snapshot', 'Tomates (sans produit lié)',
        'unit_snapshot', 'caisse',
        'unit_price_snapshot', 85,
        'quantity', 1
      )
    )
  );

  IF order_id IS NULL THEN
    RAISE EXCEPTION 'ÉCHEC: place_order n''a pas retourné d''id';
  END IF;

  SELECT quantity INTO qty FROM public.order_items WHERE order_id = order_id AND product_id = 'prod-carottes';
  IF qty IS DISTINCT FROM 2.500 THEN
    RAISE EXCEPTION 'ÉCHEC: quantité décimale non conservée (%)', qty;
  END IF;

  SELECT total INTO total FROM public.orders WHERE id = order_id;
  -- 2.5*6.50 = 16.25 ; 1*85 = 85 ; subtotal 101.25 ; fee 35 ; total 136.25
  IF total IS DISTINCT FROM 136.25 THEN
    RAISE EXCEPTION 'ÉCHEC: total recalculé incorrect (%)', total;
  END IF;

  -- Le statut demandé « confirmed » doit être forcé à « pending » pour un client
  PERFORM public.place_order(
    jsonb_build_object('order_number','PA-TEST-0002','customer_id',cust1,'status','confirmed',
      'delivery_address','Maarif','delivery_city','Casablanca','requested_delivery_date',TO_CHAR(CURRENT_DATE + 1,'YYYY-MM-DD')),
    jsonb_build_array(jsonb_build_object('product_name_snapshot','Menthe','unit_snapshot','botte','unit_price_snapshot',3,'quantity',10))
  );
  IF EXISTS (SELECT 1 FROM public.orders WHERE order_number = 'PA-TEST-0002' AND status <> 'pending') THEN
    RAISE EXCEPTION 'ÉCHEC: un client a pu forcer un statut non-pending';
  END IF;

  PERFORM test.pass('place_order : atomique, décimales OK, totaux recalculés, statut forcé');

  -- Commande pour un autre client : refusée
  BEGIN
    PERFORM public.place_order(
      jsonb_build_object('order_number','PA-TEST-HACK','customer_id',cust2),
      jsonb_build_array(jsonb_build_object('product_name_snapshot','X','unit_snapshot','kg','unit_price_snapshot',1,'quantity',1))
    );
    RAISE EXCEPTION 'ÉCHEC: commande pour un autre client autorisée !';
  EXCEPTION WHEN insufficient_privilege THEN
    PERFORM test.pass('place_order refusé pour le compte d''autrui');
  END;

  -- Insertion directe dans orders (sans RPC) : refusée
  BEGIN
    INSERT INTO public.orders (order_number, customer_id, status, delivery_address, delivery_city, requested_delivery_date, subtotal, total)
    VALUES ('PA-DIRECT-1', cust1, 'pending', 'X', 'Casablanca', CURRENT_DATE, 0, 0);
    RAISE EXCEPTION 'ÉCHEC: insertion directe orders autorisée !';
  EXCEPTION WHEN insufficient_privilege THEN
    PERFORM test.pass('insertion directe dans orders refusée (RPC obligatoire)');
  END;
END $$;

-- ------------------------------------------------------------------------
-- 7. VISIBILITÉ DES COMMANDES
-- ------------------------------------------------------------------------
DO $$
DECLARE
  cust1 UUID := '11111111-1111-4111-8111-111111111111';
  cust2 UUID := '22222222-2222-4222-8222-222222222222';
  n INT;
BEGIN
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', cust2::TEXT, true);
  SELECT COUNT(*) INTO n FROM public.orders;
  IF n > 0 THEN
    RAISE EXCEPTION 'ÉCHEC: le client2 voit % commandes étrangères', n;
  END IF;

  PERFORM set_config('request.jwt.claim.sub', cust1::TEXT, true);
  SELECT COUNT(*) INTO n FROM public.orders;
  IF n < 2 THEN
    RAISE EXCEPTION 'ÉCHEC: le client1 ne voit pas ses commandes (%)', n;
  END IF;
  PERFORM test.pass('visibilité des commandes limitée au propriétaire');
END $$;

-- ------------------------------------------------------------------------
-- 8. PROMOTION ADMIN + POUVOIRS
-- ------------------------------------------------------------------------
DO $$
DECLARE
  cust1 UUID := '11111111-1111-4111-8111-111111111111';
  cust2 UUID := '22222222-2222-4222-8222-222222222222';
  biz2 UUID := 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
  n INT;
BEGIN
  -- L'utilisateur client1 ne peut PAS s'auto-promouvoir
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', cust1::TEXT, true);
  BEGIN
    UPDATE public.profiles SET role = 'admin' WHERE id = cust1;
    RAISE EXCEPTION 'ÉCHEC: auto-promotion admin autorisée !';
  EXCEPTION WHEN insufficient_privilege THEN
    PERFORM test.pass('auto-promotion de rôle refusée');
  END;

  -- Promotion côté « migration » (comme 001/002 le font par email exact)
  RESET ROLE;
  UPDATE public.profiles p
  SET role = 'admin', updated_at = NOW()
  FROM auth.users u
  WHERE p.id = u.id AND lower(u.email) = 'admin@pontagricole.ma';

  SELECT COUNT(*) INTO n FROM public.profiles WHERE role = 'admin';
  IF n <> 1 THEN
    RAISE EXCEPTION 'ÉCHEC: promotion admin (% admins)', n;
  END IF;

  -- L'admin voit tout et peut approuver
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', (SELECT id::TEXT FROM auth.users WHERE email='admin@pontagricole.ma'), true);
  SELECT COUNT(*) INTO n FROM public.businesses;
  IF n < 2 THEN
    RAISE EXCEPTION 'ÉCHEC: admin ne voit pas tous les établissements (%)', n;
  END IF;
  UPDATE public.businesses SET approval_status = 'approved' WHERE id = biz2;
  IF (SELECT approval_status FROM public.businesses WHERE id = biz2) <> 'approved' THEN
    RAISE EXCEPTION 'ÉCHEC: admin ne peut pas approuver';
  END IF;
  SELECT COUNT(*) INTO n FROM public.orders;
  IF n < 2 THEN
    RAISE EXCEPTION 'ÉCHEC: admin ne voit pas toutes les commandes (%)', n;
  END IF;
  PERFORM test.pass('pouvoirs admin : lecture globale, approbation, commandes');
END $$;

-- ------------------------------------------------------------------------
-- 9. RPC DE CONNEXION
-- ------------------------------------------------------------------------
DO $$
DECLARE
  biz_count INT;
  rec RECORD;
  cust1 UUID := '11111111-1111-4111-8111-111111111111';
  cust2 UUID := '22222222-2222-4222-8222-222222222222';
BEGIN
  RESET ROLE;

  -- Par username
  SELECT COUNT(*) INTO biz_count FROM public.resolve_business_login('alfirdaous');
  IF biz_count <> 1 THEN RAISE EXCEPTION 'ÉCHEC: resolve par username (%)', biz_count; END IF;

  -- Par email (casse différente)
  SELECT COUNT(*) INTO biz_count FROM public.resolve_business_login('CLIENT1@PONTAGRICOLE.MA');
  IF biz_count <> 1 THEN RAISE EXCEPTION 'ÉCHEC: resolve par email (%)', biz_count; END IF;

  -- Par téléphone (8 derniers chiffres)
  SELECT COUNT(*) INTO biz_count FROM public.resolve_business_login('0612345678');
  IF biz_count <> 1 THEN RAISE EXCEPTION 'ÉCHEC: resolve par téléphone (%)', biz_count; END IF;

  SELECT * INTO rec FROM public.resolve_business_login('345678');
  IF rec.id IS NULL THEN RAISE EXCEPTION 'ÉCHEC: resolve par 8 derniers chiffres'; END IF;

  -- Priorité : compte actif plutôt que rejeté
  UPDATE public.businesses SET approval_status = 'rejected' WHERE owner_id = cust2;
  SELECT * INTO rec FROM public.resolve_business_login('caferiad');
  IF rec.approval_status IS DISTINCT FROM 'rejected' THEN
    RAISE EXCEPTION 'ÉCHEC: statut rejeté non visible via RPC';
  END IF;
  -- Le compte rejeté existe toujours : disponible = false pour ce username ?
  IF public.business_username_available('caferiad') THEN
    RAISE EXCEPTION 'ÉCHEC: username d''un compte rejeté signalé disponible';
  END IF;
  IF NOT public.business_username_available('nouveau-client') THEN
    RAISE EXCEPTION 'ÉCHEC: username libre signalé indisponible';
  END IF;
  PERFORM test.pass('resolve_business_login (username/email/téléphone) + availability');
END $$;

-- ------------------------------------------------------------------------
-- 10. RÉINITIALISATION ADMIN + ISOLEMENT
-- ------------------------------------------------------------------------
DO $$
DECLARE
  cust1 UUID := '11111111-1111-4111-8111-111111111111';
  admin_id UUID;
  old_hash TEXT;
BEGIN
  SELECT id INTO admin_id FROM auth.users WHERE email = 'admin@pontagricole.ma';

  -- Un client ne peut pas réinitialiser les mots de passe
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', cust1::TEXT, true);
  BEGIN
    PERFORM public.admin_reset_user_password(cust1, 'NouveauMotDePasse1');
    RAISE EXCEPTION 'ÉCHEC: réinitialisation par un client autorisée !';
  EXCEPTION WHEN insufficient_privilege THEN
    PERFORM test.pass('admin_reset_user_password refusé aux non-admins');
  END;

  -- L'admin réinitialise : hash changé, sessions révoquées
  RESET ROLE;
  SELECT encrypted_password INTO old_hash FROM auth.users WHERE id = cust1;
  INSERT INTO auth.sessions (user_id) VALUES (cust1);
  INSERT INTO auth.refresh_tokens (user_id, token) VALUES (cust1, 'tok');

  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', admin_id::TEXT, true);
  PERFORM public.admin_reset_user_password(cust1, 'NouveauMotDePasse1');

  RESET ROLE;
  IF (SELECT encrypted_password FROM auth.users WHERE id = cust1) = old_hash THEN
    RAISE EXCEPTION 'ÉCHEC: mot de passe inchangé';
  END IF;
  IF EXISTS (SELECT 1 FROM auth.sessions WHERE user_id = cust1) THEN
    RAISE EXCEPTION 'ÉCHEC: sessions non révoquées';
  END IF;
  IF EXISTS (SELECT 1 FROM auth.refresh_tokens WHERE user_id = cust1) THEN
    RAISE EXCEPTION 'ÉCHEC: refresh tokens non révoqués';
  END IF;
  PERFORM test.pass('admin_reset_user_password : hash + révocation des sessions');
END $$;

-- ------------------------------------------------------------------------
-- 11. PRODUITS : écriture admin + suppression sans casser l'historique
-- ------------------------------------------------------------------------
DO $$
DECLARE
  cust1 UUID := '11111111-1111-4111-8111-111111111111';
  admin_id UUID;
  order_id UUID;
  n INT;
BEGIN
  -- Un client ne peut pas modifier le catalogue
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', cust1::TEXT, true);
  BEGIN
    UPDATE public.products SET price = 0 WHERE id = 'prod-carottes';
    RAISE EXCEPTION 'ÉCHEC: modification catalogue par un client !';
  EXCEPTION WHEN insufficient_privilege THEN
    PERFORM test.pass('écriture catalogue refusée aux clients');
  END;

  -- L'admin supprime un produit référencé par une commande : FK SET NULL
  RESET ROLE;
  SELECT id INTO admin_id FROM auth.users WHERE email = 'admin@pontagricole.ma';
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', admin_id::TEXT, true);
  DELETE FROM public.products WHERE id = 'prod-carottes';

  SELECT COUNT(*) INTO n FROM public.order_items WHERE product_id = 'prod-carottes';
  IF n > 0 THEN
    RAISE EXCEPTION 'ÉCHEC: order_items pointe encore vers le produit supprimé';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.order_items
    WHERE product_id IS NULL AND product_name_snapshot = 'Carottes'
  ) THEN
    RAISE EXCEPTION 'ÉCHEC: historique de commande perdu après suppression produit';
  END IF;
  PERFORM test.pass('suppression produit : historique conservé (product_id NULL)');
END $$;

-- ------------------------------------------------------------------------
-- 12. SETTINGS & ZONES
-- ------------------------------------------------------------------------
DO $$
DECLARE
  cust1 UUID := '11111111-1111-4111-8111-111111111111';
  admin_id UUID;
BEGIN
  -- Lecture publique
  RESET ROLE;
  IF NOT EXISTS (SELECT 1 FROM public.company_settings WHERE id = 1) THEN
    RAISE EXCEPTION 'ÉCHEC: ligne company_settings par défaut absente';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.delivery_zones WHERE id = 'zone-casa') THEN
    RAISE EXCEPTION 'ÉCHEC: zones de livraison absentes (seed non chargé)';
  END IF;

  -- Écriture réservée à l'admin
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', cust1::TEXT, true);
  BEGIN
    UPDATE public.company_settings SET company_name = 'Hack' WHERE id = 1;
    RAISE EXCEPTION 'ÉCHEC: modification settings par un client !';
  EXCEPTION WHEN insufficient_privilege THEN
    PERFORM test.pass('écriture company_settings refusée aux clients');
  END;

  RESET ROLE;
  SELECT id INTO admin_id FROM auth.users WHERE email = 'admin@pontagricole.ma';
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', admin_id::TEXT, true);
  UPDATE public.company_settings
  SET ice = '001234567000012', delivery_days = '{Lundi,Mardi}'
  WHERE id = 1;
  PERFORM test.pass('écriture company_settings par l''admin');
END $$;

-- ------------------------------------------------------------------------
-- 13. SUPPRESSION D'UNE COMMANDE PAR SON PROPRIÉTAIRE
-- ------------------------------------------------------------------------
DO $$
DECLARE
  cust1 UUID := '11111111-1111-4111-8111-111111111111';
  cust2 UUID := '22222222-2222-4222-8222-222222222222';
  order_id UUID;
BEGIN
  SET LOCAL ROLE authenticated;
  PERFORM set_config('request.jwt.claim.sub', cust1::TEXT, true);
  SELECT id INTO order_id FROM public.orders WHERE order_number = 'PA-TEST-0001';

  DELETE FROM public.orders WHERE id = order_id;
  IF EXISTS (SELECT 1 FROM public.order_items WHERE order_id = order_id) THEN
    RAISE EXCEPTION 'ÉCHEC: lignes de commande orphelines après suppression';
  END IF;

  -- Un autre client ne peut pas supprimer une commande étrangère
  PERFORM set_config('request.jwt.claim.sub', cust2::TEXT, true);
  BEGIN
    DELETE FROM public.orders WHERE order_number = 'PA-TEST-0002';
    IF EXISTS (SELECT 1 FROM public.orders WHERE order_number = 'PA-TEST-0002') THEN
      PERFORM test.pass('suppression d''une commande étrangère refusée (RLS)');
    ELSE
      RAISE EXCEPTION 'ÉCHEC: commande étrangère supprimée !';
    END IF;
  EXCEPTION WHEN insufficient_privilege THEN
    PERFORM test.pass('suppression d''une commande étrangère refusée (RLS)');
  END;
END $$;

RESET ROLE;
RAISE NOTICE '=== TOUS LES TESTS SONT PASSÉS ===';

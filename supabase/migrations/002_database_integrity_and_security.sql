-- ========================================================================
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
-- PONT AGRICOLE - MIGRATION 002 : INTÉGRITÉ & SÉCURITÉ (IDEMPOTENTE)
--
-- À exécuter sur toute base existante (et sans danger après 001).
-- Peut être relancée autant de fois que nécessaire.
--
-- Contenu :
--   1. Extensions
--   2. Colonnes manquantes (profiles, businesses, company_settings, zones)
--   3. order_items : quantités décimales (kg) + FK produit supprimable
--   4. Index et unicité des noms d'utilisateur
--   5. Triggers updated_at
--   6. Politiques RLS strictes (remplacement complet des anciennes)
--   7. Triggers de garde (rôle, statut, propriétaire)
--   8. RPC : resolve_business_login, business_username_available,
--            place_order, admin_reset_user_password
--   9. Triggers auth (profil + auto-confirmation) et promotion admin
-- ========================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ========================================================================
-- 2. COLONNES MANQUANTES
-- ========================================================================
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS email TEXT;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS last_seen_at TIMESTAMPTZ;

ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS contact_name TEXT;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS phone TEXT;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS email TEXT;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS google_maps_url TEXT;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS username TEXT;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS ice TEXT;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS last_seen_at TIMESTAMPTZ;

ALTER TABLE public.products ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

ALTER TABLE public.delivery_zones ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

ALTER TABLE public.company_settings ADD COLUMN IF NOT EXISTS city TEXT DEFAULT 'Casablanca';
ALTER TABLE public.company_settings ADD COLUMN IF NOT EXISTS free_delivery_threshold NUMERIC(10, 2) NOT NULL DEFAULT 1200.00;
ALTER TABLE public.company_settings ADD COLUMN IF NOT EXISTS delivery_days TEXT[] NOT NULL DEFAULT '{Lundi,Mardi,Mercredi,Jeudi,Vendredi,Samedi}';
ALTER TABLE public.company_settings ADD COLUMN IF NOT EXISTS order_cutoff_time TEXT NOT NULL DEFAULT '21h00 pour livraison le lendemain matin';
ALTER TABLE public.company_settings ADD COLUMN IF NOT EXISTS ice TEXT;
ALTER TABLE public.company_settings ADD COLUMN IF NOT EXISTS rc TEXT;
ALTER TABLE public.company_settings ADD COLUMN IF NOT EXISTS if_code TEXT;
ALTER TABLE public.company_settings ADD COLUMN IF NOT EXISTS patente TEXT;
ALTER TABLE public.company_settings ADD COLUMN IF NOT EXISTS cnss TEXT;
ALTER TABLE public.company_settings ADD COLUMN IF NOT EXISTS capital TEXT;
ALTER TABLE public.company_settings ADD COLUMN IF NOT EXISTS rib TEXT;

-- Ligne de paramètres par défaut
INSERT INTO public.company_settings (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

-- ========================================================================
-- 3. ORDER ITEMS : décimales + FK produit
-- ========================================================================
ALTER TABLE public.order_items ADD COLUMN IF NOT EXISTS quantity NUMERIC(12, 3);

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'order_items'
      AND column_name = 'quantity'
      AND (data_type <> 'numeric' OR numeric_precision <> 12 OR numeric_scale <> 3)
  ) THEN
    ALTER TABLE public.order_items ALTER COLUMN quantity DROP DEFAULT;
    ALTER TABLE public.order_items ALTER COLUMN quantity TYPE NUMERIC(12, 3) USING quantity::NUMERIC(12, 3);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'order_items' AND column_name = 'unit_price_snapshot'
  ) THEN
    RAISE EXCEPTION 'Colonne order_items.unit_price_snapshot absente : exécutez d''abord 001_initial_schema.sql.';
  END IF;
END $$;

-- product_id nullable : un produit supprimé du catalogue ne casse plus
-- l'historique (le snapshot nom/unité/prix reste dans la ligne de commande).
DO $$
DECLARE
  fk_name TEXT;
  fk_is_set_null BOOLEAN;
BEGIN
  ALTER TABLE public.order_items ALTER COLUMN product_id DROP NOT NULL;

  SELECT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.order_items'::regclass
      AND contype = 'f'
      AND confrelid = 'public.products'::regclass
      AND pg_get_constraintdef(oid) LIKE '%ON DELETE SET NULL%'
  ) INTO fk_is_set_null;

  IF NOT fk_is_set_null THEN
    FOR fk_name IN
      SELECT conname FROM pg_constraint
      WHERE conrelid = 'public.order_items'::regclass
        AND contype = 'f'
        AND confrelid = 'public.products'::regclass
    LOOP
      EXECUTE format('ALTER TABLE public.order_items DROP CONSTRAINT %I', fk_name);
    END LOOP;

    ALTER TABLE public.order_items
      ADD CONSTRAINT order_items_product_id_fkey
      FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE SET NULL;
  END IF;
END $$;

-- ========================================================================
-- 4. INDEX & UNICITÉ
-- ========================================================================
CREATE INDEX IF NOT EXISTS idx_profiles_phone ON public.profiles (phone);
CREATE INDEX IF NOT EXISTS idx_businesses_owner_id ON public.businesses (owner_id);
CREATE INDEX IF NOT EXISTS idx_businesses_approval_status ON public.businesses (approval_status);
CREATE INDEX IF NOT EXISTS idx_businesses_phone ON public.businesses (phone);
CREATE INDEX IF NOT EXISTS idx_products_category_id ON public.products (category_id);
CREATE INDEX IF NOT EXISTS idx_products_is_available ON public.products (is_available);
CREATE INDEX IF NOT EXISTS idx_delivery_zones_city ON public.delivery_zones (city);
CREATE INDEX IF NOT EXISTS idx_orders_customer_id ON public.orders (customer_id);
CREATE INDEX IF NOT EXISTS idx_orders_business_id ON public.orders (business_id);
CREATE INDEX IF NOT EXISTS idx_orders_created_at ON public.orders (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_order_items_order_id ON public.order_items (order_id);
CREATE INDEX IF NOT EXISTS idx_order_items_product_id ON public.order_items (product_id);

CREATE UNIQUE INDEX IF NOT EXISTS businesses_username_active_unique
ON public.businesses (LOWER(btrim(username)))
WHERE username IS NOT NULL AND approval_status <> 'rejected';

-- ========================================================================
-- 5. TRIGGERS UPDATED_AT
-- ========================================================================
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_profiles_updated_at ON public.profiles;
CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_businesses_updated_at ON public.businesses;
CREATE TRIGGER trg_businesses_updated_at
  BEFORE UPDATE ON public.businesses
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_products_updated_at ON public.products;
CREATE TRIGGER trg_products_updated_at
  BEFORE UPDATE ON public.products
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_delivery_zones_updated_at ON public.delivery_zones;
CREATE TRIGGER trg_delivery_zones_updated_at
  BEFORE UPDATE ON public.delivery_zones
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_orders_updated_at ON public.orders;
CREATE TRIGGER trg_orders_updated_at
  BEFORE UPDATE ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_company_settings_updated_at ON public.company_settings;
CREATE TRIGGER trg_company_settings_updated_at
  BEFORE UPDATE ON public.company_settings
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ========================================================================
-- 6. POLITIQUES RLS STRICTES
-- On supprime TOUTES les politiques existantes (y compris les anciennes
-- politiques permissives « readable/insertable/updatable by all ») puis on
-- recrée un jeu canonique minimal.
-- ========================================================================
DO $$
DECLARE
  pol RECORD;
BEGIN
  FOR pol IN
    SELECT schemaname, tablename, policyname
    FROM pg_policies
    WHERE schemaname = 'public'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON %I.%I', pol.policyname, pol.schemaname, pol.tablename);
  END LOOP;
END $$;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role = 'admin'
  );
END;
$$;

-- PROFILES
CREATE POLICY "profiles_select_own_or_admin"
ON public.profiles FOR SELECT
USING (auth.uid() = id OR public.is_admin());

CREATE POLICY "profiles_update_own"
ON public.profiles FOR UPDATE
USING (auth.uid() = id)
WITH CHECK (auth.uid() = id);

-- BUSINESSES
CREATE POLICY "businesses_select_owner_or_admin"
ON public.businesses FOR SELECT
USING (owner_id = auth.uid() OR public.is_admin());

CREATE POLICY "businesses_insert_owner_pending_or_admin"
ON public.businesses FOR INSERT
WITH CHECK (
  public.is_admin()
  OR (owner_id = auth.uid() AND approval_status = 'pending')
);

CREATE POLICY "businesses_update_owner_or_admin"
ON public.businesses FOR UPDATE
USING (owner_id = auth.uid() OR public.is_admin())
WITH CHECK (owner_id = auth.uid() OR public.is_admin());

CREATE POLICY "businesses_delete_admin"
ON public.businesses FOR DELETE
USING (public.is_admin());

-- CATEGORIES
CREATE POLICY "categories_select_public"
ON public.categories FOR SELECT
USING (true);

CREATE POLICY "categories_insert_admin"
ON public.categories FOR INSERT
WITH CHECK (public.is_admin());

CREATE POLICY "categories_update_admin"
ON public.categories FOR UPDATE
USING (public.is_admin())
WITH CHECK (public.is_admin());

CREATE POLICY "categories_delete_admin"
ON public.categories FOR DELETE
USING (public.is_admin());

-- PRODUCTS
CREATE POLICY "products_select_public"
ON public.products FOR SELECT
USING (true);

CREATE POLICY "products_insert_admin"
ON public.products FOR INSERT
WITH CHECK (public.is_admin());

CREATE POLICY "products_update_admin"
ON public.products FOR UPDATE
USING (public.is_admin())
WITH CHECK (public.is_admin());

CREATE POLICY "products_delete_admin"
ON public.products FOR DELETE
USING (public.is_admin());

-- DELIVERY ZONES
CREATE POLICY "zones_select_public"
ON public.delivery_zones FOR SELECT
USING (true);

CREATE POLICY "zones_insert_admin"
ON public.delivery_zones FOR INSERT
WITH CHECK (public.is_admin());

CREATE POLICY "zones_update_admin"
ON public.delivery_zones FOR UPDATE
USING (public.is_admin())
WITH CHECK (public.is_admin());

CREATE POLICY "zones_delete_admin"
ON public.delivery_zones FOR DELETE
USING (public.is_admin());

-- COMPANY SETTINGS
CREATE POLICY "settings_select_public"
ON public.company_settings FOR SELECT
USING (true);

CREATE POLICY "settings_insert_admin"
ON public.company_settings FOR INSERT
WITH CHECK (public.is_admin());

CREATE POLICY "settings_update_admin"
ON public.company_settings FOR UPDATE
USING (public.is_admin())
WITH CHECK (public.is_admin());

CREATE POLICY "settings_delete_admin"
ON public.company_settings FOR DELETE
USING (public.is_admin());

-- ORDERS
CREATE POLICY "orders_select_owner_or_admin"
ON public.orders FOR SELECT
USING (customer_id = auth.uid() OR public.is_admin());

CREATE POLICY "orders_update_admin"
ON public.orders FOR UPDATE
USING (public.is_admin())
WITH CHECK (public.is_admin());

CREATE POLICY "orders_delete_owner_or_admin"
ON public.orders FOR DELETE
USING (customer_id = auth.uid() OR public.is_admin());

-- ORDER ITEMS
CREATE POLICY "order_items_select_via_order"
ON public.order_items FOR SELECT
USING (
  EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.id = order_items.order_id
      AND (o.customer_id = auth.uid() OR public.is_admin())
  )
);

CREATE POLICY "order_items_insert_admin"
ON public.order_items FOR INSERT
WITH CHECK (public.is_admin());

CREATE POLICY "order_items_update_admin"
ON public.order_items FOR UPDATE
USING (public.is_admin())
WITH CHECK (public.is_admin());

CREATE POLICY "order_items_delete_owner_or_admin"
ON public.order_items FOR DELETE
USING (
  public.is_admin()
  OR EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.id = order_items.order_id
      AND o.customer_id = auth.uid()
  )
);

-- ========================================================================
-- 7. TRIGGERS DE GARDE
-- ========================================================================
CREATE OR REPLACE FUNCTION public.guard_profile_role()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NEW.role IS DISTINCT FROM OLD.role AND NOT public.is_admin() THEN
    RAISE EXCEPTION 'Seul un administrateur peut modifier un rôle.'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_profiles_guard_role ON public.profiles;
CREATE TRIGGER trg_profiles_guard_role
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.guard_profile_role();

CREATE OR REPLACE FUNCTION public.guard_business_sensitive_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF (NEW.approval_status IS DISTINCT FROM OLD.approval_status
      OR NEW.owner_id IS DISTINCT FROM OLD.owner_id)
     AND NOT public.is_admin() THEN
    RAISE EXCEPTION 'Seul un administrateur peut modifier le statut ou le propriétaire d''un établissement.'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_businesses_guard ON public.businesses;
CREATE TRIGGER trg_businesses_guard
  BEFORE UPDATE ON public.businesses
  FOR EACH ROW EXECUTE FUNCTION public.guard_business_sensitive_fields();

-- ========================================================================
-- 8. RPC (Remote Procedure Calls)
-- ========================================================================

-- -------------------------------------------------------------------------
-- 8.1 resolve_business_login
-- Résout un identifiant de connexion (username, email ou téléphone) vers
-- l'établissement correspondant, sans exposer la table businesses entière.
-- Retourne les champs strictement nécessaires à la session applicative.
-- -------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.resolve_business_login(identifier TEXT)
RETURNS TABLE (
  id UUID,
  owner_id UUID,
  business_name TEXT,
  business_type TEXT,
  city TEXT,
  delivery_address TEXT,
  contact_name TEXT,
  phone TEXT,
  email TEXT,
  username TEXT,
  ice TEXT,
  approval_status TEXT,
  created_at TIMESTAMPTZ
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT
    b.id,
    b.owner_id,
    b.business_name,
    b.business_type,
    b.city,
    b.delivery_address,
    b.contact_name,
    b.phone,
    b.email,
    b.username,
    b.ice,
    b.approval_status,
    b.created_at
  FROM public.businesses b
  WHERE btrim(COALESCE(identifier, '')) <> ''
    AND (
      lower(btrim(b.username)) = lower(btrim(identifier))
      OR lower(btrim(b.email)) = lower(btrim(identifier))
      OR (
        char_length(regexp_replace(identifier, '[^0-9]', '', 'g')) >= 8
        AND char_length(regexp_replace(COALESCE(b.phone, ''), '[^0-9]', '', 'g')) >= 8
        AND (
          regexp_replace(COALESCE(b.phone, ''), '[^0-9]', '', 'g')
            = regexp_replace(identifier, '[^0-9]', '', 'g')
          OR right(regexp_replace(COALESCE(b.phone, ''), '[^0-9]', '', 'g'), 8)
             = right(regexp_replace(identifier, '[^0-9]', '', 'g'), 8)
          OR right(regexp_replace(identifier, '[^0-9]', '', 'g'),
                   char_length(regexp_replace(COALESCE(b.phone, ''), '[^0-9]', '', 'g')))
             = regexp_replace(COALESCE(b.phone, ''), '[^0-9]', '', 'g')
          OR right(regexp_replace(COALESCE(b.phone, ''), '[^0-9]', '', 'g'),
                   char_length(regexp_replace(identifier, '[^0-9]', '', 'g')))
             = regexp_replace(identifier, '[^0-9]', '', 'g')
        )
      )
    )
  ORDER BY
    (b.approval_status = 'rejected') ASC,
    CASE
      WHEN lower(btrim(b.username)) = lower(btrim(identifier)) THEN 0
      WHEN lower(btrim(b.email)) = lower(btrim(identifier)) THEN 1
      ELSE 2
    END ASC,
    b.created_at DESC
  LIMIT 1;
$$;

-- -------------------------------------------------------------------------
-- 8.2 business_username_available
-- Vérifie la disponibilité d'un nom d'utilisateur (comptes actifs uniquement).
-- -------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.business_username_available(requested_username TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT NOT EXISTS (
    SELECT 1 FROM public.businesses b
    WHERE btrim(COALESCE(requested_username, '')) <> ''
      AND lower(btrim(b.username)) = lower(btrim(requested_username))
      AND b.approval_status <> 'rejected'
  );
$$;

-- -------------------------------------------------------------------------
-- 8.3 place_order
-- Enregistre une commande et ses lignes de façon ATOMIQUE.
-- - Le client ne peut commander que pour lui-même (customer_id = auth.uid()).
-- - Le statut est forcé à « pending » pour les non-admins.
-- - Les totaux sont recalculés côté serveur.
-- - Le numéro de commande est régénéré en cas de collision d'unicité.
-- -------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.place_order(p_order JSONB, p_items JSONB)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_order_id UUID;
  v_customer_id UUID;
  v_business_id UUID;
  v_status TEXT;
  v_delivery_fee NUMERIC(10, 2);
  v_subtotal NUMERIC(10, 2) := 0;
  v_item JSONB;
  v_qty NUMERIC;
  v_price NUMERIC;
  v_order_number TEXT;
  v_attempt INT := 0;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentification requise pour passer une commande.'
      USING ERRCODE = '28000';
  END IF;

  v_customer_id := NULLIF(p_order->>'customer_id', '')::UUID;
  IF v_customer_id IS NULL THEN
    RAISE EXCEPTION 'customer_id est requis.';
  END IF;

  IF v_customer_id <> auth.uid() AND NOT public.is_admin() THEN
    RAISE EXCEPTION 'Vous ne pouvez passer une commande que pour votre propre compte.'
      USING ERRCODE = '42501';
  END IF;

  IF jsonb_typeof(p_items) IS DISTINCT FROM 'array' OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'La commande doit contenir au moins un article.';
  END IF;

  v_status := LOWER(COALESCE(NULLIF(p_order->>'status', ''), 'pending'));
  IF v_status NOT IN ('pending', 'confirmed', 'preparing', 'delivering', 'delivered', 'cancelled') THEN
    v_status := 'pending';
  END IF;
  IF NOT public.is_admin() AND v_status <> 'pending' THEN
    v_status := 'pending';
  END IF;

  v_business_id := NULLIF(p_order->>'business_id', '')::UUID;
  v_delivery_fee := GREATEST(0, COALESCE(NULLIF(p_order->>'delivery_fee', '')::NUMERIC, 0));

  -- Recalcul serveur du sous-total
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_qty := NULLIF(v_item->>'quantity', '')::NUMERIC;
    v_price := COALESCE(NULLIF(v_item->>'unit_price_snapshot', '')::NUMERIC, 0);
    IF v_qty IS NULL OR v_qty <= 0 THEN
      RAISE EXCEPTION 'Quantité invalide pour l''article « % ».',
        COALESCE(v_item->>'product_name_snapshot', '?');
    END IF;
    IF v_price < 0 THEN
      RAISE EXCEPTION 'Prix unitaire invalide pour l''article « % ».',
        COALESCE(v_item->>'product_name_snapshot', '?');
    END IF;
    v_subtotal := v_subtotal + ROUND(v_qty * v_price, 2);
  END LOOP;
  v_subtotal := ROUND(v_subtotal, 2);

  v_order_id := NULLIF(p_order->>'id', '')::UUID;

  LOOP
    v_attempt := v_attempt + 1;
    v_order_number := COALESCE(
      NULLIF(p_order->>'order_number', ''),
      'PA-' || TO_CHAR(NOW(), 'YYYYMMDD') || '-' ||
      LPAD((FLOOR(RANDOM() * 9000) + 1000)::TEXT, 4, '0')
    );

    BEGIN
      INSERT INTO public.orders (
        id, order_number, customer_id, business_id, status,
        delivery_address, delivery_city, requested_delivery_date,
        subtotal, delivery_fee, total, customer_notes
      ) VALUES (
        COALESCE(v_order_id, gen_random_uuid()),
        v_order_number,
        v_customer_id,
        v_business_id,
        v_status,
        COALESCE(NULLIF(p_order->>'delivery_address', ''), 'Casablanca'),
        COALESCE(NULLIF(p_order->>'delivery_city', ''), 'Casablanca'),
        COALESCE(NULLIF(p_order->>'requested_delivery_date', '')::DATE, CURRENT_DATE),
        v_subtotal,
        v_delivery_fee,
        ROUND(v_subtotal + v_delivery_fee, 2),
        NULLIF(p_order->>'customer_notes', '')
      );
      EXIT;
    EXCEPTION WHEN unique_violation THEN
      IF v_attempt >= 5 THEN
        RAISE EXCEPTION 'Numéro de commande déjà utilisé, veuillez réessayer.';
      END IF;
      v_order_id := NULL;
      p_order := jsonb_set(
        p_order,
        '{order_number}',
        to_jsonb('PA-' || TO_CHAR(NOW(), 'YYYYMMDDHH24MISS') || '-' ||
                 LPAD((FLOOR(RANDOM() * 900) + 100)::TEXT, 3, '0'))
      );
    END;
  END LOOP;

  IF v_order_id IS NULL THEN
    SELECT o.id INTO v_order_id
    FROM public.orders o
    WHERE o.order_number = v_order_number;
  END IF;

  INSERT INTO public.order_items (
    id, order_id, product_id, product_name_snapshot,
    unit_snapshot, unit_price_snapshot, quantity, line_total
  )
  SELECT
    COALESCE(NULLIF(it.value->>'id', '')::UUID, gen_random_uuid()),
    v_order_id,
    NULLIF(it.value->>'product_id', ''),
    COALESCE(NULLIF(it.value->>'product_name_snapshot', ''), 'Produit'),
    COALESCE(NULLIF(it.value->>'unit_snapshot', ''), 'kg'),
    GREATEST(0, COALESCE(NULLIF(it.value->>'unit_price_snapshot', '')::NUMERIC, 0)),
    (it.value->>'quantity')::NUMERIC(12, 3),
    ROUND(
      GREATEST(0, COALESCE(NULLIF(it.value->>'unit_price_snapshot', '')::NUMERIC, 0))
      * (it.value->>'quantity')::NUMERIC,
      2
    )
  FROM jsonb_array_elements(p_items) AS it(value);

  RETURN v_order_id;
END;
$$;

-- -------------------------------------------------------------------------
-- 8.4 admin_reset_user_password
-- Réinitialise le mot de passe Supabase Auth d'un utilisateur et déconnecte
-- toutes ses sessions. Réservé aux administrateurs (vérifié en base).
-- -------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_reset_user_password(target_user_id UUID, new_password TEXT)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_clean TEXT := btrim(COALESCE(new_password, ''));
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Action réservée exclusivement à l''administrateur.'
      USING ERRCODE = '42501';
  END IF;

  IF char_length(v_clean) < 6 THEN
    RAISE EXCEPTION 'Le mot de passe doit comporter au moins 6 caractères.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM auth.users u WHERE u.id = target_user_id) THEN
    RAISE EXCEPTION 'Utilisateur cible introuvable.';
  END IF;

  UPDATE auth.users
  SET encrypted_password = crypt(v_clean, gen_salt('bf')),
      updated_at = NOW()
  WHERE id = target_user_id;

  -- Déconnexion de tous les appareils de l'utilisateur cible
  DELETE FROM auth.refresh_tokens WHERE user_id = target_user_id;
  DELETE FROM auth.sessions WHERE user_id = target_user_id;
END;
$$;

-- Droits d'exécution explicites
GRANT EXECUTE ON FUNCTION public.resolve_business_login(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.business_username_available(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.place_order(JSONB, JSONB) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_reset_user_password(UUID, TEXT) TO authenticated;

-- ========================================================================
-- 9. TRIGGERS AUTH & PROMOTION ADMIN
-- ========================================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, phone, role, email)
  VALUES (
    NEW.id,
    COALESCE(NULLIF(NEW.raw_user_meta_data->>'full_name', ''), 'Nouveau Client Pro'),
    COALESCE(NEW.raw_user_meta_data->>'phone', ''),
    'customer',
    COALESCE(NULLIF(NEW.email, ''), NEW.raw_user_meta_data->>'email')
  )
  ON CONFLICT (id) DO UPDATE SET
    full_name = EXCLUDED.full_name,
    phone = EXCLUDED.phone,
    email = EXCLUDED.email;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

CREATE OR REPLACE FUNCTION public.auto_confirm_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  NEW.email_confirmed_at = COALESCE(NEW.email_confirmed_at, NOW());
  NEW.confirmed_at = COALESCE(NEW.confirmed_at, NOW());
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_auto_confirm_user ON auth.users;
CREATE TRIGGER trigger_auto_confirm_user
  BEFORE INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.auto_confirm_new_user();

UPDATE auth.users
SET email_confirmed_at = COALESCE(email_confirmed_at, NOW()),
    confirmed_at = COALESCE(confirmed_at, NOW())
WHERE email_confirmed_at IS NULL;

-- Promotion de l'administrateur : adresses EXACTES uniquement.
-- (L'ancien ILIKE '%admin%' promouvait n'importe quel compte contenant « admin ».)
UPDATE public.profiles p
SET role = 'admin', updated_at = NOW()
FROM auth.users u
WHERE p.id = u.id
  AND lower(u.email) IN ('admin@pontagricole.ma', 'achrafabouziad@gmail.com');

-- =====================================================================
-- WherAreThey security fix (run once in the Supabase SQL editor)
-- =====================================================================
-- Fixes two problems in the committed policies:
--   1. "Users can update own profile." had no column restriction, so any
--      signed-in user could set their own role to 'admin'.
--   2. "Public profiles are viewable by everyone." exposed every user's
--      email and phone number to anyone, even signed-out visitors.
--
-- Safe to re-run. Does not change any app code paths:
--   - users can still edit their own name (profile_screen)
--   - admins can still change roles (admin_dashboard_screen)
--   - families can still see the contact details of a finder who reported
--     a sighting on their case (sighting_details_screen)
-- =====================================================================

-- Helper: is the current user staff? SECURITY DEFINER avoids RLS recursion.
CREATE OR REPLACE FUNCTION public.is_staff(min_role text DEFAULT 'moderator')
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = auth.uid()
      AND (
        p.role = 'admin'
        OR (min_role = 'moderator' AND p.role = 'moderator')
      )
  );
$$;

-- ---------------------------------------------------------------------
-- 1. Block role escalation
-- ---------------------------------------------------------------------
-- Only admins (or the service role / SQL editor, where auth.uid() is null)
-- may change a profile's role. Everyone else gets an error.
CREATE OR REPLACE FUNCTION public.prevent_role_escalation()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.role IS DISTINCT FROM OLD.role
     AND auth.uid() IS NOT NULL
     AND NOT public.is_staff('admin') THEN
    RAISE EXCEPTION 'Only admins can change roles';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS profiles_prevent_role_escalation ON public.profiles;
CREATE TRIGGER profiles_prevent_role_escalation
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.prevent_role_escalation();

-- Same guard for inserts: new profiles can't be created as staff by users.
CREATE OR REPLACE FUNCTION public.prevent_role_on_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND NEW.role <> 'user' AND NOT public.is_staff('admin') THEN
    NEW.role := 'user';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS profiles_prevent_role_on_insert ON public.profiles;
CREATE TRIGGER profiles_prevent_role_on_insert
  BEFORE INSERT ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.prevent_role_on_insert();

-- ---------------------------------------------------------------------
-- 2. Stop exposing every profile to the public
-- ---------------------------------------------------------------------
DROP POLICY IF EXISTS "Public profiles are viewable by everyone." ON public.profiles;
DROP POLICY IF EXISTS "Public profiles are viewable by everyone" ON public.profiles;

DROP POLICY IF EXISTS "Profiles visible to self, staff and families of a sighting" ON public.profiles;
CREATE POLICY "Profiles visible to self, staff and families of a sighting"
  ON public.profiles FOR SELECT
  USING (
    auth.uid() = id
    OR public.is_staff('moderator')
    OR EXISTS (
      SELECT 1 FROM public.notifications n
      WHERE n.user_id = auth.uid()
        AND n.metadata ->> 'finder_id' = public.profiles.id::text
    )
  );

-- ---------------------------------------------------------------------
-- After running: sign in as a normal user in the app and confirm
--   (a) editing your name still works,
--   (b) a sighting notification still shows the finder's details,
--   (c) the admin dashboard still lists users for an admin account.
-- ---------------------------------------------------------------------

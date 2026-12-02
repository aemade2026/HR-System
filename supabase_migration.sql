-- ============================================================================
-- Supabase Migration for HR System  |  project: kvcvjmbxfjpqwypcauaw
-- Idempotent: safe to run more than once. No data is dropped.
-- ============================================================================
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ---------------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.companies (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  tax_number TEXT,
  subscription_plan TEXT DEFAULT 'basic',
  is_active BOOLEAN DEFAULT true,
  company_lat NUMERIC,
  company_lng NUMERIC,
  allowed_radius_meters NUMERIC DEFAULT 50,
  status TEXT DEFAULT 'pending',
  manager_name TEXT,
  manager_phone TEXT,
  manager_email TEXT,
  manager_pin TEXT,
  manager_pin_hash TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.employees (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  employee_code TEXT,
  first_name TEXT,
  last_name TEXT,
  email TEXT,
  phone TEXT,
  department TEXT,
  job_title TEXT,
  role TEXT,
  salary NUMERIC DEFAULT 0,
  hire_date TEXT,
  status TEXT DEFAULT 'active',
  shift_start TEXT DEFAULT '08:00',
  shift_end TEXT DEFAULT '16:00',
  housing_allowance NUMERIC DEFAULT 0,
  transport_allowance NUMERIC DEFAULT 0,
  other_allowances NUMERIC DEFAULT 0,
  insurance_percent NUMERIC DEFAULT 11,
  leave_balance NUMERIC DEFAULT 20,
  sales_target NUMERIC DEFAULT 0,
  sales_achieved NUMERIC DEFAULT 0,
  commission_rate NUMERIC DEFAULT 0,
  salary_status TEXT DEFAULT 'processing',
  pin TEXT,
  pin_hash TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.departments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  name_en TEXT,
  code TEXT,
  description TEXT,
  manager_id TEXT,
  manager_name TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.attendance (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE,
  employee_id UUID REFERENCES public.employees(id) ON DELETE CASCADE,
  date TEXT NOT NULL,
  check_in TEXT,
  check_out TEXT,
  actual_hours NUMERIC DEFAULT 0,
  late_minutes INTEGER DEFAULT 0,
  early_leave_minutes INTEGER DEFAULT 0,
  overtime_hours NUMERIC DEFAULT 0,
  status TEXT DEFAULT 'present',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.leaves (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE,
  employee_id UUID REFERENCES public.employees(id) ON DELETE CASCADE,
  leave_type TEXT DEFAULT 'annual',
  start_date TEXT,
  end_date TEXT,
  reason TEXT,
  status TEXT DEFAULT 'pending',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE,
  employee_id UUID REFERENCES public.employees(id) ON DELETE CASCADE,
  request_type TEXT,
  subject TEXT,            -- kept for legacy compat, must stay nullable
  details JSONB,
  status TEXT DEFAULT 'pending',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.adjustments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE,
  employee_id UUID REFERENCES public.employees(id) ON DELETE CASCADE,
  adjustment_type TEXT DEFAULT 'bonus',
  amount NUMERIC DEFAULT 0,
  effective_date TEXT,
  status TEXT DEFAULT 'approved',
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE,
  action TEXT NOT NULL,
  target TEXT,
  target_id TEXT,
  details TEXT,
  performed_by JSONB,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- ---------------------------------------------------------------------------
-- 2. Patch columns on pre-existing tables
-- ---------------------------------------------------------------------------
ALTER TABLE public.companies
  ADD COLUMN IF NOT EXISTS tax_number TEXT,
  ADD COLUMN IF NOT EXISTS subscription_plan TEXT DEFAULT 'basic',
  ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT true,
  ADD COLUMN IF NOT EXISTS company_lat NUMERIC,
  ADD COLUMN IF NOT EXISTS company_lng NUMERIC,
  ADD COLUMN IF NOT EXISTS allowed_radius_meters NUMERIC DEFAULT 50,
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS manager_name TEXT,
  ADD COLUMN IF NOT EXISTS manager_phone TEXT,
  ADD COLUMN IF NOT EXISTS manager_email TEXT,
  ADD COLUMN IF NOT EXISTS manager_pin TEXT,
  ADD COLUMN IF NOT EXISTS manager_pin_hash TEXT;

ALTER TABLE public.employees
  ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS employee_code TEXT,
  ADD COLUMN IF NOT EXISTS pin TEXT,
  ADD COLUMN IF NOT EXISTS pin_hash TEXT,
  ADD COLUMN IF NOT EXISTS shift_start TEXT DEFAULT '08:00',
  ADD COLUMN IF NOT EXISTS shift_end TEXT DEFAULT '16:00',
  ADD COLUMN IF NOT EXISTS housing_allowance NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS transport_allowance NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS other_allowances NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS insurance_percent NUMERIC DEFAULT 11,
  ADD COLUMN IF NOT EXISTS leave_balance NUMERIC DEFAULT 20,
  ADD COLUMN IF NOT EXISTS sales_target NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS sales_achieved NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS commission_rate NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS salary_status TEXT DEFAULT 'processing';

ALTER TABLE public.departments
  ADD COLUMN IF NOT EXISTS name_en TEXT,
  ADD COLUMN IF NOT EXISTS code TEXT,
  ADD COLUMN IF NOT EXISTS description TEXT,
  ADD COLUMN IF NOT EXISTS manager_id TEXT,
  ADD COLUMN IF NOT EXISTS manager_name TEXT;

ALTER TABLE public.attendance
  ADD COLUMN IF NOT EXISTS actual_hours NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS late_minutes INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS early_leave_minutes INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS overtime_hours NUMERIC DEFAULT 0;

ALTER TABLE public.leaves
  ADD COLUMN IF NOT EXISTS reviewed_by TEXT;

ALTER TABLE public.requests
  ADD COLUMN IF NOT EXISTS request_type TEXT,
  ADD COLUMN IF NOT EXISTS subject TEXT,
  ADD COLUMN IF NOT EXISTS details JSONB,
  ADD COLUMN IF NOT EXISTS reviewed_by TEXT,
  ADD COLUMN IF NOT EXISTS review_notes TEXT,
  ADD COLUMN IF NOT EXISTS reviewed_at TIMESTAMPTZ;

ALTER TABLE public.audit_logs
  ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS action TEXT,
  ADD COLUMN IF NOT EXISTS target TEXT,
  ADD COLUMN IF NOT EXISTS target_id TEXT,
  ADD COLUMN IF NOT EXISTS details TEXT,
  ADD COLUMN IF NOT EXISTS performed_by JSONB,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT now();

DO $$
DECLARE r RECORD;
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
     WHERE table_schema = 'public' AND table_name = 'audit_logs'
       AND column_name = 'performed_by' AND data_type = 'uuid'
  ) THEN
    FOR r IN (
      SELECT con.conname
        FROM pg_constraint con
        JOIN pg_class rel ON rel.oid = con.conrelid
        JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace
        JOIN pg_attribute att ON att.attrelid = rel.oid AND att.attnum = ANY(con.conkey)
       WHERE nsp.nspname = 'public' AND rel.relname = 'audit_logs'
         AND con.contype = 'f' AND att.attname = 'performed_by'
    ) LOOP
      EXECUTE format('ALTER TABLE public.audit_logs DROP CONSTRAINT IF EXISTS %I;', r.conname);
    END LOOP;

    ALTER TABLE public.audit_logs
      ALTER COLUMN performed_by TYPE JSONB
      USING CASE WHEN performed_by IS NULL THEN NULL ELSE to_jsonb(performed_by::text) END;
  END IF;

  IF EXISTS (
    SELECT 1 FROM information_schema.columns
     WHERE table_schema = 'public' AND table_name = 'audit_logs'
       AND column_name = 'target_id' AND data_type = 'uuid'
  ) THEN
    ALTER TABLE public.audit_logs
      ALTER COLUMN target_id TYPE TEXT USING target_id::text;
  END IF;
END $$;

ALTER TABLE public.audit_logs ALTER COLUMN target_id DROP NOT NULL;

-- ---------------------------------------------------------------------------
-- 3. THE ACTUAL BUG FIX
-- The client (api.js) inserts only: company_id, employee_id, request_type,
-- details, status, created_at. A legacy NOT NULL constraint on
-- requests.subject made every insert fail with 22P02/23502.
-- ---------------------------------------------------------------------------
ALTER TABLE public.requests ALTER COLUMN subject DROP NOT NULL;
ALTER TABLE public.requests ALTER COLUMN request_type DROP NOT NULL;

-- ---------------------------------------------------------------------------
-- 4. PIN hashing for existing rows (columns are then hidden from the client)
-- ---------------------------------------------------------------------------
UPDATE public.employees
   SET pin_hash = crypt(TRIM(pin), gen_salt('bf'))
 WHERE pin IS NOT NULL AND TRIM(pin) <> '' AND pin_hash IS NULL;

UPDATE public.companies
   SET manager_pin_hash = crypt(TRIM(manager_pin), gen_salt('bf'))
 WHERE manager_pin IS NOT NULL AND TRIM(manager_pin) <> '' AND manager_pin_hash IS NULL;

-- ---------------------------------------------------------------------------
-- 5. RLS
-- ---------------------------------------------------------------------------
ALTER TABLE public.companies   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.employees   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.departments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.leaves      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.requests    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.adjustments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs  ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE r RECORD;
BEGIN
  FOR r IN (
    SELECT tablename, policyname FROM pg_policies
     WHERE schemaname = 'public'
       AND tablename IN ('companies','employees','departments','attendance',
                         'leaves','requests','adjustments','audit_logs')
  ) LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I;', r.policyname, r.tablename);
  END LOOP;
END $$;

-- ---------------------------------------------------------------------------
-- 6. Grants (client reads restricted column lists; secrets stay server-side)
-- ---------------------------------------------------------------------------
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM authenticated;

GRANT SELECT (
  id, company_id, user_id, employee_code, first_name, last_name, email, phone,
  department, job_title, role, salary, hire_date, status, shift_start, shift_end,
  housing_allowance, transport_allowance, other_allowances, insurance_percent,
  leave_balance, sales_target, sales_achieved, commission_rate, salary_status,
  created_at, updated_at
) ON public.employees TO authenticated;
GRANT INSERT, UPDATE, DELETE ON public.employees TO authenticated;

GRANT SELECT (
  id, name, tax_number, subscription_plan, is_active, company_lat, company_lng,
  allowed_radius_meters, status, manager_name, manager_phone, manager_email,
  created_at, updated_at
) ON public.companies TO authenticated;
GRANT INSERT, UPDATE, DELETE ON public.companies TO authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.departments TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.attendance  TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.leaves      TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.requests    TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.adjustments TO authenticated;
GRANT SELECT, INSERT ON public.audit_logs TO authenticated;

-- ---------------------------------------------------------------------------
-- 7. Helper functions
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.my_company_id()
RETURNS UUID LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT company_id FROM public.employees
   WHERE user_id = auth.uid() AND status = 'active' LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.my_employee_id()
RETURNS UUID LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT id FROM public.employees
   WHERE user_id = auth.uid() AND status = 'active' LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.my_role()
RETURNS TEXT LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT role::text FROM public.employees
   WHERE user_id = auth.uid() AND status = 'active' LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.is_manager_or_admin()
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT COALESCE(public.my_role() IN ('manager','admin','hr','programmer'), false);
$$;

-- ---------------------------------------------------------------------------
-- 8. Policies
-- ---------------------------------------------------------------------------
CREATE POLICY companies_select ON public.companies FOR SELECT TO authenticated
  USING (id = public.my_company_id() OR public.my_role() = 'programmer');
CREATE POLICY companies_insert ON public.companies FOR INSERT TO authenticated
  WITH CHECK (public.my_role() = 'programmer');
CREATE POLICY companies_update ON public.companies FOR UPDATE TO authenticated
  USING ((id = public.my_company_id() AND public.is_manager_or_admin()) OR public.my_role() = 'programmer')
  WITH CHECK ((id = public.my_company_id() AND public.is_manager_or_admin()) OR public.my_role() = 'programmer');
CREATE POLICY companies_delete ON public.companies FOR DELETE TO authenticated
  USING (public.my_role() = 'programmer');

CREATE POLICY employees_select ON public.employees FOR SELECT TO authenticated
  USING ((company_id = public.my_company_id()
          AND (id = public.my_employee_id() OR public.is_manager_or_admin()))
         OR public.my_role() = 'programmer');
CREATE POLICY employees_insert ON public.employees FOR INSERT TO authenticated
  WITH CHECK ((company_id = public.my_company_id() AND public.is_manager_or_admin())
              OR public.my_role() = 'programmer');
CREATE POLICY employees_update ON public.employees FOR UPDATE TO authenticated
  USING ((company_id = public.my_company_id() AND public.is_manager_or_admin())
         OR public.my_role() = 'programmer')
  WITH CHECK ((company_id = public.my_company_id() AND public.is_manager_or_admin())
              OR public.my_role() = 'programmer');
CREATE POLICY employees_delete ON public.employees FOR DELETE TO authenticated
  USING ((company_id = public.my_company_id() AND public.is_manager_or_admin())
         OR public.my_role() = 'programmer');

CREATE POLICY departments_select ON public.departments FOR SELECT TO authenticated
  USING (company_id = public.my_company_id() OR public.my_role() = 'programmer');
CREATE POLICY departments_manage ON public.departments FOR ALL TO authenticated
  USING (company_id = public.my_company_id() AND public.is_manager_or_admin())
  WITH CHECK (company_id = public.my_company_id() AND public.is_manager_or_admin());

CREATE POLICY attendance_select ON public.attendance FOR SELECT TO authenticated
  USING (company_id = public.my_company_id()
         AND (employee_id = public.my_employee_id() OR public.is_manager_or_admin()));
CREATE POLICY attendance_insert ON public.attendance FOR INSERT TO authenticated
  WITH CHECK (company_id = public.my_company_id()
              AND (employee_id = public.my_employee_id() OR public.is_manager_or_admin()));
CREATE POLICY attendance_update ON public.attendance FOR UPDATE TO authenticated
  USING (company_id = public.my_company_id()
         AND (employee_id = public.my_employee_id() OR public.is_manager_or_admin()))
  WITH CHECK (company_id = public.my_company_id()
              AND (employee_id = public.my_employee_id() OR public.is_manager_or_admin()));
CREATE POLICY attendance_delete ON public.attendance FOR DELETE TO authenticated
  USING (company_id = public.my_company_id() AND public.is_manager_or_admin());

CREATE POLICY leaves_select ON public.leaves FOR SELECT TO authenticated
  USING (company_id = public.my_company_id()
         AND (employee_id = public.my_employee_id() OR public.is_manager_or_admin()));
CREATE POLICY leaves_insert ON public.leaves FOR INSERT TO authenticated
  WITH CHECK (company_id = public.my_company_id()
              AND ((employee_id = public.my_employee_id() AND status = 'pending')
                   OR public.is_manager_or_admin()));
CREATE POLICY leaves_update ON public.leaves FOR UPDATE TO authenticated
  USING (company_id = public.my_company_id() AND public.is_manager_or_admin())
  WITH CHECK (company_id = public.my_company_id() AND public.is_manager_or_admin());
CREATE POLICY leaves_delete ON public.leaves FOR DELETE TO authenticated
  USING (company_id = public.my_company_id() AND public.is_manager_or_admin());

CREATE POLICY requests_select ON public.requests FOR SELECT TO authenticated
  USING (company_id = public.my_company_id()
         AND (employee_id = public.my_employee_id() OR public.is_manager_or_admin()));
CREATE POLICY requests_insert ON public.requests FOR INSERT TO authenticated
  WITH CHECK (company_id = public.my_company_id()
              AND ((employee_id = public.my_employee_id() AND status = 'pending')
                   OR public.is_manager_or_admin()));
CREATE POLICY requests_update ON public.requests FOR UPDATE TO authenticated
  USING (company_id = public.my_company_id() AND public.is_manager_or_admin())
  WITH CHECK (company_id = public.my_company_id() AND public.is_manager_or_admin());
CREATE POLICY requests_delete ON public.requests FOR DELETE TO authenticated
  USING (company_id = public.my_company_id() AND public.is_manager_or_admin());

CREATE POLICY adjustments_select ON public.adjustments FOR SELECT TO authenticated
  USING (company_id = public.my_company_id()
         AND (employee_id = public.my_employee_id() OR public.is_manager_or_admin()));
CREATE POLICY adjustments_manage ON public.adjustments FOR ALL TO authenticated
  USING (company_id = public.my_company_id() AND public.is_manager_or_admin())
  WITH CHECK (company_id = public.my_company_id() AND public.is_manager_or_admin());

CREATE POLICY audit_logs_insert ON public.audit_logs FOR INSERT TO authenticated
  WITH CHECK (company_id = public.my_company_id() OR public.my_role() = 'programmer');
CREATE POLICY audit_logs_select ON public.audit_logs FOR SELECT TO authenticated
  USING ((company_id = public.my_company_id() AND public.is_manager_or_admin())
         OR public.my_role() = 'programmer');

-- ---------------------------------------------------------------------------
-- 9. RPC functions used by the client
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.register_new_tenant(
  p_name TEXT, p_tax_number TEXT, p_manager_name TEXT,
  p_manager_phone TEXT, p_manager_email TEXT, p_manager_pin TEXT
)
RETURNS UUID LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_company_id UUID;
BEGIN
  INSERT INTO public.companies
    (name, tax_number, status, is_active, manager_name, manager_phone, manager_email, manager_pin_hash)
  VALUES
    (p_name, p_tax_number, 'pending', false, p_manager_name, p_manager_phone,
     LOWER(TRIM(p_manager_email)), crypt(p_manager_pin, gen_salt('bf')))
  RETURNING id INTO v_company_id;
  RETURN v_company_id;
END;
$$;
GRANT EXECUTE ON FUNCTION public.register_new_tenant(TEXT,TEXT,TEXT,TEXT,TEXT,TEXT) TO anon, authenticated;

CREATE OR REPLACE FUNCTION public.resolve_login_email(p_identifier TEXT, p_company_id UUID DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
DECLARE
  v_clean TEXT := TRIM(COALESCE(p_identifier, ''));
  v_matches INTEGER := 0;
  v_email TEXT;
BEGIN
  IF v_clean = '' THEN RETURN jsonb_build_object('status','not_found'); END IF;
  IF POSITION('@' IN v_clean) > 0 THEN
    RETURN jsonb_build_object('status','ok','email',LOWER(v_clean));
  END IF;

  IF p_company_id IS NOT NULL THEN
    SELECT COUNT(*), MIN(u.email) INTO v_matches, v_email
      FROM public.employees e JOIN auth.users u ON u.id = e.user_id
     WHERE UPPER(TRIM(e.employee_code)) = UPPER(v_clean)
       AND e.status = 'active' AND e.company_id = p_company_id;
  END IF;

  IF v_matches = 0 THEN
    SELECT COUNT(*), MIN(u.email) INTO v_matches, v_email
      FROM public.employees e JOIN auth.users u ON u.id = e.user_id
     WHERE UPPER(TRIM(e.employee_code)) = UPPER(v_clean) AND e.status = 'active';
  END IF;

  IF v_matches = 1 AND v_email IS NOT NULL THEN
    RETURN jsonb_build_object('status','ok','email',LOWER(v_email));
  ELSIF v_matches > 1 THEN
    RETURN jsonb_build_object('status','ambiguous');
  ELSE
    RETURN jsonb_build_object('status','not_found');
  END IF;
END;
$$;
REVOKE ALL ON FUNCTION public.resolve_login_email(TEXT, UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.resolve_login_email(TEXT, UUID) TO anon, authenticated;

-- ---------------------------------------------------------------------------
-- 10. Verify
-- ---------------------------------------------------------------------------
SELECT 'migration_ok' AS status;
SELECT table_name, column_name, is_nullable, data_type
  FROM information_schema.columns
 WHERE table_schema = 'public'
   AND table_name IN ('requests','attendance','audit_logs')
 ORDER BY table_name, ordinal_position;
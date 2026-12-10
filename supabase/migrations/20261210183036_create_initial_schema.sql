-- Phase 1 schema: profiles, teacher onboarding, availability, booking/scheduling,
-- sessions, reviews, notifications, and billing/commission.
-- Auth identity = Firebase UID via Supabase Third-Party Auth (see Documents/architecture-phase1.md §1.0).
-- All "owner" ids are `text` (Firebase UID), not `uuid`/`auth.users`.
-- Written to be rerunnable: tables/indexes use IF NOT EXISTS, policies are dropped then recreated.

create extension if not exists postgis;
create extension if not exists pgcrypto;

-- ───────────────────────── Tables ─────────────────────────

create table if not exists public.profiles (
  id text primary key,
  role text not null check (role in ('parent', 'teacher', 'admin')),
  full_name text,
  email text,
  phone text,
  phone_verified_at timestamptz,
  address_text text,
  address_verified_at timestamptz,
  avatar_url text,
  created_at timestamptz not null default now()
);

create table if not exists public.children (
  id uuid primary key default gen_random_uuid(),
  parent_id text not null references public.profiles(id) on delete cascade,
  name text not null,
  age int,
  grade_level text,
  notes text
);

create table if not exists public.teacher_profiles (
  id text primary key references public.profiles(id) on delete cascade,
  bio text,
  years_experience int,
  subjects text[] not null default '{}',
  grade_levels text[] not null default '{}',
  hourly_rate numeric,
  home_location geography(Point, 4326),
  service_radius_km numeric,
  verification_status text not null default 'pending_docs'
    check (verification_status in ('pending_docs', 'interview_scheduled', 'interview_done', 'approved', 'rejected')),
  commission_percent numeric not null default 15,
  payment_link_url text,
  onboarded_at timestamptz
);

create table if not exists public.teacher_documents (
  id uuid primary key default gen_random_uuid(),
  teacher_id text not null references public.teacher_profiles(id) on delete cascade,
  doc_type text not null check (doc_type in ('degree', 'certificate', 'id_proof', 'experience_letter')),
  file_path text not null,
  uploaded_at timestamptz not null default now(),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected'))
);

create table if not exists public.teacher_interviews (
  id uuid primary key default gen_random_uuid(),
  teacher_id text not null references public.teacher_profiles(id) on delete cascade,
  scheduled_at timestamptz,
  meeting_link text,
  interviewer_admin_id text references public.profiles(id),
  outcome text not null default 'pending' check (outcome in ('pending', 'pass', 'fail')),
  notes text
);

create table if not exists public.teacher_availability_rules (
  id uuid primary key default gen_random_uuid(),
  teacher_id text not null references public.teacher_profiles(id) on delete cascade,
  weekday int not null check (weekday between 0 and 6),
  start_time time,
  end_time time,
  is_day_off boolean not null default false
);

create table if not exists public.teacher_availability_exceptions (
  id uuid primary key default gen_random_uuid(),
  teacher_id text not null references public.teacher_profiles(id) on delete cascade,
  date date not null,
  type text not null check (type in ('leave', 'extra_slot')),
  start_time time,
  end_time time,
  reason text,
  status text not null default 'n/a' check (status in ('requested', 'approved_by_parent', 'n/a'))
);

create table if not exists public.student_verifications (
  id uuid primary key default gen_random_uuid(),
  parent_id text not null references public.profiles(id) on delete cascade,
  child_id uuid references public.children(id) on delete set null,
  phone_call_status text,
  phone_call_notes text,
  address_proof_path text,
  verified_by_admin_id text references public.profiles(id),
  verified_at timestamptz
);

create table if not exists public.demo_requests (
  id uuid primary key default gen_random_uuid(),
  parent_id text not null references public.profiles(id) on delete cascade,
  child_id uuid not null references public.children(id) on delete cascade,
  teacher_id text not null references public.teacher_profiles(id) on delete cascade,
  subject text not null,
  preferred_slot timestamptz,
  status text not null default 'requested' check (status in ('requested', 'accepted', 'declined', 'completed')),
  created_at timestamptz not null default now()
);

create table if not exists public.recurring_schedules (
  id uuid primary key default gen_random_uuid(),
  parent_id text not null references public.profiles(id) on delete cascade,
  child_id uuid not null references public.children(id) on delete cascade,
  teacher_id text not null references public.teacher_profiles(id) on delete cascade,
  subject text not null,
  weekday int not null check (weekday between 0 and 6),
  start_time time not null,
  end_time time not null,
  rate_per_hour numeric not null,
  active boolean not null default true,
  started_at timestamptz not null default now()
);

create table if not exists public.sessions (
  id uuid primary key default gen_random_uuid(),
  schedule_id uuid not null references public.recurring_schedules(id) on delete cascade,
  date date not null,
  start_time time not null,
  end_time time not null,
  status text not null default 'scheduled'
    check (status in ('scheduled', 'in_progress', 'completed', 'cancelled', 'rescheduled', 'missed')),
  cancelled_reason text,
  actual_start_at timestamptz,
  actual_end_at timestamptz,
  started_by text references public.profiles(id)
);

create table if not exists public.commission_invoices (
  id uuid primary key default gen_random_uuid(),
  teacher_id text not null references public.teacher_profiles(id) on delete cascade,
  period_start date not null,
  period_end date not null,
  total_session_amount numeric not null default 0,
  commission_percent numeric not null,
  commission_amount numeric not null default 0,
  status text not null default 'pending' check (status in ('pending', 'paid', 'overdue')),
  razorpay_order_id text,
  razorpay_payment_id text,
  paid_at timestamptz
);

create table if not exists public.session_payments (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null unique references public.sessions(id) on delete cascade,
  amount numeric not null,
  status text not null default 'pending' check (status in ('pending', 'paid', 'disputed')),
  payment_method text check (payment_method in ('upi', 'google_pay', 'razorpay_link', 'cash')),
  marked_by text references public.profiles(id),
  paid_at timestamptz,
  commission_invoice_id uuid references public.commission_invoices(id) on delete set null
);

create table if not exists public.commission_invoice_items (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.commission_invoices(id) on delete cascade,
  session_id uuid not null references public.sessions(id) on delete cascade,
  session_amount numeric not null,
  commission_amount numeric not null
);

create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  teacher_id text not null references public.teacher_profiles(id) on delete cascade,
  parent_id text not null references public.profiles(id) on delete cascade,
  session_id uuid not null references public.sessions(id) on delete cascade,
  rating int not null check (rating between 1 and 5),
  comment text,
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id text not null references public.profiles(id) on delete cascade,
  type text not null,
  payload jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

-- ───────────────────────── Helpers ─────────────────────────

create or replace function public.current_uid()
returns text
language sql
stable
as $$
  select auth.jwt() ->> 'sub';
$$;

create or replace function public.is_admin()
returns boolean
language sql
stable
as $$
  select exists (
    select 1 from public.profiles
    where id = public.current_uid() and role = 'admin'
  );
$$;

-- ───────────────────────── Indexes ─────────────────────────

create index if not exists idx_teacher_profiles_home_location on public.teacher_profiles using gist (home_location);
create index if not exists idx_children_parent_id on public.children (parent_id);
create index if not exists idx_teacher_documents_teacher_id on public.teacher_documents (teacher_id);
create index if not exists idx_teacher_interviews_teacher_id on public.teacher_interviews (teacher_id);
create index if not exists idx_availability_rules_teacher_id on public.teacher_availability_rules (teacher_id);
create index if not exists idx_availability_exceptions_teacher_id on public.teacher_availability_exceptions (teacher_id);
create index if not exists idx_student_verifications_parent_id on public.student_verifications (parent_id);
create index if not exists idx_demo_requests_parent_id on public.demo_requests (parent_id);
create index if not exists idx_demo_requests_teacher_id on public.demo_requests (teacher_id);
create index if not exists idx_recurring_schedules_parent_id on public.recurring_schedules (parent_id);
create index if not exists idx_recurring_schedules_teacher_id on public.recurring_schedules (teacher_id);
create index if not exists idx_sessions_schedule_id on public.sessions (schedule_id);
create index if not exists idx_commission_invoices_teacher_id on public.commission_invoices (teacher_id);
create index if not exists idx_commission_invoice_items_invoice_id on public.commission_invoice_items (invoice_id);
create index if not exists idx_reviews_teacher_id on public.reviews (teacher_id);
create index if not exists idx_notifications_user_id on public.notifications (user_id);

-- ───────────────────────── RLS ─────────────────────────

alter table public.profiles enable row level security;
alter table public.children enable row level security;
alter table public.teacher_profiles enable row level security;
alter table public.teacher_documents enable row level security;
alter table public.teacher_interviews enable row level security;
alter table public.teacher_availability_rules enable row level security;
alter table public.teacher_availability_exceptions enable row level security;
alter table public.student_verifications enable row level security;
alter table public.demo_requests enable row level security;
alter table public.recurring_schedules enable row level security;
alter table public.sessions enable row level security;
alter table public.commission_invoices enable row level security;
alter table public.session_payments enable row level security;
alter table public.commission_invoice_items enable row level security;
alter table public.reviews enable row level security;
alter table public.notifications enable row level security;

-- profiles
drop policy if exists profiles_select_own_or_admin on public.profiles;
create policy profiles_select_own_or_admin on public.profiles
  for select using (id = current_uid() or is_admin());
drop policy if exists profiles_select_public_approved_teacher on public.profiles;
create policy profiles_select_public_approved_teacher on public.profiles
  for select using (
    role = 'teacher' and exists (
      select 1 from public.teacher_profiles tp
      where tp.id = profiles.id and tp.verification_status = 'approved'
    )
  );
drop policy if exists profiles_insert_own on public.profiles;
create policy profiles_insert_own on public.profiles
  for insert with check (id = current_uid());
drop policy if exists profiles_update_own_or_admin on public.profiles;
create policy profiles_update_own_or_admin on public.profiles
  for update using (id = current_uid() or is_admin());

-- children
drop policy if exists children_all_owner_or_admin on public.children;
create policy children_all_owner_or_admin on public.children
  for all using (parent_id = current_uid() or is_admin())
  with check (parent_id = current_uid() or is_admin());

-- teacher_profiles
drop policy if exists teacher_profiles_select on public.teacher_profiles;
create policy teacher_profiles_select on public.teacher_profiles
  for select using (id = current_uid() or is_admin() or verification_status = 'approved');
drop policy if exists teacher_profiles_write_own_or_admin on public.teacher_profiles;
create policy teacher_profiles_write_own_or_admin on public.teacher_profiles
  for all using (id = current_uid() or is_admin())
  with check (id = current_uid() or is_admin());

-- teacher_documents
drop policy if exists teacher_documents_owner_or_admin on public.teacher_documents;
create policy teacher_documents_owner_or_admin on public.teacher_documents
  for all using (teacher_id = current_uid() or is_admin())
  with check (teacher_id = current_uid() or is_admin());

-- teacher_interviews
drop policy if exists teacher_interviews_select on public.teacher_interviews;
create policy teacher_interviews_select on public.teacher_interviews
  for select using (teacher_id = current_uid() or is_admin());
drop policy if exists teacher_interviews_write_admin on public.teacher_interviews;
create policy teacher_interviews_write_admin on public.teacher_interviews
  for insert with check (is_admin());
drop policy if exists teacher_interviews_update_admin on public.teacher_interviews;
create policy teacher_interviews_update_admin on public.teacher_interviews
  for update using (is_admin());

-- availability (public read so parents can see open slots; teacher/admin write)
drop policy if exists availability_rules_select_public on public.teacher_availability_rules;
create policy availability_rules_select_public on public.teacher_availability_rules
  for select using (true);
drop policy if exists availability_rules_write_owner_or_admin on public.teacher_availability_rules;
create policy availability_rules_write_owner_or_admin on public.teacher_availability_rules
  for all using (teacher_id = current_uid() or is_admin())
  with check (teacher_id = current_uid() or is_admin());

drop policy if exists availability_exceptions_select_public on public.teacher_availability_exceptions;
create policy availability_exceptions_select_public on public.teacher_availability_exceptions
  for select using (true);
drop policy if exists availability_exceptions_write_owner_or_admin on public.teacher_availability_exceptions;
create policy availability_exceptions_write_owner_or_admin on public.teacher_availability_exceptions
  for all using (teacher_id = current_uid() or is_admin())
  with check (teacher_id = current_uid() or is_admin());

-- student_verifications
drop policy if exists student_verifications_owner_or_admin on public.student_verifications;
create policy student_verifications_owner_or_admin on public.student_verifications
  for all using (parent_id = current_uid() or is_admin())
  with check (parent_id = current_uid() or is_admin());

-- demo_requests
drop policy if exists demo_requests_select on public.demo_requests;
create policy demo_requests_select on public.demo_requests
  for select using (parent_id = current_uid() or teacher_id = current_uid() or is_admin());
drop policy if exists demo_requests_insert on public.demo_requests;
create policy demo_requests_insert on public.demo_requests
  for insert with check (parent_id = current_uid());
drop policy if exists demo_requests_update on public.demo_requests;
create policy demo_requests_update on public.demo_requests
  for update using (parent_id = current_uid() or teacher_id = current_uid() or is_admin());

-- recurring_schedules
drop policy if exists recurring_schedules_select on public.recurring_schedules;
create policy recurring_schedules_select on public.recurring_schedules
  for select using (parent_id = current_uid() or teacher_id = current_uid() or is_admin());
drop policy if exists recurring_schedules_write on public.recurring_schedules;
create policy recurring_schedules_write on public.recurring_schedules
  for all using (parent_id = current_uid() or teacher_id = current_uid() or is_admin())
  with check (parent_id = current_uid() or teacher_id = current_uid() or is_admin());

-- sessions
drop policy if exists sessions_select on public.sessions;
create policy sessions_select on public.sessions
  for select using (
    is_admin() or exists (
      select 1 from public.recurring_schedules rs
      where rs.id = sessions.schedule_id
        and (rs.parent_id = current_uid() or rs.teacher_id = current_uid())
    )
  );
drop policy if exists sessions_update_teacher_or_admin on public.sessions;
create policy sessions_update_teacher_or_admin on public.sessions
  for update using (
    is_admin() or exists (
      select 1 from public.recurring_schedules rs
      where rs.id = sessions.schedule_id and rs.teacher_id = current_uid()
    )
  );

-- commission_invoices
drop policy if exists commission_invoices_select on public.commission_invoices;
create policy commission_invoices_select on public.commission_invoices
  for select using (teacher_id = current_uid() or is_admin());
drop policy if exists commission_invoices_update on public.commission_invoices;
create policy commission_invoices_update on public.commission_invoices
  for update using (teacher_id = current_uid() or is_admin());
drop policy if exists commission_invoices_insert_admin on public.commission_invoices;
create policy commission_invoices_insert_admin on public.commission_invoices
  for insert with check (is_admin());

-- session_payments
drop policy if exists session_payments_select on public.session_payments;
create policy session_payments_select on public.session_payments
  for select using (
    is_admin() or exists (
      select 1 from public.sessions s
      join public.recurring_schedules rs on rs.id = s.schedule_id
      where s.id = session_payments.session_id
        and (rs.parent_id = current_uid() or rs.teacher_id = current_uid())
    )
  );
drop policy if exists session_payments_write on public.session_payments;
create policy session_payments_write on public.session_payments
  for all using (
    is_admin() or exists (
      select 1 from public.sessions s
      join public.recurring_schedules rs on rs.id = s.schedule_id
      where s.id = session_payments.session_id
        and (rs.parent_id = current_uid() or rs.teacher_id = current_uid())
    )
  )
  with check (
    is_admin() or exists (
      select 1 from public.sessions s
      join public.recurring_schedules rs on rs.id = s.schedule_id
      where s.id = session_payments.session_id
        and (rs.parent_id = current_uid() or rs.teacher_id = current_uid())
    )
  );

-- commission_invoice_items
drop policy if exists commission_invoice_items_select on public.commission_invoice_items;
create policy commission_invoice_items_select on public.commission_invoice_items
  for select using (
    is_admin() or exists (
      select 1 from public.commission_invoices ci
      where ci.id = commission_invoice_items.invoice_id and ci.teacher_id = current_uid()
    )
  );

-- reviews
drop policy if exists reviews_select_public on public.reviews;
create policy reviews_select_public on public.reviews
  for select using (true);
drop policy if exists reviews_insert_parent on public.reviews;
create policy reviews_insert_parent on public.reviews
  for insert with check (parent_id = current_uid());
drop policy if exists reviews_update_owner_or_admin on public.reviews;
create policy reviews_update_owner_or_admin on public.reviews
  for update using (parent_id = current_uid() or is_admin());

-- notifications
drop policy if exists notifications_select_own_or_admin on public.notifications;
create policy notifications_select_own_or_admin on public.notifications
  for select using (user_id = current_uid() or is_admin());
drop policy if exists notifications_update_own on public.notifications;
create policy notifications_update_own on public.notifications
  for update using (user_id = current_uid());

-- ───────────────────────── RPC: search_teachers ─────────────────────────

create or replace function public.search_teachers(
  p_lat double precision,
  p_lng double precision,
  p_subject text default null,
  p_grade_level text default null,
  p_radius_km double precision default null
)
returns table (
  teacher_id text,
  full_name text,
  avatar_url text,
  bio text,
  years_experience int,
  hourly_rate numeric,
  subjects text[],
  grade_levels text[],
  distance_km double precision
)
language sql
stable
as $$
  select
    tp.id as teacher_id,
    p.full_name,
    p.avatar_url,
    tp.bio,
    tp.years_experience,
    tp.hourly_rate,
    tp.subjects,
    tp.grade_levels,
    ST_Distance(tp.home_location, ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography) / 1000 as distance_km
  from public.teacher_profiles tp
  join public.profiles p on p.id = tp.id
  where tp.verification_status = 'approved'
    and (p_subject is null or p_subject = any(tp.subjects))
    and (p_grade_level is null or p_grade_level = any(tp.grade_levels))
    and tp.home_location is not null
    and ST_DWithin(
      tp.home_location,
      ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography,
      coalesce(p_radius_km, tp.service_radius_km) * 1000
    )
  order by distance_km asc;
$$;

-- Loan Manager schema
-- Run this once in the Supabase SQL editor on a new, empty project.
-- Row Level Security stays enabled. Do not disable it.

create extension if not exists "uuid-ossp";

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and role = 'admin'
  );
$$;

comment on function public.is_admin() is
  'True when the signed-in user has an admin profile. Security definer avoids RLS recursion.';

-- ---------------------------------------------------------------------------
-- Profiles
-- id matches auth.users.id for real accounts. Demo investors in seed.sql
-- are profiles without a login, so there is no foreign key to auth.users.
-- ---------------------------------------------------------------------------

create table public.profiles (
  id uuid primary key,
  email text,
  full_name text,
  role text not null default 'investor' check (role in ('admin', 'investor')),
  admin_fee_percent numeric not null default 40 check (admin_fee_percent >= 0 and admin_fee_percent <= 100),
  created_at timestamptz not null default timezone('utc'::text, now())
);

alter table public.profiles enable row level security;

create policy "profiles_select_own_or_admin"
  on public.profiles
  for select
  to authenticated
  using (auth.uid() = id or public.is_admin());

create policy "profiles_insert_own_investor_or_admin"
  on public.profiles
  for insert
  to authenticated
  with check (
    public.is_admin()
    or (
      auth.uid() = id
      and role = 'investor'
      and admin_fee_percent = 40
    )
  );

-- Investors do not edit profiles. admin_fee_percent is copied onto new loans,
-- so a self-serve update would change the administrator's share.
create policy "profiles_update_admin"
  on public.profiles
  for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create policy "profiles_delete_admin"
  on public.profiles
  for delete
  to authenticated
  using (public.is_admin());

-- Block signed-in users from changing role, email, or the admin fee.
-- The SQL editor and the service role have a null auth.uid(), so an
-- operator can still promote the first account with an UPDATE.
create or replace function public.prevent_role_escalation()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is not null and not public.is_admin() then
    if new.role is distinct from old.role
       or new.email is distinct from old.email
       or new.admin_fee_percent is distinct from old.admin_fee_percent
       or new.id is distinct from old.id then
      raise exception 'Only an admin can change role, email, or admin fee';
    end if;
  end if;
  return new;
end;
$$;

create trigger profiles_prevent_role_escalation
  before update on public.profiles
  for each row
  execute procedure public.prevent_role_escalation();

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, email, full_name, role)
  values (
    new.id,
    new.email,
    coalesce(nullif(new.raw_user_meta_data->>'full_name', ''), split_part(new.email, '@', 1)),
    'investor'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row
  execute procedure public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Clients (borrowers)
-- ---------------------------------------------------------------------------

create table public.clients (
  id uuid primary key default uuid_generate_v4(),
  full_name text not null,
  document_id text not null unique,
  phone text,
  email text,
  address text,
  city text,
  id_photo_url text,
  created_at timestamptz not null default timezone('utc'::text, now())
);

alter table public.clients enable row level security;

create policy "clients_admin_all"
  on public.clients
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- The investor read policy is created after public.loans exists.

-- ---------------------------------------------------------------------------
-- Loans
-- ---------------------------------------------------------------------------

create table public.loans (
  id uuid primary key default uuid_generate_v4(),
  legacy_id integer unique,
  client_id uuid not null references public.clients(id),
  investor_id uuid not null references public.profiles(id),
  amount numeric not null check (amount > 0),
  interest_rate numeric not null check (interest_rate >= 0),
  admin_fee_percent numeric not null default 40 check (admin_fee_percent >= 0 and admin_fee_percent <= 100),
  start_date date not null,
  cutoff_day integer not null check (cutoff_day between 1 and 31),
  status text not null default 'active' check (status in ('active', 'paid', 'defaulted', 'completed')),
  promissory_note_url text,
  transfer_proof_url text,
  paid_until date,
  created_at timestamptz not null default timezone('utc'::text, now())
);

create index loans_client_id_idx on public.loans (client_id);
create index loans_investor_id_idx on public.loans (investor_id);
create index loans_status_idx on public.loans (status);

alter table public.loans enable row level security;

create policy "loans_admin_all"
  on public.loans
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create policy "loans_investor_select_own"
  on public.loans
  for select
  to authenticated
  using (auth.uid() = investor_id);

create policy "clients_investor_select_own"
  on public.clients
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.loans
      where loans.client_id = clients.id
        and loans.investor_id = auth.uid()
    )
  );

-- ---------------------------------------------------------------------------
-- Payments
-- ---------------------------------------------------------------------------

create table public.payments (
  id uuid primary key default uuid_generate_v4(),
  loan_id uuid not null references public.loans(id) on delete cascade,
  amount numeric not null check (amount > 0),
  payment_date date not null,
  payment_type text not null default 'interest' check (payment_type in ('interest', 'capital', 'principal', 'fee', 'abono')),
  notes text,
  is_late boolean not null default false,
  late_fee_waived boolean not null default false,
  proof_url text,
  created_at timestamptz not null default timezone('utc'::text, now())
);

create index payments_loan_id_idx on public.payments (loan_id);

alter table public.payments enable row level security;

create policy "payments_admin_all"
  on public.payments
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create policy "payments_investor_select_own"
  on public.payments
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.loans
      where loans.id = payments.loan_id
        and loans.investor_id = auth.uid()
    )
  );

-- ---------------------------------------------------------------------------
-- Investor wallet movements
-- type: payout (withdrawal), reinvestment (earnings moved into capital),
--       injection (new external capital).
-- fund_source: earnings or capital.
-- ---------------------------------------------------------------------------

create table public.investor_payouts (
  id uuid primary key default uuid_generate_v4(),
  investor_id uuid not null references public.profiles(id),
  amount numeric not null check (amount > 0),
  date date not null default (timezone('utc'::text, now()))::date,
  type text not null default 'payout' check (type in ('payout', 'reinvestment', 'injection')),
  fund_source text not null default 'earnings' check (fund_source in ('earnings', 'capital')),
  notes text,
  proof_url text,
  created_at timestamptz not null default timezone('utc'::text, now())
);

create index investor_payouts_investor_id_idx on public.investor_payouts (investor_id);

alter table public.investor_payouts enable row level security;

create policy "payouts_admin_all"
  on public.investor_payouts
  for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create policy "payouts_investor_select_own"
  on public.investor_payouts
  for select
  to authenticated
  using (auth.uid() = investor_id);

-- ---------------------------------------------------------------------------
-- Loan application drafts
-- ---------------------------------------------------------------------------

create table public.loan_applications (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid references auth.users(id) default auth.uid(),
  step integer not null default 1,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create index loan_applications_user_id_idx on public.loan_applications (user_id);

alter table public.loan_applications enable row level security;

create policy "drafts_owner_or_admin"
  on public.loan_applications
  for all
  to authenticated
  using (auth.uid() = user_id or public.is_admin())
  with check (auth.uid() = user_id or public.is_admin());

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger loan_applications_touch_updated_at
  before update on public.loan_applications
  for each row
  execute procedure public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Private documents bucket
-- Identity photos, signed notes, and transfer proofs are not world-readable.
-- Paths are clients/<client_id>_..., loans/<client_id>_..., and
-- payments/<loan_id>_... . Listing uses this SELECT policy, so an investor
-- only sees files for borrowers on their own loans. Writes are admin-only.
-- ---------------------------------------------------------------------------

create or replace function public.can_read_document(object_name text)
returns boolean
language sql
stable
security invoker
set search_path = public
as $$
  select
    public.is_admin()
    or exists (
      select 1
      from public.loans
      where loans.investor_id = auth.uid()
        and (
          starts_with(object_name, 'clients/' || loans.client_id::text || '_')
          or starts_with(object_name, 'loans/' || loans.client_id::text || '_')
          or starts_with(object_name, 'payments/' || loans.id::text || '_')
        )
    );
$$;

insert into storage.buckets (id, name, public)
values ('documents', 'documents', false)
on conflict (id) do update set public = false;

create policy "documents_select_admin_or_own_loan"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'documents'
    and public.can_read_document(storage.objects.name)
  );

create policy "documents_admin_insert"
  on storage.objects
  for insert
  to authenticated
  with check (bucket_id = 'documents' and public.is_admin());

create policy "documents_admin_update"
  on storage.objects
  for update
  to authenticated
  using (bucket_id = 'documents' and public.is_admin())
  with check (bucket_id = 'documents' and public.is_admin());

create policy "documents_admin_delete"
  on storage.objects
  for delete
  to authenticated
  using (bucket_id = 'documents' and public.is_admin());

-- Supabase API roles. RLS still decides which rows each role can see.
-- anon is granted so the keep-alive ping can run; with no anon policies it sees zero rows.
grant select, insert, update, delete on
  public.profiles,
  public.clients,
  public.loans,
  public.payments,
  public.investor_payouts,
  public.loan_applications
to anon, authenticated, service_role;

grant execute on function public.is_admin() to anon, authenticated, service_role;

revoke all on function public.can_read_document(text) from public;
grant execute on function public.can_read_document(text) to authenticated, service_role;

-- After the first person signs up, promote them from the SQL editor:
--   update public.profiles
--   set role = 'admin', full_name = 'Admin Demo'
--   where email = 'you@example.com';

-- Fictional sample data for local demos. None of these people, documents,
-- phones, emails, or amounts are real. Safe to skip in a production project.
-- Run after supabase/migrations/20241204000000_initial_schema.sql.

insert into public.profiles (id, email, full_name, role, admin_fee_percent)
values
  (
    '11111111-1111-4111-8111-111111111111',
    'investor.demo.1@example.com',
    'Inversionista Demo 1',
    'investor',
    40
  ),
  (
    '22222222-2222-4222-8222-222222222222',
    'investor.demo.2@example.com',
    'Inversionista Demo 2',
    'investor',
    30
  )
on conflict (id) do nothing;

insert into public.clients (id, full_name, document_id, phone, email, address, city)
values
  (
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
    'Cliente Demo 1',
    'DEMO-0001',
    '555-0101',
    'cliente.demo.1@example.com',
    'Calle 10 # 20-30',
    'Ciudad Demo'
  ),
  (
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
    'Cliente Demo 2',
    'DEMO-0002',
    '555-0102',
    'cliente.demo.2@example.com',
    'Carrera 5 # 6-70',
    'Ciudad Demo'
  )
on conflict (id) do nothing;

insert into public.loans (
  id, legacy_id, client_id, investor_id, amount, interest_rate, admin_fee_percent,
  start_date, cutoff_day, status, paid_until
)
values
  (
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1',
    1,
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
    '11111111-1111-4111-8111-111111111111',
    250000,
    5,
    40,
    '2024-06-15',
    15,
    'active',
    '2024-07-15'
  ),
  (
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
    2,
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
    '22222222-2222-4222-8222-222222222222',
    180000,
    4,
    30,
    '2024-03-01',
    1,
    'paid',
    '2024-04-01'
  )
on conflict (id) do nothing;

insert into public.payments (id, loan_id, amount, payment_date, payment_type, notes, is_late, late_fee_waived)
values
  (
    'cccccccc-cccc-4ccc-8ccc-ccccccccccc1',
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1',
    12500,
    '2024-07-10',
    'interest',
    'Cuota demo al dia',
    false,
    false
  ),
  (
    'cccccccc-cccc-4ccc-8ccc-ccccccccccc2',
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
    7200,
    '2024-03-28',
    'interest',
    'Cuota demo',
    false,
    false
  ),
  (
    'cccccccc-cccc-4ccc-8ccc-ccccccccccc3',
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
    180000,
    '2024-04-02',
    'capital',
    'Saldo de capital demo',
    false,
    false
  )
on conflict (id) do nothing;

insert into public.investor_payouts (id, investor_id, amount, date, type, fund_source, notes)
values
  (
    'dddddddd-dddd-4ddd-8ddd-ddddddddddd1',
    '11111111-1111-4111-8111-111111111111',
    300000,
    '2024-06-01',
    'injection',
    'capital',
    'Aporte de capital demo'
  ),
  (
    'dddddddd-dddd-4ddd-8ddd-ddddddddddd2',
    '11111111-1111-4111-8111-111111111111',
    5000,
    '2024-08-01',
    'reinvestment',
    'earnings',
    'Reinversion demo'
  ),
  (
    'dddddddd-dddd-4ddd-8ddd-ddddddddddd3',
    '22222222-2222-4222-8222-222222222222',
    4000,
    '2024-04-15',
    'payout',
    'earnings',
    'Retiro demo'
  )
on conflict (id) do nothing;

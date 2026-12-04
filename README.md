# Loan Manager

Loan Manager is a small-lender workspace for tracking borrowers, loans, payments, and investor capital. The interface is in Spanish and the product name shown in the app is **ZALDO**. It is aimed at a personal or family lending operation: one administrator runs the book, and investors (socios) can see the loans funded with their money.

Everything in `supabase/seed.sql` is fictional. Do not load real client files into a public repository.

## What it does

- **Borrowers.** Name, identity-document number, phone, email, address, and an optional photo of the document.
- **Loans.** Principal, monthly interest rate, cutoff day, status (`active`, `paid`, `defaulted`, `completed`), and the investor whose capital funded the loan.
- **Payments.** Interest, principal, or a late fee, with an optional proof image. A payment can be marked as a waived late fee.
- **Late fees.** Interest is due within 8 days of the cutoff. After that, the promissory note states a daily late fee of 10% of that month's interest installment. The fee split between the administrator and the investor follows each loan's `admin_fee_percent` (default 40% to the administrator).
- **Investors and wallet.** Each investor has an earnings balance and a capital balance. The administrator can record a withdrawal, a reinvestment of earnings back into capital, or an external capital injection.
- **Documents.** The loan wizard generates a PDF promissory note (pagaré). The app also generates payment receipts and a debt-clearance letter (paz y salvo) when a loan is fully paid.
- **Drafts.** An unfinished loan application can be saved and resumed.
- **Roles.** `admin` sees the whole book. `investor` sees only their own loans, the related borrowers, payments, and wallet movements.

## Stack

- [Next.js](https://nextjs.org) 16 (App Router) and React 19
- TypeScript, Tailwind CSS, shadcn/ui
- [Supabase](https://supabase.com): Postgres, Auth, and Storage
- jsPDF for promissory notes, receipts, and clearance letters
- Optional deploy target: Vercel, including a daily cron that pings the database

## Setup

1. Install dependencies:

   ```bash
   npm install
   ```

2. Copy the environment template and fill in your own project. Use placeholders until the Supabase project exists. Do not commit `.env.local`.

   ```bash
   cp env.example .env.local
   ```

3. Create a Supabase project and, in the SQL editor, run:

   - `supabase/migrations/20241204000000_initial_schema.sql`
   - optionally `supabase/seed.sql` (fictional borrowers and investors only)

   The migration enables Row Level Security on every table, adds policies, creates the signup trigger, and creates a **private** `documents` bucket. Do not run any script that disables RLS.

4. In Supabase Auth, enable the email provider and create an account from the app's login page (or from the Auth dashboard). New accounts are investors. Promote yours from the SQL editor:

   ```sql
   update public.profiles
   set role = 'admin', full_name = 'Admin Demo'
   where email = 'you@example.com';
   ```

5. Start the app:

   ```bash
   npm run dev
   ```

   Open [http://localhost:3000](http://localhost:3000) and sign in. Admins land on `/dashboard`. Investors land on `/dashboard/investor`.

Demo investors in the seed file have no Auth user, so they cannot log in. They exist so the admin dashboard has something to show. Create real investor users in Auth, then set `profiles.role` to `investor` (the default) and `admin_fee_percent` to the share you keep from their interest.

## Deploy

1. Push the project to Git and import it in Vercel.
2. Set the same variables as `env.example`:

   - `NEXT_PUBLIC_SUPABASE_URL`
   - `NEXT_PUBLIC_SUPABASE_ANON_KEY`
   - `CRON_SECRET` (a long random string)

3. `vercel.json` schedules `GET /api/cron/keep-alive` once a day. Vercel sends `Authorization: Bearer <CRON_SECRET>` when `CRON_SECRET` is set. The route returns 401 when the header is missing or wrong, including when the secret was never configured. The query only checks that the database answers; it does not return rows.

4. In the Supabase dashboard, add your production URL to the Auth redirect allow list if you enable email confirmation links.

The anon key is meant for the browser. Protection comes from Row Level Security, not from hiding that key. Never ship the service-role key in `NEXT_PUBLIC_*` or in client code.

## Security model

| Actor | Access |
| --- | --- |
| Anonymous | No table access. The keep-alive route requires `CRON_SECRET`. |
| Investor | Own profile, own loans, borrowers on those loans, payments and wallet rows for those loans. |
| Admin | Full access to clients, loans, payments, payouts, drafts, and profiles. |
| Documents | Private bucket. Admins upload and can read every file. Investors can list and open only files for borrowers on their own loans (`clients/<client_id>_…`, `loans/<client_id>_…`, `payments/<loan_id>_…`), via a 10-minute signed URL. |

A signed-in user cannot change their own `role`, `email`, or `admin_fee_percent`. Promote accounts from the SQL editor. The first profile created by the signup trigger is an investor, with the default 40% admin fee.

Identity photos and signed notes are stored as object paths, not public URLs.

## Publishing this tree

This app was prepared so it can be published **without** the private git history. Create a new empty repository and add the files from this branch (for example with an orphan commit). Do not push the history of a private deployment. If any password, API key, or client record ever lived in that history, rotate it before the public repo exists. History on the old remote is still readable even after later commits delete the files.

## Scripts

```bash
npm run dev     # local development
npm run build   # production build
npm run start   # serve the production build
npm run lint    # eslint
```

## License

MIT. Copyright Eduardo Diaz. See [LICENSE](LICENSE).

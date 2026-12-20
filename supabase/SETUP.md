# Cloud synchronization setup — 3D-Ryl Factory

## Decision

Use **a dedicated Supabase project** for 3D-Ryl Factory (Auth + PostgreSQL + Row Level Security). Do not point this app at Bitey/BiteFixes production data. The Bitey repositories demonstrate a working Supabase Auth pattern, but this is a separate business with customer, stock, cost and order data that deserves its own project and access boundary.

The existing repository `3d-ryl-factory` is the public marketing site. Its Cloudflare Worker currently only serves static assets; it is not a database/API. Keep it as the public website and make the admin/customer app consume the dedicated Supabase project.

## What is already present

- `3d-Ryl-Factory-app`: responsive admin prototype, Spanish/Portuguese, product/customer/sales screens, backup export, PWA and desktop/Android packaging configuration.
- The current app stores products, customers and sales in browser `localStorage`. That data does not sync and has no user login.
- `3d-ryl-factory`: public catalogue/marketing site with a static-assets Worker; no D1 database, auth or order API is configured.
- `bitey-web`: contains a Supabase Auth client pattern and a public publishable key. It is useful as a technical reference only; do not reuse its production project for this business.
- `bitefixes-backend` and `bitey-enterprise-app`: separate backend/enterprise architecture; do not merge this business's operational records into those services.

## Create the cloud project

1. Create a new Supabase project named **3D-Ryl Factory**. Keep it on the free plan initially; do not enable paid add-ons or billing upgrades.
2. In Supabase SQL Editor, run `supabase/migrations/001_initial.sql` from this repository.
3. In Authentication settings, enable email/password sign-in and email confirmation.
4. Create your owner account using the email you want to use as the factory administrator.
5. In SQL Editor, find your account UUID:
   ```sql
   select id, email from auth.users where email = 'YOUR_ADMIN_EMAIL';
   ```
6. Create the business and grant the owner role (replace the UUID):
   ```sql
   insert into public.businesses (name) values ('3D-Ryl Factory') returning id;
   ```
   Copy the returned business UUID, then run:
   ```sql
   insert into public.business_members (business_id, user_id, role)
   values ('YOUR_BUSINESS_UUID', 'YOUR_AUTH_USER_UUID', 'owner');
   ```
7. Copy the project URL and **publishable/anon key** from Project Settings → API. These two values may be used by the browser client. Never place a `service_role` key or database password in the app, GitHub, Windows EXE or APK.

## Security model

- Owner/admin/staff can manage products, customers, orders and internal cost records.
- Customers authenticate and can only read their own orders.
- Customers browse `public_catalog`, which deliberately excludes internal costs and exact inventory.
- Customer orders go through `place_order()`, which checks availability and stock and records price/cost snapshots atomically.
- Admin roles are assigned in SQL by the owner; a customer cannot promote themselves.
- All app clients (web, Windows and Android) use the same project URL and publishable key. That is what makes records appear across devices.

## Before enabling live sync

The app still needs its login screen, role-aware navigation, cloud repository adapter, first-time local-data import and conflict/error handling wired to this schema. Do not advertise synchronization as active until those client changes are completed and tested with two devices and separate admin/customer accounts.

## Backup and migration

Keep the existing JSON export. Before first cloud sync, export local data and review it. A later import step should map local products/customers/sales to the cloud schema and ask before uploading duplicates.

# Cloud synchronization setup — 3D-Ryl Factory

## Decision

Use **a dedicated Supabase project** for 3D-Ryl Factory (Auth + PostgreSQL + Row Level Security). Do not point this app at Bitey/BiteFixes production data. The Bitey repositories demonstrate useful Supabase Auth and server-side persistence patterns, but this is a separate business with customer, stock, cost and order data that deserves its own project and access boundary.

The repository `3d-ryl-factory` is the public marketing site. Its Cloudflare Worker currently serves static assets; it is not a database/API. Keep it as the public website and make the admin/customer app consume the dedicated Supabase project.

## What is already present

- `3d-Ryl-Factory-app`: responsive admin prototype, Spanish/Portuguese, product/customer/sales screens, backup export, PWA and desktop/Android packaging configuration.
- The current app stores products, customers and sales in browser `localStorage`. That data does not sync and has no user login.
- `3d-ryl-factory`: public catalogue/marketing site with a static-assets Worker; no D1 database, auth or order API is configured.
- `bitey-web`: contains a Supabase Auth client pattern. It is a technical reference only; do not reuse its production project for this business.
- `bitefixes-backend` and `bitey-enterprise-app`: separate backend/enterprise architecture; do not merge this business's operational records into those services.

## Create the cloud project

1. Create a new Supabase project named **3D-Ryl Factory**. Keep it on the free plan initially; do not enable paid add-ons or billing upgrades.
2. In Supabase SQL Editor, run these migrations **in numerical order**:
   - `supabase/migrations/001_initial.sql`
   - `supabase/migrations/002_security_hardening.sql`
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
7. Copy the project URL and **publishable key** from Project Settings → API. These two values may be used by the browser client. Never place a `service_role` key or database password in the app, GitHub, Windows EXE or APK.

## Security model

- Only `owner` and `admin` memberships can manage products, customers, orders, memberships and internal cost records.
- Customers authenticate and can only read their own orders.
- Customers browse `public_catalog`, which deliberately excludes internal costs and exact inventory.
- Customer orders go through `public.place_order()`. The public RPC runs as invoker and delegates the privileged transaction to a helper in the non-exposed `private` schema. It checks product publication and stock and records price/cost snapshots atomically.
- Privileged helper functions use an empty `search_path`, fully qualified table references, and restricted execute grants.
- Keep the `private` schema out of Supabase's exposed API schemas. Do not expose `service_role` credentials to any client.
- Admin roles are assigned by the owner; a customer cannot promote themselves.
- All app clients (web, Windows and Android) will use the same project URL and publishable key. That is what makes records appear across devices.

## Before enabling live sync

The app still needs its login screen, role-aware navigation, cloud repository adapter, first-time local-data import and conflict/error handling wired to this schema. Do not advertise synchronization as active until those client changes are completed and tested with two devices and separate admin/customer accounts.

## Verification checklist

After applying both migrations, verify:
- anonymous users can read only the published public catalogue;
- anonymous users cannot call `place_order` or read private business tables;
- a signed-in customer can place an order only for a published product with sufficient stock;
- the order decrements stock once and creates its item and internal cost snapshot atomically;
- a customer cannot read another customer's order or any internal cost;
- an owner/admin can manage products and view internal cost records;
- a normal customer cannot create an admin membership or modify product prices/stock.

Use Supabase's Database Linter/Advisors and SQL tests before production. Supabase recommends RLS on exposed tables, explicit grants and policy tests for both allowed and denied operations.

## Backup and migration

Keep the existing JSON export. Before first cloud sync, export local data and review it. A later import step should map local products/customers/sales to the cloud schema and ask before uploading duplicates.

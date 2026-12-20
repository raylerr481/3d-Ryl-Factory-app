-- 3D-Ryl Factory: shared cloud data with customer/admin isolation.
-- Apply in a NEW, dedicated Supabase project for 3D-Ryl Factory.

create extension if not exists pgcrypto;

create table if not exists public.businesses (
  id uuid primary key default gen_random_uuid(),
  name text not null default '3D-Ryl Factory',
  created_at timestamptz not null default now()
);

create table if not exists public.business_members (
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('owner','admin','staff')),
  created_at timestamptz not null default now(),
  primary key (business_id, user_id)
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null,
  category text not null default 'Outros',
  description text not null default '',
  price numeric(12,2) not null check (price >= 0),
  cost numeric(12,2) not null default 0 check (cost >= 0),
  stock integer not null default 0 check (stock >= 0),
  published boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.customers (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  auth_user_id uuid references auth.users(id) on delete set null,
  name text not null,
  phone text not null default '',
  email text not null default '',
  created_at timestamptz not null default now(),
  unique (business_id, auth_user_id)
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  customer_user_id uuid not null references auth.users(id) on delete restrict,
  customer_name text not null,
  customer_phone text not null default '',
  status text not null default 'pending' check (status in ('pending','confirmed','production','ready','delivered','cancelled')),
  total numeric(12,2) not null check (total >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  quantity integer not null check (quantity > 0),
  unit_price numeric(12,2) not null check (unit_price >= 0)
);

-- Internal cost snapshots are kept in a separate admin-only table.
create table if not exists public.order_costs (
  order_id uuid primary key references public.orders(id) on delete cascade,
  internal_cost numeric(12,2) not null check (internal_cost >= 0)
);

create index if not exists products_business_idx on public.products(business_id);
create index if not exists orders_business_created_idx on public.orders(business_id, created_at desc);
create index if not exists orders_customer_idx on public.orders(customer_user_id, created_at desc);

create or replace function public.is_business_admin(p_business_id uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.business_members m
    where m.business_id = p_business_id
      and m.user_id = auth.uid()
      and m.role in ('owner','admin','staff')
  );
$$;

create or replace function public.is_business_owner(p_business_id uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.business_members m
    where m.business_id = p_business_id
      and m.user_id = auth.uid()
      and m.role = 'owner'
  );
$$;

alter table public.businesses enable row level security;
alter table public.business_members enable row level security;
alter table public.products enable row level security;
alter table public.customers enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.order_costs enable row level security;

create policy "business members read own business"
on public.businesses for select to authenticated
using (public.is_business_admin(id));

create policy "members read own membership"
on public.business_members for select to authenticated
using (user_id = auth.uid() or public.is_business_admin(business_id));

create policy "owners manage memberships"
on public.business_members for all to authenticated
using (public.is_business_owner(business_id))
with check (public.is_business_owner(business_id));

create policy "admins manage products"
on public.products for all to authenticated
using (public.is_business_admin(business_id))
with check (public.is_business_admin(business_id));

create policy "admins manage customers"
on public.customers for all to authenticated
using (public.is_business_admin(business_id))
with check (public.is_business_admin(business_id));

create policy "customers and admins read orders"
on public.orders for select to authenticated
using (customer_user_id = auth.uid() or public.is_business_admin(business_id));

create policy "admins update orders"
on public.orders for update to authenticated
using (public.is_business_admin(business_id))
with check (public.is_business_admin(business_id));

create policy "customers and admins read order items"
on public.order_items for select to authenticated
using (
  exists (
    select 1 from public.orders o
    where o.id = order_id
      and (o.customer_user_id = auth.uid() or public.is_business_admin(o.business_id))
  )
);

create policy "admins read internal order costs"
on public.order_costs for select to authenticated
using (
  exists (
    select 1 from public.orders o
    where o.id = order_id and public.is_business_admin(o.business_id)
  )
);

-- Public catalog view intentionally excludes internal costs and exact stock.
create or replace view public.public_catalog
with (security_barrier = true)
as
select p.id, p.business_id, b.name as business_name,
       p.name, p.category, p.description, p.price
from public.products p
join public.businesses b on b.id = p.business_id
where p.published = true;

grant select on public.public_catalog to anon, authenticated;
grant select, insert, update, delete on public.businesses, public.business_members,
  public.products, public.customers, public.orders, public.order_items, public.order_costs
to authenticated;

-- A customer order is created atomically: server verifies published product,
-- price, stock, then decrements stock and records the internal cost snapshot.
create or replace function public.place_order(
  p_business_id uuid,
  p_product_id uuid,
  p_quantity integer,
  p_customer_name text,
  p_customer_phone text default ''
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_product public.products%rowtype;
  v_order_id uuid;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if p_quantity is null or p_quantity < 1 or p_quantity > 100 then
    raise exception 'Invalid quantity';
  end if;
  if length(trim(coalesce(p_customer_name,''))) < 2 then
    raise exception 'Customer name is required';
  end if;

  select * into v_product
  from public.products
  where id = p_product_id
    and business_id = p_business_id
    and published = true
  for update;

  if not found then raise exception 'Product not available'; end if;
  if v_product.stock < p_quantity then raise exception 'Insufficient stock'; end if;

  update public.products
  set stock = stock - p_quantity, updated_at = now()
  where id = p_product_id;

  insert into public.orders(business_id, customer_user_id, customer_name, customer_phone, total)
  values (p_business_id, v_user_id, trim(p_customer_name), trim(coalesce(p_customer_phone,'')), v_product.price * p_quantity)
  returning id into v_order_id;

  insert into public.order_items(order_id, product_id, product_name, quantity, unit_price)
  values (v_order_id, v_product.id, v_product.name, p_quantity, v_product.price);

  insert into public.order_costs(order_id, internal_cost)
  values (v_order_id, v_product.cost * p_quantity);

  return v_order_id;
end;
$$;

revoke all on function public.place_order(uuid,uuid,integer,text,text) from public;
grant execute on function public.place_order(uuid,uuid,integer,text,text) to authenticated;

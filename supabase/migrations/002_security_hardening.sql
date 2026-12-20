-- 3D-Ryl Factory security hardening.
-- Apply AFTER 001_initial.sql. Keeps privileged helpers outside the exposed public schema.

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create or replace function private.is_business_admin(p_business_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.business_members m
    where m.business_id = p_business_id
      and m.user_id = (select auth.uid())
      and m.role in ('owner', 'admin')
  );
$$;

create or replace function private.is_business_owner(p_business_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.business_members m
    where m.business_id = p_business_id
      and m.user_id = (select auth.uid())
      and m.role = 'owner'
  );
$$;

revoke all on function private.is_business_admin(uuid) from public, anon;
revoke all on function private.is_business_owner(uuid) from public, anon;
grant execute on function private.is_business_admin(uuid) to authenticated;
grant execute on function private.is_business_owner(uuid) to authenticated;

-- Rebuild policies to use the private, hardened helpers.
drop policy if exists "business members read own business" on public.businesses;
drop policy if exists "members read own membership" on public.business_members;
drop policy if exists "owners manage memberships" on public.business_members;
drop policy if exists "admins manage products" on public.products;
drop policy if exists "admins manage customers" on public.customers;
drop policy if exists "customers and admins read orders" on public.orders;
drop policy if exists "admins update orders" on public.orders;
drop policy if exists "customers and admins read order items" on public.order_items;
drop policy if exists "admins read internal order costs" on public.order_costs;

create policy "business members read own business"
on public.businesses for select to authenticated
using (private.is_business_admin(id));

create policy "members read own membership"
on public.business_members for select to authenticated
using (user_id = (select auth.uid()) or private.is_business_admin(business_id));

create policy "owners manage memberships"
on public.business_members for all to authenticated
using (private.is_business_owner(business_id))
with check (private.is_business_owner(business_id));

create policy "admins manage products"
on public.products for all to authenticated
using (private.is_business_admin(business_id))
with check (private.is_business_admin(business_id));

create policy "admins manage customers"
on public.customers for all to authenticated
using (private.is_business_admin(business_id))
with check (private.is_business_admin(business_id));

create policy "customers and admins read orders"
on public.orders for select to authenticated
using (customer_user_id = (select auth.uid()) or private.is_business_admin(business_id));

create policy "admins update orders"
on public.orders for update to authenticated
using (private.is_business_admin(business_id))
with check (private.is_business_admin(business_id));

create policy "customers and admins read order items"
on public.order_items for select to authenticated
using (
  exists (
    select 1
    from public.orders o
    where o.id = order_id
      and (o.customer_user_id = (select auth.uid()) or private.is_business_admin(o.business_id))
  )
);

create policy "admins read internal order costs"
on public.order_costs for select to authenticated
using (
  exists (
    select 1
    from public.orders o
    where o.id = order_id and private.is_business_admin(o.business_id)
  )
);

-- Remove the old privileged helpers from the exposed public schema.
drop function if exists public.is_business_admin(uuid);
drop function if exists public.is_business_owner(uuid);

-- Move the privileged order-writing implementation into the non-exposed schema.
create or replace function private.place_order_internal(
  p_business_id uuid,
  p_product_id uuid,
  p_quantity integer,
  p_customer_name text,
  p_customer_phone text default ''
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_product public.products%rowtype;
  v_order_id uuid;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  if p_quantity is null or p_quantity < 1 or p_quantity > 100 then
    raise exception 'Invalid quantity';
  end if;

  if pg_catalog.length(pg_catalog.btrim(coalesce(p_customer_name, ''))) < 2 then
    raise exception 'Customer name is required';
  end if;

  select *
  into v_product
  from public.products
  where id = p_product_id
    and business_id = p_business_id
    and published = true
  for update;

  if not found then
    raise exception 'Product not available';
  end if;

  if v_product.stock < p_quantity then
    raise exception 'Insufficient stock';
  end if;

  update public.products
  set stock = stock - p_quantity,
      updated_at = pg_catalog.now()
  where id = p_product_id;

  insert into public.orders (
    business_id, customer_user_id, customer_name, customer_phone, total
  )
  values (
    p_business_id,
    v_user_id,
    pg_catalog.btrim(p_customer_name),
    pg_catalog.btrim(coalesce(p_customer_phone, '')),
    v_product.price * p_quantity
  )
  returning id into v_order_id;

  insert into public.order_items (
    order_id, product_id, product_name, quantity, unit_price
  )
  values (
    v_order_id, v_product.id, v_product.name, p_quantity, v_product.price
  );

  insert into public.order_costs (order_id, internal_cost)
  values (v_order_id, v_product.cost * p_quantity);

  return v_order_id;
end;
$$;

revoke all on function private.place_order_internal(uuid, uuid, integer, text, text) from public, anon;
grant execute on function private.place_order_internal(uuid, uuid, integer, text, text) to authenticated;

-- The exposed RPC is SECURITY INVOKER; only the private helper gets elevated rights.
create or replace function public.place_order(
  p_business_id uuid,
  p_product_id uuid,
  p_quantity integer,
  p_customer_name text,
  p_customer_phone text default ''
)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.place_order_internal(
    p_business_id,
    p_product_id,
    p_quantity,
    p_customer_name,
    p_customer_phone
  );
$$;

revoke all on function public.place_order(uuid, uuid, integer, text, text) from public, anon;
grant execute on function public.place_order(uuid, uuid, integer, text, text) to authenticated;

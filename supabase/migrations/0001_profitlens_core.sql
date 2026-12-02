-- ProfitLens — schema principal (aplicado no projeto Supabase)
-- Valores monetários são armazenados em centavos (integer) para precisão exata.

create extension if not exists pgcrypto;

create or replace function public.pl_set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- Garante que user_id sempre venha da sessão autenticada e nunca possa ser trocado.
create or replace function public.pl_enforce_owner()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    new.user_id := auth.uid();
  else
    if new.user_id is distinct from old.user_id then
      raise exception 'user_id nao pode ser alterado' using errcode = '42501';
    end if;
    new.user_id := old.user_id;
  end if;
  return new;
end;
$$;

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null,
  platform text not null default 'outro',
  price_cents integer not null default 0,
  status text not null default 'ativo',
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint products_name_len check (char_length(btrim(name)) between 1 and 120),
  constraint products_platform_chk check (platform in ('kiwify','hotmart','eduzz','outro')),
  constraint products_price_chk check (price_cents >= 0),
  constraint products_status_chk check (status in ('ativo','arquivado'))
);

create unique index if not exists products_user_name_uq on public.products (user_id, lower(btrim(name)));
create index if not exists products_user_idx on public.products (user_id, created_at desc);

create table if not exists public.sales (
  id uuid primary key default gen_random_uuid(),
  client_token uuid not null default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  sale_date date not null default current_date,
  quantity integer not null default 1,
  gross_cents integer not null,
  fee_cents integer not null default 0,
  commission_cents integer not null default 0,
  refund_cents integer not null default 0,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint sales_qty_chk check (quantity between 1 and 100000),
  constraint sales_gross_chk check (gross_cents >= 0),
  constraint sales_fee_chk check (fee_cents >= 0),
  constraint sales_commission_chk check (commission_cents >= 0),
  constraint sales_refund_chk check (refund_cents >= 0 and refund_cents <= gross_cents)
);

-- client_token vem do formulário e evita lançamentos duplicados por duplo clique/reenvio.
create unique index if not exists sales_user_token_uq on public.sales (user_id, client_token);
create index if not exists sales_user_date_idx on public.sales (user_id, sale_date desc);
create index if not exists sales_product_idx on public.sales (product_id);

create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  client_token uuid not null default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  expense_date date not null default current_date,
  category text not null default 'outros',
  description text not null,
  amount_cents integer not null,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint expenses_category_chk check (category in ('anuncios','ferramentas','impostos','equipe','plataforma','outros')),
  constraint expenses_amount_chk check (amount_cents >= 0),
  constraint expenses_desc_len check (char_length(btrim(description)) between 1 and 160)
);

create unique index if not exists expenses_user_token_uq on public.expenses (user_id, client_token);
create index if not exists expenses_user_date_idx on public.expenses (user_id, expense_date desc);

drop trigger if exists products_touch on public.products;
create trigger products_touch before update on public.products for each row execute function public.pl_set_updated_at();
drop trigger if exists sales_touch on public.sales;
create trigger sales_touch before update on public.sales for each row execute function public.pl_set_updated_at();
drop trigger if exists expenses_touch on public.expenses;
create trigger expenses_touch before update on public.expenses for each row execute function public.pl_set_updated_at();

drop trigger if exists products_owner on public.products;
create trigger products_owner before insert or update on public.products for each row execute function public.pl_enforce_owner();
drop trigger if exists sales_owner on public.sales;
create trigger sales_owner before insert or update on public.sales for each row execute function public.pl_enforce_owner();
drop trigger if exists expenses_owner on public.expenses;
create trigger expenses_owner before insert or update on public.expenses for each row execute function public.pl_enforce_owner();

alter table public.products enable row level security;
alter table public.products force row level security;
alter table public.sales enable row level security;
alter table public.sales force row level security;
alter table public.expenses enable row level security;
alter table public.expenses force row level security;

drop policy if exists products_select on public.products;
create policy products_select on public.products for select to authenticated using (user_id = auth.uid());
drop policy if exists products_insert on public.products;
create policy products_insert on public.products for insert to authenticated with check (user_id = auth.uid());
drop policy if exists products_update on public.products;
create policy products_update on public.products for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists products_delete on public.products;
create policy products_delete on public.products for delete to authenticated using (user_id = auth.uid());

drop policy if exists sales_select on public.sales;
create policy sales_select on public.sales for select to authenticated using (user_id = auth.uid());
drop policy if exists sales_insert on public.sales;
create policy sales_insert on public.sales for insert to authenticated with check (user_id = auth.uid());
drop policy if exists sales_update on public.sales;
create policy sales_update on public.sales for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists sales_delete on public.sales;
create policy sales_delete on public.sales for delete to authenticated using (user_id = auth.uid());

drop policy if exists expenses_select on public.expenses;
create policy expenses_select on public.expenses for select to authenticated using (user_id = auth.uid());
drop policy if exists expenses_insert on public.expenses;
create policy expenses_insert on public.expenses for insert to authenticated with check (user_id = auth.uid());
drop policy if exists expenses_update on public.expenses;
create policy expenses_update on public.expenses for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists expenses_delete on public.expenses;
create policy expenses_delete on public.expenses for delete to authenticated using (user_id = auth.uid());

revoke all on public.products from anon;
revoke all on public.sales from anon;
revoke all on public.expenses from anon;
grant select, insert, update, delete on public.products to authenticated;
grant select, insert, update, delete on public.sales to authenticated;
grant select, insert, update, delete on public.expenses to authenticated;

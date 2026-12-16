-- 0001: tabelas, restrições e gatilhos.
-- Rodar uma vez, num projeto novo, no SQL Editor. Ver supabase/README.md.
--
-- Convenções (CLAUDE.md e GDD, seção 7):
-- - ids são UUID gerados no aparelho;
-- - dinheiro em centavos, inteiro (bigint);
-- - nenhuma linha de negócio é apagada: deleted_at marca a exclusão;
-- - synced_at é preenchido só pelo servidor, a cada gravação, e serve só para
--   o aparelho baixar o que mudou (created_at e updated_at vêm do relógio do
--   aparelho e não servem para isso).

create schema if not exists private;

-- Perfis --------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null,
  role text not null check (role in ('seller', 'admin')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

comment on table public.profiles is
  'Perfil de cada usuário. O role vem daqui, nunca do user_metadata; '
  'só é alterado pelo SQL Editor.';

-- Catálogo (só a administradora escreve) -------------------------------------

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  synced_at timestamptz not null default now()
);

create table public.products (
  id uuid primary key default gen_random_uuid(),
  code text not null,
  category_id uuid not null references public.categories (id),
  name text not null,
  description text not null default '',
  image_path text,
  units_per_pack integer not null check (units_per_pack > 0),
  unit_price_cents bigint not null check (unit_price_cents >= 0),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  synced_at timestamptz not null default now()
);

-- Clientes -------------------------------------------------------------------

create table public.clients (
  id uuid primary key,
  protocol text not null,
  seller_id uuid not null references public.profiles (id),
  owner_name text not null,
  business_name text not null,
  street text not null,
  number text not null,
  neighborhood text,
  city text not null,
  state text,
  phone text not null,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  synced_at timestamptz not null default now(),
  constraint clients_seller_protocol_key unique (seller_id, protocol)
);

-- Pedidos --------------------------------------------------------------------

create table public.orders (
  id uuid primary key,
  seller_id uuid not null references public.profiles (id),
  client_id uuid not null references public.clients (id),
  number integer not null check (number > 0),
  status text not null check (status in ('confirmed', 'cancelled')),
  payment_method text,
  notes text,
  total_cents bigint not null check (total_cents >= 0),
  ordered_at timestamptz not null,
  revision integer not null default 0 check (revision >= 0),
  last_edited_by uuid references public.profiles (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  synced_at timestamptz not null default now(),
  constraint orders_seller_number_key unique (seller_id, number)
);

create table public.order_items (
  id uuid primary key,
  order_id uuid not null references public.orders (id),
  product_id uuid not null references public.products (id),
  product_code text not null,
  product_name text not null,
  sale_unit text not null check (sale_unit in ('pack', 'unit')),
  quantity integer not null check (quantity > 0),
  units_per_pack integer not null check (units_per_pack > 0),
  list_price_cents bigint not null,
  price_cents bigint not null check (price_cents >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  synced_at timestamptz not null default now()
);

-- Índices para o download por synced_at e para as políticas de acesso.
create index categories_synced_at_idx on public.categories (synced_at);
create index products_synced_at_idx on public.products (synced_at);
create index clients_seller_synced_at_idx on public.clients (seller_id, synced_at);
create index clients_synced_at_idx on public.clients (synced_at);
create index orders_seller_synced_at_idx on public.orders (seller_id, synced_at);
create index orders_synced_at_idx on public.orders (synced_at);
create index orders_client_id_idx on public.orders (client_id);
create index order_items_order_id_idx on public.order_items (order_id);
create index order_items_synced_at_idx on public.order_items (synced_at);

-- Funções auxiliares ---------------------------------------------------------

-- Perfil do usuário logado ('seller', 'admin') ou null.
-- security definer: lê profiles sem passar pelo RLS (evita recursão nas
-- políticas). search_path vazio: todo nome é qualificado.
create or replace function private.my_role()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select p.role
  from public.profiles p
  where p.id = (select auth.uid()) and p.deleted_at is null
$$;

create or replace function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select private.my_role()) = 'admin', false)
$$;

-- Gatilhos -------------------------------------------------------------------

-- synced_at é sempre do relógio do servidor, mesmo que o app mande outro.
create or replace function private.set_synced_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.synced_at := now();
  return new;
end;
$$;

create trigger set_synced_at before insert or update on public.categories
  for each row execute function private.set_synced_at();
create trigger set_synced_at before insert or update on public.products
  for each row execute function private.set_synced_at();
create trigger set_synced_at before insert or update on public.clients
  for each row execute function private.set_synced_at();
create trigger set_synced_at before insert or update on public.orders
  for each row execute function private.set_synced_at();
create trigger set_synced_at before insert or update on public.order_items
  for each row execute function private.set_synced_at();

-- Cliente: a alteração mais recente vence (GDD, seção 8). Uma gravação com
-- updated_at mais antigo que o do servidor é ignorada, sem erro; o aparelho
-- recebe a versão do servidor no próximo download.
create or replace function private.keep_newer_client()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.updated_at < old.updated_at then
    return null;
  end if;
  return new;
end;
$$;

create trigger keep_newer_client before update on public.clients
  for each row execute function private.keep_newer_client();

-- Pedido: toda edição da administradora aumenta a revisão e registra quem
-- editou. É isso que tira o pedido do vendedor (ver submit_order).
create or replace function private.track_admin_edit()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if private.is_admin() then
    new.revision := old.revision + 1;
    new.last_edited_by := (select auth.uid());
  end if;
  return new;
end;
$$;

create trigger track_admin_edit before update on public.orders
  for each row execute function private.track_admin_edit();

-- Total do pedido = soma dos itens não excluídos (quantidade × preço
-- praticado). Conferido no fim da transação, para que pedido e itens possam
-- ser gravados em qualquer ordem. Vale para qualquer caminho de gravação.
create or replace function private.check_order_total()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order_id uuid;
  v_total bigint;
  v_items bigint;
begin
  if tg_table_name = 'orders' then
    v_order_id := new.id;
  elsif tg_op = 'DELETE' then
    v_order_id := old.order_id;
  else
    v_order_id := new.order_id;
  end if;

  select o.total_cents into v_total from public.orders o where o.id = v_order_id;
  if not found then
    return null; -- pedido apagado na mesma transação (reset de teste)
  end if;

  select coalesce(sum(i.quantity::bigint * i.price_cents), 0) into v_items
  from public.order_items i
  where i.order_id = v_order_id and i.deleted_at is null;

  if v_total <> v_items then
    raise exception 'Pedido %: total_cents (%) diferente da soma dos itens (%)',
      v_order_id, v_total, v_items
      using errcode = 'check_violation';
  end if;
  return null;
end;
$$;

create constraint trigger check_order_total
  after insert or update on public.orders
  deferrable initially deferred
  for each row execute function private.check_order_total();

create constraint trigger check_order_total
  after insert or update or delete on public.order_items
  deferrable initially deferred
  for each row execute function private.check_order_total();

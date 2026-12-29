-- 0007: metas por vendedor (M5).
--
-- Uma linha ativa por vendedor. A meta principal é de CLIENTES ATENDIDOS
-- (clientes distintos com pedido não cancelado no dia ou na semana); a de
-- vendas, em centavos, é secundária. Vazio = sem meta.
-- Só a administradora grava; o vendedor lê a própria.
--
-- Pode rodar de novo.

create table if not exists public.seller_goals (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles (id),
  daily_clients integer check (daily_clients >= 0),
  weekly_clients integer check (weekly_clients >= 0),
  daily_sales_cents bigint check (daily_sales_cents >= 0),
  weekly_sales_cents bigint check (weekly_sales_cents >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  synced_at timestamptz not null default now()
);

create unique index if not exists seller_goals_seller_key
  on public.seller_goals (seller_id) where deleted_at is null;

drop trigger if exists set_synced_at on public.seller_goals;
create trigger set_synced_at before insert or update on public.seller_goals
  for each row execute function private.set_synced_at();

revoke all on public.seller_goals from public, anon, authenticated;
grant select, insert, update on public.seller_goals to authenticated;

alter table public.seller_goals enable row level security;

drop policy if exists seller_goals_select on public.seller_goals;
create policy seller_goals_select on public.seller_goals
  for select to authenticated
  using (seller_id = (select auth.uid()) or (select private.is_admin()));
drop policy if exists seller_goals_insert on public.seller_goals;
create policy seller_goals_insert on public.seller_goals
  for insert to authenticated
  with check ((select private.is_admin()));
drop policy if exists seller_goals_update on public.seller_goals;
create policy seller_goals_update on public.seller_goals
  for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));
drop policy if exists active_profile_required on public.seller_goals;
create policy active_profile_required on public.seller_goals
  as restrictive for all to authenticated
  using ((select private.my_role()) is not null)
  with check ((select private.my_role()) is not null);

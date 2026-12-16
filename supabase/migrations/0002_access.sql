-- 0002: permissões (GRANT) e regras de acesso por linha (RLS).
--
-- O acesso automático da API está desligado no projeto: nenhuma tabela ou
-- função nova fica visível ao app sem um GRANT explícito. O GRANT diz o que
-- o perfil `authenticated` pode tentar; o RLS diz em quais linhas.
-- O perfil `anon` (sem login) não recebe nada.

-- Funções auxiliares ---------------------------------------------------------

revoke all on all functions in schema private from public, anon, authenticated;
grant usage on schema private to authenticated;
grant execute on function private.my_role() to authenticated;
grant execute on function private.is_admin() to authenticated;

-- Tabelas --------------------------------------------------------------------

revoke all on public.profiles, public.categories, public.products,
  public.clients, public.orders, public.order_items
  from public, anon, authenticated;

-- Perfil: só leitura. Ninguém altera o próprio role pelo app.
grant select on public.profiles to authenticated;

-- Sem DELETE para ninguém: exclusão é lógica (deleted_at).
grant select, insert, update on public.categories, public.products,
  public.clients, public.orders, public.order_items
  to authenticated;

alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.products enable row level security;
alter table public.clients enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;

-- Perfis ---------------------------------------------------------------------

create policy profiles_select on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or (select private.is_admin()));

-- Catálogo: todo usuário com perfil lê; só a administradora grava ------------

create policy categories_select on public.categories
  for select to authenticated
  using ((select private.my_role()) is not null);
create policy categories_insert on public.categories
  for insert to authenticated
  with check ((select private.is_admin()));
create policy categories_update on public.categories
  for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

create policy products_select on public.products
  for select to authenticated
  using ((select private.my_role()) is not null);
create policy products_insert on public.products
  for insert to authenticated
  with check ((select private.is_admin()));
create policy products_update on public.products
  for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

-- Clientes: o vendedor só os dele; a administradora todos --------------------

create policy clients_select on public.clients
  for select to authenticated
  using (seller_id = (select auth.uid()) or (select private.is_admin()));
create policy clients_insert on public.clients
  for insert to authenticated
  with check (seller_id = (select auth.uid()) or (select private.is_admin()));
create policy clients_update on public.clients
  for update to authenticated
  using (seller_id = (select auth.uid()) or (select private.is_admin()))
  with check (seller_id = (select auth.uid()) or (select private.is_admin()));

-- Pedidos --------------------------------------------------------------------
-- O vendedor lê os pedidos dele. Grava só enquanto a administradora não
-- tiver mexido no pedido (revision = 0 e last_edited_by vazio): é o que
-- permite reenviar quando a resposta do servidor se perdeu (decisão 2).

create policy orders_select on public.orders
  for select to authenticated
  using (seller_id = (select auth.uid()) or (select private.is_admin()));
create policy orders_insert on public.orders
  for insert to authenticated
  with check (
    (select private.is_admin())
    or (seller_id = (select auth.uid()) and revision = 0 and last_edited_by is null)
  );
create policy orders_update on public.orders
  for update to authenticated
  using (
    (select private.is_admin())
    or (seller_id = (select auth.uid()) and revision = 0 and last_edited_by is null)
  )
  with check (
    (select private.is_admin())
    or (seller_id = (select auth.uid()) and revision = 0 and last_edited_by is null)
  );

-- Itens seguem o pedido: visíveis se o pedido for visível; graváveis pelo
-- vendedor só nas mesmas condições do pedido.

create policy order_items_select on public.order_items
  for select to authenticated
  using (exists (select 1 from public.orders o where o.id = order_id));
create policy order_items_insert on public.order_items
  for insert to authenticated
  with check (
    (select private.is_admin())
    or exists (
      select 1 from public.orders o
      where o.id = order_id
        and o.seller_id = (select auth.uid())
        and o.revision = 0
        and o.last_edited_by is null
    )
  );
create policy order_items_update on public.order_items
  for update to authenticated
  using (
    (select private.is_admin())
    or exists (
      select 1 from public.orders o
      where o.id = order_id
        and o.seller_id = (select auth.uid())
        and o.revision = 0
        and o.last_edited_by is null
    )
  )
  with check (
    (select private.is_admin())
    or exists (
      select 1 from public.orders o
      where o.id = order_id
        and o.seller_id = (select auth.uid())
        and o.revision = 0
        and o.last_edited_by is null
    )
  );

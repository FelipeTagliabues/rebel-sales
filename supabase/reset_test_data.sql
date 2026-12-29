-- APAGA todos os pedidos, itens, clientes e rotas (paradas e histórico) do
-- servidor. Mantém perfis, usuários, metas e catálogo.
--
-- Uso: depois dos primeiros envios de teste, antes do uso real (ver
-- supabase/README.md). É a única exceção à exclusão lógica: dado de teste
-- não é dado de negócio.
--
-- Para rodar, troque 'nao' por 'sim' na linha abaixo, só na cópia colada no
-- SQL Editor. Depois, apague os dados do app nos aparelhos usados no teste
-- (Configurações > Apps > Rebel Sales > Armazenamento > Limpar dados), senão
-- eles continuam com cópias locais do que foi apagado aqui.

do $$
declare
  v_confirm constant text := 'nao';
  v_items integer;
  v_orders integer;
  v_clients integer;
  v_routes integer;
begin
  if v_confirm <> 'sim' then
    raise exception 'Nada foi apagado. Troque ''nao'' por ''sim'' para confirmar.';
  end if;

  -- Rotas apontam para clientes: saem antes deles (M5).
  delete from public.route_changes;
  delete from public.route_stops;
  delete from public.routes;
  get diagnostics v_routes = row_count;

  delete from public.order_items;
  get diagnostics v_items = row_count;
  delete from public.orders;
  get diagnostics v_orders = row_count;
  update public.clients set merged_into = null, status = 'rejected' where merged_into is not null;
  delete from public.clients;
  get diagnostics v_clients = row_count;

  raise notice 'Apagados: % itens, % pedidos, % clientes, % rotas',
    v_items, v_orders, v_clients, v_routes;
end;
$$;

select
  (select count(*) from public.order_items) as itens,
  (select count(*) from public.orders) as pedidos,
  (select count(*) from public.clients) as clientes,
  (select count(*) from public.routes) as rotas;

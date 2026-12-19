-- Remove os DADOS FICTÍCIOS de seed_demo_routes.sql (ids com prefixo `de`).
-- Não toca em nenhum outro dado.
--
-- Dois modos (troque na cópia colada no SQL Editor):
-- - 'ocultar' (padrão): marca tudo com deleted_at. Os celulares recebem a
--   remoção na próxima sincronização. Recomendado.
-- - 'apagar': apaga as linhas de vez (exceção à exclusão lógica, como o
--   reset_test_data.sql: dado fictício não é dado de negócio). Depois, limpe
--   os dados do app nos aparelhos que baixaram os fictícios.
--
-- Recusa se algum pedido usar um cliente fictício: reatribua o pedido a um
-- cliente real (app da administradora) antes.

do $$
declare
  v_mode constant text := 'ocultar';
  v_orders integer;
  v_merged integer;
  v_clients constant text := 'de000000-%';
  v_routes constant text := 'de100000-%';
begin
  if v_mode not in ('ocultar', 'apagar') then
    raise exception 'Modo deve ser ''ocultar'' ou ''apagar''.';
  end if;

  select count(*) into v_orders
    from public.orders o where o.client_id::text like v_clients;
  if v_orders > 0 then
    raise exception 'Nada foi removido: % pedido(s) usam clientes fictícios. Reatribua-os antes.', v_orders;
  end if;
  select count(*) into v_merged
    from public.clients c
   where c.merged_into::text like v_clients and c.id::text not like v_clients;
  if v_merged > 0 then
    raise exception 'Nada foi removido: % cliente(s) reais foram mesclados num fictício.', v_merged;
  end if;

  if v_mode = 'ocultar' then
    update public.route_stops set deleted_at = now(), updated_at = now()
     where deleted_at is null
       and (route_id::text like v_routes or client_id::text like v_clients);
    update public.routes set deleted_at = now(), updated_at = now()
     where deleted_at is null and id::text like v_routes;
    update public.seller_goals set deleted_at = now(), updated_at = now()
     where deleted_at is null and id = 'de300000-0000-4000-8000-000000000001';
    update public.clients set deleted_at = now(), updated_at = now()
     where deleted_at is null and id::text like v_clients;
    raise notice 'Fictícios ocultados (deleted_at).';
  else
    delete from public.route_changes
     where route_id::text like v_routes or client_id::text like v_clients;
    delete from public.route_stops
     where route_id::text like v_routes or client_id::text like v_clients;
    delete from public.routes where id::text like v_routes;
    delete from public.seller_goals where id = 'de300000-0000-4000-8000-000000000001';
    delete from public.clients where id::text like v_clients;
    raise notice 'Fictícios apagados.';
  end if;
end;
$$;

select
  (select count(*) from public.clients where id::text like 'de000000-%' and deleted_at is null) as clientes_ficticios_visiveis,
  (select count(*) from public.routes where id::text like 'de100000-%' and deleted_at is null) as rotas_ficticias_visiveis;

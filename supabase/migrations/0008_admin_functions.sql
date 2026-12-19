-- 0008: funções da administradora (M5).
--
-- security invoker: rodam com o RLS de quem chama, e ainda conferem que é a
-- administradora. search_path vazio, como as do 0003.
--
-- Pode rodar de novo.

-- Edição do pedido -------------------------------------------------------------
-- Pedido e itens numa transação. O gatilho track_admin_edit (0001) sobe a
-- revisão e registra quem editou; o aparelho do vendedor recebe a versão nova
-- e avisa. Só edita pedido que já existe (o vendedor é quem cria).
--
-- p_order: a linha do pedido em JSON (client_id, status, payment_method,
--          notes, total_cents).
-- p_items: todos os itens, inclusive os excluídos (deleted_at) e os novos.

create or replace function public.admin_save_order(p_order jsonb, p_items jsonb)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_order public.orders;
  v_item public.order_items;
  v_items_total bigint;
  v_active_items integer;
begin
  if not (select private.is_admin()) then
    raise exception 'admin_save_order: só a administradora'
      using errcode = 'insufficient_privilege';
  end if;
  if jsonb_typeof(p_order) is distinct from 'object'
     or jsonb_typeof(p_items) is distinct from 'array' then
    raise exception 'admin_save_order: pedido deve ser objeto e itens, lista'
      using errcode = 'invalid_parameter_value';
  end if;

  v_order := jsonb_populate_record(null::public.orders, p_order);

  update public.orders o set
    client_id = v_order.client_id,
    status = v_order.status,
    payment_method = v_order.payment_method,
    notes = v_order.notes,
    total_cents = v_order.total_cents,
    updated_at = now()
  where o.id = v_order.id;
  if not found then
    raise exception 'admin_save_order: pedido % não encontrado', v_order.id
      using errcode = 'no_data_found';
  end if;

  for v_item in
    select * from jsonb_populate_recordset(null::public.order_items, p_items)
  loop
    if v_item.order_id is distinct from v_order.id then
      raise exception 'admin_save_order: item % não é do pedido %', v_item.id, v_order.id
        using errcode = 'invalid_parameter_value';
    end if;

    insert into public.order_items as cur (
      id, order_id, product_id, product_code, product_name, sale_unit,
      quantity, units_per_pack, list_price_cents, price_cents,
      created_at, updated_at, deleted_at
    ) values (
      coalesce(v_item.id, gen_random_uuid()), v_item.order_id, v_item.product_id,
      v_item.product_code, v_item.product_name, v_item.sale_unit, v_item.quantity,
      v_item.units_per_pack, v_item.list_price_cents, v_item.price_cents,
      now(), now(), v_item.deleted_at
    )
    on conflict (id) do update set
      sale_unit = excluded.sale_unit,
      quantity = excluded.quantity,
      price_cents = excluded.price_cents,
      updated_at = now(),
      deleted_at = excluded.deleted_at
    where cur.order_id = excluded.order_id;

    if not found then
      raise exception 'admin_save_order: item % pertence a outro pedido', v_item.id
        using errcode = 'invalid_parameter_value';
    end if;
  end loop;

  select coalesce(sum(i.quantity::bigint * i.price_cents), 0), count(*)
  into v_items_total, v_active_items
  from public.order_items i
  where i.order_id = v_order.id and i.deleted_at is null;

  if v_active_items = 0 then
    raise exception 'admin_save_order: o pedido precisa de pelo menos um item'
      using errcode = 'check_violation';
  end if;
  if v_items_total <> v_order.total_cents then
    raise exception 'admin_save_order: total (%) diferente da soma dos itens (%)',
      v_order.total_cents, v_items_total
      using errcode = 'check_violation';
  end if;
end;
$$;

-- Mesclar clientes duplicados ----------------------------------------------------
-- Move os pedidos e as paradas de rota da origem para o destino (do mesmo
-- vendedor) e marca a origem como 'merged', apontando para o destino.
-- Nada é excluído. Parada repetida na mesma rota: a da origem sai da rota
-- (deleted_at), a do destino fica.

create or replace function public.merge_clients(p_source uuid, p_target uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_source public.clients;
  v_target public.clients;
begin
  if not (select private.is_admin()) then
    raise exception 'merge_clients: só a administradora'
      using errcode = 'insufficient_privilege';
  end if;
  if p_source is null or p_target is null or p_source = p_target then
    raise exception 'merge_clients: escolha dois clientes diferentes'
      using errcode = 'invalid_parameter_value';
  end if;

  select * into v_source from public.clients c where c.id = p_source for update;
  select * into v_target from public.clients c where c.id = p_target for update;
  if v_source.id is null or v_target.id is null then
    raise exception 'merge_clients: cliente não encontrado'
      using errcode = 'no_data_found';
  end if;
  if v_source.seller_id <> v_target.seller_id then
    raise exception 'merge_clients: os dois clientes têm de ser do mesmo vendedor'
      using errcode = 'check_violation';
  end if;
  if v_source.status = 'merged' or v_target.status = 'merged'
     or v_target.deleted_at is not null then
    raise exception 'merge_clients: cliente já mesclado ou excluído'
      using errcode = 'check_violation';
  end if;

  update public.orders o
     set client_id = p_target, updated_at = now()
   where o.client_id = p_source;

  update public.route_stops s
     set deleted_at = now(), updated_at = now()
   where s.client_id = p_source
     and s.deleted_at is null
     and exists (
       select 1 from public.route_stops t
        where t.route_id = s.route_id
          and t.client_id = p_target
          and t.deleted_at is null
     );
  update public.route_stops s
     set client_id = p_target, updated_at = now()
   where s.client_id = p_source and s.deleted_at is null;

  update public.clients c
     set status = 'merged', merged_into = p_target, updated_at = now()
   where c.id = p_source;
end;
$$;

revoke all on function public.admin_save_order(jsonb, jsonb) from public, anon;
revoke all on function public.merge_clients(uuid, uuid) from public, anon;
grant execute on function public.admin_save_order(jsonb, jsonb) to authenticated;
grant execute on function public.merge_clients(uuid, uuid) to authenticated;

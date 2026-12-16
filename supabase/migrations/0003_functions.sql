-- 0003: funções chamadas pelo app (RPC).
--
-- security invoker: rodam com as permissões e o RLS de quem chama.
-- search_path vazio: todo nome é qualificado, nada pode ser trocado por
-- um objeto de mesmo nome em outro schema.

-- Envio do pedido ------------------------------------------------------------
-- Pedido e itens numa única chamada: tudo ou nada (decisão 1).
--
-- p_order: a linha do pedido em JSON, com as colunas do servidor.
-- p_items: todos os itens do pedido, inclusive os excluídos (deleted_at).
--
-- Retorna:
--   'applied'  o pedido do servidor agora é igual ao enviado;
--   'conflict' a administradora já mexeu no pedido; nada foi gravado e vale
--              a versão do servidor (decisão 2). O app deve avisar o vendedor.
--
-- Reenviar o mesmo pedido não duplica nada: tudo é gravado pelo id.

create or replace function public.submit_order(p_order jsonb, p_items jsonb)
returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_order public.orders;
  v_existing public.orders;
  v_item public.order_items;
  v_items_total bigint;
  v_active_items integer;
begin
  if jsonb_typeof(p_order) is distinct from 'object'
     or jsonb_typeof(p_items) is distinct from 'array' then
    raise exception 'submit_order: pedido deve ser objeto e itens, lista'
      using errcode = 'invalid_parameter_value';
  end if;

  v_order := jsonb_populate_record(null::public.orders, p_order);

  if v_order.id is null then
    raise exception 'submit_order: pedido sem id'
      using errcode = 'invalid_parameter_value';
  end if;
  if v_order.seller_id is distinct from (select auth.uid()) then
    raise exception 'submit_order: o pedido % não é do usuário logado', v_order.id
      using errcode = 'insufficient_privilege';
  end if;
  if not exists (select 1 from public.clients c where c.id = v_order.client_id) then
    raise exception 'submit_order: cliente % não encontrado', v_order.client_id
      using errcode = 'foreign_key_violation';
  end if;

  select * into v_existing from public.orders o where o.id = v_order.id;

  if found then
    if v_existing.revision > 0 or v_existing.last_edited_by is not null then
      return 'conflict';
    end if;
    update public.orders o set
      client_id = v_order.client_id,
      number = v_order.number,
      status = v_order.status,
      payment_method = v_order.payment_method,
      notes = v_order.notes,
      total_cents = v_order.total_cents,
      ordered_at = v_order.ordered_at,
      updated_at = coalesce(v_order.updated_at, now()),
      deleted_at = v_order.deleted_at
    where o.id = v_order.id
      and o.revision = 0
      and o.last_edited_by is null;
    if not found then
      -- A administradora editou entre a leitura e a gravação.
      return 'conflict';
    end if;
  else
    -- Se o id já existir para outro vendedor (invisível pelo RLS), o insert
    -- falha pela chave primária.
    insert into public.orders (
      id, seller_id, client_id, number, status, payment_method, notes,
      total_cents, ordered_at, revision, last_edited_by,
      created_at, updated_at, deleted_at
    ) values (
      v_order.id, v_order.seller_id, v_order.client_id, v_order.number,
      v_order.status, v_order.payment_method, v_order.notes,
      v_order.total_cents, v_order.ordered_at, 0, null,
      coalesce(v_order.created_at, now()), coalesce(v_order.updated_at, now()),
      v_order.deleted_at
    );
  end if;

  for v_item in
    select * from jsonb_populate_recordset(null::public.order_items, p_items)
  loop
    if v_item.order_id is distinct from v_order.id then
      raise exception 'submit_order: item % não é do pedido %', v_item.id, v_order.id
        using errcode = 'insufficient_privilege';
    end if;

    insert into public.order_items as cur (
      id, order_id, product_id, product_code, product_name, sale_unit,
      quantity, units_per_pack, list_price_cents, price_cents,
      created_at, updated_at, deleted_at
    ) values (
      v_item.id, v_item.order_id, v_item.product_id, v_item.product_code,
      v_item.product_name, v_item.sale_unit, v_item.quantity,
      v_item.units_per_pack, v_item.list_price_cents, v_item.price_cents,
      coalesce(v_item.created_at, now()), coalesce(v_item.updated_at, now()),
      v_item.deleted_at
    )
    on conflict (id) do update set
      product_id = excluded.product_id,
      product_code = excluded.product_code,
      product_name = excluded.product_name,
      sale_unit = excluded.sale_unit,
      quantity = excluded.quantity,
      units_per_pack = excluded.units_per_pack,
      list_price_cents = excluded.list_price_cents,
      price_cents = excluded.price_cents,
      updated_at = excluded.updated_at,
      deleted_at = excluded.deleted_at
    where cur.order_id = excluded.order_id;

    if not found then
      raise exception 'submit_order: item % pertence a outro pedido', v_item.id
        using errcode = 'insufficient_privilege';
    end if;
  end loop;

  select coalesce(sum(i.quantity::bigint * i.price_cents), 0), count(*)
  into v_items_total, v_active_items
  from public.order_items i
  where i.order_id = v_order.id and i.deleted_at is null;

  if v_active_items = 0 then
    raise exception 'submit_order: pedido % sem itens', v_order.id
      using errcode = 'check_violation';
  end if;
  if v_items_total <> v_order.total_cents then
    raise exception 'submit_order: total_cents (%) diferente da soma dos itens (%)',
      v_order.total_cents, v_items_total
      using errcode = 'check_violation';
  end if;

  return 'applied';
end;
$$;

-- Contadores -----------------------------------------------------------------
-- Maior número de pedido e de protocolo (C-0001 → 1) do usuário logado no
-- servidor. No login o app usa o maior entre este e o local (decisão 4).

create or replace function public.my_counters()
returns table (last_order_number integer, last_client_protocol integer)
language sql
stable
security invoker
set search_path = ''
as $$
  select
    (select coalesce(max(o.number), 0)
       from public.orders o
      where o.seller_id = (select auth.uid())),
    (select coalesce(max(substring(c.protocol from '^C-([0-9]+)$')::integer), 0)
       from public.clients c
      where c.seller_id = (select auth.uid()))
$$;

revoke all on function public.submit_order(jsonb, jsonb) from public, anon;
revoke all on function public.my_counters() from public, anon;
grant execute on function public.submit_order(jsonb, jsonb) to authenticated;
grant execute on function public.my_counters() to authenticated;

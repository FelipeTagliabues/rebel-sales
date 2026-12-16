-- Testes das regras de acesso (GRANT, RLS, gatilhos e funções).
--
-- Rode o arquivo inteiro no SQL Editor, depois das migrações e do
-- setup/profiles.sql. Cada usuário é simulado aqui mesmo (role
-- `authenticated` + o id dele no JWT); não usa senha nem token.
-- Nada fica gravado: tudo é desfeito no fim.
--
-- Resultado: uma linha por teste, falhas primeiro. Todas devem ter ok = true.
-- Se aparecer um erro em vez da tabela, um passo deu um erro inesperado:
-- a mensagem diz qual.

create temp table if not exists access_test_results (
  n integer,
  ok boolean,
  teste text,
  detalhe text
);
truncate access_test_results;

do $$
declare
  v_sa uuid;  -- vendedor A
  v_sb uuid;  -- vendedor B
  v_ad uuid;  -- administradora
  v_r jsonb := '[]';
  v_t text;
  v_count integer;
  v_count2 integer;
  v_text text;
  v_bool boolean;
  v_cat uuid := gen_random_uuid();
  v_prod uuid := gen_random_uuid();
  v_ca uuid := gen_random_uuid();   -- cliente de A
  v_ca2 uuid := gen_random_uuid();  -- cliente de A, criado por A
  v_cb uuid := gen_random_uuid();   -- cliente de B
  v_ob uuid := gen_random_uuid();   -- pedido de B
  v_ib uuid := gen_random_uuid();
  v_oe uuid := gen_random_uuid();   -- pedido de A já editado pela administradora
  v_ie uuid := gen_random_uuid();
  v_on uuid := gen_random_uuid();   -- pedido novo de A, enviado pela função
  v_i1 uuid := gen_random_uuid();
  v_i2 uuid := gen_random_uuid();
  v_ox uuid := gen_random_uuid();   -- pedidos que devem ser recusados
  v_ix uuid := gen_random_uuid();
  v_order jsonb;
  v_items jsonb;
  v_when constant text := '2026-12-16T12:00:00.000Z';
begin
  select id into v_ad from public.profiles
   where role = 'admin' and deleted_at is null order by created_at limit 1;
  select id into v_sa from public.profiles
   where role = 'seller' and deleted_at is null order by created_at limit 1;
  select id into v_sb from public.profiles
   where role = 'seller' and deleted_at is null order by created_at offset 1 limit 1;
  if v_ad is null or v_sa is null or v_sb is null then
    raise exception 'Rode antes o setup/profiles.sql: são precisos 1 administradora e 2 vendedores.';
  end if;

  begin -- tudo deste bloco é desfeito no fim

    -- Dados de teste, gravados como dono do banco (sem RLS) -----------------
    insert into public.categories (id, name) values (v_cat, 'Teste');
    insert into public.products (id, category_id, code, name, units_per_pack, unit_price_cents)
    values (v_prod, v_cat, 'T-1', 'Produto teste', 6, 100);
    insert into public.clients
      (id, protocol, seller_id, owner_name, business_name, street, number, city, phone)
    values
      (v_ca, 'C-990001', v_sa, 'Titular A', 'Loja A', 'Rua', '1', 'Cidade', '0'),
      (v_cb, 'C-990001', v_sb, 'Titular B', 'Loja B', 'Rua', '1', 'Cidade', '0');
    insert into public.orders (id, seller_id, client_id, number, status, total_cents, ordered_at)
    values (v_ob, v_sb, v_cb, 990001, 'confirmed', 600, now());
    insert into public.order_items
      (id, order_id, product_id, product_code, product_name, sale_unit, quantity,
       units_per_pack, list_price_cents, price_cents)
    values (v_ib, v_ob, v_prod, 'T-1', 'Produto teste', 'pack', 1, 6, 600, 600);
    insert into public.orders
      (id, seller_id, client_id, number, status, total_cents, ordered_at, revision, last_edited_by)
    values (v_oe, v_sa, v_ca, 990002, 'confirmed', 100, now(), 1, v_ad);
    insert into public.order_items
      (id, order_id, product_id, product_code, product_name, sale_unit, quantity,
       units_per_pack, list_price_cents, price_cents)
    values (v_ie, v_oe, v_prod, 'T-1', 'Produto teste', 'unit', 1, 6, 100, 100);
    execute 'set constraints all immediate';
    execute 'set constraints all deferred';

    -- O pedido novo de A, no formato que o app envia: 2 × 600 + 1 × 100.
    v_order := jsonb_build_object(
      'id', v_on, 'seller_id', v_sa, 'client_id', v_ca, 'number', 990003,
      'status', 'confirmed', 'payment_method', null, 'notes', 'do vendedor',
      'total_cents', 1300, 'ordered_at', v_when, 'revision', 0,
      'last_edited_by', null, 'created_at', v_when, 'updated_at', v_when,
      'deleted_at', null);
    v_items := jsonb_build_array(
      jsonb_build_object(
        'id', v_i1, 'order_id', v_on, 'product_id', v_prod, 'product_code', 'T-1',
        'product_name', 'Produto teste', 'sale_unit', 'pack', 'quantity', 2,
        'units_per_pack', 6, 'list_price_cents', 600, 'price_cents', 600,
        'created_at', v_when, 'updated_at', v_when, 'deleted_at', null),
      jsonb_build_object(
        'id', v_i2, 'order_id', v_on, 'product_id', v_prod, 'product_code', 'T-1',
        'product_name', 'Produto teste', 'sale_unit', 'unit', 'quantity', 1,
        'units_per_pack', 6, 'list_price_cents', 100, 'price_cents', 100,
        'created_at', v_when, 'updated_at', v_when, 'deleted_at', null));

    -- Vendedor A -------------------------------------------------------------
    perform set_config('request.jwt.claims',
      jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';

    v_t := 'Vendedor vê só o próprio perfil';
    select count(*), bool_and(id = v_sa) into v_count, v_bool from public.profiles;
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', coalesce(v_count = 1 and v_bool, false), 'd', v_count || ' perfil(is)'));

    v_t := 'Vendedor não altera o próprio role';
    begin
      update public.profiles set role = 'admin' where id = v_sa;
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Vendedor lê o catálogo';
    select count(*) into v_count from public.products where id = v_prod;
    select count(*) into v_count2 from public.categories where id = v_cat;
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', v_count = 1 and v_count2 = 1));

    v_t := 'Vendedor não altera produto';
    update public.products set unit_price_cents = 1 where id = v_prod;
    get diagnostics v_count = row_count;
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', v_count = 0, 'd', v_count || ' linha(s)'));

    v_t := 'Vendedor não cria produto';
    begin
      insert into public.products (category_id, code, name, units_per_pack, unit_price_cents)
      values (v_cat, 'T-2', 'Outro', 1, 1);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Vendedor vê os próprios clientes e não os de outro';
    select count(*) filter (where id = v_ca), count(*) filter (where id = v_cb)
      into v_count, v_count2 from public.clients;
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', v_count = 1 and v_count2 = 0));

    v_t := 'Vendedor não cria cliente em nome de outro';
    begin
      insert into public.clients
        (id, protocol, seller_id, owner_name, business_name, street, number, city, phone)
      values (gen_random_uuid(), 'C-990009', v_sb, 'X', 'X', 'X', '1', 'X', '0');
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Vendedor cria e altera o próprio cliente';
    begin
      insert into public.clients
        (id, protocol, seller_id, owner_name, business_name, street, number, city, phone)
      values (v_ca2, 'C-990002', v_sa, 'Titular A2', 'Loja A2', 'Rua', '2', 'Cidade', '0');
      update public.clients set phone = '1', updated_at = now() + interval '1 second'
       where id = v_ca2;
      get diagnostics v_count = row_count;
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 1));
    exception when others then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false, 'd', sqlerrm));
    end;

    v_t := 'Vendedor não altera cliente de outro';
    update public.clients set notes = 'x' where id = v_cb;
    get diagnostics v_count = row_count;
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', v_count = 0, 'd', v_count || ' linha(s)'));

    v_t := 'Vendedor não passa cliente para outro vendedor';
    begin
      update public.clients set seller_id = v_sb, updated_at = now() + interval '1 minute'
       where id = v_ca;
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Ninguém apaga cliente (exclusão é lógica)';
    begin
      delete from public.clients where id = v_ca;
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Protocolo repetido no mesmo vendedor é recusado';
    begin
      insert into public.clients
        (id, protocol, seller_id, owner_name, business_name, street, number, city, phone)
      values (gen_random_uuid(), 'C-990001', v_sa, 'X', 'X', 'X', '1', 'X', '0');
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when unique_violation then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Cliente: alteração mais antiga não sobrescreve a mais nova';
    update public.clients set notes = 'velha', updated_at = updated_at - interval '1 day'
     where id = v_ca;
    select notes into v_text from public.clients where id = v_ca;
    v_bool := v_text is distinct from 'velha';
    update public.clients set notes = 'nova', updated_at = updated_at + interval '1 minute'
     where id = v_ca;
    select notes into v_text from public.clients where id = v_ca;
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', v_bool and v_text = 'nova'));

    v_t := 'Envio cria o pedido com os itens';
    begin
      v_text := public.submit_order(v_order, v_items);
      execute 'set constraints all immediate';
      execute 'set constraints all deferred';
      select count(*) into v_count from public.orders where id = v_on;
      select count(*) into v_count2 from public.order_items where order_id = v_on;
      v_r := v_r || jsonb_build_array(jsonb_build_object(
        't', v_t, 'ok', v_text = 'applied' and v_count = 1 and v_count2 = 2, 'd', v_text));
    exception when others then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false, 'd', sqlerrm));
    end;

    v_t := 'Reenviar o mesmo pedido não duplica';
    begin
      v_text := public.submit_order(v_order, v_items);
      execute 'set constraints all immediate';
      execute 'set constraints all deferred';
      select count(*) into v_count from public.orders where id = v_on;
      select count(*) into v_count2 from public.order_items where order_id = v_on;
      v_r := v_r || jsonb_build_array(jsonb_build_object(
        't', v_t, 'ok', v_text = 'applied' and v_count = 1 and v_count2 = 2, 'd', v_text));
    exception when others then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false, 'd', sqlerrm));
    end;

    v_t := 'synced_at vem do relógio do servidor';
    begin
      v_text := public.submit_order(
        v_order || jsonb_build_object('synced_at', '2000-01-01T00:00:00Z'), v_items);
      select bool_and(synced_at > '2001-01-01') into v_bool
        from public.order_items where order_id = v_on;
      select v_bool and synced_at > '2001-01-01' into v_bool
        from public.orders where id = v_on;
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));
    exception when others then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false, 'd', sqlerrm));
    end;

    v_t := 'Envio com total diferente da soma dos itens é recusado';
    begin
      perform public.submit_order(v_order || '{"total_cents": 1301}', v_items);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when check_violation then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Item excluído sai do total';
    begin
      v_text := public.submit_order(
        v_order || '{"total_cents": 1200}',
        jsonb_build_array(
          v_items -> 0,
          (v_items -> 1) || jsonb_build_object('deleted_at', v_when)));
      execute 'set constraints all immediate';
      execute 'set constraints all deferred';
      -- devolve o pedido ao estado original para os próximos testes
      perform public.submit_order(v_order, v_items);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_text = 'applied'));
    exception when others then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false, 'd', sqlerrm));
    end;

    v_t := 'Envio em nome de outro vendedor é recusado';
    begin
      perform public.submit_order(v_order || jsonb_build_object('seller_id', v_sb), v_items);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Envio com cliente de outro vendedor é recusado';
    begin
      perform public.submit_order(v_order || jsonb_build_object('client_id', v_cb), v_items);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when foreign_key_violation then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Pedido já editado pela administradora: envio devolve conflict e não grava';
    begin
      v_text := public.submit_order(
        jsonb_build_object(
          'id', v_oe, 'seller_id', v_sa, 'client_id', v_ca, 'number', 990002,
          'status', 'cancelled', 'notes', 'do vendedor', 'total_cents', 100,
          'ordered_at', v_when),
        jsonb_build_array(jsonb_build_object(
          'id', v_ie, 'order_id', v_oe, 'product_id', v_prod, 'product_code', 'T-1',
          'product_name', 'Produto teste', 'sale_unit', 'unit', 'quantity', 1,
          'units_per_pack', 6, 'list_price_cents', 100, 'price_cents', 100)));
      select status = 'confirmed' and notes is null into v_bool
        from public.orders where id = v_oe;
      v_r := v_r || jsonb_build_array(jsonb_build_object(
        't', v_t, 'ok', v_text = 'conflict' and v_bool, 'd', v_text));
    exception when others then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false, 'd', sqlerrm));
    end;

    v_t := 'Vendedor não altera direto na tabela pedido editado pela administradora';
    update public.orders set notes = 'x' where id = v_oe;
    get diagnostics v_count = row_count;
    update public.order_items set quantity = 9 where id = v_ie;
    get diagnostics v_count2 = row_count;
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', v_count = 0 and v_count2 = 0));

    v_t := 'Vendedor não vê pedido nem itens de outro';
    select count(*) into v_count from public.orders where id = v_ob;
    select count(*) into v_count2 from public.order_items where id = v_ib;
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', v_count = 0 and v_count2 = 0));

    v_t := 'Envio não sobrescreve pedido de outro vendedor (mesmo id)';
    begin
      perform public.submit_order(
        v_order || jsonb_build_object('id', v_ob, 'number', 990004),
        jsonb_build_array((v_items -> 0) || jsonb_build_object('id', v_ix, 'order_id', v_ob)));
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when unique_violation or insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Número de pedido repetido no mesmo vendedor é recusado';
    begin
      perform public.submit_order(
        v_order || jsonb_build_object('id', v_ox, 'number', 990002),
        jsonb_build_array(
          (v_items -> 0) || jsonb_build_object('id', v_ix, 'order_id', v_ox),
          (v_items -> 1) || jsonb_build_object('id', gen_random_uuid(), 'order_id', v_ox)));
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when unique_violation then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Item de outro pedido não é movido pelo envio';
    begin
      perform public.submit_order(
        v_order || jsonb_build_object('id', v_ox, 'number', 990005),
        jsonb_build_array(
          (v_items -> 0) || jsonb_build_object('order_id', v_ox),
          (v_items -> 1) || jsonb_build_object('order_id', v_ox)));
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Total errado gravado direto na tabela é recusado no fim da transação';
    begin
      insert into public.orders (id, seller_id, client_id, number, status, total_cents, ordered_at)
      values (v_ox, v_sa, v_ca, 990006, 'confirmed', 999, now());
      execute 'set constraints all immediate';
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when check_violation then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;
    execute 'set constraints all deferred';

    v_t := 'Contadores do servidor: maior número e maior protocolo do vendedor';
    select last_order_number, last_client_protocol into v_count, v_count2
      from public.my_counters();
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', v_count = 990003 and v_count2 = 990002,
      'd', v_count || ' / ' || v_count2));

    -- Vendedor B -------------------------------------------------------------
    execute 'reset role';
    perform set_config('request.jwt.claims',
      jsonb_build_object('sub', v_sb, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';

    v_t := 'Vendedor B não vê pedido, itens nem clientes de A';
    select count(*) into v_count from public.orders where id in (v_on, v_oe);
    select count(*) into v_count2 from public.order_items where id in (v_i1, v_i2, v_ie);
    select v_count + count(*) into v_count from public.clients where id in (v_ca, v_ca2);
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', v_count = 0 and v_count2 = 0));

    v_t := 'Contadores do vendedor B são só dele';
    select last_order_number, last_client_protocol into v_count, v_count2
      from public.my_counters();
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', v_count = 990001 and v_count2 = 990001,
      'd', v_count || ' / ' || v_count2));

    -- Administradora ---------------------------------------------------------
    execute 'reset role';
    perform set_config('request.jwt.claims',
      jsonb_build_object('sub', v_ad, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';

    v_t := 'Administradora vê clientes, pedidos e itens de todos';
    select count(*) into v_count from public.clients where id in (v_ca, v_cb);
    select count(*) into v_count2 from public.orders where id in (v_on, v_ob, v_oe);
    select v_count + count(*) into v_count from public.order_items where id in (v_i1, v_ib);
    v_r := v_r || jsonb_build_array(jsonb_build_object(
      't', v_t, 'ok', v_count = 4 and v_count2 = 3));

    v_t := 'Edição da administradora aumenta a revisão e registra quem editou';
    update public.orders set notes = 'da administradora' where id = v_on;
    select revision = 1 and last_edited_by = v_ad into v_bool
      from public.orders where id = v_on;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Administradora altera produto';
    update public.products set unit_price_cents = 101 where id = v_prod;
    get diagnostics v_count = row_count;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 1));

    v_t := 'Administradora não altera perfis pelo app';
    begin
      update public.profiles set role = 'seller' where id = v_ad;
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Ninguém apaga pedido (exclusão é lógica)';
    begin
      delete from public.orders where id = v_on;
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    -- Vendedor A de novo -----------------------------------------------------
    execute 'reset role';
    perform set_config('request.jwt.claims',
      jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';

    v_t := 'Reenvio depois da edição da administradora devolve conflict e vale a versão dela';
    begin
      v_text := public.submit_order(v_order, v_items);
      select notes = 'da administradora' into v_bool from public.orders where id = v_on;
      v_r := v_r || jsonb_build_array(jsonb_build_object(
        't', v_t, 'ok', v_text = 'conflict' and v_bool, 'd', v_text));
    exception when others then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false, 'd', sqlerrm));
    end;

    -- Sem login (anon) -------------------------------------------------------
    execute 'reset role';
    perform set_config('request.jwt.claims', '{"role": "anon"}', true);
    execute 'set local role anon';

    v_t := 'Sem login não lê o catálogo';
    begin
      perform count(*) from public.products;
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Sem login não envia pedido';
    begin
      perform public.submit_order(v_order, v_items);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    execute 'reset role';
    raise exception 'fim_dos_testes';
  exception when raise_exception then
    if sqlerrm <> 'fim_dos_testes' then
      raise;
    end if;
  end;

  insert into access_test_results (n, ok, teste, detalhe)
  select x.n, (x.e ->> 'ok')::boolean, x.e ->> 't', x.e ->> 'd'
  from jsonb_array_elements(v_r) with ordinality as x (e, n);
end;
$$;

select n, ok, teste, detalhe
from access_test_results
order by ok, n;

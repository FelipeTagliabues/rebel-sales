-- Testes do M5: perfis ativos, aprovação de clientes, rotas e histórico,
-- metas, funções da administradora e fotos de perfil.
--
-- Rode o arquivo inteiro no SQL Editor, depois das migrações 0001 a 0009 e
-- do setup/profiles.sql (1 administradora e 2 vendedores). Mesmo estilo do
-- access_test.sql: cada usuário é simulado aqui mesmo (role `authenticated`
-- + o id dele no JWT), sem senha nem token, e nada fica gravado.
--
-- Resultado: uma linha por teste, falhas primeiro. Todas devem ter ok = true.

create temp table if not exists admin_test_results (
  n integer,
  ok boolean,
  teste text,
  detalhe text
);
truncate admin_test_results;

do $$
declare
  v_sa uuid;  -- vendedor A
  v_sb uuid;  -- vendedor B
  v_ad uuid;  -- administradora
  v_r jsonb := '[]';
  v_t text;
  v_count integer;
  v_text text;
  v_bool boolean;
  v_cat uuid := gen_random_uuid();
  v_prod uuid := gen_random_uuid();
  v_ca uuid := gen_random_uuid();   -- cliente de A, criado por A (pendente)
  v_ca2 uuid := gen_random_uuid();  -- outro cliente de A (duplicado de v_ca)
  v_cb uuid := gen_random_uuid();   -- cliente de B
  v_cad uuid := gen_random_uuid();  -- cliente de A, criado pela administradora
  v_oa uuid := gen_random_uuid();   -- pedido de A, com o cliente v_ca2
  v_ia uuid := gen_random_uuid();
  v_ra uuid := gen_random_uuid();   -- rota de A (segunda)
  v_rb uuid := gen_random_uuid();   -- rota de B
  v_s1 uuid := gen_random_uuid();   -- paradas da rota de A
  v_s2 uuid := gen_random_uuid();
  v_goal uuid := gen_random_uuid();
  v_when constant timestamptz := '2026-12-16T12:00:00Z';
begin
  select id into v_ad from public.profiles
   where role = 'admin' and deleted_at is null and active order by created_at limit 1;
  select id into v_sa from public.profiles
   where role = 'seller' and deleted_at is null and active order by created_at limit 1;
  select id into v_sb from public.profiles
   where role = 'seller' and deleted_at is null and active order by created_at offset 1 limit 1;
  if v_ad is null or v_sa is null or v_sb is null then
    raise exception 'Rode antes o setup/profiles.sql: são precisos 1 administradora e 2 vendedores ativos.';
  end if;

  begin -- tudo deste bloco é desfeito no fim

    -- Dados de teste, gravados como dono do banco (sem RLS) -----------------
    insert into public.categories (id, name) values (v_cat, 'Teste');
    insert into public.products (id, category_id, code, name, units_per_pack, unit_price_cents)
    values (v_prod, v_cat, 'T-1', 'Produto teste', 6, 100);
    insert into public.clients
      (id, protocol, seller_id, owner_name, business_name, street, number, city, phone)
    values
      (v_ca2, 'C-990002', v_sa, 'Titular A2', 'Loja A (repetida)', 'Rua', '1', 'Cidade', '0'),
      (v_cb, 'C-990001', v_sb, 'Titular B', 'Loja B', 'Rua', '1', 'Cidade', '0');
    insert into public.orders (id, seller_id, client_id, number, status, total_cents, ordered_at)
    values (v_oa, v_sa, v_ca2, 990001, 'confirmed', 600, now());
    insert into public.order_items
      (id, order_id, product_id, product_code, product_name, sale_unit, quantity,
       units_per_pack, list_price_cents, price_cents)
    values (v_ia, v_oa, v_prod, 'T-1', 'Produto teste', 'pack', 1, 6, 600, 600);
    insert into public.routes (id, seller_id, weekday, name) values (v_rb, v_sb, 1, 'Rota de B');
    execute 'set constraints all immediate';
    execute 'set constraints all deferred';

    -- Vendedor A -------------------------------------------------------------
    perform set_config('request.jwt.claims',
      jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';

    v_t := 'Cliente criado pelo vendedor nasce pendente, mesmo se ele mandar aprovado';
    insert into public.clients
      (id, protocol, seller_id, owner_name, business_name, street, number, city, phone, status)
    values (v_ca, 'C-990001', v_sa, 'Titular A', 'Loja A', 'Rua', '1', 'Cidade', '0', 'approved');
    select status = 'pending' into v_bool from public.clients where id = v_ca;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Vendedor não aprova o próprio cliente (status mantido)';
    update public.clients set status = 'approved', updated_at = now() where id = v_ca;
    select status = 'pending' into v_bool from public.clients where id = v_ca;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Vendedor não passa o cliente para outro vendedor';
    begin
      update public.clients set seller_id = v_sb, updated_at = now() where id = v_ca;
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when check_violation or insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Vendedor cria a própria rota';
    insert into public.routes (id, seller_id, weekday, name, updated_at)
    values (v_ra, v_sa, 1, 'Pederneiras', v_when);
    get diagnostics v_count = row_count;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 1));

    v_t := 'Vendedor não cria rota para outro vendedor';
    begin
      insert into public.routes (seller_id, weekday, name) values (v_sb, 2, 'Outra');
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Vendedor não vê a rota de outro vendedor';
    select count(*) into v_count from public.routes where id = v_rb;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 0));

    v_t := 'Vendedor inclui clientes na própria rota (pendente também)';
    insert into public.route_stops (id, route_id, seller_id, client_id, position, updated_at)
    values (v_s1, v_ra, v_sa, v_ca, 1024, v_when),
           (v_s2, v_ra, v_sa, v_ca2, 2048, v_when);
    get diagnostics v_count = row_count;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 2));

    v_t := 'Parada com cliente de outro vendedor é recusada';
    begin
      insert into public.route_stops (route_id, seller_id, client_id, position)
      values (v_ra, v_sa, v_cb, 3072);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when check_violation then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Vendedor move cliente na rota e o histórico registra de onde para onde';
    update public.route_stops set position = 512, updated_at = v_when + interval '1 minute'
     where id = v_s2;
    select from_position = 2 and to_position = 1 and actor_id = v_sa
      into v_bool
      from public.route_changes
     where route_id = v_ra and action = 'client_moved' and client_id = v_ca2;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Reenviar a mesma parada não gera histórico';
    select count(*) into v_count from public.route_changes where route_id = v_ra;
    update public.route_stops set position = 512 where id = v_s2;
    select count(*) - v_count into v_count from public.route_changes where route_id = v_ra;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 0, 'd', v_count || ' linha(s) nova(s)'));

    v_t := 'Vendedor tira cliente da rota (registrado)';
    update public.route_stops set deleted_at = now(), updated_at = now() where id = v_s1;
    select count(*) into v_count from public.route_changes
     where route_id = v_ra and action = 'client_removed' and client_id = v_ca;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 1));

    v_t := 'Histórico tem criação da rota e inclusões';
    select count(*) into v_count from public.route_changes
     where route_id = v_ra and action in ('route_created', 'client_added');
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 3, 'd', v_count || ' linha(s)'));

    v_t := 'Vendedor não grava no histórico direto';
    begin
      insert into public.route_changes (route_id, seller_id, action, changed_at)
      values (v_ra, v_sa, 'route_created', now());
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Vendedor não exclui rota (deleted_at mantido)';
    update public.routes set deleted_at = now(), updated_at = now() where id = v_ra;
    select deleted_at is null into v_bool from public.routes where id = v_ra;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Vendedor renomeia a própria rota (registrado)';
    update public.routes set name = 'Pederneiras (centro)', updated_at = now() where id = v_ra;
    select count(*) into v_count from public.route_changes
     where route_id = v_ra and action = 'route_renamed';
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 1));

    v_t := 'Vendedor não grava meta';
    begin
      insert into public.seller_goals (seller_id, daily_clients) values (v_sa, 99);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Vendedor não usa as funções da administradora';
    begin
      perform public.merge_clients(v_ca2, v_ca);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Vendedor não muda a situação de outro vendedor';
    begin
      perform public.admin_update_seller(v_sb, 'B', false);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Vendedor grava a própria foto de perfil';
    perform public.set_my_avatar(v_sa::text || '/avatar.jpg');
    select avatar_path = v_sa::text || '/avatar.jpg' into v_bool from public.profiles where id = v_sa;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Foto de perfil fora da própria pasta é recusada';
    begin
      perform public.set_my_avatar(v_sb::text || '/avatar.jpg');
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when invalid_parameter_value then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Storage: vendedor grava arquivo na própria pasta';
    begin
      insert into storage.objects (bucket_id, name) values ('avatars', v_sa::text || '/teste.jpg');
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true));
    exception when others then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false, 'd', sqlstate || ': ' || sqlerrm));
    end;

    v_t := 'Storage: vendedor não grava na pasta de outro';
    begin
      insert into storage.objects (bucket_id, name) values ('avatars', v_sb::text || '/teste.jpg');
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    -- Administradora ---------------------------------------------------------
    execute 'reset role';
    perform set_config('request.jwt.claims',
      jsonb_build_object('sub', v_ad, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';

    v_t := 'Administradora vê o perfil de todos';
    select count(*) into v_count from public.profiles where id in (v_sa, v_sb, v_ad);
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 3));

    v_t := 'Cliente da administradora nasce aprovado com protocolo A-';
    insert into public.clients
      (id, protocol, seller_id, owner_name, business_name, street, number, city, phone)
    values (v_cad, '', v_sa, 'Titular AD', 'Loja da adm', 'Rua', '1', 'Cidade', '0');
    select status = 'approved' and protocol like 'A-%' and reviewed_by = v_ad
      into v_bool from public.clients where id = v_cad;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Administradora aprova cliente pendente (registra quem revisou)';
    update public.clients set status = 'approved', updated_at = now() where id = v_ca;
    select status = 'approved' and reviewed_by = v_ad into v_bool from public.clients where id = v_ca;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Pedido não pode apontar para cliente de outro vendedor';
    begin
      update public.orders set client_id = v_cb where id = v_oa;
      execute 'set constraints all immediate';
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when check_violation then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;
    execute 'set constraints all deferred';

    v_t := 'Mesclar move pedidos e paradas e marca a origem, sem excluir';
    perform public.merge_clients(v_ca2, v_ca);
    select (select client_id from public.orders where id = v_oa) = v_ca
       and (select client_id from public.route_stops where id = v_s2) = v_ca
       and (select status = 'merged' and merged_into = v_ca and deleted_at is null
              from public.clients where id = v_ca2)
       and (select revision from public.orders where id = v_oa) = 1
      into v_bool;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Mesclar clientes de vendedores diferentes é recusado';
    begin
      perform public.merge_clients(v_cb, v_ca);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when check_violation then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Administradora edita pedido com itens (revisão sobe, total conferido)';
    perform public.admin_save_order(
      jsonb_build_object('id', v_oa, 'client_id', v_ca, 'status', 'confirmed',
        'payment_method', 'Pix', 'notes', 'editado', 'total_cents', 1200),
      jsonb_build_array(jsonb_build_object(
        'id', v_ia, 'order_id', v_oa, 'product_id', v_prod, 'product_code', 'T-1',
        'product_name', 'Produto teste', 'sale_unit', 'pack', 'quantity', 2,
        'units_per_pack', 6, 'list_price_cents', 600, 'price_cents', 600)));
    select revision = 2 and total_cents = 1200 and last_edited_by = v_ad
      into v_bool from public.orders where id = v_oa;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Edição da administradora com total errado é recusada';
    begin
      perform public.admin_save_order(
        jsonb_build_object('id', v_oa, 'client_id', v_ca, 'status', 'confirmed',
          'total_cents', 1), '[]'::jsonb);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when check_violation then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Administradora grava meta do vendedor';
    insert into public.seller_goals (id, seller_id, daily_clients, weekly_clients)
    values (v_goal, v_sa, 8, 40);
    get diagnostics v_count = row_count;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 1));

    v_t := 'Administradora monta rota de outro vendedor e o histórico registra quem fez';
    insert into public.route_stops (route_id, seller_id, client_id, position)
    values (v_rb, v_sb, v_cb, 1024);
    select count(*) into v_count from public.route_changes
     where route_id = v_rb and action = 'client_added' and actor_id = v_ad;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 1));

    v_t := 'Administradora exclui rota (logicamente, registrado)';
    update public.routes set deleted_at = now(), updated_at = now() where id = v_rb;
    select count(*) into v_count from public.route_changes
     where route_id = v_rb and action = 'route_removed';
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 1));

    v_t := 'Administradora não muda o papel de ninguém pelo app';
    begin
      perform public.admin_update_seller(v_ad, 'Adm', true);
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when invalid_parameter_value then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Administradora desativa o vendedor B';
    perform public.admin_update_seller(v_sb, 'Vendedor B', false);
    select not active into v_bool from public.profiles where id = v_sb;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Ninguém apaga rota (exclusão é lógica)';
    begin
      delete from public.routes where id = v_ra;
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    -- Vendedor B, desativado -------------------------------------------------
    execute 'reset role';
    perform set_config('request.jwt.claims',
      jsonb_build_object('sub', v_sb, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';

    v_t := 'Vendedor desativado não vê os próprios clientes';
    select count(*) into v_count from public.clients where id = v_cb;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 0));

    v_t := 'Vendedor desativado não grava cliente';
    begin
      insert into public.clients
        (protocol, id, seller_id, owner_name, business_name, street, number, city, phone)
      values ('C-990009', gen_random_uuid(), v_sb, 'X', 'X', 'R', '1', 'C', '0');
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Vendedor desativado ainda lê o próprio perfil (o app explica)';
    select count(*) into v_count from public.profiles where id = v_sb and not active;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 1));

    -- Vendedor A de novo -----------------------------------------------------
    execute 'reset role';
    perform set_config('request.jwt.claims',
      jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';

    v_t := 'Vendedor lê a própria meta';
    select count(*) into v_count from public.seller_goals where id = v_goal;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count = 1));

    v_t := 'Vendedor reenvia cliente mesclado sem desfazer a mesclagem';
    update public.clients set status = 'pending', merged_into = null, updated_at = now()
     where id = v_ca2;
    select status = 'merged' and merged_into = v_ca into v_bool from public.clients where id = v_ca2;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', coalesce(v_bool, false)));

    v_t := 'Vendedor vê o histórico da própria rota';
    select count(*) into v_count from public.route_changes where route_id = v_ra;
    v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', v_count >= 5, 'd', v_count || ' linha(s)'));

    -- Sem login (anon) -------------------------------------------------------
    execute 'reset role';
    perform set_config('request.jwt.claims', '{"role": "anon"}', true);
    execute 'set local role anon';

    v_t := 'Sem login não lê rotas';
    begin
      perform count(*) from public.routes;
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', false));
    exception when insufficient_privilege then
      v_r := v_r || jsonb_build_array(jsonb_build_object('t', v_t, 'ok', true, 'd', sqlerrm));
    end;

    v_t := 'Sem login não lê metas';
    begin
      perform count(*) from public.seller_goals;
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

  insert into admin_test_results (n, ok, teste, detalhe)
  select x.n, (x.e ->> 'ok')::boolean, x.e ->> 't', x.e ->> 'd'
  from jsonb_array_elements(v_r) with ordinality as x (e, n);
end;
$$;

select n, ok, teste, detalhe
from admin_test_results
order by ok, n;

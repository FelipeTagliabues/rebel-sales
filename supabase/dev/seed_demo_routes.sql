-- DADOS FICTÍCIOS para testar rotas e metas. NÃO é catálogo nem dado real.
--
-- Cria, para UM vendedor:
-- - 20 clientes fictícios (4 por cidade), já aprovados, protocolo D-0001...;
-- - 5 rotas, uma por dia útil: segunda Pederneiras, terça Macatuba, quarta
--   Bauru, quinta Piratininga, sexta Agudos, com os clientes em ordem;
-- - metas de exemplo (diária 4 clientes, semanal 20; vendas como secundária).
-- Sem pedidos fictícios: o painel só mostra vendas reais.
--
-- Tudo tem id com prefixo `de` (de000000-, de100000-, de200000-, de300000-)
-- e é apagado por remove_demo_routes.sql, sem tocar em mais nada.
--
-- Uso: troque o e-mail abaixo SÓ na cópia colada no SQL Editor (não faça
-- commit de e-mail real) e rode. Rodar de novo não duplica nada.

do $$
declare
  v_email constant text := 'VENDEDOR@EXEMPLO.COM';
  v_seller uuid;
  v_cities constant text[] := array['Pederneiras', 'Macatuba', 'Bauru', 'Piratininga', 'Agudos'];
  v_shops constant text[] := array[
    'Mercearia Boa Vista', 'Empório Central', 'Mercadinho Bom Preço', 'Armazém da Praça'
  ];
  v_owners constant text[] := array[
    'Ana Fictícia', 'Bruno Exemplo', 'Carla Demonstração', 'Davi Teste'
  ];
  v_day integer;
  v_shop integer;
  v_n integer;
  v_route uuid;
  v_client uuid;
begin
  select p.id into v_seller
    from public.profiles p
    join auth.users u on u.id = p.id
   where lower(u.email) = lower(v_email) and p.role = 'seller';
  if v_seller is null then
    raise exception 'Não existe vendedor com o e-mail %. Troque o e-mail na cópia colada.', v_email;
  end if;

  for v_day in 1..5 loop
    v_route := ('de100000-0000-4000-8000-' || lpad(v_day::text, 12, '0'))::uuid;
    insert into public.routes (id, seller_id, weekday, name)
    values (v_route, v_seller, v_day, v_cities[v_day])
    on conflict (id) do nothing;

    for v_shop in 1..4 loop
      v_n := (v_day - 1) * 4 + v_shop;
      v_client := ('de000000-0000-4000-8000-' || lpad(v_n::text, 12, '0'))::uuid;
      insert into public.clients (
        id, protocol, seller_id, owner_name, business_name, street, number,
        neighborhood, city, state, phone, notes, status
      ) values (
        v_client, 'D-' || lpad(v_n::text, 4, '0'), v_seller,
        v_owners[v_shop], v_shops[v_shop] || ' (fictício)',
        'Rua Exemplo', (100 + v_n)::text, 'Centro', v_cities[v_day], 'SP',
        '(14) 0000-' || lpad(v_n::text, 4, '0'),
        'Cliente fictício para teste de rotas (supabase/dev).', 'approved'
      )
      on conflict (id) do nothing;

      insert into public.route_stops (id, route_id, seller_id, client_id, position)
      values (
        ('de200000-0000-4000-8000-' || lpad(v_n::text, 12, '0'))::uuid,
        v_route, v_seller, v_client, v_shop * 1024
      )
      on conflict (id) do nothing;
    end loop;
  end loop;

  insert into public.seller_goals (
    id, seller_id, daily_clients, weekly_clients, daily_sales_cents, weekly_sales_cents
  ) values (
    'de300000-0000-4000-8000-000000000001', v_seller, 4, 20, 150000, 750000
  )
  on conflict (id) do nothing;
end;
$$;

select r.weekday, r.name, count(s.id) as clientes
from public.routes r
left join public.route_stops s on s.route_id = r.id and s.deleted_at is null
where r.id::text like 'de100000-%'
group by r.weekday, r.name
order by r.weekday;

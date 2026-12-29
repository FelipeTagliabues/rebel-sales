-- 0006: rotas de venda por dia da semana (M5).
--
-- - routes: uma rota é de um vendedor, num dia da semana (1 = segunda ...
--   7 = domingo), com o nome da cidade ou região.
-- - route_stops: clientes da rota, em ordem de posição (inteiro com folga:
--   mover um cliente muda só a posição dele). seller_id repetido da rota,
--   para o aparelho baixar só as paradas dele.
-- - route_changes: histórico, escrito SÓ por gatilho (o app não grava nem
--   altera): quem, a hora do aparelho, o quê, de onde e para onde.
--
-- Vendedor cria e ajusta a própria rota (incluir, tirar, mover, renomear);
-- só a administradora exclui uma rota. Parada só com cliente do mesmo
-- vendedor da rota.
--
-- Pode rodar de novo.

create table if not exists public.routes (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles (id),
  weekday smallint not null check (weekday between 1 and 7),
  name text not null check (btrim(name) <> ''),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  synced_at timestamptz not null default now()
);

create table if not exists public.route_stops (
  id uuid primary key default gen_random_uuid(),
  route_id uuid not null references public.routes (id),
  seller_id uuid not null references public.profiles (id),
  client_id uuid not null references public.clients (id),
  position integer not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  synced_at timestamptz not null default now()
);

create table if not exists public.route_changes (
  id uuid primary key default gen_random_uuid(),
  route_id uuid not null references public.routes (id),
  seller_id uuid not null references public.profiles (id),
  actor_id uuid references public.profiles (id),
  action text not null check (action in (
    'route_created', 'route_renamed', 'route_moved_day', 'route_removed',
    'route_restored', 'client_added', 'client_removed', 'client_moved',
    'client_merged'
  )),
  client_id uuid references public.clients (id),
  from_position integer,
  to_position integer,
  from_weekday smallint,
  to_weekday smallint,
  details text,
  -- Hora da mudança no aparelho (updated_at do registro); created_at é a
  -- hora em que chegou ao servidor.
  changed_at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  synced_at timestamptz not null default now()
);

create index if not exists routes_seller_synced_at_idx on public.routes (seller_id, synced_at);
create index if not exists routes_synced_at_idx on public.routes (synced_at);
create index if not exists route_stops_seller_synced_at_idx on public.route_stops (seller_id, synced_at);
create index if not exists route_stops_synced_at_idx on public.route_stops (synced_at);
create index if not exists route_stops_route_idx on public.route_stops (route_id);
create index if not exists route_stops_client_idx on public.route_stops (client_id);
create index if not exists route_changes_route_idx on public.route_changes (route_id, created_at);

drop trigger if exists set_synced_at on public.routes;
create trigger set_synced_at before insert or update on public.routes
  for each row execute function private.set_synced_at();
drop trigger if exists set_synced_at on public.route_stops;
create trigger set_synced_at before insert or update on public.route_stops
  for each row execute function private.set_synced_at();
drop trigger if exists set_synced_at on public.route_changes;
create trigger set_synced_at before insert or update on public.route_changes
  for each row execute function private.set_synced_at();

-- Regras de gravação ----------------------------------------------------------

-- Rota: não muda de vendedor; o vendedor não exclui nem restaura rota.
create or replace function private.guard_route()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null or (select private.is_admin()) then
    if tg_op = 'UPDATE' and new.seller_id is distinct from old.seller_id
       and (select auth.uid()) is not null then
      raise exception 'A rota % não pode mudar de vendedor', old.id
        using errcode = 'check_violation';
    end if;
    return new;
  end if;
  -- Vendedor: trocar o dono já é barrado pelo RLS; excluir e restaurar, aqui.
  if tg_op = 'INSERT' then
    new.deleted_at := null;
  else
    new.deleted_at := old.deleted_at;
  end if;
  return new;
end;
$$;

drop trigger if exists guard_route on public.routes;
create trigger guard_route before insert or update on public.routes
  for each row execute function private.guard_route();

-- Parada: mesma rota e mesmo cliente do mesmo vendedor.
create or replace function private.guard_route_stop()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.routes r
     where r.id = new.route_id and r.seller_id = new.seller_id
  ) then
    raise exception 'A parada % não é de uma rota do vendedor %', new.id, new.seller_id
      using errcode = 'check_violation';
  end if;
  if not exists (
    select 1 from public.clients c
     where c.id = new.client_id and c.seller_id = new.seller_id
  ) then
    raise exception 'O cliente % não é da carteira do vendedor da rota', new.client_id
      using errcode = 'check_violation';
  end if;
  return new;
end;
$$;

drop trigger if exists guard_route_stop on public.route_stops;
create trigger guard_route_stop before insert or update on public.route_stops
  for each row execute function private.guard_route_stop();

-- Histórico ------------------------------------------------------------------

-- Posição na lista (1, 2, 3...) de uma parada com a posição p, sem contar a
-- própria parada.
create or replace function private.stop_ordinal(p_route uuid, p_stop uuid, p_position integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select 1 + count(*)::integer
    from public.route_stops s
   where s.route_id = p_route
     and s.id <> p_stop
     and s.deleted_at is null
     and (s.position < p_position or (s.position = p_position and s.id < p_stop))
$$;

create or replace function private.log_route_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
begin
  if tg_op = 'INSERT' then
    insert into public.route_changes
      (route_id, seller_id, actor_id, action, to_weekday, details, changed_at)
    values
      (new.id, new.seller_id, v_actor, 'route_created', new.weekday, new.name, new.updated_at);
    return null;
  end if;

  if new.deleted_at is not null and old.deleted_at is null then
    insert into public.route_changes
      (route_id, seller_id, actor_id, action, from_weekday, details, changed_at)
    values
      (new.id, new.seller_id, v_actor, 'route_removed', old.weekday, old.name, new.updated_at);
    return null;
  end if;
  if new.deleted_at is null and old.deleted_at is not null then
    insert into public.route_changes
      (route_id, seller_id, actor_id, action, to_weekday, details, changed_at)
    values
      (new.id, new.seller_id, v_actor, 'route_restored', new.weekday, new.name, new.updated_at);
  end if;
  if new.name is distinct from old.name then
    insert into public.route_changes
      (route_id, seller_id, actor_id, action, details, changed_at)
    values
      (new.id, new.seller_id, v_actor, 'route_renamed', old.name || ' → ' || new.name, new.updated_at);
  end if;
  if new.weekday is distinct from old.weekday then
    insert into public.route_changes
      (route_id, seller_id, actor_id, action, from_weekday, to_weekday, details, changed_at)
    values
      (new.id, new.seller_id, v_actor, 'route_moved_day', old.weekday, new.weekday, new.name, new.updated_at);
  end if;
  return null;
end;
$$;

drop trigger if exists log_route_change on public.routes;
create trigger log_route_change after insert or update on public.routes
  for each row execute function private.log_route_change();

-- Reenviar a mesma parada (upsert sem mudança) não gera histórico.
create or replace function private.log_route_stop_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
begin
  if tg_op = 'INSERT' then
    if new.deleted_at is null then
      insert into public.route_changes
        (route_id, seller_id, actor_id, action, client_id, to_position, changed_at)
      values
        (new.route_id, new.seller_id, v_actor, 'client_added', new.client_id,
         private.stop_ordinal(new.route_id, new.id, new.position), new.updated_at);
    end if;
    return null;
  end if;

  if new.deleted_at is not null and old.deleted_at is null then
    insert into public.route_changes
      (route_id, seller_id, actor_id, action, client_id, from_position, changed_at)
    values
      (old.route_id, old.seller_id, v_actor, 'client_removed', old.client_id,
       private.stop_ordinal(old.route_id, old.id, old.position), new.updated_at);
  elsif new.deleted_at is null and old.deleted_at is not null then
    insert into public.route_changes
      (route_id, seller_id, actor_id, action, client_id, to_position, changed_at)
    values
      (new.route_id, new.seller_id, v_actor, 'client_added', new.client_id,
       private.stop_ordinal(new.route_id, new.id, new.position), new.updated_at);
  elsif new.deleted_at is null and new.route_id is distinct from old.route_id then
    insert into public.route_changes
      (route_id, seller_id, actor_id, action, client_id, from_position, to_position, details, changed_at)
    values
      (new.route_id, new.seller_id, v_actor, 'client_moved', new.client_id,
       private.stop_ordinal(old.route_id, old.id, old.position),
       private.stop_ordinal(new.route_id, new.id, new.position),
       'Veio de outra rota (' || old.route_id || ')', new.updated_at);
  elsif new.deleted_at is null and new.client_id is distinct from old.client_id then
    insert into public.route_changes
      (route_id, seller_id, actor_id, action, client_id, to_position, details, changed_at)
    values
      (new.route_id, new.seller_id, v_actor, 'client_merged', new.client_id,
       private.stop_ordinal(new.route_id, new.id, new.position),
       'Cliente mesclado: antes ' || old.client_id, new.updated_at);
  elsif new.deleted_at is null and new.position is distinct from old.position then
    insert into public.route_changes
      (route_id, seller_id, actor_id, action, client_id, from_position, to_position, changed_at)
    values
      (new.route_id, new.seller_id, v_actor, 'client_moved', new.client_id,
       private.stop_ordinal(old.route_id, old.id, old.position),
       private.stop_ordinal(new.route_id, new.id, new.position), new.updated_at);
  end if;
  return null;
end;
$$;

drop trigger if exists log_route_stop_change on public.route_stops;
create trigger log_route_stop_change after insert or update on public.route_stops
  for each row execute function private.log_route_stop_change();

-- Acesso ---------------------------------------------------------------------

revoke all on public.routes, public.route_stops, public.route_changes
  from public, anon, authenticated;
grant select, insert, update on public.routes, public.route_stops to authenticated;
grant select on public.route_changes to authenticated;

alter table public.routes enable row level security;
alter table public.route_stops enable row level security;
alter table public.route_changes enable row level security;

drop policy if exists routes_select on public.routes;
create policy routes_select on public.routes
  for select to authenticated
  using (seller_id = (select auth.uid()) or (select private.is_admin()));
drop policy if exists routes_insert on public.routes;
create policy routes_insert on public.routes
  for insert to authenticated
  with check (seller_id = (select auth.uid()) or (select private.is_admin()));
drop policy if exists routes_update on public.routes;
create policy routes_update on public.routes
  for update to authenticated
  using (seller_id = (select auth.uid()) or (select private.is_admin()))
  with check (seller_id = (select auth.uid()) or (select private.is_admin()));
drop policy if exists active_profile_required on public.routes;
create policy active_profile_required on public.routes
  as restrictive for all to authenticated
  using ((select private.my_role()) is not null)
  with check ((select private.my_role()) is not null);

drop policy if exists route_stops_select on public.route_stops;
create policy route_stops_select on public.route_stops
  for select to authenticated
  using (seller_id = (select auth.uid()) or (select private.is_admin()));
drop policy if exists route_stops_insert on public.route_stops;
create policy route_stops_insert on public.route_stops
  for insert to authenticated
  with check (seller_id = (select auth.uid()) or (select private.is_admin()));
drop policy if exists route_stops_update on public.route_stops;
create policy route_stops_update on public.route_stops
  for update to authenticated
  using (seller_id = (select auth.uid()) or (select private.is_admin()))
  with check (seller_id = (select auth.uid()) or (select private.is_admin()));
drop policy if exists active_profile_required on public.route_stops;
create policy active_profile_required on public.route_stops
  as restrictive for all to authenticated
  using ((select private.my_role()) is not null)
  with check ((select private.my_role()) is not null);

drop policy if exists route_changes_select on public.route_changes;
create policy route_changes_select on public.route_changes
  for select to authenticated
  using (seller_id = (select auth.uid()) or (select private.is_admin()));
drop policy if exists active_profile_required on public.route_changes;
create policy active_profile_required on public.route_changes
  as restrictive for all to authenticated
  using ((select private.my_role()) is not null);

-- Funções novas em private nascem executáveis por todos: fecha de novo e
-- devolve só as duas de papel (como no 0002). Gatilhos não precisam de GRANT.
revoke all on all functions in schema private from public, anon, authenticated;
grant execute on function private.my_role() to authenticated;
grant execute on function private.is_admin() to authenticated;

-- 0005: aprovação de clientes (M5).
--
-- - Cliente gravado por vendedor nasce 'pending' e não bloqueia a venda.
-- - Cliente da administradora nasce 'approved', com protocolo A-0001 de uma
--   sequência do servidor (o vendedor usa C-0001, gerado no aparelho).
-- - O vendedor não muda status, mesclagem nem revisão; nem o dono do cliente.
-- - O cliente do pedido tem de ser do mesmo vendedor do pedido.
-- - Nada é excluído: recusado fica 'rejected'; mesclado fica 'merged' com
--   merged_into (a mesclagem está no 0008).
--
-- Pode rodar de novo.

alter table public.clients add column if not exists status text not null default 'approved';
alter table public.clients add column if not exists merged_into uuid references public.clients (id);
alter table public.clients add column if not exists reviewed_by uuid references public.profiles (id);
alter table public.clients add column if not exists reviewed_at timestamptz;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'clients_status_check'
  ) then
    alter table public.clients add constraint clients_status_check
      check (status in ('pending', 'approved', 'rejected', 'merged'));
  end if;
  if not exists (
    select 1 from pg_constraint where conname = 'clients_merged_into_check'
  ) then
    alter table public.clients add constraint clients_merged_into_check
      check ((status = 'merged') = (merged_into is not null) and merged_into is distinct from id);
  end if;
end;
$$;

create index if not exists clients_status_idx on public.clients (status)
  where deleted_at is null;

create sequence if not exists private.admin_client_protocol;

-- Quem pode mexer em quê no cliente. Roda antes de keep_newer_client (ordem
-- alfabética dos gatilhos), em toda gravação, inclusive no upsert do app.
--
-- auth.uid() nulo = dono do banco (SQL Editor, scripts de setup): grava o que
-- veio, sem regra.
create or replace function private.guard_client()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    return new;
  end if;

  if (select private.is_admin()) then
    -- O vendedor que tenta trocar o dono já é barrado pelo RLS (0002).
    if tg_op = 'UPDATE' and new.seller_id is distinct from old.seller_id then
      raise exception 'O cliente % não pode mudar de vendedor', old.id
        using errcode = 'check_violation';
    end if;
    if tg_op = 'INSERT' then
      if coalesce(btrim(new.protocol), '') = '' then
        new.protocol := 'A-' || lpad(nextval('private.admin_client_protocol')::text, 4, '0');
      end if;
      new.reviewed_by := v_uid;
      new.reviewed_at := now();
    elsif new.status is distinct from old.status then
      new.reviewed_by := v_uid;
      new.reviewed_at := now();
    end if;
    return new;
  end if;

  -- Vendedor: o status é só da administradora.
  if tg_op = 'INSERT' then
    new.status := 'pending';
    new.merged_into := null;
    new.reviewed_by := null;
    new.reviewed_at := null;
  else
    new.status := old.status;
    new.merged_into := old.merged_into;
    new.reviewed_by := old.reviewed_by;
    new.reviewed_at := old.reviewed_at;
  end if;
  return new;
end;
$$;

drop trigger if exists guard_client on public.clients;
create trigger guard_client before insert or update on public.clients
  for each row execute function private.guard_client();

-- O cliente do pedido é da carteira do vendedor do pedido. O aparelho do
-- vendedor só baixa os clientes dele; um pedido apontando para o cliente de
-- outro quebraria a chave estrangeira no aparelho.
create or replace function private.check_order_client_seller()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.clients c
     where c.id = new.client_id and c.seller_id = new.seller_id
  ) then
    raise exception 'O cliente % não é da carteira do vendedor do pedido', new.client_id
      using errcode = 'check_violation';
  end if;
  return new;
end;
$$;

drop trigger if exists check_order_client_seller on public.orders;
create trigger check_order_client_seller
  before insert or update of client_id, seller_id on public.orders
  for each row execute function private.check_order_client_seller();

-- Funções novas em private nascem executáveis por todos: fecha de novo e
-- devolve só as duas de papel (como no 0002). Gatilhos não precisam de GRANT.
revoke all on all functions in schema private from public, anon, authenticated;
grant execute on function private.my_role() to authenticated;
grant execute on function private.is_admin() to authenticated;

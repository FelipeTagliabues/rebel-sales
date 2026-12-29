-- 0004: perfis da administradora e dos vendedores (M5).
--
-- - profiles.active: vendedor desativado não lê nem grava nada (o papel só
--   vale com perfil ativo, e cada tabela de negócio exige perfil ativo).
-- - profiles.avatar_path e profiles.email.
-- - Perfis continuam sem UPDATE pelo app: só pelas funções abaixo.
--
-- Pode rodar de novo.

alter table public.profiles add column if not exists active boolean not null default true;
alter table public.profiles add column if not exists avatar_path text;
alter table public.profiles add column if not exists email text;

comment on column public.profiles.active is
  'false: o usuário não lê nem grava nada (desativado pela administradora).';

-- O papel só vale com perfil ativo. Como is_admin() usa my_role(), a
-- administradora desativada também perde o acesso.
create or replace function private.my_role()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select p.role
  from public.profiles p
  where p.id = (select auth.uid()) and p.deleted_at is null and p.active
$$;

-- Política RESTRITIVA: soma-se (com "e") às permissivas do 0002. Sem perfil
-- ativo, nenhuma linha de cliente, pedido ou item passa.
drop policy if exists active_profile_required on public.clients;
create policy active_profile_required on public.clients
  as restrictive for all to authenticated
  using ((select private.my_role()) is not null)
  with check ((select private.my_role()) is not null);

drop policy if exists active_profile_required on public.orders;
create policy active_profile_required on public.orders
  as restrictive for all to authenticated
  using ((select private.my_role()) is not null)
  with check ((select private.my_role()) is not null);

drop policy if exists active_profile_required on public.order_items;
create policy active_profile_required on public.order_items
  as restrictive for all to authenticated
  using ((select private.my_role()) is not null)
  with check ((select private.my_role()) is not null);

-- A Edge Function create-seller grava o perfil com a chave service_role.
-- O acesso automático da API está desligado, então o GRANT é explícito.
grant select, insert on public.profiles to service_role;

-- Foto de perfil -------------------------------------------------------------
-- Cada um grava só a própria foto, numa pasta com o próprio id
-- (`<id>/avatar.jpg`, ver 0009). Null tira a foto.

create or replace function public.set_my_avatar(p_path text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null or (select private.my_role()) is null then
    raise exception 'set_my_avatar: sem perfil ativo'
      using errcode = 'insufficient_privilege';
  end if;
  if p_path is not null
     and p_path !~ ('^' || v_uid::text || '/[A-Za-z0-9._-]{1,64}$') then
    raise exception 'set_my_avatar: caminho deve ficar na pasta do usuário'
      using errcode = 'invalid_parameter_value';
  end if;
  update public.profiles
     set avatar_path = p_path, updated_at = now()
   where id = v_uid;
end;
$$;

-- Equipe ---------------------------------------------------------------------
-- Só a administradora, e só sobre vendedores: nome e situação. Papel não muda
-- pelo app; a administradora não se desativa por aqui.

create or replace function public.admin_update_seller(
  p_id uuid,
  p_name text,
  p_active boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text;
begin
  if not (select private.is_admin()) then
    raise exception 'admin_update_seller: só a administradora'
      using errcode = 'insufficient_privilege';
  end if;
  select p.role into v_role
    from public.profiles p
   where p.id = p_id and p.deleted_at is null;
  if v_role is distinct from 'seller' then
    raise exception 'admin_update_seller: % não é um vendedor', p_id
      using errcode = 'invalid_parameter_value';
  end if;
  if p_name is null or btrim(p_name) = '' or p_active is null then
    raise exception 'admin_update_seller: nome e situação são obrigatórios'
      using errcode = 'invalid_parameter_value';
  end if;
  update public.profiles
     set name = btrim(p_name), active = p_active, updated_at = now()
   where id = p_id;
end;
$$;

revoke all on function public.set_my_avatar(text) from public, anon;
revoke all on function public.admin_update_seller(uuid, text, boolean) from public, anon;
grant execute on function public.set_my_avatar(text) to authenticated;
grant execute on function public.admin_update_seller(uuid, text, boolean) to authenticated;

-- PLANO B para cadastrar um vendedor novo, sem a Edge Function create-seller.
--
-- 1. No painel: Authentication > Users > Add user > Create new user.
--    Informe o e-mail e uma senha inicial e marque "Auto Confirm User".
--    (A senha você passa ao vendedor pessoalmente; ela nunca vai para o Git.)
-- 2. Troque o e-mail e o nome abaixo SÓ na cópia colada no SQL Editor e rode.
--
-- Rodar de novo é seguro: atualiza o nome e mantém o papel 'seller'.

do $$
declare
  v_email constant text := 'NOVO-VENDEDOR@EXEMPLO.COM';
  v_name constant text := 'Nome do vendedor';
  v_user_id uuid;
begin
  select u.id into v_user_id from auth.users u where lower(u.email) = lower(v_email);
  if v_user_id is null then
    raise exception 'Não existe usuário com o e-mail %. Crie em Authentication > Users antes.', v_email;
  end if;

  insert into public.profiles (id, name, role, email)
  values (v_user_id, v_name, 'seller', lower(v_email))
  on conflict (id) do update
    set name = excluded.name, email = excluded.email, updated_at = now()
    where public.profiles.role = 'seller';
end;
$$;

select p.name, p.role, p.active, p.email
from public.profiles p
order by p.role, p.name;

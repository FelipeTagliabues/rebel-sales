-- Cria (ou atualiza) os perfis dos três usuários.
--
-- Antes: crie os três usuários em Authentication > Users.
-- Troque os três e-mails abaixo SÓ na cópia colada no SQL Editor.
-- Não faça commit dos e-mails reais.
--
-- Rodar de novo é seguro: atualiza nome e perfil.

do $$
declare
  v_wanted constant jsonb := '[
    {"email": "VENDEDOR@EXEMPLO.COM",        "name": "Vendedor",          "role": "seller"},
    {"email": "ADMINISTRADORA@EXEMPLO.COM",  "name": "Administradora",    "role": "admin"},
    {"email": "VENDEDOR-TESTE@EXEMPLO.COM",  "name": "Vendedor de teste", "role": "seller"}
  ]';
  v_person record;
  v_user_id uuid;
begin
  for v_person in
    select * from jsonb_to_recordset(v_wanted) as x (email text, name text, role text)
  loop
    select u.id into v_user_id
    from auth.users u
    where lower(u.email) = lower(v_person.email);

    if v_user_id is null then
      raise exception 'Não existe usuário com o e-mail %. Crie em Authentication > Users ou corrija o e-mail.',
        v_person.email;
    end if;

    insert into public.profiles (id, name, role, email)
    values (v_user_id, v_person.name, v_person.role, lower(v_person.email))
    on conflict (id) do update
      set name = excluded.name, role = excluded.role, email = excluded.email,
          updated_at = now();
  end loop;
end;
$$;

select p.name, p.role, u.email
from public.profiles p
join auth.users u on u.id = p.id
order by p.role, p.name;

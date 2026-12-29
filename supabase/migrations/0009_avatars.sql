-- 0009: fotos de perfil no Storage (M5).
--
-- Bucket privado `avatars`. Cada usuário grava só na pasta com o próprio id
-- (`<id>/avatar.jpg`); quem tem perfil ativo lê as fotos (a administradora vê
-- a equipe). Sem DELETE: trocar a foto sobrescreve o arquivo, e tirar a foto
-- é só limpar profiles.avatar_path (set_my_avatar(null)).
-- O app reduz a foto (256 px, JPEG) antes de enviar; o limite abaixo é a
-- segunda barreira.
--
-- Pode rodar de novo.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 524288, array['image/jpeg', 'image/png'])
on conflict (id) do update set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists avatars_select on storage.objects;
create policy avatars_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'avatars'
    and (select private.my_role()) is not null
  );

drop policy if exists avatars_insert on storage.objects;
create policy avatars_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select private.my_role()) is not null
  );

drop policy if exists avatars_update on storage.objects;
create policy avatars_update on storage.objects
  for update to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select private.my_role()) is not null
  )
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select private.my_role()) is not null
  );

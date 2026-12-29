# Servidor (Supabase)

Tudo o que existe no banco do servidor está aqui, em SQL versionado. Os arquivos são rodados à mão, no **SQL Editor** do painel do Supabase, colando o conteúdo inteiro de cada um.

Nunca coloque aqui (nem em nenhum outro lugar do repositório) a chave secreta (*secret* / *service_role*), a senha do banco ou senhas de usuários. A chave pública (*publishable*) não é segredo, mas fica no arquivo de configuração do app, fora do repositório (ver o passo 2 do M3).

## Arquivos

| Arquivo | O que faz | Quando rodar |
| --- | --- | --- |
| `migrations/0001_schema.sql` | Tabelas, restrições, índices e gatilhos | Uma vez, em projeto novo |
| `migrations/0002_access.sql` | GRANTs e regras de acesso (RLS) | Uma vez, depois do 0001 |
| `migrations/0003_functions.sql` | Funções do app: `submit_order` e `my_counters` | Uma vez, depois do 0002 (pode rodar de novo) |
| `setup/profiles.sql` | Perfis dos três usuários | Depois das migrações; trocar os e-mails só na cópia colada |
| `setup/seed_catalog.sql` | Catálogo fictício, com os mesmos ids do app | Opcional, até chegar o catálogo real |
| `tests/access_test.sql` | Testes das regras de acesso | Depois de tudo acima, e a cada mudança de regra |
| `reset_test_data.sql` | Apaga pedidos, itens e clientes | Depois dos envios de teste, antes do uso real |
| `migrations/0004_profiles_admin.sql` | Perfil ativo/desativado, foto e e-mail no perfil; funções `set_my_avatar` e `admin_update_seller` | M5, uma vez, depois do 0003 |
| `migrations/0005_clients_approval.sql` | Status do cliente (pendente, aprovado, recusado, mesclado), protocolo `A-` da administradora, pedido só com cliente do mesmo vendedor | M5, depois do 0004 |
| `migrations/0006_routes.sql` | Rotas por dia da semana, paradas e histórico (por gatilho) | M5, depois do 0005 |
| `migrations/0007_goals.sql` | Metas por vendedor | M5, depois do 0006 |
| `migrations/0008_admin_functions.sql` | `admin_save_order` (edição do pedido) e `merge_clients` | M5, depois do 0007 |
| `migrations/0009_avatars.sql` | Bucket `avatars` e regras de acesso às fotos | M5, depois do 0008 |
| `setup/new_seller.sql` | Plano B: perfil de um vendedor criado à mão no painel | Só se não usar a Edge Function |
| `functions/create-seller/index.ts` | Edge Function: a administradora cadastra vendedor pelo app | Publicar pelo painel (ver abaixo) |
| `tests/admin_test.sql` | Testes do M5 (aprovação, rotas, histórico, metas, desativação, fotos) | Depois de 0004 a 0009 |
| `dev/seed_demo_routes.sql` | Dados FICTÍCIOS: 20 clientes, 5 rotas (seg a sex) e metas de um vendedor | Opcional, para testar |
| `dev/remove_demo_routes.sql` | Remove só os fictícios | Quando não quiser mais os fictícios |

Mudança futura no banco entra como um arquivo novo em `migrations/` (`0004_...`), nunca editando um já rodado.

## Primeira instalação

1. No painel, crie os três usuários em **Authentication > Users** (vendedor, administradora e vendedor de teste), com o cadastro público desligado.
2. Rode, nesta ordem, `0001_schema.sql`, `0002_access.sql` e `0003_functions.sql`. Cada um deve terminar com "Success. No rows returned".
3. Abra `setup/profiles.sql`, troque os três e-mails **na cópia colada** e rode. O resultado lista os três perfis.
4. Rode `setup/seed_catalog.sql`. O resultado lista os 12 produtos.
5. Rode `tests/access_test.sql`. O resultado é uma tabela com um teste por linha, falhas primeiro: todas devem ter `ok = true`. Os testes não gravam nada.

## Como as regras funcionam

- **Perfil.** O papel (`seller` ou `admin`) vem da tabela `profiles`, nunca do `user_metadata`. O app só lê o próprio perfil; ninguém altera perfis pelo app. Para trocar um papel, use o SQL Editor.
- **GRANT + RLS.** O acesso automático da API está desligado, então cada tabela e função tem GRANT explícito para `authenticated`; `anon` não recebe nada. O RLS decide quais linhas cada um vê e grava. Ninguém tem `DELETE`: exclusão é lógica, por `deleted_at`.
- **Vendedor:** lê o catálogo; lê e grava os próprios clientes; lê os próprios pedidos e grava um pedido só enquanto a administradora não mexeu nele (`revision = 0`).
- **Administradora:** lê e grava tudo. Toda edição dela num pedido aumenta `revision` e preenche `last_edited_by` (gatilho).
- **Envio do pedido:** `submit_order(pedido, itens)` grava pedido e itens numa transação só e confere que `total_cents` é a soma dos itens não excluídos. Devolve `applied` ou, se a administradora já mexeu, `conflict` sem gravar nada. Roda com as permissões de quem chama (`security invoker`) e `search_path` vazio.
- **Total.** Além da função, um gatilho no fim da transação recusa qualquer pedido cujo total não bata com os itens, venha de onde vier.
- **Cliente:** a alteração mais recente vence; uma gravação com `updated_at` mais antigo que o do servidor é ignorada.
- **Download:** toda gravação preenche `synced_at` com o relógio do servidor. O app baixa o que tem `synced_at` maior que o último marcador menos alguns minutos (janela de sobreposição), incluindo as linhas com `deleted_at`.
- **Numeração:** `(seller_id, number)` e `(seller_id, protocol)` são únicos. `my_counters()` devolve o maior número de pedido e de protocolo do usuário logado, para o app retomar a numeração.
- **Bloquear um usuário:** use *Ban user* em Authentication > Users. Apagar o usuário é recusado se ele tiver clientes ou pedidos.

## Catálogo até o M5

Até o app da administradora (M5), produtos e categorias entram por SQL (como `setup/seed_catalog.sql`) ou pelo **Table Editor** do painel, que roda como dono do banco. As fotos continuam embutidas no app; `image_path` aponta para `assets/catalog/...`.

## Dados de teste e reset

Os dados de teste que já estão no celular **não sobem**: antes do primeiro login, o app tem os dados locais apagados (Configurações > Apps > Rebel Sales > Armazenamento > Limpar dados, ou desinstalar e instalar de novo).

1. Faça os primeiros envios logado como o **vendedor de teste**.
2. Conferido o envio, rode `reset_test_data.sql`, trocando `'nao'` por `'sim'` na cópia colada. Ele apaga todos os pedidos, itens e clientes (perfis, usuários e catálogo ficam).
3. Limpe os dados do app no aparelho usado no teste.
4. Só então o vendedor real faz login.

## M5: administradora, rotas, metas e fotos

Rode no SQL Editor, nesta ordem, colando cada arquivo inteiro. Cada um deve terminar com "Success" (os de `setup/` e `dev/` mostram uma tabela).

1. `migrations/0004_profiles_admin.sql`
2. `migrations/0005_clients_approval.sql`
3. `migrations/0006_routes.sql`
4. `migrations/0007_goals.sql`
5. `migrations/0008_admin_functions.sql`
6. `migrations/0009_avatars.sql`
7. `setup/profiles.sql` de novo (agora grava também o e-mail no perfil; troque os e-mails só na cópia colada).
8. `tests/access_test.sql` e `tests/admin_test.sql`: todas as linhas com `ok = true`.
9. Opcional: `dev/seed_demo_routes.sql` (troque o e-mail do vendedor na cópia colada).

### Publicar a Edge Function `create-seller`

A chave `service_role` fica só no servidor: o Supabase a injeta na função como variável de ambiente. Você não copia a chave para lugar nenhum.

1. No painel: **Edge Functions > Deploy a new function > Via Editor**.
2. Nome: `create-seller` (exatamente assim; o app chama por esse nome).
3. Apague o exemplo e cole o conteúdo de `functions/create-seller/index.ts`. Clique em **Deploy**.
4. Em **Details** da função, deixe **Verify JWT** ligado (a função também confere o JWT por conta própria).
5. Teste: entre no app como administradora, vá em **Equipe > Novo vendedor** e cadastre um vendedor de teste. Ele aparece na lista; em Authentication > Users o usuário aparece já confirmado.

Erros comuns: 403 = quem chamou não é administradora ativa; 409 = e-mail já cadastrado; "Function not found" = nome diferente de `create-seller`.

**Plano B (sem a função):** crie o usuário em Authentication > Users > Add user (marque *Auto Confirm User*) e rode `setup/new_seller.sql` com o e-mail e o nome dele.

### Regras novas

- **Perfil desativado** (`active = false`, pela tela Equipe): o usuário não lê nem grava nada; o login avisa que a conta está desativada. Nada é apagado; reativar devolve o acesso.
- **Cliente do vendedor** nasce `pending` e a venda segue normalmente. A administradora aprova, recusa (o cliente e os pedidos ficam, marcados) ou mescla com outro do mesmo vendedor (pedidos e paradas vão para o destino; a origem fica `merged`). O vendedor não muda o status.
- **Cliente da administradora** nasce aprovado, com protocolo `A-0001` (sequência do servidor). O vendedor usa `C-0001`; os fictícios, `D-0001`.
- **Pedido e parada de rota** só com cliente do mesmo vendedor.
- **Rotas:** o vendedor cria e ajusta a própria (incluir, tirar, mover, renomear); só a administradora exclui. Todo ajuste vira uma linha em `route_changes`, escrita por gatilho (quem, a hora do aparelho, de onde e para onde); o app não grava no histórico.
- **Metas:** só a administradora grava; o vendedor lê a própria.
- **Fotos:** bucket privado `avatars`; cada um grava só em `<seu id>/...`; quem tem perfil ativo lê.

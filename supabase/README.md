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

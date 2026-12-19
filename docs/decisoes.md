# Decisões

Uma linha por decisão importante, da mais antiga para a mais recente.

| Data | Decisão | Motivo |
| --- | --- | --- |
| 07/12/2026 | `seller_id` é opcional no aparelho e será preenchido no M3, antes do primeiro envio | O login só chega no M3 |
| 07/12/2026 | A `outbox` entra já no M1 | Clientes cadastrados antes da sincronização não podem ficar de fora do primeiro envio |
| 07/12/2026 | Protocolo do cliente no formato `C-0001` (4 dígitos, cresce depois de 9999), com contador em tabela só do aparelho | Curto de ler e ditar; funciona offline |
| 07/12/2026 | `image_path` aceita tanto asset do app quanto arquivo baixado | No M1 as fotos vêm no app; a partir do M3, do servidor |
| 07/12/2026 | Quantidade é inteira por ora | Não há venda fracionada prevista |
| 07/12/2026 | Smart App Control desativado no computador de desenvolvimento; reativar depois do M1 e testar | Bloqueava o `impellerc.exe` no build do Flutter; ao reativar, testar o build |
| 07/12/2026 | Identificador do app: `br.com.felipetagliabues.vendas` em todas as plataformas | Trocar depois de haver dados no aparelho criaria outro app, sem esses dados |
| 07/12/2026 | Datas gravadas em UTC, como texto ISO 8601 | Mantém os milissegundos para a sincronização comparar `updated_at` |
| 07/12/2026 | `outbox` e `counters` não têm exclusão lógica nem `updated_at` | Só existem no aparelho; a linha da `outbox` sai quando o envio dá certo |
| 07/12/2026 | `state` (UF) do cliente é opcional | A tela de cadastro do GDD (seção 4) não pede UF |
| 07/12/2026 | Fotos do catálogo fictício vêm do Pexels; a origem de cada uma está em `docs/fotos-catalogo.md` | Uso livre, até chegarem as fotos reais |
| 07/12/2026 | A carga fictícia usa ids fixos, não passa pela `outbox` e precisa ser removida no M3, quando o catálogo vier do servidor | Não duplica ao rodar de novo nem se mistura com o catálogo real |
| 07/12/2026 | Cada marco é feito inteiro de uma vez, com um commit por passo, parando antes só para decisão de modelo ou de regra | Ritmo pedido pelo autor |
| 07/12/2026 | Número do pedido é um inteiro sequencial, mostrado como `#0001` | Curto de ditar; o contador fica no aparelho |
| 07/12/2026 | `list_price_cents` usa a mesma base de `price_cents` (do fardo ou da unidade) | Permite comparar tabela e praticado direto |
| 07/12/2026 | Editar antes do envio não aumenta `revision` (começa em 0) nem preenche `last_edited_by` | O GDD conta revisões nas edições feitas depois do envio |
| 07/12/2026 | Pedido cancelado não pode ser editado nem reativado | Evita um pedido voltar sem ninguém perceber |
| 07/12/2026 | A `outbox` tem uma linha por registro; o envio (M3) deve ordenar por tipo: clientes, pedidos, itens | Um pedido editado pode apontar para um cliente criado depois dele |
| 07/12/2026 | Antes do primeiro envio real (M3), apagar os dados de teste do aparelho | Clientes e pedidos de teste estão na `outbox` e subiriam ao servidor |
| 07/12/2026 | Ideia de rotas de venda e de entrega documentada como projeto futuro, fora do MVP (GDD, seção 13) | Guardar a ideia sem ampliar o escopo antes do primeiro uso real |
| 07/12/2026 | Rascunho do pedido fica em `order_drafts`, tabela só do aparelho (esquema 3), e não em `orders` | Não consome número, não entra na lista nem na `outbox` e não muda o modelo do servidor |
| 07/12/2026 | Há um rascunho por vez; "Novo pedido" o retoma, e "voltar" sai sem perguntar | Uma interrupção não pode perder o pedido nem custar toques a mais |
| 07/12/2026 | O rascunho nasce no primeiro item e só some ao confirmar ou descartar | Escolher um cliente e desistir não deixa sobra |
| 07/12/2026 | O PDF do pedido (parte do M4) foi feito antes do M3 | Não depende do servidor |
| 07/12/2026 | O PDF mostra só o preço praticado e traz "Este documento não é nota fiscal" | É o papel que vai para o cliente |
| 07/12/2026 | Pedido cancelado ainda pode ser compartilhado, marcado como cancelado | Serve para avisar o cliente, sem risco de ser confundido com um pedido válido |
| 07/12/2026 | O PDF usa a fonte Roboto embutida no app; estilo e textos ficam em `order_pdf_style.dart` | A fonte padrão do pacote não cobre aspas curvas e travessão; trocar o visual mexe em um arquivo só |
| 07/12/2026 | Redesenho visual na branch `design`: tema escuro quase preto com um único destaque dourado; tema claro secundário. Sistema em `docs/design.md` | Referência visual pedida pelo autor; só interface, sem mudar regras, banco nem sincronização |
| 07/12/2026 | Navegação inferior com 5 destinos (Início, Pedidos, Vender, Clientes, Catálogo) usando as rotas que já existiam, aninhadas na Início | O "voltar" do Android continua levando à Início, sem mudar o roteador |
| 07/12/2026 | Tema escuro é o padrão; o claro fica num botão da Início, guardado num arquivo do app (fora do banco) | Escolha visual do aparelho, não dado de negócio; nenhum pacote novo |
| 07/12/2026 | Sem pacote novo de fonte ou ícones: Roboto do sistema e Material Icons | Já atendem; menos dependências |
| 07/12/2026 | Componentes recebem valores simples (texto, centavos, datas), não linhas do Drift | Funcionam no Widget Preview, que roda na web sem banco |
| 07/12/2026 | Resumo "Hoje" da Início conta pedidos não cancelados do dia; "pendentes" conta todo pedido ainda não enviado | Só leitura dos dados existentes, sem regra nova |
| 16/12/2026 | Plano do M3 aprovado com ajustes; trabalho na branch `m3-sync` | Decisões abaixo |
| 16/12/2026 | Pedido e itens sobem numa única chamada (`submit_order`), tudo ou nada; a ordem do envio passa a ser clientes, depois cada pedido com os itens | Queda no meio não deixa pedido sem todos os itens no servidor |
| 16/12/2026 | O servidor aceita o reenvio do vendedor enquanto a administradora não mexeu no pedido (`revision = 0` e `last_edited_by` vazio); se ela já mexeu, `submit_order` devolve `conflict`, nada é gravado, vale a versão dela e o app avisa o vendedor | A resposta do envio pode se perder e o app continuar mostrando "pendente" |
| 16/12/2026 | Toda edição da administradora num pedido aumenta `revision` e preenche `last_edited_by`, por gatilho no servidor | É o que marca que o pedido saiu das mãos do vendedor, venha a edição de onde vier |
| 16/12/2026 | Coluna `synced_at`, preenchida só pelo servidor a cada gravação, usada só para baixar; o app baixa desde o último marcador menos alguns minutos (janela de sobreposição), incluindo linhas com `deleted_at` | `updated_at` vem do relógio do celular; registro feito offline chega com data antiga; transação lenta pode gravar `synced_at` anterior ao marcador |
| 16/12/2026 | Contadores no login: o maior entre o local e o do servidor (`my_counters`); `(seller_id, number)` e `(seller_id, protocol)` únicos no servidor | Reinstalar ou trocar de celular não pode recomeçar em `#0001` nem `C-0001` |
| 16/12/2026 | O vendedor também baixa os próprios pedidos e itens (GDD, seção 8, corrigida) | Ele precisa receber a versão editada pela administradora |
| 16/12/2026 | Download de fotos fica para o M5; no M3 as fotos continuam embutidas no app | Quem sobe fotos é o app da administradora, que só vem no M5 |
| 16/12/2026 | Até o M5, o catálogo real entra por SQL (como `supabase/setup/seed_catalog.sql`) ou pelo Table Editor do painel do Supabase | O app da administradora, que gerencia o catálogo, só vem no M5 |
| 16/12/2026 | Sair da conta fica bloqueado até a `outbox` esvaziar; com erro permanente, há uma saída clara, com aviso do que será perdido | Não perder pedido sem impedir o vendedor de sair num caso sem solução |
| 16/12/2026 | Se outro usuário entrar num aparelho com dados de outro dono, o app bloqueia ou exige apagar os dados locais; nunca troca o `seller_id` em silêncio | Pedidos de um vendedor não podem subir no nome de outro |
| 16/12/2026 | O acesso automático da API fica desligado: cada tabela e função tem GRANT explícito para `authenticated`; `anon` não recebe nada; ninguém tem DELETE | Nada fica exposto por padrão; exclusão é lógica |
| 16/12/2026 | O perfil (`seller`/`admin`) vem da tabela `profiles`, nunca do `user_metadata`; o app só lê o próprio perfil e ninguém altera perfis pelo app | O usuário pode alterar o próprio `user_metadata` |
| 16/12/2026 | `submit_order` usa `security invoker` e `search_path` vazio e confere `total_cents` = soma dos itens não excluídos; um gatilho no fim da transação faz a mesma conferência para qualquer gravação | O RLS vale dentro da função; o total nunca diverge dos itens |
| 16/12/2026 | Cliente: a alteração mais recente vence, por gatilho que ignora gravação com `updated_at` mais antigo que o do servidor | Regra do GDD (seção 8) aplicada no banco |
| 16/12/2026 | O SQL do servidor fica em `supabase/` e é rodado pelo autor no SQL Editor; os testes de acesso simulam cada usuário no próprio SQL, sem senha nem token | Senhas e chaves secretas não passam pelo Claude |
| 16/12/2026 | Dados de teste não sobem: apagar os dados do app antes do primeiro login, fazer os primeiros envios com o vendedor de teste e depois rodar `supabase/reset_test_data.sql`, a única exclusão física | Substitui a decisão de 07/12 sobre apagar os dados de teste, com o passo a passo |
| 16/12/2026 | URL e chave pública do Supabase ficam num arquivo de configuração fora do repositório (`--dart-define-from-file`), com um modelo de exemplo versionado | Cada build escolhe o servidor sem mudar código |
| 16/12/2026 | No envio, erro de chave duplicada (23505) é "tentar de novo", não erro permanente; o mesmo vale para chave estrangeira (23503, cliente ainda não chegou) e para conflito de transação (40xxx). Só é permanente o que o servidor rejeita pelos dados (classes 22 e 42, 23502, 23514, P0001) | Dois envios simultâneos do mesmo pedido batem na chave primária; no reenvio a função já enxerga o pedido e responde `applied` |
| 16/12/2026 | A sessão do app é um registro local (`sync_state`), não o token do Supabase: o vendedor continua dentro sem internet e só sai pelo botão "Sair". Se o servidor invalidar a sessão (evento `signedOut` não pedido), o app continua funcionando e a Início pede para entrar de novo | Falha de renovação do token sem internet não pode derrubar o vendedor nem impedir pedidos |
| 16/12/2026 | A tabela `sync_state` (chave e valor) entra já no passo 2, no esquema 4; guarda o dono dos dados do aparelho, o usuário logado e, no passo 4, os marcadores de download | O dono dos dados precisa ser gravado no login; evita duas migrações seguidas |
| 16/12/2026 | Só conta com perfil `seller` entra no app do celular; a administradora recebe aviso e é desconectada até o app dela (M5) | As telas atuais são do vendedor |
| 16/12/2026 | Primeiro login num aparelho sem dono: os clientes e pedidos sem `seller_id` (e as linhas deles na `outbox`) passam a ser do usuário; registros novos já nascem com o `seller_id` do dono | Plano do M3, passo 2 |
| 16/12/2026 | Login de outro usuário num aparelho com dono: tela que bloqueia, com "Sair" ou "Apagar os dados deste aparelho e continuar"; havendo itens não enviados, a confirmação diz quantos serão perdidos. O catálogo é mantido | Nunca trocar o dono em silêncio; o caso sem solução precisa de saída clara |
| 16/12/2026 | Configuração do servidor em `config/supabase.json` (fora do Git), lida com `--dart-define-from-file`; modelo versionado em `config/supabase.example.json`. Sem configuração, o app abre e avisa na tela de login | Chave e URL fora do código; o mesmo código serve a qualquer servidor |
| 19/12/2026 | Commits e PRs sem linha de atribuição ao Claude (`Co-Authored-By`, `Claude-Session`); regra em `.claude/settings.json` e no CLAUDE.md | Preferência do autor; o histórico já publicado só é reescrito com confirmação dele |
| 19/12/2026 | Passo 2 validado no celular: login do vendedor, sessão continua em modo avião, conta de administradora recusada | Roteiro do passo 2 cumprido |
| 19/12/2026 | Passo 3 (envio): `outbox` ganha `next_attempt_at`, `sending_since` e `permanent` (esquema 5). Espera entre tentativas: 15 s, 30 s, 1 min... até 5 min; erro permanente não é repetido até o registro mudar | Espera crescente sem martelar o servidor; o que o servidor rejeita pelos dados não se resolve reenviando |
| 19/12/2026 | A linha sai da `outbox` só se o `payload` continua igual ao enviado; se o vendedor editou no meio, a versão nova fica e vai no ciclo seguinte | Nenhuma edição se perde durante o envio |
| 19/12/2026 | Enquanto o pedido é enviado (`sending_since`), editar ou cancelar é recusado ("está sendo enviado"). Linhas "enviando" que sobraram de um app fechado são liberadas ao iniciar | Pedido bloqueado durante o envio, sem travar para sempre |
| 19/12/2026 | Resposta `conflict`: as linhas saem da fila, grava-se `conflict:<id>` em `sync_state` e o pedido mostra "Alterado pela administradora" com aviso; a versão do servidor só chega no passo 4 | Vale a versão do servidor; o vendedor precisa saber |
| 19/12/2026 | Falha que não é resposta do servidor (rede, tempo esgotado) para o ciclo; pedido cujo cliente ainda está na `outbox` espera sem contar tentativa. Disparo: ao entrar, a cada mudança da `outbox` e a cada 20 s; `connectivity_plus` e botão ficam no passo 5 | Não esperar vários tempos esgotados seguidos; ordem clientes antes de pedidos |
| 19/12/2026 | O disparo periódico (a cada 20 s) só roda quando a `outbox` tem linha; o pedido de um cliente com erro permanente mostra "Aguardando o cliente X, que teve erro: ..." | Não acordar o servidor à toa; o vendedor precisa saber por que o pedido não sai |
| 19/12/2026 | Passo 4 (recebimento): motor genérico em `lib/core/sync/` — cada tabela baixada é uma linha em `downloadTables` (nome, tabela local, se é do vendedor, gancho opcional); ordem das chaves estrangeiras: categorias, produtos, clientes, pedidos, itens | Tabela nova no futuro (rotas, por exemplo) entra com uma linha, sem mexer no motor |
| 19/12/2026 | Download por `synced_at` em ordem (`synced_at`, `id`), páginas de 500, desde o marcador da tabela (`sync_state`, `marker:<tabela>`) menos 5 min; cada página e o marcador vão na mesma transação; traz as linhas com `deleted_at` | Uma transação grava várias linhas no mesmo `synced_at`, então a página continua pelo par (`synced_at`, `id`); a janela cobre transações lentas |
| 19/12/2026 | O download não grava linha que está na `outbox` (nem em envio); falha de rede para o download e fica em `sync_state` (`download_error`), sem apagar nada | O aparelho vence até o envio; qualquer falha de requisição é offline |
| 19/12/2026 | Pedido que chega com `revision` maior que a local (editado pela administradora) substitui o local, com os itens, e o vendedor é avisado (chip "Alterado pela administradora" e cartão no detalhe) até tocar em "Entendi" | O servidor vence depois do envio; o vendedor precisa saber |
| 19/12/2026 | Envio recusado com `conflict` grava `refetch:<id>`: o próximo download busca o pedido e os itens pelo id, sem olhar o marcador | O download pode ter pulado o pedido (ainda na `outbox`) e o marcador já ter passado dele |
| 19/12/2026 | Download roda ao abrir o app, ao entrar, depois de um `conflict` e a cada 5 min (botão e `connectivity_plus` no passo 5). Sem catálogo ainda, a tela diz que ele chega sozinho com internet | Tela vazia sem explicação confundiria o vendedor |
| 19/12/2026 | A carga fictícia local saiu do app (`seed_catalog.dart` passou para `test/support/`); o catálogo vem do servidor, com os mesmos ids de `supabase/setup/seed_catalog.sql` | O catálogo é sempre do servidor; os mesmos ids mantêm os pedidos de teste já gravados |
| 19/12/2026 | Passo 4 validado no celular e no painel: catálogo do servidor, preço novo e produto excluído refletidos, edição da administradora (`revision`) chegando com o chip "Alterado pela administradora", cliente e pedido offline enviados sem duplicar e reinstalação recuperando tudo | Roteiro do passo 4 cumprido |

# GDD — App de Vendas Offline-First (Flutter)

Atualizado em 07/12/2026

## 1. Visão geral

Rebel Sales (nome provisório): app de vendas em Flutter, offline-first, que substitui o talão de pedidos em papel de um vendedor e dá à administradora um app no notebook para acompanhar, filtrar e corrigir os pedidos.

**Problema.** O vendedor anota cada venda à mão. Não há catálogo à mão, cálculo automático, histórico por cliente nem visão consolidada para quem administra.

**Solução.** Um app Android (APK) para registrar pedidos com catálogo e clientes, mesmo sem internet, que sincroniza sozinho quando houver conexão. Um app para a administradora, no mesmo projeto e instalado no notebook, para consultar, filtrar, editar e cancelar pedidos e para montar a separação dos produtos.

**Dois objetivos, nesta ordem:**

1. **Produto:** um MVP que o vendedor usa de verdade no lugar do talão. É o primeiro cliente real do autor.
2. **Aprendizado e portfólio:** Flutter e Dart, banco local, sincronização offline, backend com regras de acesso, build e distribuição de APK, e trabalho estruturado com Claude Code.

**Princípios**

- Registrar um pedido tem de ser tão rápido quanto no papel.
- Nenhum pedido pode se perder, com ou sem internet.
- Simples primeiro: cada recurso extra só entra depois que o MVP for usado em campo.
- O catálogo usa os dados reais da empresa, incluindo o código de cada produto no sistema de estoque atual.
- O modelo deve poder ser reaproveitado em outros negócios de venda por pedido.
- Este documento é a fonte de verdade e é atualizado a cada decisão.

## 2. Usuários e perfis

São dois perfis sobre o mesmo backend: o vendedor usa o app Android e a administradora usa um app instalado no notebook.

| Perfil | Quem | Onde usa | O que pode fazer |
| --- | --- | --- | --- |
| Vendedor | Pai do autor | App Android (APK) | Consultar o catálogo, cadastrar o cliente na hora, criar pedidos, editar o pedido antes de enviar, compartilhar o PDF, seguir e ajustar a rota do dia, trocar a foto de perfil |
| Administradora | Patroa do vendedor | O mesmo app, no computador (Windows 10 ou 11) ou no celular | Painel com vendas e metas, ver, editar e cancelar pedidos, aprovar, recusar e mesclar clientes, gerenciar catálogo e preços, montar rotas, cadastrar e desativar vendedores, definir metas |

**Decisões**

- É um app só, no mesmo projeto Flutter: depois do login, o papel (`role`) em `profiles` decide a experiência (vendedor em `/`, administradora em `/admin`). O mesmo APK serve aos dois; a administradora também usa o build de Windows. (M5, 19/12/2026.)
- O perfil (`role`) e a situação (`active`) vêm de `profiles` no servidor. Perfil desativado não lê nem grava nada. As regras de acesso são aplicadas no banco, não só escondendo telas.
- A área da administradora exige internet (lê e grava direto no servidor); a do vendedor continua offline-first.
- Todo pedido e todo cliente guardam o vendedor dono (`seller_id`), então entrar mais vendedores no futuro não muda o modelo.
- Dono do pedido: antes de sincronizar, o pedido pertence ao aparelho do vendedor, que pode editá-lo; depois de enviado, só a administradora edita ou cancela.

## 3. Escopo do MVP

O MVP está pronto quando o vendedor registra uma semana de pedidos reais no app, sem perder nenhum, e a administradora os vê, filtra e corrige no app dela.

**Dentro do MVP**

- Login de vendedor e de administradora.
- Catálogo com categorias, foto, mini descrição, código do produto e preço, cadastrado pela administradora (no início, com dados fictícios).
- Cadastro de clientes antes de qualquer pedido ou na hora do primeiro, a critério do vendedor, com protocolo gerado (titular, estabelecimento, endereço e telefone).
- Importação de clientes por planilha, feita pela administradora.
- Pedido com itens em fardo ou unidade, preço editável por item (desconto ou acréscimo), forma de pagamento opcional e observação.
- Edição do pedido pelo vendedor antes do envio; depois do envio, edição e cancelamento só pela administradora.
- Funcionamento completo sem internet e sincronização automática.
- Pedido em PDF para enviar por WhatsApp (não é nota fiscal).
- App da administradora (desktop no Windows 10 ou 11, ou site), com leitura sem internet dos dados já sincronizados quando possível: pedidos, filtro por cidade, produtos a separar, clientes, catálogo, totais por período e CSV.
- APK assinado, instalado direto no aparelho do vendedor.

**Trazido para o M5 (decisão do autor, 19/12/2026)**

- Experiência por papel no mesmo app (seção 2).
- Aprovação de cliente cadastrado pelo vendedor, sem bloquear a venda; recusar e mesclar duplicados.
- Rotas de venda por dia da semana, com histórico de alterações, e a rota do dia como checklist no app do vendedor.
- Metas por vendedor (clientes atendidos e vendas, por dia e por semana) e painel com evolução diária e mensal.
- Equipe: cadastrar, ativar e desativar vendedores.
- Foto de perfil.
- Botão "Enviar pedidos pendentes" e opção de desligar o envio automático.

**Fora do MVP (versões futuras)**

- Nota fiscal e qualquer integração fiscal.
- Pagamento: o app não processa nem controla pagamentos; a forma de pagamento é só uma anotação opcional.
- Integração com o estoque, rota de entrega e dashboard de vendas avançado (seção 13).
- Data de entrega prevista, logotipo e modelo de PDF da empresa (seção 13).
- Comissão e contas a receber.
- Recursos para vários vendedores além da equipe e das metas do M5 (comissão, ranking, carteiras transferíveis).
- iOS e publicação em loja.
- Impressão térmica e notificações push.

**Critérios de aceite**

- [ ] Criar um pedido de 5 itens, com cliente novo, em modo avião.
- [ ] Editar a quantidade e o preço de um item antes do envio.
- [ ] Ao voltar a internet, o pedido aparece no app da administradora uma única vez.
- [ ] Fechar e reabrir o app não perde nenhum pedido.
- [ ] O PDF do pedido sai pelo WhatsApp com itens, total e dados do cliente.
- [ ] O vendedor não vê pedidos de outro vendedor; a administradora vê todos.
- [ ] A administradora edita um pedido já enviado e o PDF é gerado de novo.
- [ ] A administradora filtra os pedidos por cidade e vê o total de cada produto a separar.
- [ ] A administradora altera um preço e o app do vendedor o recebe na próxima sincronização.
- [ ] Importar uma planilha de clientes cria todos de uma vez e aponta os erros linha a linha.
- [ ] O app da administradora abre sem internet e mostra os dados da última sincronização.

## 4. Requisitos funcionais

O vendedor cadastra o cliente e registra o pedido em poucos toques, mesmo sem internet, e a administradora acompanha, filtra e corrige tudo no app dela.

**App do vendedor**

| Tela | O que faz |
| --- | --- |
| Login | E-mail e senha. A sessão continua válida offline. |
| Início | Atalhos para Novo pedido, Pedidos, Clientes e Catálogo, e um indicador de sincronização (pendentes, ok, erro). Se houver rascunho, o atalho Novo pedido avisa de qual cliente é. |
| Catálogo | Produtos agrupados por categoria, com foto, nome, código, mini descrição e preço. Busca por nome ou código. Somente leitura. |
| Novo pedido | 1. Cliente: buscar ou cadastrar na hora, se ainda não existir (nome completo do titular, nome do estabelecimento, endereço com rua, número e cidade, telefone). 2. Itens: escolher o produto, fardo ou unidade, e a quantidade; o preço aparece e pode ser editado. 3. Revisão: total, forma de pagamento (opcional) e observação. 4. Confirmar. O pedido em montagem fica guardado como rascunho (ver regras de negócio). |
| Detalhe do pedido | Itens, total, estado de sincronização, compartilhar o PDF, editar (enquanto não enviado) e cancelar. |
| Pedidos | Lista com filtro por data e cliente e ícone de sincronização por pedido. |
| Clientes | Lista com busca, criar e editar. O cliente pode ser cadastrado antes de qualquer pedido ou na hora do primeiro. Cada cliente tem um protocolo gerado. Cliente novo mostra "Aguardando aprovação"; recusado mostra "Recusado pela administradora". |
| Início (M5) | Cartão "Rota de hoje" (atendidos × total e próximo cliente) e botão destacado "Enviar pedidos pendentes (N)". Botão "Minha rota" no topo. |
| Minha rota (M5) | Rotas por dia da semana: criar, renomear, incluir e tirar cliente, subir e descer, passar para outro dia. Mostra quem já foi atendido hoje e abre "Novo pedido" com o cliente. Funciona sem internet. |
| Configurações (M5) | Envio automático (ligado por padrão), tema e Meu perfil. |
| Meu perfil (M5) | Foto de perfil (galeria ou câmera, exige internet); sem foto, as iniciais. |

**Área da administradora (M5: mesmo app, no computador ou no celular, com internet)**

| Tela | O que faz |
| --- | --- |
| Login | E-mail e senha (o mesmo login do vendedor; o papel decide a área). |
| Painel (M5) | Clientes atendidos (meta principal) e vendas, hoje e na semana, com % da meta; cobertura da rota de hoje; por vendedor e da equipe; evolução por dia (30 dias) e por mês (12 meses), com tabela. Estado vazio quando não há dados. |
| Rotas (M5) | Por vendedor e dia da semana: criar, renomear, excluir, incluir, tirar e mover clientes; aba Histórico (quem, o quê, quando). |
| Equipe (M5) | Vendedores com foto e situação; cadastrar (função do servidor), renomear, ativar e desativar; metas por vendedor. |
| Meu perfil (M5) | Foto de perfil. |

As telas abaixo são o plano original. No M5 já existem: Pedidos (filtros por vendedor, cliente e período; detalhe; editar itens, preços, pagamento e observação; trocar o cliente por outro do mesmo vendedor; cancelar), Catálogo (sem foto) e Clientes (com aprovação, recusa, mesclagem e pedidos do cliente). Ainda faltam: Resumo, filtro por cidade, Separação, PDF na área dela, Importar, Exportar e leitura sem internet.

| Tela | O que faz |
| --- | --- |
| Resumo | Total vendido, número de pedidos e ticket médio no período, mais maiores clientes e produtos. |
| Pedidos | Tabela com filtros por período, cidade, vendedor, cliente e status. Abre o detalhe, cria pedido, edita e cancela qualquer pedido. Toda edição gera o PDF de novo. Pedido criado por ela fica no nome dela; pedido de um vendedor, quando ela edita, continua no nome dele. |
| Separação | Para os pedidos filtrados (por exemplo, de uma cidade), mostra o total de cada produto a separar, em fardos e unidades. |
| Catálogo | Criar, editar e desativar produtos: código, categoria, foto, descrição, preço e unidades por fardo. |
| Clientes | Lista, edição e histórico de pedidos de cada cliente. |
| Importar clientes | Sobe uma planilha (CSV ou Excel) com vários clientes de uma vez, escolhe o vendedor dono, mostra os erros linha a linha antes de gravar e oferece uma planilha modelo para baixar. |
| Exportar | Baixar os pedidos do período em CSV. |

**Regras de negócio**

- O item guarda o preço de tabela e o preço praticado. O vendedor pode alterar o preço praticado, para menos (desconto) ou para mais, item a item.
- Venda em fardo ou unidade, sem diferença de preço: o fardo vale as unidades que contém vezes o preço unitário, e o produto informa quantas unidades tem o fardo. Se a empresa tiver preço próprio por fardo, isso entra depois da validação.
- O total do pedido é a soma dos itens. Valores em centavos, nunca em decimal de ponto flutuante.
- O item copia nome, código e preços no momento da venda. Mudar o catálogo depois não altera pedidos antigos.
- Edição: enquanto o pedido não foi sincronizado, o vendedor o edita livremente. Depois de enviado, só a administradora o edita ou cancela, e o PDF é gerado de novo. A edição registra quem editou.
- O pedido fica no nome de quem o criou. Pedido criado pela administradora fica no nome dela.
- O cliente recebe um protocolo e o pedido recebe um número, ambos sequenciais por vendedor e gerados no aparelho, porque offline não existe contador central.
- Rascunho: o pedido novo é guardado no aparelho a cada alteração, a partir do primeiro item. Há um rascunho por vez; "Novo pedido" o retoma. Ele não aparece na lista de pedidos, não consome número sequencial e não é enviado ao servidor. Só é apagado quando o pedido é confirmado ou quando o vendedor o descarta de propósito. Editar um pedido já confirmado não usa rascunho.
- A forma de pagamento é uma anotação opcional. O app não processa nem controla pagamento.
- O PDF é o pedido do cliente, não uma nota fiscal. Ele traz número, data, dados do cliente, itens, quantidades, preço praticado (não o de tabela), total, forma de pagamento e observação, sem logotipo por ora. É gerado no aparelho, sem internet, na hora de compartilhar; o de um pedido cancelado sai marcado como cancelado.
- Produto desativado some do catálogo do app, mas continua nos pedidos antigos.
- Aprovação de cliente (M5): cliente gravado pelo vendedor nasce `pending` e já pode receber pedido. A administradora aprova, recusa ou mescla com outro do mesmo vendedor. Recusar não apaga o cliente nem os pedidos dele. Mesclar move pedidos e paradas de rota para o cliente que fica e marca o outro `merged` (some das listas). Cliente cadastrado pela administradora nasce aprovado, com protocolo `A-0001`.
- Rotas (M5): cada vendedor tem rotas por dia da semana (1 = segunda), cada uma com clientes em ordem. Vendedor e administradora criam e ajustam; só a administradora exclui rota. Toda mudança fica no histórico (`route_changes`), escrito pelo servidor. O vendedor vende para qualquer cliente, dentro ou fora da rota. Se os dois mexerem na mesma parada antes de sincronizar, vale a última gravação que chega ao servidor.
- Cliente atendido (M5): cliente com pedido não cancelado no dia (hora local). Cobertura da rota = clientes da rota de hoje atendidos ÷ total da rota. Na semana (segunda a hoje) e no mês somam-se os atendimentos de cada dia.
- Metas (M5): por vendedor, clientes atendidos por dia e por semana (principal) e vendas por dia e por semana (opcional), definidas pela administradora. Meta da equipe = soma das metas de quem tem meta. O painel nunca inventa vendas: sem dados, mostra estado vazio.
- Vendedor desativado (M5): não entra nem sincroniza; nada é apagado, e o que estiver só no celular dele fica lá até reativar.

## 5. Requisitos não funcionais

O requisito que manda no projeto é não perder pedido: tudo o mais se ajusta a ele.

| Requisito | Meta |
| --- | --- |
| Offline | Depois do primeiro login e da primeira sincronização, todas as telas do vendedor funcionam sem internet. O app da administradora abre sem internet e mostra, só para leitura, os dados da última sincronização; editar exige conexão. |
| Durabilidade | O pedido é gravado em disco (SQLite) antes de qualquer tentativa de envio. |
| Sincronização | Automática ao abrir o app e ao voltar a rede, e manual por botão. Reenviar nunca duplica. |
| Rapidez | Pedido de 5 itens em até 1 minuto, abertura do app em até 3 segundos (metas a medir no aparelho real). |
| Segurança | HTTPS, regras de acesso por linha no banco (vendedor só vê o que é seu), nenhuma chave secreta de servidor dentro do APK. |
| Privacidade (LGPD) | Do cliente guardar apenas titular, estabelecimento, endereço e telefone. Sem dados sensíveis. Excluir ou anonimizar a pedido. |
| Imagens | Fotos reduzidas antes de subir ao servidor e guardadas no aparelho na sincronização, para aparecerem sem internet. |
| Backup | Exportação periódica do banco do servidor. Confirmar nas condições atuais do plano gratuito se há backup automático e se projetos inativos são pausados, antes de ir a campo. |
| Compatibilidade | Android 8.0 ou superior no app do vendedor e Windows 10 ou superior para o app de desktop da administradora; em Windows mais antigo, ela usa o site. Confirmar as versões nos equipamentos. |
| Manutenção | Testes de unidade nas regras de cálculo e na sincronização. Código organizado por funcionalidade. |

## 6. Arquitetura e stack

O app é offline-first: tudo passa pelo banco local, e só a camada de sincronização conversa com o servidor, quando há internet. O app da administradora guarda uma cópia local para leitura sem internet e edita direto no servidor, quando está online.

**Diagrama em texto: o app grava no aparelho primeiro e sincroniza com o servidor depois**

```
App Android do vendedor (APK)               Servidor (Supabase)
  Telas e fluxo do pedido                     Login (Auth) e fotos (Storage)
        |                                     API REST automática
  Estado e regras (Riverpod)                  Postgres + regras por linha (RLS)
        |                                     Backup: exportação periódica
  Banco local SQLite (Drift)  <-- fonte
        |                               ^
  Sincronização (caixa de saída) <---- só com internet ----> Servidor
                                                    ^
                              App da administradora (Flutter desktop ou site)
                              sincroniza online, guarda cópia local para leitura
```

- Pedidos nascem no aparelho e depois sobem.
- Catálogo e preços nascem no servidor e descem.

| Camada | Escolha | Por quê |
| --- | --- | --- |
| Linguagem e interface | Flutter (Dart), Material 3 | Um código para Android e desktop (e web, se precisar), e é a tecnologia que o autor quer aprender |
| Editor | VS Code com extensões Flutter e Dart | Preferência do autor |
| Estado | Riverpod | Fácil de testar e muito usado na comunidade Flutter |
| Navegação | go_router | Rotas declarativas, funcionam no app e no desktop |
| Banco local | Drift (SQLite) | Tipado, com migrações e consultas SQL; é a base do offline |
| Backend | Supabase (Postgres, Auth, regras por linha) | SQL de verdade, login pronto e sem servidor próprio para manter |
| Imagens | Supabase Storage e cache no aparelho | Fotos do catálogo ficam no servidor e são baixadas na sincronização, para funcionar offline |
| Cliente do backend | supabase_flutter | Integração oficial com Flutter |
| Rede | connectivity_plus, mais tentativa e falha | Dica de rede, nunca certeza de internet |
| Comprovante | pdf e share_plus | Gera o PDF do pedido e abre o compartilhamento do WhatsApp |
| Testes | flutter_test | Unidade nas regras de cálculo e sincronização |

**Alternativas descartadas por ora.** Firebase com Firestore tem offline pronto, mas esconde justamente o que o autor quer aprender e guarda dados em documentos, não em tabelas. Bibliotecas de sincronização prontas (PowerSync, por exemplo) economizam trabalho, mas adicionam dependência; podem ser reavaliadas depois do MVP. React Native e Kotlin ficam fora porque o objetivo é Flutter.

## 7. Modelo de dados

Seis tabelas guardam o negócio (dez a partir do M5); os identificadores nascem no aparelho para que o app crie registros sem falar com o servidor.

**Convenções**

- `id` é UUID v4 gerado no aparelho (não existe contador central offline).
- Dinheiro em centavos, como inteiro.
- Todas as tabelas de negócio têm `created_at`, `updated_at` e `deleted_at` (exclusão lógica, para a sincronização propagar remoções).
- No servidor, as tabelas sincronizadas têm também `synced_at`, preenchido só pelo servidor a cada gravação e usado só para baixar o que mudou.
- O perfil (`role`) vem da tabela `profiles`, nunca do `user_metadata`, e não é alterado pelo app.

| Tabela | Campos principais |
| --- | --- |
| profiles | id (igual ao usuário do login), name, role (seller ou admin), active (M5), avatar_path (M5, caminho no bucket `avatars`) |
| clients | id, protocol (protocolo do cliente), seller_id, owner_name (nome completo do titular), business_name (nome do estabelecimento), street, number, neighborhood (opcional), city, state (opcional), phone, notes, status (M5: pending, approved, rejected ou merged), merged_into, reviewed_by, reviewed_at |
| categories | id, name, sort_order |
| products | id, code (código no sistema de estoque), category_id, name, description, image_path, units_per_pack (unidades por fardo), unit_price_cents (o fardo vale units_per_pack vezes esse preço), active |
| orders | id, seller_id (quem criou o pedido), client_id, number, status (confirmed ou cancelled), payment_method (opcional), notes, total_cents, ordered_at, revision (número da edição), last_edited_by |
| order_items | id, order_id, product_id, product_code, product_name, sale_unit (pack ou unit), quantity, units_per_pack, list_price_cents (preço de tabela), price_cents (preço praticado por fardo ou por unidade) |
| routes (M5) | id, seller_id, weekday (1 a 7, 1 = segunda), name (cidade ou região) |
| route_stops (M5) | id, route_id, client_id, seller_id, position (ordem; passos de 1024) |
| route_changes (M5, só servidor) | id, seller_id, actor_id, action, client_id, from/to_position, from/to_weekday, details, changed_at. Escrita só por gatilho. |
| seller_goals (M5, só servidor) | id, seller_id, daily/weekly_clients, daily/weekly_sales_cents (vazio = sem meta); uma ativa por vendedor |

No servidor, o bucket privado `avatars` guarda as fotos de perfil em `<id do usuário>/avatar-<ms>.jpg` (JPEG de 256 px, até 512 KB). Cada um grava só na própria pasta; autenticados com perfil ativo leem.

**Relações.** Um vendedor tem muitos clientes e muitos pedidos. Uma categoria agrupa muitos produtos. Um pedido pertence a um cliente e tem muitos itens. Cada item aponta para um produto, mas guarda cópia do nome, do código e dos preços.

**Só no aparelho (não existem no servidor)**

- `outbox`: fila do que ainda precisa subir (tabela, id do registro, operação, dados, tentativas, último erro).
- `sync_state`: último `synced_at` baixado de cada tabela.
- `counters`: último número usado no protocolo do cliente (formato `C-0001`) e no pedido.
- `order_drafts`: o rascunho do pedido, em JSON (no máximo um).

O banco do aparelho está no esquema 6 (M5): `clients.status`, `clients.merged_into`, `routes` e `route_stops`. Histórico de rotas e metas não descem para o aparelho.

No aparelho, `seller_id` fica vazio até o login (M3) e é preenchido antes do primeiro envio. `image_path` aceita um asset do app ou um arquivo baixado. `number` é um inteiro por vendedor (mostrado como `#0001`), `list_price_cents` usa a mesma base de `price_cents` e `revision` começa em 0.

O fardo é definido no produto (`units_per_pack`). Quantidade fracionada (por exemplo, 2,5 kg) não está prevista; se existir, `quantity` passa de inteiro para decimal.

## 8. Sincronização offline

O aparelho é a fonte de verdade de um pedido até ele ser enviado; depois de enviado, o servidor assume. O catálogo é sempre do servidor. O padrão é banco local mais caixa de saída (outbox).

**Envio (aparelho para servidor)**

1. Toda criação ou alteração grava no SQLite e, na mesma transação, uma linha na outbox.
2. O serviço de sincronização roda ao abrir o app, quando a rede volta e quando o usuário toca em sincronizar. No M5, a Início ganhou o botão destacado "Enviar pedidos pendentes (N)", e o envio automático pode ser desligado em Configurações (ligado por padrão; desligado, só o botão envia).
3. Ele envia a outbox em ordem: primeiro os clientes, com upsert pelo UUID; depois as rotas e as paradas (M5); depois cada pedido junto com todos os itens, numa única chamada ao servidor (tudo ou nada). Reenviar o mesmo pedido não duplica.
4. Sucesso remove a linha da outbox. Falha aumenta as tentativas e tenta de novo com espera crescente. Erro permanente fica visível para o usuário.

**Recebimento (servidor para aparelho)**

5. O app do vendedor baixa produtos, categorias, os clientes dele e os pedidos dele (com os itens), inclusive os excluídos, e atualiza o banco local sem sobrescrever o que ainda está na outbox. Baixa pelo `synced_at`, desde o último marcador menos alguns minutos, porque `updated_at` vem do relógio do aparelho e um registro feito offline chega com data antiga. Fotos novas ou trocadas vêm junto, já reduzidas, e ficam guardadas no aparelho (a partir do M5; até lá vêm no app).
6. O app do vendedor baixa também as rotas e paradas dele e o status de aprovação dos clientes (M5).
7. Plano original: o app da administradora baixa pedidos e clientes do mesmo jeito e guarda uma cópia local para leitura sem internet. No M5 a área dela lê e grava direto no servidor e exige internet; a cópia local fica para depois.

**Quem escreve o quê**

| Dado | Quem escreve | Regra de conflito |
| --- | --- | --- |
| Pedidos e itens, antes do envio | Só o vendedor, no aparelho | Sem conflito: o pedido só existe no aparelho e é editado livremente. |
| Pedidos e itens, depois do envio | Só a administradora, com internet | O servidor vence. Cada edição aumenta a revisão do pedido, e o aparelho do vendedor recebe a versão nova. Se a resposta do envio se perder, o servidor aceita o reenvio do vendedor enquanto a administradora não tiver mexido no pedido; se ela já mexeu, vale a versão dela e o app avisa o vendedor. |
| Clientes | Vendedor e administradora | A alteração mais recente vence. Status de aprovação: só a administradora. |
| Rotas e paradas (M5) | Vendedor e administradora | A última gravação que chega ao servidor vence; as duas ficam no histórico. Excluir rota: só a administradora. |
| Metas e equipe (M5) | Só a administradora, com internet | O servidor vence. |
| Produtos, categorias, fotos e preços | Só a administradora | O servidor vence. Os apps só leem. |

**Estado do pedido no app.** Cada pedido mostra um ícone: pendente (na outbox), enviado ou com erro. Só pedido pendente ou com erro pode ser editado pelo vendedor; durante o envio ele fica bloqueado.

**Detecção de rede.** O sistema só informa se há uma conexão ativa, não se a internet funciona. Por isso a sincronização trata qualquer falha de requisição como estar offline e tenta depois.

## 9. Distribuição do APK e acesso ao painel

O vendedor recebe um APK assinado direto no celular, sem loja, e a administradora instala um app no notebook.

**APK**

- Build de produção com `flutter build apk --release`, assinado com uma keystore própria.
- A keystore e a senha ficam fora do repositório, com cópia de segurança. Perder a keystore impede atualizar o app já instalado.
- Entrega: o arquivo vai por WhatsApp ou Drive. No Android, é preciso permitir a instalação de apps de fonte desconhecida para o aplicativo que abriu o arquivo. O Play Protect pode exibir um aviso.
- Atualização no MVP: novo APK instalado por cima, sempre com número de versão maior. Depois, o app pode checar sozinho se há versão nova.

**App da administradora (desktop ou site)**

- O formato depende do Windows do computador dela, ainda a confirmar (tecla Windows + R, digitar `winver`). O Flutter para desktop [suporta apenas Windows 10 e 11](https://docs.flutter.dev/reference/supported-platforms); Windows 7 e 8 foram abandonados nas versões novas.
- Windows 10 ou 11: build com `flutter build windows`, que gera uma pasta ou instalador. Só se faz em uma máquina Windows e exige o Visual Studio com a carga de trabalho de desktop em C++. O app guarda uma cópia local e abre sem internet, só para leitura.
- Windows 7 ou 8: usar o mesmo código como site, com `flutter build web`, em hospedagem estática gratuita com HTTPS. Exige um navegador que ainda funcione no computador, e a leitura sem internet fica limitada (a verificar).
- Alternativa que simplifica tudo: atualizar o Windows ou usar outro computador com Windows 10 ou 11.

**Ambiente de desenvolvimento sem Android Studio**

- O Flutter exige o Android SDK, não o editor Android Studio. O caminho oficial instala o Android Studio uma vez só para baixar o SDK; depois, todo o trabalho acontece no VS Code com as extensões Flutter e Dart.
- Alternativa mais manual: instalar apenas as ferramentas de linha de comando do SDK e apontar o Flutter para elas.
- Para testar, usar o celular físico com depuração USB. Isso dispensa o emulador do Android Studio. O comando `flutter doctor` diz o que falta.

## 10. Roadmap por marcos

O projeto avança em sete marcos, cada um rodando no celular antes do próximo, e só passa de fase quando o portão é cumprido. Não há datas: o ritmo é do autor.

| Marco | Entrega |
| --- | --- |
| M0 · Fundação | VS Code, Flutter e Claude Code, repositório, projeto no servidor, app de teste no celular. |
| M1 · Catálogo, clientes e banco local | SQLite com Drift, catálogo com categorias e fotos, cadastro de clientes, tudo offline. |
| M2 · Pedido offline | Novo pedido em fardo ou unidade, preço editável, edição antes do envio, totais, cancelamento. |
| M3 · Login e sincronização — **concluído em 19/12/2026** | Login, caixa de saída, envio e recebimento, regras de acesso, testes de sincronização. |
| Portão — **cumprido em 19/12/2026** | Um pedido criado sem internet chega ao servidor, sem duplicar. |
| M4 · Comprovante e APK | PDF do pedido para WhatsApp, APK assinado, instalação no aparelho do vendedor. |
| Portão | O vendedor instala o APK e registra um pedido real. |
| M5 · App da administradora | Pedidos com filtro por cidade, separação de produtos, edição, catálogo, leitura offline, CSV. **Primeira parte feita em 28/12/2026** (branch `feat/admin`, aguardando o SQL no servidor e o teste no celular): experiência por papel, pedidos, clientes com aprovação, catálogo, rotas com histórico, equipe, metas, painel, foto de perfil, envio manual. Faltam filtro por cidade, separação, PDF na área dela, leitura offline e CSV. |
| M6 · Piloto | Uso em paralelo ao talão por cerca de duas semanas, com correções do que atrapalhar. |
| Portão | Uma semana inteira de pedidos sem recorrer ao talão (MVP pronto). |

O primeiro marco a começar é o M0. As decisões em aberto da seção 11 precisam estar respondidas até o fim do M1, quando o modelo de dados é congelado.

## 11. Riscos e decisões em aberto

O maior risco é o vendedor voltar ao papel porque o app ficou mais lento; os demais se controlam com testes e rotinas simples.

| Risco | Resposta |
| --- | --- |
| O app é mais lento que o talão e o vendedor desiste | Medir o tempo do pedido no aparelho dele; usar app e talão em paralelo no piloto |
| Bug de sincronização duplica ou perde pedido | UUID e upsert, outbox persistente, testes de sincronização, tela de erros |
| Edição do mesmo pedido pelo vendedor e pela administradora | O pedido muda de dono ao ser enviado: antes, só o vendedor; depois, só a administradora |
| Regra de fardo e preço diferente da do sistema da empresa | Validar com o sistema atual antes de congelar o modelo de dados (fim do M1) |
| Fotos grandes deixam a sincronização lenta e ocupam espaço | Reduzir a foto antes de subir e baixar só o que mudou |
| Perda da keystore do APK | Cópia em dois lugares, fora do repositório |
| Plano gratuito do servidor pausa o projeto ou não tem backup | Verificar condições atuais e agendar exportação periódica |
| Escopo cresce antes do primeiro uso real | A lista "fora do MVP" só muda depois do piloto |
| Curva de aprendizado de Flutter e Dart atrasa tudo | Marcos pequenos, cada um rodando no celular |
| Computador antigo da administradora (Windows 7 ou 8) | Descobrir a versão com winver; se for antiga, usar o site no lugar do app de desktop, ou atualizar o computador |

**Decisões em aberto**

- [ ] Versão do Windows do computador da administradora (tecla Windows + R, digitar `winver`). Define se ela usa o app de desktop ou o site.
- [ ] Marca e versão do Android do celular dele.
- [ ] Nome final do app (Rebel Sales ou outro) e a grafia correta do nome da empresa.
- [ ] Logotipo da empresa, para o PDF.
- [ ] Lista real de produtos e códigos do sistema de estoque, para trocar os dados fictícios.
- [ ] Preço próprio por fardo, se a empresa passar a ter.

**Decididas em 02/12/2026**

- Preço editável por item, para menos ou para mais.
- Venda em fardo ou unidade, sem diferença de preço: o fardo vale as unidades que contém.
- Cliente cadastrado antes de qualquer pedido ou na hora, a critério do vendedor, com titular, estabelecimento, endereço (rua, número, cidade), telefone e protocolo.
- Importação de clientes por planilha, feita pela administradora.
- Catálogo com categoria, foto, mini descrição e código do sistema de estoque. No início, dados fictícios e fotos da internet, trocados pelos reais depois.
- PDF do pedido, sem nota fiscal e sem pagamento. Forma de pagamento opcional, como anotação. Sem data de entrega por ora. Logotipo depois.
- O vendedor edita antes do envio; depois, só a administradora edita, cancela e cria pedidos. O pedido criado por ela fica no nome dela; o editado por ela continua no nome do vendedor.
- Estoque, rotas e dashboard avançado ficam para depois (seção 13).
- Nome provisório: Rebel Sales.

## 12. Guia de trabalho com Claude Code

O projeto avança por marcos pequenos, cada um numa conversa curta, com este documento e um `CLAUDE.md` enxuto como memória.

**Arquivos de contexto no repositório**

- `CLAUDE.md` na raiz: stack, comandos (rodar, testar, gerar APK), convenções de código e um link para este GDD. O Claude Code lê esse arquivo no início de cada sessão, então ele deve ser curto.
- `docs/GDD.md`: cópia exportada deste documento. Atualizar quando uma decisão mudar.
- `docs/decisoes.md`: um registro curto, uma linha por decisão (data, decisão, motivo).

**Estrutura de pastas (por funcionalidade)**

- `lib/core/`: banco local, sincronização, tema, rotas, utilitários.
- `lib/features/`: `auth`, `catalog`, `clients`, `orders`, `admin`, cada uma com `data`, `domain` e `ui`.
- `test/`: espelha `lib/`, com foco em cálculo de pedido e sincronização.

**Rotina por marco**

1. Abrir a sessão dizendo: "Leia o `CLAUDE.md` e a seção do marco Mx do GDD."
2. Pedir um plano curto antes de qualquer código grande e aprovar.
3. Implementar em passos pequenos, com testes como critério de pronto e um commit por passo.
4. Rodar no celular real antes de dar o marco por concluído.
5. Ao fim, atualizar o GDD e `docs/decisoes.md`, e começar a próxima conversa do zero.

**Para gastar poucos tokens**

- Apontar a seção necessária em vez de colar o GDD inteiro.
- Uma conversa por marco, limpando o contexto entre marcos.
- Descrever o resultado esperado e o critério de teste, não o código.

**Contexto e erros**

- Uma conversa nova não lembra as anteriores. A memória do projeto é o `CLAUDE.md`, este GDD e o próprio código.
- Conversas longas são resumidas para caber no limite de contexto, e o resumo pode perder detalhes. Por isso toda decisão importante vai para um arquivo e não fica só na conversa.
- Para reduzir erros: pedir que leia o código antes de alterar, rodar `flutter analyze` e os testes a cada passo e conferir na documentação do pacote as funções que mudam entre versões.

## 13. Projetos futuros

Estes itens ficam fora do MVP, mas o modelo de dados já guarda o que eles vão precisar.

- **Integração com o estoque:** mostrar a disponibilidade no catálogo e dar baixa ao confirmar o pedido. O código do produto é o elo com o sistema da empresa. Só depois do processo de validação.
- **Rotas:** o endereço é guardado em campos separados (rua, número, cidade), o que permite agrupar pedidos por cidade e gerar a rota de entrega para a administradora. A ideia tem duas rotas, a de venda e a de entrega. Diferente do que diz a abertura desta seção, elas vão exigir dados que o modelo atual não guarda.
  - **Rota de venda**
    - A administradora cadastra rotas (por exemplo, "rota de segunda" e "rota de terça"), cada uma com uma lista de clientes.
    - Ela designa cada rota a um vendedor e pode editá-la a qualquer momento: incluir, tirar e reordenar clientes.
    - O vendedor vê no app a sua rota, ou rotas, e marca cada cliente conforme completa o pedido dele.
    - Ao terminar, o vendedor conclui a rota. Com a rota consolidada, o app permite enviar os comprovantes dos pedidos.
    - Cada pedido tem o seu próprio comprovante, porque a entrega exige que ele seja enviado.
    - Cada rota tem também um consolidado: o resumo de todos os pedidos dela.
  - **Rota de entrega**
    - É montada pela administradora, no app dela.
    - Ela pode modificar a rota e marcar o que saiu para entrega, o que foi entregue e o que não foi.
  - **A definir antes de implementar**
    - Se a rota de entrega parte dos pedidos feitos na rota de venda.
    - Se o vendedor pode vender para um cliente fora da rota.
    - O que fazer com o cliente da rota que não comprou (por exemplo, marcar como "visitado sem pedido").
    - Se a entrega depende de um status do pedido (confirmado, entregue, não entregue). Hoje o pedido só pode estar confirmado ou cancelado.
    - Como as rotas se combinam com o filtro por cidade e com a tela de Separação (seção 4).
- **Rota de venda — feita em parte no M5:** rotas por dia da semana, criadas pela administradora ou pelo vendedor, com histórico e checklist do dia (seção 4). Ainda não existem: concluir a rota, estado por visita ("visitado sem pedido", "pulado"), consolidado da rota e envio dos comprovantes em lote.
- **App único com duas experiências, aprovação de cliente e rotas do vendedor:** aprovado e feito no M5 (seções 2 e 4). O que sobrou está em `docs/ideias-futuras.md`.
- **Dashboard de vendas:** por período, cidade, cliente, produto e vendedor. O M5 entregou o básico (clientes atendidos e vendas por dia e por mês, por vendedor e da equipe, com metas).
- **Vários vendedores,** cada um com a sua carteira de clientes.
- **Modelo reaproveitável:** separar o que é do negócio (catálogo, campos do cliente) do que é genérico, para aplicar o app a outros negócios de venda por pedido.
- **Importação do catálogo por planilha,** com os códigos reais da empresa, e troca dos dados fictícios pelos reais.
- **PDF com logotipo e modelo da empresa,** e data de entrega prevista no pedido.
- **Preço próprio por fardo,** se a empresa passar a ter.
- **Atualização do APK** dentro do próprio app.

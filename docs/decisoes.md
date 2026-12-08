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

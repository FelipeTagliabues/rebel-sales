# Plano do M5 — Administradora, rotas, metas e fotos de perfil

Escrito em 19/12/2026, na branch `feat/admin`, por pedido do autor: executar sem esperar aprovação, registrando cada escolha em `docs/decisoes.md`. O M4 (APK assinado) continua pendente e não entra aqui.

## Objetivo

Um app só, com a experiência decidida pelo papel em `profiles`:

- **Vendedor** (celular, offline-first): o que já existe, mais o status de aprovação dos clientes, a rota do dia como checklist, ajustes na própria rota, o botão "Enviar pedidos pendentes" e a opção de desligar o envio automático.
- **Administradora** (Windows e celular, com internet): painel com vendas e metas, pedidos (lista, filtros, detalhe e edição), clientes com aprovação e mesclagem, catálogo, rotas por dia da semana com histórico e equipe (cadastrar, ativar e desativar vendedores, metas).
- **Os dois:** foto de perfil.

## Modelo de dados (servidor)

Tudo em migrações novas, no padrão das anteriores: `revoke all`, GRANT mínimo, sem DELETE, papel lido só de `profiles` e funções de papel em `private` com `search_path` vazio. Cada arquivo pode ser rodado de novo.

| Migração | O que muda |
| --- | --- |
| `0004_profiles_admin.sql` | `profiles.active` (padrão `true`) e `profiles.avatar_path`. `private.my_role()` passa a exigir perfil ativo; política *restritiva* em todas as tabelas de negócio exige perfil ativo (usuário desativado não lê nem grava nada). Funções: `set_my_avatar(path)` (cada um grava só a própria foto) e `admin_update_seller(id, name, active)` (só administradora, só sobre vendedores). |
| `0005_clients_approval.sql` | `clients.status` (`pending`, `approved`, `rejected`, `merged`; os existentes ficam `approved`), `merged_into`, `reviewed_by`, `reviewed_at`. Gatilho: cliente gravado por vendedor nasce `pending` e o vendedor não altera status nem revisão. Gatilho: o cliente do pedido é do mesmo vendedor do pedido. Cliente gravado pela administradora nasce `approved`, com protocolo `A-0001` de uma sequência do servidor. |
| `0006_routes.sql` | `routes` (vendedor, dia da semana 1–7, nome da cidade ou região), `route_stops` (rota, cliente, vendedor, posição) e `route_changes` (histórico, escrito só por gatilho: quem, quando, o quê, de onde, para onde). Vendedor cria e ajusta a própria rota; só a administradora exclui rota. Parada só com cliente do mesmo vendedor. |
| `0007_goals.sql` | `seller_goals`: por vendedor, meta diária e semanal de clientes atendidos (principal) e de vendas em centavos (secundária). Administradora grava; vendedor lê a própria. |
| `0008_admin_functions.sql` | `admin_save_order(pedido, itens)`: edição da administradora com pedido e itens numa transação (o gatilho já sobe `revision`). `merge_clients(origem, destino)`: move pedidos e paradas de rota e marca a origem `merged`. |
| `0009_avatars.sql` | Bucket `avatars` privado; cada um grava só em `<seu id>/...`; leitura para autenticados com perfil ativo; sem DELETE. |

**Edge Function** `supabase/functions/create-seller`: valida o JWT de quem chama, confere em `profiles` se é administradora ativa, cria o usuário no Auth (com a chave `service_role`, que só existe no servidor) e o perfil `seller`; se o perfil falhar, desfaz o usuário. **Plano B:** criar o usuário no painel e rodar `setup/profiles.sql`.

**Dados fictícios separados** (`supabase/dev/`): `seed_demo_routes.sql` cria, para um vendedor escolhido, clientes fictícios (protocolo `D-0001`, ids com prefixo fixo) em Pederneiras, Macatuba, Bauru, Piratininga e Agudos, uma rota por dia útil e metas de exemplo. Sem pedidos. `remove_demo_routes.sql` apaga só isso e recusa se algum pedido usar um cliente fictício.

## Banco do aparelho (esquema 6)

- `clients.status` e `clients.merged_into` (o vendedor vê "Aguardando aprovação" ou "Recusado"; cliente mesclado some das listas).
- `routes` e `route_stops`, baixadas pelo motor genérico (uma linha cada em `downloadTables`) e enviadas pela `outbox` (clientes → rotas → paradas → pedidos).
- Histórico e metas não descem para o aparelho.

## Navegação por papel

- `SignedIn` ganha o papel. Rotas do vendedor em `/`, da administradora em `/admin`; o redirecionamento leva cada um à sua área.
- Login da administradora não toma posse dos dados do aparelho (não preenche `seller_id`, não mexe em contadores) e não liga a sincronização do vendedor.
- Administradora: `NavigationRail` em tela larga (≥ 840 dp) e barra inferior no celular. Destinos: Painel, Pedidos, Clientes, Rotas, Catálogo, Equipe (no celular, Catálogo, Equipe e Perfil ficam em "Mais").

## Telas

| Papel | Tela | O que faz |
| --- | --- | --- |
| Vendedor | Início | Rota de hoje (atendidos/total, checklist; tocar abre "Novo pedido" com o cliente), botão destacado "Enviar pedidos pendentes (N)" |
| Vendedor | Rota | Dias da semana; mover cliente antes/depois, incluir e tirar; tudo offline |
| Vendedor | Configurações | Envio automático (ligado por padrão), tema, Meu perfil |
| Os dois | Meu perfil | Foto (exige internet; aviso na tela), iniciais como reserva |
| Administradora | Painel | Vendas por dia (30 dias) e por mês (12 meses), por vendedor e consolidado; metas diária e semanal com % cumprido; cobertura da rota de hoje; estado vazio sem dados |
| Administradora | Pedidos | Filtros por vendedor, período e cliente; detalhe; edição (itens, preços, pagamento, observação, cancelar, trocar cliente do mesmo vendedor). PDF ficou para depois (decisão de 28/12/2026) |
| Administradora | Clientes | Filtros por vendedor, status e busca; Pendentes com aprovar, recusar e mesclar; cadastrar (já aprovado) e editar; pedidos do cliente |
| Administradora | Rotas | Vendedor × dia: cidade, clientes em ordem, incluir, tirar, mover; histórico |
| Administradora | Catálogo | Categorias e produtos: criar, editar, desativar |
| Administradora | Equipe | Vendedores com foto e situação; cadastrar (Edge Function); ativar/desativar; metas |

## Offline e internet

| O quê | Sem internet |
| --- | --- |
| Vendedor: pedidos, clientes, rota, checklist | Funciona; vai pela `outbox` |
| Vendedor: envio | Automático por padrão; manual pelo botão; desligável em Configurações |
| Administradora: tudo | Exige internet; sem rede, a tela avisa e oferece "Tentar de novo" (leitura offline fica para depois) |
| Foto de perfil | Exige internet para enviar e para baixar |

## Marcos (um commit cada, com `flutter analyze` e `flutter test`)

1. **Servidor:** migrações 0004–0009, testes SQL (`tests/admin_test.sql`), Edge Function, scripts de `dev/`, README.
2. **Papéis no app:** sessão com papel, login da administradora, rotas por papel, casca responsiva da administradora.
3. **Envio manual:** botão "Enviar pedidos pendentes", Configurações com envio automático.
4. **Vendedor, clientes e rotas:** esquema 6, status do cliente, rotas no envio e no download, tela Rota, rota de hoje na Início.
5. **Administradora, pedidos:** acesso ao servidor (`AdminGateway`), lista com filtros, detalhe, edição.
6. **Administradora, clientes:** lista, cadastro, aprovação, recusa, mesclagem, reatribuição.
7. **Administradora, catálogo.**
8. **Administradora, rotas e histórico.**
9. **Administradora, equipe e metas.**
10. **Painel.**
11. **Foto de perfil.**
12. **Docs, GDD e PR.**

Cada marco tem testes de domínio (cálculos do painel, metas, ordem da rota, checklist) e de tela com servidores falsos. O SQL é rodado pelo autor no SQL Editor; a lista ordenada fica no fim (README e PR).

## Situação em 28/12/2026

Os 12 marcos estão feitos na branch `feat/admin`, cada um com `flutter analyze` limpo, `flutter test` passando (289 testes no fim) e um commit. Diferenças em relação ao plano, todas em `docs/decisoes.md`:

- A área da administradora não gera PDF (o comprovante continua no celular do vendedor).
- O checklist da rota marca "atendido" pelo pedido do dia; não há estado por visita (visitado sem pedido, pulado).
- Excluir categoria só é permitido sem produtos nela (nem inativos), para nada sumir do celular do vendedor.

Falta o que depende do autor: rodar o SQL (0004–0009, `setup/profiles.sql`, testes), publicar a função `create-seller` e testar no celular e no Windows. A lista ordenada está em `supabase/README.md` e na descrição do PR.

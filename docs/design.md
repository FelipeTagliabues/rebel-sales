# Design do app do vendedor

Sistema visual do app Android do vendedor. Fonte de verdade do código: `lib/core/theme/`.
Referência de estilo: `docs/referencias/layout-referencia.jpg` (só inspiração: nada de marca, logo, textos ou dados).

## 1. Crítica das telas antes do redesenho

**Impressão geral.** O app funciona e o fluxo do pedido é curto, mas tudo tem o mesmo peso: Material 3 padrão (semente índigo), `ListTile` cinza sobre fundo claro. O olho não acha primeiro o que importa (total, preço, próxima ação).

### Usabilidade

| Achado | Gravidade | Recomendação |
| --- | --- | --- |
| Início é só um menu de 4 atalhos; não mostra nada do dia nem o que está pendente de envio | 🟡 | Resumo do dia no topo, últimos pedidos no meio, "Novo pedido" grande embaixo |
| Para ir de Pedidos a Clientes é preciso voltar à Início | 🟡 | Barra de navegação inferior com 5 destinos |
| Ação principal muda de lugar: FAB em Clientes, botão no fim da rolagem no formulário, barra fixa no pedido | 🟡 | Ação principal sempre num rodapé fixo, botão largo de 52 dp |
| Detalhe do pedido empilha 3 botões de mesmo peso no fim da rolagem | 🟡 | "Enviar PDF" fixo no rodapé; editar e cancelar como secundárias dentro do conteúdo |
| Situação de envio só aparece como ícone de 20 dp na lista | 🟡 | Chip de status com texto (Pendente, Enviado, Erro, Cancelado) |
| Formulário de cliente é uma coluna única de 9 campos sem grupos | 🟢 | Grupos "Estabelecimento", "Endereço", "Observações"; Rua+Número e Cidade+UF lado a lado quando couber |
| Não há indicação de em que passo do pedido se está | 🟢 | Indicador de 3 passos no topo do editor |

### Hierarquia visual

- **O que chama o olho primeiro:** o título da AppBar e os ícones. Deveria ser o total e a ação principal.
- **Preços:** mesmo estilo do texto comum, misturados no subtítulo. Devem ter cor de destaque e peso maior.
- **Espaçamento:** listas coladas, sem respiro entre itens; categorias do catálogo quase iguais aos produtos.

### Consistência

| Elemento | Problema | Correção |
| --- | --- | --- |
| Campos | `OutlineInputBorder` repetido em cada tela | Tema único de campo (`InputDecorationTheme`) |
| Espaços | 4, 8, 12, 16, 20, 88 soltos no código | Escala `AppSpacing` |
| Cores | `colors.outline`, `colors.primary` usados com sentidos diferentes (o ícone "enviado" é índigo) | Cores com papel fixo; verde só para status positivo |
| Estado vazio, erro, carregando | Texto solto centralizado, cada tela de um jeito | Componentes `EmptyState` e `LoadingView` |

### Acessibilidade

- Contraste do tema atual passa, mas a cor não carrega significado (status só por ícone).
- `IconButton` e `ListTile` já têm 48 dp; manter isso nos novos componentes.
- Já existe teste com fonte 1,6×; manter e ampliar para as telas novas.

### O que já funciona

- Fluxo de pedido em 3 passos com rascunho automático; voltar do Android previsível.
- Barra de total fixa no pedido, que quebra linha com fonte grande em vez de estourar.

## 2. Princípios

1. **Escuro, um destaque.** Fundo quase preto; dourado só no que é ação principal, preço/total e item ativo.
2. **Cor tem significado.** Verde = deu certo (enviado). Vermelho = erro ou ação destrutiva. Neutro = pendente.
3. **Resumo no topo, lista no meio, ação embaixo.** Toda tela de lista ou de pedido segue essa ordem.
4. **Tudo no tema.** Nenhuma cor, fonte ou medida solta nas telas: só `Theme.of(context)`, `AppSpacing`, `AppRadius` e a extensão `AppPalette`.
5. **Rápido como o papel.** Alvos de toque ≥ 48 dp, botão principal de 52 dp, sem animações longas.

## 3. Cores

Tema escuro é o padrão. Tema claro é secundário, escolhido por um botão na Início. Contraste medido (WCAG): texto ≥ 4,5:1, bordas de campo ≥ 3:1.

| Papel (`ColorScheme`) | Escuro | Claro | Uso |
| --- | --- | --- | --- |
| `surface` | `#0E0E10` | `#F6F4EF` | Fundo das telas |
| `surfaceContainerLow` | `#131315` | `#FBFAF7` | Barras fixas (rodapé, navegação) |
| `surfaceContainer` | `#17171A` | `#FFFFFF` | Cartões, folha inferior |
| `surfaceContainerHigh` | `#1F1F23` | `#EFECE5` | Campos, diálogos |
| `surfaceContainerHighest` | `#2A2A2F` | `#E7E3DA` | Chip neutro |
| `onSurface` | `#F2EFEA` (15,6:1) | `#1B1A17` (15,8:1) | Texto principal |
| `onSurfaceVariant` | `#A9A6A0` (7,4:1) | `#5A564E` (7,3:1) | Texto de apoio |
| `outline` | `#77737C` (3,9:1) | `#8A8478` (3,7:1) | Borda de campo |
| `outlineVariant` | `#2E2E34` | `#DDD8CE` | Borda fina de cartão, divisória |
| `primary` | `#D9A441` dourado (8,0:1) | `#8A5A0B` cobre (5,9:1) | Botão principal, preço, item ativo |
| `onPrimary` | `#1C1405` (8,1:1) | `#FFFFFF` (5,9:1) | Texto no botão principal |
| `primaryContainer` | `#3A2A0E` | `#F7E3BC` | Fundo de destaque suave (rascunho, navegação ativa) |
| `onPrimaryContainer` | `#F3D08A` (9,4:1) | `#3A2600` (11,4:1) | Texto sobre o destaque suave |
| `error` | `#F2867C` (7,2:1) | `#B3261E` (6,5:1) | Erro, ação destrutiva |
| `errorContainer` / `onErrorContainer` | `#3B1512` / `#FFD9D4` | `#F9DEDC` / `#410E0B` | Chip de erro |

Extensão `AppPalette` (cores que o `ColorScheme` não tem):

| Token | Escuro | Claro | Uso |
| --- | --- | --- | --- |
| `success` | `#5CC98A` (8,7:1) | `#1F7A47` (5,3:1) | Ícone/texto de status positivo |
| `successContainer` / `onSuccessContainer` | `#12301F` / `#8FE3B0` | `#D7F0E0` / `#0F5130` | Chip "Enviado" |
| `price` | = `primary` | = `primary` | Preços e totais |

`secondary` e `tertiary` são neutros (não há segundo destaque).

## 4. Tipografia

Roboto (fonte do sistema Android; nenhum pacote novo). Números de preço com algarismos de largura fixa (`tabularFigures`) em títulos, para totais não "dançarem".

| Estilo | Tamanho / peso | Uso |
| --- | --- | --- |
| `headlineMedium` | 28 / 700 | Total grande (resumo, rodapé) |
| `headlineSmall` | 22 / 600 | Valor do resumo |
| `titleLarge` | 20 / 600 | Título da AppBar, nome no detalhe |
| `titleMedium` | 16 / 600 | Nome no cartão, preço no cartão |
| `titleSmall` | 14 / 600 | Cabeçalho de seção |
| `bodyLarge` | 16 / 400 | Texto de campo |
| `bodyMedium` | 14 / 400 | Texto de apoio do cartão |
| `bodySmall` | 12 / 400 | Código, data |
| `labelLarge` | 15 / 600 | Botões |
| `labelMedium` | 12 / 600 | Chip de status, navegação |

## 5. Espaçamento, raios e elevação

```dart
abstract final class AppSpacing {
  static const double unit = 4;
  static const double xxs = unit;      // 4
  static const double xs = 2 * unit;   // 8
  static const double sm = 3 * unit;   // 12
  static const double md = 4 * unit;   // 16  margem lateral das telas
  static const double lg = 6 * unit;   // 24
  static const double xl = 8 * unit;   // 32
}
```

| Raio (`AppRadius`) | Valor | Uso |
| --- | --- | --- |
| `sm` | 8 | Foto do produto, chip |
| `md` | 12 | Campo, botão |
| `lg` | 16 | Cartão, folha inferior, diálogo |

**Elevação:** sem sombras. Profundidade por tom de superfície (`surface` → `surfaceContainer` → `surfaceContainerHigh`) e borda fina de 1 dp (`outlineVariant`). Item ativo/destacado: borda de 1,5 dp em `primary`.

**Medidas:** botão principal 52 dp de altura; alvo de toque mínimo 48 dp; foto do produto 64 dp.

## 6. Estados

| Estado | Visual |
| --- | --- |
| Normal | Cartão `surfaceContainer` + borda `outlineVariant` |
| Pressionado | Ondulação (`InkWell`) em `onSurface` 10 %; botão principal escurece 10 % |
| Foco (teclado/leitor) | Borda `primary` 2 dp nos campos |
| Selecionado/ativo | Borda `primary` 1,5 dp; navegação com indicador `primaryContainer` |
| Desabilitado | Texto e fundo em `onSurface` 38 % / 12 % (padrão M3) |
| Erro | Borda e texto `error`; mensagem embaixo do campo |
| Vazio | `EmptyState`: ícone 48 dp, título, frase de ajuda e, se houver, ação |
| Carregando | `LoadingView`: indicador circular `primary` centralizado; botão em uso mostra indicador no lugar do ícone |

## 7. Componentes

Genéricos em `lib/core/ui/`; os ligados a um dado ficam na funcionalidade.

| Componente | Arquivo | Para quê |
| --- | --- | --- |
| `AppCard` | `core/ui/app_card.dart` | Base dos cartões: borda fina, raio 16, toque, destaque opcional |
| `PrimaryButton`, `SecondaryButton` | `core/ui/buttons.dart` | Ação principal (dourada, larga) e secundária (contorno); estado "ocupado" |
| `StatusChip` | `core/ui/status_chip.dart` | Situação com texto: positivo, neutro, erro, destaque |
| `AppNavigationBar` | `core/ui/app_navigation_bar.dart` | 5 destinos: Início, Pedidos, Vender, Clientes, Catálogo |
| `BottomActionBar` | `core/ui/bottom_action_bar.dart` | Rodapé fixo com total opcional e botão principal |
| `SummaryHeader` | `core/ui/summary_header.dart` | Cabeçalho de resumo: título, valor grande, métricas |
| `EmptyState`, `LoadingView` | `core/ui/empty_state.dart` | Vazio/erro e carregando |
| `SectionHeader` | `core/ui/section_header.dart` | Título de grupo (categoria, seção do formulário) |
| `AppTextField` | `core/ui/app_text_field.dart` | Campo de formulário com obrigatório/opcional e espaço padrão |
| `SearchField` | `core/ui/search_field.dart` | Busca com limpar |
| `StepIndicator` | `core/ui/step_indicator.dart` | Passo atual do pedido (Cliente, Itens, Revisão) |
| `ProductCard` | `features/catalog/ui/product_card.dart` | Foto, nome, código, preço do fardo em destaque e da unidade |
| `ClientCard` | `features/clients/ui/client_card.dart` | Estabelecimento, titular, cidade e protocolo |
| `OrderCard` | `features/orders/ui/order_card.dart` | Cliente, número, data, total e status |

Cada componente tem uma prévia em `lib/core/ui/previews.dart` (Widget Preview), em tema escuro e claro.

## 8. Padrão das telas

| Tela | Topo | Meio | Rodapé |
| --- | --- | --- | --- |
| Início | Resumo de hoje (pedidos, total, pendentes) | Rascunho em andamento + últimos pedidos | "Novo pedido" + navegação |
| Catálogo | Busca | Produtos por categoria | Navegação |
| Clientes | Busca | Cartões de cliente | "Novo cliente" + navegação |
| Formulário de cliente | — | Grupos de campos | "Salvar cliente" |
| Novo pedido | Indicador de passo | Cliente / catálogo / revisão | Total + avançar |
| Pedidos | Busca + filtro de data | Cartões de pedido | Navegação |
| Detalhe do pedido | Número, status, data e total | Cliente, itens, pagamento; editar/cancelar | "Enviar PDF por WhatsApp" |

**Telas de tamanhos diferentes:** margem lateral fixa de 16 dp; conteúdo limitado a 640 dp de largura e centralizado em telas largas; linhas com dois campos (Rua+Número, Cidade+UF) viram coluna quando a largura útil é menor que 360 dp ou a fonte está ampliada; rodapés usam `Wrap` para o botão descer em vez de espremer o total.

## 9. Acessibilidade (WCAG 2.2 AA, Android)

Revisão feita no fim do redesenho. Fica garantida por `test/features/screens_accessibility_test.dart`, que passa por todas as telas do vendedor nos dois temas.

| Item | Como está |
| --- | --- |
| Contraste (1.4.3, 1.4.11) | Pares do tema medidos em `test/core/theme_test.dart`; texto renderizado conferido com `textContrastGuideline` em cada tela |
| Toque (2.5.8) | Todo alvo ≥ 48 dp (`androidTapTargetGuideline`); botão principal 52 dp |
| Rótulos (4.1.2) | Botões só de ícone têm `tooltip`; todo alvo tem rótulo (`labeledTapTargetGuideline`); cartões lidos como um item, exceto quando têm botão próprio (remover item, "Trocar") |
| Imagens (1.1.1) | Foto do produto é decorativa (`excludeFromSemantics`): o nome vem ao lado |
| Cor (1.4.1) | Status sempre com texto (chip), nunca só cor |
| Texto ampliado (1.4.4) | Todas as telas sem estouro com fonte 2×; rodapés quebram linha; Rua+Número e Cidade+UF viram coluna |
| Cabeçalhos (2.4.6) | `SectionHeader` marcado como cabeçalho |
| Formulário (1.3.5) | `autofillHints` em nome, telefone, rua, cidade e UF |
| Passos (2.4.8) | Indicador lido como "Passo 2 de 3: Itens" |

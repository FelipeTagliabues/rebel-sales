# Ideias futuras

Registro de ideias do autor, ainda **não aprovadas**. Não mudam marcos, modelo de dados, telas nem código do MVP. Serão tratadas depois que a fase inicial (M3 e M4) estiver pronta.

## App único com duas experiências (registrada em 19/12/2026)

### Um app, dois perfis
- O app é um só, com duas experiências conforme o perfil (`seller` e `admin`), no mesmo código Flutter.
- A administradora usa no computador (desktop Windows ou site) e também pode usar no celular. Hoje o app do celular recusa a conta de administradora; isso muda no futuro.

### Perfil da administradora
Muito diferente do vendedor. Ela:
- cadastra todos os produtos e categorias;
- cadastra e gerencia clientes;
- aprova o cadastro de cliente enviado pelo vendedor;
- controla vendas e acompanha o que ficou pendente;
- organiza rotas e vê o histórico de alterações delas;
- filtra por cidade e por vendedor.

### Aprovação de cliente
- O vendedor pode cadastrar o cliente na hora. Ele entra como "pendente de aprovação" e **não bloqueia a venda**: offline, o vendedor fecha o pedido na hora.
- A administradora aprova, recusa ou une duplicados depois.

### Rotas de venda
- Lista de clientes por dia da semana ("pedidos de segunda", "de terça"), criada pela administradora e atribuída a um vendedor, ou montada pelo próprio vendedor.
- A tela inicial do vendedor mostra a rota do dia como checklist ("passei neste, neste, neste").
- Cada visita, por data, tem estado: pendente, visitado com pedido, visitado sem pedido ou pulado. O checklist reinicia a cada semana.
- O vendedor pode abrir rotas de outros dias, buscar qualquer cliente da sua carteira e registrar pedido avulso, fora da rota. O pedido pode ou não estar ligado a uma visita.
- O vendedor reorganiza a própria rota (mover cliente de terça para segunda, reordenar, incluir cliente só naquele dia) sem depender da administradora. Toda mudança gera histórico: quem, quando, de onde, para onde.
- A administradora vê o histórico e também pode editar a rota.

### Mais para frente
- Rota de entrega (marcar o que foi para entrega, entregue ou não), mapa e otimização.

### Propostas a confirmar
- Pedido sem validação obrigatória da administradora: ela acompanha, edita e cancela, com status opcional "validado".
- Dados fictícios de rotas por dia da semana, para testes.

### Perguntas em aberto
- O que é exatamente a "validação" do pedido?
- O que fazer com os pedidos de um cliente recusado?
- Como unir clientes duplicados?

## Situação em 28/12/2026 (M5, branch `feat/admin`)

**Aprovado e feito:** app único com duas experiências (a administradora também no celular), aprovação de cliente sem bloquear a venda (aprovar, recusar, mesclar), rotas por dia da semana criadas pelos dois com histórico, checklist da rota de hoje, venda fora da rota, dados fictícios de rotas separados (`supabase/dev/`).

**Respostas dadas no M5:**
- Pedido não precisa de validação da administradora: ela acompanha, edita e cancela. O status "validado" não foi criado.
- Pedidos de cliente recusado ficam como estão (aparecem com o aviso "Cliente recusado"); nada é apagado.
- Duplicados se unem com "Mesclar com outro": pedidos e paradas vão para o cliente que fica; o outro some das listas.

## Ainda não feito (ideias para depois do M5)

- Estado por visita (visitado sem pedido, pulado), concluir a rota e consolidado da rota.
- Rota de entrega, mapa e otimização.
- PDF do pedido na área da administradora (hoje só no celular do vendedor).
- Leitura sem internet na área da administradora (hoje ela exige internet).
- Aviso de conflito quando vendedor e administradora mexem na mesma parada antes de sincronizar (hoje vence a última gravação).
- Pacote de gráficos, se o painel crescer (hoje são barras feitas com widgets).
- Painel por cidade, produto e cliente; ranking entre vendedores.
- Apagar do bucket as fotos de perfil antigas (hoje ficam guardadas).
- Trocar o vendedor dono de um cliente (carteira transferível).

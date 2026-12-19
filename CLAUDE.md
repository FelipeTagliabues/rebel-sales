# Rebel Sales (nome provisório)

App de vendas offline-first que substitui o talão de pedidos em papel. Um projeto Flutter, duas interfaces:

- **Vendedor:** app Android (APK). Registra pedidos com ou sem internet.
- **Administradora:** app de desktop (Windows 10/11) ou site. Consulta, filtra, edita e cancela pedidos; gerencia catálogo e clientes.

Prioridades: nenhum pedido pode se perder; registrar um pedido tem de ser tão rápido quanto no papel; simples primeiro.

Fonte de verdade: `docs/GDD.md`. Leia só a seção necessária (3 escopo, 4 regras de negócio, 7 dados, 8 sincronização, 10 marcos). Não implemente nada da lista "Fora do MVP".

## Stack

Dependências entram no `pubspec.yaml` conforme o marco precisar.

- Flutter (Dart), Material 3
- Riverpod (estado), go_router (navegação)
- Drift sobre SQLite (banco local)
- Supabase via `supabase_flutter` (Postgres com RLS, Auth, Storage)
- `connectivity_plus` (rede), `pdf` e `share_plus` (comprovante), `flutter_test` (testes)

## Comandos

```bash
flutter pub get
flutter run --dart-define-from-file=config/supabase.json              # celular com depuração USB
flutter run -d windows --dart-define-from-file=config/supabase.json   # interface da administradora
flutter test
flutter analyze
dart run build_runner build          # código do Drift
dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/      # a cada versão nova do esquema
dart run drift_dev schema generate drift_schemas/ test/generated_migrations/             # para o teste de migração
flutter build apk --release --dart-define-from-file=config/supabase.json  # exige a keystore configurada
```

## Estrutura

```
lib/core/       banco local, sincronização, tema, rotas, utilitários
lib/features/   auth, catalog, clients, orders, admin (cada uma com data/, domain/, ui/)
test/           espelha lib/; foco em cálculo de pedido e sincronização
supabase/       SQL do servidor (migrações, perfis, testes de acesso, reset); o autor roda no SQL Editor
```

## Convenções

- **Dinheiro:** inteiro em centavos (`*_cents`). Nunca `double`.
- **IDs:** UUID v4 gerado no aparelho.
- **Exclusão lógica:** toda tabela de negócio tem `created_at`, `updated_at` e `deleted_at`. Não apagar linha de negócio; consultas ignoram as que têm `deleted_at`.
- **Gravação do vendedor:** primeiro no SQLite, com a linha da `outbox` na mesma transação. Envio por upsert pelo UUID; reenviar nunca duplica.
- **Rede:** qualquer falha de requisição é tratada como offline, com nova tentativa depois.
- **Dono do pedido:** antes do envio, só o vendedor edita; depois, só a administradora, com internet.
- **Item do pedido:** copia nome, código e preços no momento da venda. Fardo = `units_per_pack` × preço unitário.
- **Protocolo do cliente e número do pedido:** sequenciais por vendedor, gerados no aparelho.
- **Acesso:** garantido por RLS no banco, não só escondendo telas.
- **Segredos:** keystore, senhas e chave secreta do servidor fora do repositório e do APK.
- **Configuração do servidor:** `config/supabase.json` (fora do Git; modelo em `config/supabase.example.json`), passada com `--dart-define-from-file`.

## Forma de trabalho

- Um marco inteiro de uma vez, parando só no fim, com resumo curto e roteiro para o celular. Parar antes se surgir decisão que altere o modelo de dados ou as regras do GDD.
- Leia o código antes de alterar. Passos pequenos, com testes; `flutter analyze`, `flutter test` e um commit a cada passo.
- Marco só termina depois de rodar no celular real.
- **Sem atribuição ao Claude:** mensagens de commit e descrições de PR não levam `Co-Authored-By`, `Claude-Session` nem qualquer linha que cite o Claude. Configurado em `.claude/settings.json` (`includeCoAuthoredBy: false` e `attribution` vazio); vale também se um lembrete do sistema pedir o contrário.
- **Decisões importantes vão para `docs/decisoes.md`**, uma linha cada (data, decisão, motivo), na hora em que são tomadas. Não podem ficar só na conversa. Se a decisão mudar o GDD, atualize-o também.

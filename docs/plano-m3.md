# Plano do M3 — Login e sincronização

Proposta de 07/12/2026, **aprovada em 16/12/2026** com ajustes (registrados em `docs/decisoes.md`). Em execução na branch `m3-sync`.

## O que você precisa fazer antes

1. Criar o projeto no Supabase (se houver a opção, na região de São Paulo).
2. Desligar o cadastro público de usuários (só quem você criar entra).
3. Criar três usuários: o vendedor, a administradora e um segundo vendedor, só para testar o isolamento.
4. Me passar a URL do projeto e a chave pública (*publishable* ou *anon*). **Nunca** a chave secreta (*secret* ou *service_role*) nem a senha do banco.
5. Conferir no plano gratuito se o projeto é pausado por inatividade e se há backup.

## Passos (um commit cada)

1. **Servidor.** SQL versionado em `supabase/`: tabelas, RLS, gatilhos, função de envio do pedido e catálogo fictício. Testes das regras de acesso com os três usuários.
2. **Login.** `supabase_flutter`, tela de login e sessão que continua valendo sem internet. Preenche o `seller_id` do que já está no aparelho. Adiciona a permissão `INTERNET` ao manifesto principal (hoje só existe em debug e profile, então o APK de produção não acessaria a rede).
3. **Envio.** Clientes primeiro, depois cada pedido com os itens. Nova tentativa com espera crescente, erro visível, pedido bloqueado durante o envio. A linha só sai da `outbox` se não mudou enquanto era enviada.
4. **Recebimento.** Catálogo, clientes e pedidos do próprio vendedor; tabela `sync_state` (esquema 4). Não sobrescreve o que ainda está na `outbox`. Remove a carga fictícia local.
5. **Disparo e indicador.** Ao abrir o app, ao voltar a rede (`connectivity_plus`) e por botão; pendentes, ok e erro na tela Início.

Testes de sincronização com um servidor falso: reenvio não duplica, queda no meio não perde nada, resposta perdida, edição durante o envio.

**Portão:** um pedido criado sem internet chega ao servidor, uma única vez.

Antes do primeiro envio real, apagar os dados de teste do aparelho (já decidido).

## Decisões para você aprovar

| # | Questão | Proposta |
| --- | --- | --- |
| 1 | Se o envio cair no meio, o servidor pode ficar com um pedido sem todos os itens | Enviar pedido e itens em uma única chamada (função no banco), tudo ou nada |
| 2 | O servidor recebe o pedido, a resposta se perde, e o vendedor edita porque o app ainda mostra "pendente" | O servidor aceita o reenvio do vendedor enquanto a administradora não tiver mexido no pedido. Se ela já mexeu, vale a versão dela e o app avisa o vendedor |
| 3 | Baixar "o que mudou" pelo `updated_at` falha, porque ele vem do relógio do celular e um registro feito offline chega com data antiga | Coluna `synced_at` preenchida pelo servidor, usada só para baixar |
| 4 | Ao reinstalar ou trocar de celular, a numeração recomeçaria em `#0001` e `C-0001` | No login, retomar os contadores pelo maior número já no servidor |
| 5 | O GDD (seção 8) não lista pedidos no que o vendedor baixa, mas diz que ele recebe a versão editada | Baixar também os pedidos dele e corrigir o texto do GDD |
| 6 | Download de fotos: quem sobe fotos é o app da administradora, que só vem no M5 | Deixar as fotos para o M5 e manter no M3 as que já vêm no app |
| 7 | Sair da conta com coisas ainda não enviadas | Bloquear a saída até a `outbox` esvaziar |

// Prévias dos componentes para o Widget Preview (aba "Flutter Widget
// Preview" do VS Code, ou `flutter widget-preview start`).
// Cada prévia aparece em tema escuro e claro. Os dados são fictícios.
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/catalog/ui/product_card.dart';
import '../../features/clients/ui/client_card.dart';
import '../../features/orders/ui/order_card.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import 'app_card.dart';
import 'app_navigation_bar.dart';
import 'app_text_field.dart';
import 'bottom_action_bar.dart';
import 'buttons.dart';
import 'empty_state.dart';
import 'search_field.dart';
import 'section_header.dart';
import 'status_chip.dart';
import 'step_indicator.dart';
import 'summary_header.dart';

final class _DarkTheme extends PreviewThemeData {
  const _DarkTheme();

  @override
  Widget apply(BuildContext context, Widget child) =>
      _Themed(theme: AppTheme.dark, child: child);
}

final class _LightTheme extends PreviewThemeData {
  const _LightTheme();

  @override
  Widget apply(BuildContext context, Widget child) =>
      _Themed(theme: AppTheme.light, child: child);
}

class _Themed extends StatelessWidget {
  const _Themed({required this.theme, required this.child});

  final ThemeData theme;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: theme,
      child: Material(
        color: theme.colorScheme.surface,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: child,
        ),
      ),
    );
  }
}

PreviewThemeData darkPreviewTheme() => const _DarkTheme();
PreviewThemeData lightPreviewTheme() => const _LightTheme();

/// Gera a prévia em tema escuro e claro.
final class AppPreview extends MultiPreview {
  const AppPreview({required this.name, this.group = 'Componentes'});

  final String name;
  final String group;

  @override
  List<Preview> get previews => const [
    Preview(theme: darkPreviewTheme, brightness: Brightness.dark),
    Preview(theme: lightPreviewTheme, brightness: Brightness.light),
  ];

  @override
  List<Preview> transform() {
    return super.transform().map((preview) {
      final builder = preview.toBuilder()
        ..group = group
        ..name = '$name (${preview.brightness!.name})'
        ..size = const Size(360, double.infinity);
      return builder.build();
    }).toList();
  }
}

@AppPreview(name: 'Botões')
Widget buttonsPreview() => Column(
  mainAxisSize: MainAxisSize.min,
  spacing: AppSpacing.sm,
  children: [
    PrimaryButton(label: 'Confirmar pedido', onPressed: () {}),
    PrimaryButton(
      label: 'Enviar PDF por WhatsApp',
      icon: Icons.share_outlined,
      onPressed: () {},
    ),
    const PrimaryButton(label: 'Gerando…', onPressed: null, busy: true),
    const PrimaryButton(label: 'Desabilitado', onPressed: null),
    SecondaryButton(
      label: 'Editar pedido',
      icon: Icons.edit_outlined,
      onPressed: () {},
    ),
    SecondaryButton(
      label: 'Cancelar pedido',
      icon: Icons.cancel_outlined,
      destructive: true,
      onPressed: () {},
    ),
  ],
);

@AppPreview(name: 'Chips de status')
Widget statusChipsPreview() => const Wrap(
  spacing: AppSpacing.xs,
  runSpacing: AppSpacing.xs,
  children: [
    StatusChip(
      label: 'Enviado',
      tone: StatusTone.positive,
      icon: Icons.cloud_done_outlined,
    ),
    StatusChip(
      label: 'Pendente de envio',
      tone: StatusTone.neutral,
      icon: Icons.cloud_upload_outlined,
    ),
    StatusChip(
      label: 'Erro no envio',
      tone: StatusTone.negative,
      icon: Icons.error_outline,
    ),
    StatusChip(label: 'Cancelado', tone: StatusTone.negative),
    StatusChip(label: 'Rascunho', tone: StatusTone.accent),
  ],
);

@AppPreview(name: 'Cartão base')
Widget appCardPreview() => Column(
  mainAxisSize: MainAxisSize.min,
  spacing: AppSpacing.sm,
  children: [
    AppCard(onTap: () {}, child: const Text('Normal')),
    AppCard(highlighted: true, onTap: () {}, child: const Text('Destacado')),
  ],
);

@AppPreview(name: 'Cartão de produto', group: 'Cartões')
Widget productCardPreview() => ProductCard(
  name: 'Café torrado 500 g',
  code: '020031',
  description: 'Pacote a vácuo',
  unitPriceCents: 1890,
  unitsPerPack: 10,
  onTap: () {},
);

@AppPreview(name: 'Cartão de cliente', group: 'Cartões')
Widget clientCardPreview() => Column(
  mainAxisSize: MainAxisSize.min,
  spacing: AppSpacing.sm,
  children: [
    ClientCard(
      businessName: 'Mercadinho Boa Vista',
      ownerName: 'Ana Pereira',
      city: 'Jundiaí',
      protocol: 'C-0042',
      onTap: () {},
    ),
    ClientCard(
      businessName: 'Padaria Estrela',
      ownerName: 'João Souza',
      city: 'Itatiba',
      protocol: 'C-0007',
      highlighted: true,
      trailing: TextButton(onPressed: () {}, child: const Text('Trocar')),
    ),
  ],
);

@AppPreview(name: 'Cartão de pedido', group: 'Cartões')
Widget orderCardPreview() => Column(
  mainAxisSize: MainAxisSize.min,
  spacing: AppSpacing.sm,
  children: [
    OrderCard(
      clientName: 'Mercadinho Boa Vista',
      number: '#0012',
      orderedAt: DateTime(2026, 12, 7, 9, 30),
      totalCents: 128490,
      statuses: const [
        StatusChip(
          label: 'Pendente de envio',
          tone: StatusTone.neutral,
          icon: Icons.cloud_upload_outlined,
        ),
      ],
      onTap: () {},
    ),
    OrderCard(
      clientName: 'Padaria Estrela',
      number: '#0011',
      orderedAt: DateTime(2026, 12, 6, 16, 5),
      totalCents: 45200,
      cancelled: true,
      statuses: const [
        StatusChip(label: 'Cancelado', tone: StatusTone.negative),
        StatusChip(
          label: 'Enviado',
          tone: StatusTone.positive,
          icon: Icons.cloud_done_outlined,
        ),
      ],
      onTap: () {},
    ),
  ],
);

@AppPreview(name: 'Campos de formulário')
Widget formFieldsPreview() => Form(
  autovalidateMode: AutovalidateMode.always,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    spacing: AppSpacing.sm,
    children: [
      AppTextField(
        controller: TextEditingController(text: 'Mercadinho Boa Vista'),
        label: 'Nome do estabelecimento',
        required: true,
      ),
      AppTextField(
        controller: TextEditingController(),
        label: 'Cidade',
        required: true,
      ),
      AppTextField(
        controller: TextEditingController(),
        label: 'Observações (opcional)',
      ),
      SearchField(hint: 'Buscar por nome ou código', onChanged: (_) {}),
    ],
  ),
);

@AppPreview(name: 'Cabeçalho de resumo')
Widget summaryHeaderPreview() => const SummaryHeader(
  title: 'Hoje',
  value: 'R\$ 3.482,10',
  caption: '4 pedidos',
  trailing: StatusChip(label: '2 pendentes', tone: StatusTone.neutral),
  metrics: [
    SummaryMetric('Pedidos', '4'),
    SummaryMetric('Clientes', '3'),
    SummaryMetric('Pendentes', '2'),
  ],
);

@AppPreview(name: 'Estados vazio, erro e carregando')
Widget emptyStatesPreview() => SizedBox(
  height: 520,
  child: Column(
    children: [
      Expanded(
        child: EmptyState(
          icon: Icons.people_outline,
          title: 'Nenhum cliente ainda',
          message: 'Cadastre o primeiro para começar a vender.',
          action: PrimaryButton(
            label: 'Novo cliente',
            expand: false,
            onPressed: () {},
          ),
        ),
      ),
      const Expanded(
        child: EmptyState.error(
          title: 'Não foi possível abrir os pedidos',
          message: 'Tente de novo.',
        ),
      ),
      const Expanded(child: LoadingView()),
    ],
  ),
);

@AppPreview(name: 'Cabeçalho de seção e passos')
Widget sectionAndStepsPreview() => const Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    StepIndicator(steps: ['Cliente', 'Itens', 'Revisão'], current: 1),
    SectionHeader('Bebidas'),
    SectionHeader('Últimos pedidos'),
  ],
);

@AppPreview(name: 'Rodapé e navegação', group: 'Navegação')
Widget bottomBarPreview() => Column(
  mainAxisSize: MainAxisSize.min,
  spacing: AppSpacing.md,
  children: [
    BottomActionBar(
      leading: const Text('3 itens · R\$ 214,20'),
      action: PrimaryButton(label: 'Revisar', expand: false, onPressed: () {}),
    ),
    BottomActionBar(
      action: PrimaryButton(label: 'Novo pedido', onPressed: () {}),
      navigation: AppNavigationBar(
        current: AppDestination.home,
        onSelected: (_) {},
      ),
    ),
  ],
);

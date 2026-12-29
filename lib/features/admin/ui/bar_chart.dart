import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';

/// Uma barra: rótulo do eixo, valor e o texto da leitura ("23/12: 5").
typedef BarPoint = ({String label, String tooltip, int value});

/// Gráfico de barras de uma só medida, feito com widgets (sem pacote).
/// Uma cor (a primária), eixo discreto. Tocar ou passar o mouse numa barra
/// mostra o valor dela na linha de cima (abre na mais recente); embaixo,
/// "Ver em tabela" com os mesmos números.
class BarChart extends StatefulWidget {
  const BarChart({
    super.key,
    required this.points,
    required this.semanticLabel,
    required this.formatValue,
    this.height = 160,
    this.labelEvery = 1,
  });

  final List<BarPoint> points;

  /// Resumo para leitor de tela ("Gráfico por dia, últimos 30 dias").
  final String semanticLabel;
  final String Function(int value) formatValue;
  final double height;

  /// Mostra o rótulo do eixo a cada N barras (as de dia são muitas).
  final int labelEvery;

  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final points = widget.points;
    final max = points.fold<int>(0, (m, p) => p.value > m ? p.value : m);
    final selected = (_selected ?? points.length - 1).clamp(
      0,
      points.length - 1,
    );
    final axisStyle = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (points.isNotEmpty)
          Text(
            points[selected].tooltip,
            style: theme.textTheme.bodyMedium,
            semanticsLabel: '',
          ),
        Text('máx. ${widget.formatValue(max)}', style: axisStyle),
        const SizedBox(height: AppSpacing.xxs),
        Semantics(
          label: widget.semanticLabel,
          hint: 'Os valores estão em "Ver em tabela".',
          child: ExcludeSemantics(
            child: SizedBox(
              height: widget.height,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (i, p) in points.indexed)
                    Expanded(
                      // A área de toque é a coluna inteira, não só a barra.
                      child: MouseRegion(
                        onEnter: (_) => setState(() => _selected = i),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _selected = i),
                          child: Container(
                            alignment: Alignment.bottomCenter,
                            padding: const EdgeInsets.symmetric(horizontal: 1),
                            child: Container(
                              height: max == 0 || p.value == 0
                                  ? 0
                                  : (p.value / max * widget.height).clamp(
                                      2,
                                      widget.height,
                                    ),
                              decoration: BoxDecoration(
                                color: i == selected
                                    ? colors.primary
                                    : colors.primary.withValues(alpha: 0.6),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Divider(height: 1, color: colors.outlineVariant),
        const SizedBox(height: AppSpacing.xxs),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final (i, p) in points.indexed)
                Expanded(
                  child: Text(
                    // Contado a partir da barra mais recente: ela sempre tem
                    // rótulo e nenhum encosta no vizinho.
                    (points.length - 1 - i) % widget.labelEvery == 0
                        ? p.label
                        : '',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: axisStyle,
                  ),
                ),
            ],
          ),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('Ver em tabela', style: theme.textTheme.bodyMedium),
          children: [
            for (final p in points.reversed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                child: Text(p.tooltip),
              ),
          ],
        ),
      ],
    );
  }
}

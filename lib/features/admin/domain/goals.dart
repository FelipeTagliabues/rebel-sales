import 'package:uuid/uuid.dart';

import '../../../core/format.dart';
import 'admin_models.dart';

/// Lê o formulário de metas. Campo vazio = sem meta. Devolve a meta ou os
/// erros por campo.
({SellerGoal? goal, Map<String, String> problems}) goalFromForm({
  required String sellerId,
  SellerGoal? current,
  required String dailyClients,
  required String weeklyClients,
  required String dailySales,
  required String weeklySales,
}) {
  final problems = <String, String>{};
  int? count(String key, String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    final value = int.tryParse(t);
    if (value == null || value < 0) problems[key] = 'Número inteiro, 0 ou mais';
    return value;
  }

  int? money(String key, String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    final value = parseCents(t);
    if (value == null) problems[key] = 'Valor inválido';
    return value;
  }

  final goal = SellerGoal(
    id: current?.id ?? const Uuid().v4(),
    sellerId: sellerId,
    dailyClients: count('dailyClients', dailyClients),
    weeklyClients: count('weeklyClients', weeklyClients),
    dailySalesCents: money('dailySales', dailySales),
    weeklySalesCents: money('weeklySales', weeklySales),
  );
  return (goal: problems.isEmpty ? goal : null, problems: problems);
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Solves the real ParentalGateDialog if it is currently displayed on screen.
Future<bool> solveParentalGateIfPresent(WidgetTester tester) async {
  final exprFinder = find.byKey(const Key('parental_gate_expression'));
  if (exprFinder.evaluate().isEmpty) return false;
  final text = tester.widget<Text>(exprFinder).data ?? '';
  final match = RegExp(r'^(\d+)\s*([×+])\s*(\d+)\s*=\s*\?$').firstMatch(text);
  if (match == null) return false;
  final a = int.parse(match.group(1)!);
  final op = match.group(2)!;
  final b = int.parse(match.group(3)!);
  final answer = op == '×' ? a * b : a + b;
  await tester.enterText(
    find.byKey(const Key('parental_gate_input')),
    '$answer',
  );
  await tester.tap(find.byKey(const Key('parental_gate_submit')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  return true;
}

import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:aquago/widgets/stat_card.dart';

void main() {
  testWidgets('stat value is on the right, with label below the icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 280,
            child: StatCard(
              icon: LucideIcons.receiptText,
              label: 'Orders today',
              value: '42',
            ),
          ),
        ),
      ),
    );

    final icon = tester.getRect(find.byType(Icon));
    final label = tester.getRect(find.text('Orders today'));
    final value = tester.getRect(find.text('42'));

    expect(value.left, greaterThan(icon.right));
    expect(value.center.dy, closeTo(icon.center.dy, 0.1));
    expect(label.top, greaterThan(icon.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('values are on the right in every stat card', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: StatGrid(
              cards: [
                StatCard(
                  icon: LucideIcons.banknote,
                  label: 'Sales today',
                  value: '100',
                ),
                StatCard(
                  icon: LucideIcons.hourglass,
                  label: 'Pending',
                  value: '5',
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final salesValue = tester.getRect(find.text('100'));
    final pendingValue = tester.getRect(find.text('5'));
    final salesIcon = tester.getRect(find.byIcon(LucideIcons.banknote).first);
    final pendingIcon = tester.getRect(
      find.byIcon(LucideIcons.hourglass).first,
    );

    expect(salesValue.left, greaterThan(salesIcon.right));
    expect(pendingValue.left, greaterThan(pendingIcon.right));
    expect(salesValue.center.dy, closeTo(salesIcon.center.dy, 0.1));
    expect(pendingValue.center.dy, closeTo(pendingIcon.center.dy, 0.1));
    expect(tester.takeException(), isNull);
  });
}

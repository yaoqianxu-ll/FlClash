import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/config/rules.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../helpers/test_app.dart';
import '../helpers/test_database_providers.dart';

/// An action button, which the kit draws as a glyth tooltipped [label].
Finder _action(String label) => find.byWidgetPredicate(
  (widget) => widget is prism.Tooltip && widget.message == label,
);

final _deleteAction = _action(currentAppLocalizations.delete);
final _selectAllAction = _action(currentAppLocalizations.selectAll);
final _addTooltip = _action(currentAppLocalizations.add);

class _RecordingGlobalRules extends TestGlobalRules {
  _RecordingGlobalRules(super.initial);

  final deleted = <List<int>>[];

  @override
  void delAll(Iterable<int> ruleIds) {
    deleted.add(List<int>.from(ruleIds));
  }
}

Rule _rule(int id, String content) {
  return Rule(
    id: id,
    content: content,
    ruleTarget: 'DIRECT',
    order: id.toString(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  late _RecordingGlobalRules rules;

  Future<void> pumpRules(WidgetTester tester, List<Rule> initial) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    rules = _RecordingGlobalRules(initial);
    container = ProviderContainer(
      overrides: [globalRulesProvider.overrideWith(() => rules)],
    );
    addTearDown(container.dispose);
    globalState.container = container;
    container
        .read(viewSizeProvider.notifier)
        .update((_) => const Size(1200, 2400));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: AddedRulesView()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the empty state without any rule', (tester) async {
    await pumpRules(tester, const []);

    expect(find.byType(prism.NullStatus), findsOneWidget);
    expect(_addTooltip, findsOneWidget);
  });

  testWidgets('lists every rule when the store is populated', (tester) async {
    await pumpRules(tester, [_rule(1, 'a.com'), _rule(2, 'b.com')]);

    expect(find.byType(prism.NullStatus), findsNothing);
    expect(find.text('a.com'), findsOneWidget);
    expect(find.text('b.com'), findsOneWidget);
  });

  testWidgets('checking a rule enters selection mode', (tester) async {
    await pumpRules(tester, [_rule(1, 'a.com'), _rule(2, 'b.com')]);

    expect(_selectAllAction, findsNothing);

    await tester.tap(find.byType(CommonCheckBox).first);
    await tester.pumpAndSettle();

    expect(_selectAllAction, findsOneWidget);
    expect(_deleteAction, findsOneWidget);
  });

  testWidgets('select all covers every rule and toggles back off', (
    tester,
  ) async {
    await pumpRules(tester, [_rule(1, 'a.com'), _rule(2, 'b.com')]);

    await tester.tap(find.byType(CommonCheckBox).first);
    await tester.pumpAndSettle();
    await tester.tap(_selectAllAction);
    await tester.pumpAndSettle();

    await tester.tap(_deleteAction);
    await tester.pumpAndSettle();
    await tester.tap(find.text(currentAppLocalizations.confirm));
    await tester.pumpAndSettle();

    expect(rules.deleted, [
      unorderedEquals(<int>[1, 2]),
    ]);
  });

  testWidgets('declining the delete dialog keeps every rule', (tester) async {
    await pumpRules(tester, [_rule(1, 'a.com'), _rule(2, 'b.com')]);

    await tester.tap(find.byType(CommonCheckBox).first);
    await tester.pumpAndSettle();
    await tester.tap(_deleteAction);
    await tester.pumpAndSettle();
    await tester.tap(find.text(currentAppLocalizations.cancel));
    await tester.pumpAndSettle();

    expect(rules.deleted, isEmpty);
    expect(_selectAllAction, findsOneWidget);
  });

  testWidgets('deleting only removes the selected rule', (tester) async {
    await pumpRules(tester, [_rule(1, 'a.com'), _rule(2, 'b.com')]);

    await tester.tap(find.byType(CommonCheckBox).last);
    await tester.pumpAndSettle();
    await tester.tap(_deleteAction);
    await tester.pumpAndSettle();
    await tester.tap(find.text(currentAppLocalizations.confirm));
    await tester.pumpAndSettle();

    expect(rules.deleted, [
      [2],
    ]);
  });
}

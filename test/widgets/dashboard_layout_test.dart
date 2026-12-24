import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/dashboard/dashboard.dart';
import 'package:fl_clash/views/dashboard/official/status_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

const _bodyInsets = 16.0 + 24.0;
const _gap = 14.0;

Future<void> _pumpDashboard(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer();
  addTearDown(container.dispose);
  globalState.container = container;
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const TestApp(child: DashboardView()),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('dashboard folds to two columns under 860 logical pixels', (
    tester,
  ) async {
    await _pumpDashboard(tester, const Size(859, 1000));
    expect(
      tester.getSize(find.byType(StatusCard)).width,
      closeTo(859 - _bodyInsets, 0.01),
    );

    tester.view.physicalSize = const Size(860, 1000);
    await tester.pump();
    const column = (860 - _bodyInsets - _gap * 3) / 4;
    expect(
      tester.getSize(find.byType(StatusCard)).width,
      closeTo(column * 2 + _gap, 0.01),
    );
    expect(tester.takeException(), null);
  });

  testWidgets('dashboard limits a wide grid to four 440 wide columns', (
    tester,
  ) async {
    await _pumpDashboard(tester, const Size(2000, 1000));
    const grid = 440.0 * 4 + _gap * 3;
    const inset = (2000 - _bodyInsets - grid) / 2;
    final status = find.byType(StatusCard);
    expect(tester.getSize(status).width, closeTo(440.0 * 2 + _gap, 0.01));
    expect(tester.getTopLeft(status).dx, closeTo(16 + inset, 0.01));
    expect(tester.takeException(), null);
  });
}

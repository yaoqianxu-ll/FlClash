import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/dashboard/widgets/start_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

// The prism surface holds the 22pt glyph in 20pt of padding.
const _collapsedWidth = 20 + 22 + 20;
const _buttonHeight = 14 + 22 + 14;

void main() {
  testWidgets('RunTimeText formats long runtimes in days', (tester) async {
    final colorScheme = prism.ColorScheme.fromSeed(
      seedColor: const Color(0xFF6750A4),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: prism.Theme(
          data: prism.ThemeData(colorScheme: colorScheme),
          child: const RunTimeText(timeStamp: 100 * 60 * 60 * 1000),
        ),
      ),
    );

    final text = tester.widget<Text>(
      find.descendant(
        of: find.byType(RunTimeText),
        matching: find.byType(Text),
      ),
    );
    expect(text.data, '4d 04:00:00');
    expect(text.style?.color, colorScheme.onPrimary);
  });

  testWidgets('RunTimeText formats multi-day runtimes below 100 hours', (
    tester,
  ) async {
    final colorScheme = prism.ColorScheme.fromSeed(
      seedColor: const Color(0xFF6750A4),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: prism.Theme(
          data: prism.ThemeData(colorScheme: colorScheme),
          child: const RunTimeText(timeStamp: 99 * 60 * 60 * 1000),
        ),
      ),
    );

    final text = tester.widget<Text>(
      find.descendant(
        of: find.byType(RunTimeText),
        matching: find.byType(Text),
      ),
    );

    expect(text.data, '4d 03:00:00');
    expect(text.style?.color, colorScheme.onPrimary);
  });

  testWidgets('StartButton animates its width when runtime reaches one day', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        profilesProvider.overrideWithValue([
          const Profile(id: 1, autoUpdateDuration: Duration.zero),
        ]),
        suspendProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
    globalState.container = container;
    container.read(runTimeProvider.notifier).value = 23 * 60 * 60 * 1000;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          setTheme: false,
          homeBuilder: (child) => Scaffold(floatingActionButton: child),
          child: const StartButton(),
        ),
      ),
    );
    await tester.pump();

    final button = find.byType(prism.PressSurface);
    expect(tester.getSize(button).height, _buttonHeight);
    final hourlyWidth = tester.getSize(button).width;

    container.read(runTimeProvider.notifier).value = 24 * 60 * 60 * 1000;
    await tester.pump();
    expect(tester.getSize(button).width, hourlyWidth);

    await tester.pump(const Duration(milliseconds: 100));
    final animatedWidth = tester.getSize(button).width;
    expect(animatedWidth, greaterThan(hourlyWidth));

    await tester.pumpAndSettle();
    expect(tester.getSize(button).width, greaterThan(animatedWidth));
    expect(tester.getSize(button).height, _buttonHeight);
  });

  testWidgets('StartButton resets its text after the close animation', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        profilesProvider.overrideWithValue([
          const Profile(id: 1, autoUpdateDuration: Duration.zero),
        ]),
        suspendProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
    globalState.container = container;
    container.read(runTimeProvider.notifier).value = const Duration(
      hours: 100,
      minutes: 2,
      seconds: 3,
    ).inMilliseconds;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          setTheme: false,
          homeBuilder: (child) => Scaffold(floatingActionButton: child),
          child: const StartButton(),
        ),
      ),
    );
    await tester.pump();

    final button = find.byType(prism.PressSurface);
    String runTimeText() {
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byType(RunTimeText),
          matching: find.byType(Text),
        ),
      );
      return text.data ?? text.textSpan!.toPlainText();
    }

    final expandedTextWidth = tester.getSize(find.byType(RunTimeText)).width;
    final expandedButtonWidth = tester.getSize(button).width;
    expect(runTimeText(), '4d 04:02:03');

    container.read(runTimeProvider.notifier).value = null;
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      tester.getSize(button).width,
      inExclusiveRange(_collapsedWidth, expandedButtonWidth),
    );
    expect(tester.getSize(find.byType(RunTimeText)).width, expandedTextWidth);
    expect(runTimeText(), '4d 04:02:03');

    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.getSize(button).width, greaterThan(_collapsedWidth));
    expect(runTimeText(), '4d 04:02:03');

    await tester.pumpAndSettle();

    expect(tester.getSize(button).width, _collapsedWidth);
    expect(runTimeText(), '00:00:00');
  });

  testWidgets('dispatches each toggle through the shared running state', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        initProvider.overrideWithBuild((_, _) => true),
        profilesProvider.overrideWithValue([
          const Profile(id: 1, autoUpdateDuration: Duration.zero),
        ]),
        setupActionProvider.overrideWith(_RecordingSetupAction.new),
      ],
    );
    addTearDown(container.dispose);
    globalState.container = container;
    container.read(runTimeProvider.notifier).value = 1;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          setTheme: false,
          homeBuilder: (child) => Scaffold(floatingActionButton: child),
          child: const StartButton(),
        ),
      ),
    );

    final action =
        container.read(setupActionProvider.notifier) as _RecordingSetupAction;
    final button = find.byType(prism.PressSurface);

    await tester.tap(button);
    expect(action.requests, [false]);
    expect(container.read(isStartProvider), isFalse);

    await tester.tap(button);
    expect(action.requests, [false, true]);
    expect(container.read(isStartProvider), isTrue);
  });
}

class _RecordingSetupAction extends SetupAction {
  final requests = <bool>[];

  @override
  Future<bool> setRunning(bool running, {bool initialize = false}) {
    requests.add(running);
    ref.read(runTimeProvider.notifier).value = running ? 1 : null;
    return Future.value(true);
  }
}

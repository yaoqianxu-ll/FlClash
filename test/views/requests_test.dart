import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/connection/requests.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

TrackerInfo _tracker({required String id, String host = 'example.com'}) {
  return TrackerInfo(
    id: id,
    start: DateTime.utc(2026),
    metadata: Metadata(
      network: 'tcp',
      host: host,
      destinationIP: '1.1.1.1',
      destinationPort: '443',
      process: 'curl',
    ),
    chains: const ['Proxy'],
    rule: 'DOMAIN',
    rulePayload: host,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [profilesProvider.overrideWith(TestProfiles.new)],
    );
    globalState.container = container;
    container
        .read(viewSizeProvider.notifier)
        .update((_) => const Size(1400, 1000));
  });

  tearDown(() => container.dispose());

  void seedRequests(List<TrackerInfo> requests) {
    final notifier = container.read(requestsProvider.notifier);
    notifier.value = FixedList<TrackerInfo>(500);
    for (final request in requests) {
      notifier.addRequest(request);
    }
  }

  void addRequest(TrackerInfo request) {
    container.read(requestsProvider.notifier).addRequest(request);
  }

  Future<void> pumpRequests(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: RequestsView()),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> teardownView(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('shows the empty state without any request', (tester) async {
    await pumpRequests(tester);

    expect(find.byType(prism.NullStatus), findsOneWidget);
    expect(tester.takeException(), null);

    await teardownView(tester);
  });

  testWidgets('renders the requests already in the store on mount', (
    tester,
  ) async {
    seedRequests([
      _tracker(id: 'a', host: 'alpha.test'),
      _tracker(id: 'b', host: 'beta.test'),
    ]);

    await pumpRequests(tester);

    expect(find.byType(prism.NullStatus), findsNothing);
    expect(find.textContaining('alpha.test'), findsWidgets);
    expect(find.textContaining('beta.test'), findsWidgets);

    await teardownView(tester);
  });

  testWidgets('opens stored requests at the newest entry', (tester) async {
    seedRequests(
      List.generate(200, (i) => _tracker(id: '$i', host: 'host-$i.test')),
    );

    await pumpRequests(tester);

    expect(find.textContaining('host-199.test'), findsWidgets);
    expect(find.textContaining('host-0.test'), findsNothing);

    await teardownView(tester);
  });

  testWidgets('a request arriving after mount reaches the list', (
    tester,
  ) async {
    seedRequests([_tracker(id: 'a', host: 'alpha.test')]);

    await pumpRequests(tester);
    expect(find.textContaining('gamma.test'), findsNothing);

    addRequest(_tracker(id: 'c', host: 'gamma.test'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('gamma.test'), findsWidgets);

    await teardownView(tester);
  });

  testWidgets('scrubbing the scrollbar floats the start time next to it', (
    tester,
  ) async {
    final requests = List.generate(
      200,
      (i) => TrackerInfo(
        id: '$i',
        start: DateTime.utc(2026, 1, 1, 0, 0, i),
        metadata: Metadata(
          network: 'tcp',
          host: 'host-$i.test',
          destinationIP: '1.1.1.1',
          destinationPort: '443',
          process: 'curl',
        ),
        chains: const ['Proxy'],
        rule: 'DOMAIN',
        rulePayload: 'host-$i.test',
      ),
    );
    seedRequests(requests);

    await pumpRequests(tester);

    const hintKey = ValueKey('scrollbarHintPill');
    expect(find.byKey(hintKey), findsNothing);

    final scrollable = find.byType(Scrollable).first;
    final controller = tester.widget<Scrollable>(scrollable).controller!;
    final barRect = tester.getRect(find.byType(prism.FloatingScrollbar));

    // The list opens on its newest entry, which puts the thumb at the top of
    // the track; drag the content off the end so the thumb lands mid-track,
    // then let the bar fade in to be grabbed.
    final drag = await tester.startGesture(tester.getCenter(scrollable));
    for (var i = 0; i < 20; i++) {
      await drag.moveBy(const Offset(0, -500));
      await tester.pump();
    }
    await drag.up();
    await tester.pump(const Duration(milliseconds: 300));

    double thumbCenter() {
      final grabPoints = <double>[];
      for (final element in find.byType(CustomPaint).evaluate()) {
        final painter = (element.widget as CustomPaint).foregroundPainter;
        if (painter is! ScrollbarPainter) {
          continue;
        }
        final box = element.renderObject! as RenderBox;
        final x = box.size.width - 6;
        for (var y = 0.0; y < box.size.height; y += 1) {
          if (painter.hitTestOnlyThumbInteractive(
            Offset(x, y),
            PointerDeviceKind.touch,
          )) {
            grabPoints.add(y + box.localToGlobal(Offset.zero).dy);
          }
        }
      }
      expect(grabPoints, isNotEmpty, reason: 'the thumb has to be grabbable');
      return (grabPoints.first + grabPoints.last) / 2;
    }

    String? pillLabel() {
      final pill = find.byKey(hintKey);
      if (pill.evaluate().isEmpty) {
        return null;
      }
      return tester
          .widget<Text>(find.descendant(of: pill, matching: find.byType(Text)))
          .data;
    }

    int entryOf(String? label) => requests.indexWhere(
      (request) => request.start.toLocal().showFull == label,
    );

    /// The pill names the entry the list sits on and rides the thumb: the few
    /// entries of slack are the lazy list refining its extent in the frame the
    /// pill was built in.
    void expectNamesTheListPosition() {
      final metrics = controller.position;
      final scrollableExtent =
          metrics.maxScrollExtent - metrics.minScrollExtent;
      final fraction =
          ((metrics.pixels - metrics.minScrollExtent) / scrollableExtent).clamp(
            0.0,
            1.0,
          );
      final expected = (fraction * (requests.length - 1)).round();
      expect(entryOf(pillLabel()), inInclusiveRange(expected - 6, expected + 6));
      expect(
        tester.getCenter(find.byKey(hintKey)).dy,
        closeTo(thumbCenter(), 2),
      );
    }

    String startTimeAtThumb() {
      final metrics = controller.position;
      final scrollableExtent =
          metrics.maxScrollExtent - metrics.minScrollExtent;
      final fraction =
          ((metrics.pixels - metrics.minScrollExtent) / scrollableExtent).clamp(
            0.0,
            1.0,
          );
      final index = (fraction * (requests.length - 1)).round();
      return requests[index].start.toLocal().showFull;
    }

    final grabLabel = startTimeAtThumb();
    final scrub = await tester.startGesture(
      Offset(barRect.right - 6, thumbCenter()),
    );
    await tester.pump();

    expect(find.byKey(hintKey), findsOneWidget);
    expectNamesTheListPosition();

    await scrub.moveBy(const Offset(0, 200));
    await tester.pump();

    expectNamesTheListPosition();
    expect(pillLabel(), isNot(grabLabel));

    await scrub.up();
    // The pill outlives the gesture briefly so letting go and grabbing again
    // does not blink it.
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(hintKey), findsOneWidget);
    for (var i = 0; i < 20 && find.byKey(hintKey).evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(hintKey), findsNothing);
    await tester.pumpAndSettle();

    await teardownView(tester);
  });

  testWidgets('the scroll-to-end button toggles its icon', (tester) async {
    seedRequests([_tracker(id: 'a', host: 'alpha.test')]);

    await pumpRequests(tester);

    Finder actionWithTooltip(String tooltip) => find.byWidgetPredicate(
      (widget) => widget is prism.IconButton && widget.tooltip == tooltip,
    );
    GlyphIcon glyphOf(String tooltip) => tester.widget<GlyphIcon>(
      find.descendant(
        of: actionWithTooltip(tooltip),
        matching: find.byType(GlyphIcon),
      ),
    );

    expect(
      identical(glyphOf(currentAppLocalizations.stop).glyph, AppGlyphs.toggleOn),
      isTrue,
    );

    await tester.tap(actionWithTooltip(currentAppLocalizations.stop));
    await tester.pumpAndSettle();

    expect(
      identical(
        glyphOf(currentAppLocalizations.start).glyph,
        AppGlyphs.toggle,
      ),
      isTrue,
    );

    await teardownView(tester);
  });
}

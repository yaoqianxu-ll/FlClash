import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart'
    show AppGlyphs, Glyph, GlyphIcon;
import 'package:fl_clash/ui/ui.dart' as prism
    show DecorationListItem, ItemPositionProvider, Switch;
import 'package:fl_clash/views/resources.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' hide context;

import '../helpers/test_app.dart';

Finder _glyph(Glyph glyph) => find.byWidgetPredicate(
  (widget) => widget is GlyphIcon && widget.glyph == glyph,
  description: 'GlyphIcon',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory home;
  final supportDirectory = AppPath.supportDirectory;
  final temporaryDirectory = AppPath.temporaryDirectory;
  final cacheDirectory = AppPath.cacheDirectory;

  setUpAll(() async {
    home = Directory.systemTemp.createTempSync('flclash-resources-');
    AppPath.supportDirectory = () async => home;
    AppPath.temporaryDirectory = () async => home;
    AppPath.cacheDirectory = () async => home;
    await appPath.homeDirPath;
  });

  tearDownAll(() {
    AppPath.supportDirectory = supportDirectory;
    AppPath.temporaryDirectory = temporaryDirectory;
    AppPath.cacheDirectory = cacheDirectory;
    if (home.existsSync()) home.deleteSync(recursive: true);
  });

  // `getFileInfo` stats the file on the real event loop, outside fake-async.
  Future<void> settle(WidgetTester tester, {int rounds = 1}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 100; i++) {
      await settle(tester);
      if (finder.evaluate().isNotEmpty) {
        return;
      }
    }
    fail('timed out waiting for $finder');
  }

  testWidgets('edits a resource by row and keeps sync as a separate action', (
    tester,
  ) async {
    const size = Size(1000, 1000);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    globalState.container = container;
    container.read(viewSizeProvider.notifier).update((_) => size);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: ResourcesView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(prism.DecorationListItem), findsNWidgets(6));
    // generateGroup positions each row, and prism's ListItem re-provides the
    // position so OpenContainer can reparent its closed tile: two per row.
    expect(find.byType(prism.ItemPositionProvider), findsNWidgets(12));
    expect(find.byType(prism.Switch), findsOneWidget);
    expect(_glyph(AppGlyphs.sync), findsNWidgets(5));
    expect(find.byType(FutureBuilder<FileInfo?>), findsNWidgets(4));
    for (final url in defaultGeoXUrl.values) {
      expect(find.text(url), findsOneWidget);
    }

    final mmdbItem = find.ancestor(
      of: find.text(GeoResource.MMDB.name),
      matching: find.byType(prism.DecorationListItem),
    );
    await tester.tap(mmdbItem);
    await tester.pumpAndSettle();

    expect(find.byType(UpdateGeoUrlFormDialog), findsOneWidget);
    expect(find.text(GeoResource.MMDB.name), findsNWidgets(2));
    expect(tester.takeException(), null);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('refreshes the file info once the core finishes updating', (
    tester,
  ) async {
    const size = Size(1000, 1000);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final file = File(join(home.path, MMDB))..writeAsBytesSync([0]);
    addTearDown(file.deleteSync);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    globalState.container = container;
    container.read(viewSizeProvider.notifier).update((_) => size);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: ResourcesView()),
      ),
    );
    await pumpUntilFound(tester, find.text(1.traffic.show, findRichText: true));

    final updatingKeys = container.read(updatingKeysProvider.notifier);
    final key = GeoResource.MMDB.updatingKey;
    final operation = updatingKeys.start(key, scope: UpdatingScope.core);
    await settle(tester);
    file.writeAsBytesSync(List.filled(2048, 0));
    await settle(tester, rounds: 5);
    expect(find.text(1.traffic.show, findRichText: true), findsOneWidget);

    updatingKeys.stop(key, operation);
    await pumpUntilFound(
      tester,
      find.text(2048.traffic.show, findRichText: true),
    );

    expect(find.text(1.traffic.show, findRichText: true), findsNothing);
    expect(tester.takeException(), null);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

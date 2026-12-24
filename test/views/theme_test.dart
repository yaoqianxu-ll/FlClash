import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/theme.dart';
import 'package:fl_clash/common/ui_localizations.dart';
import 'package:fl_clash/common/layout.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [profilesProvider.overrideWith(TestProfiles.new)],
    );
    globalState.container = container;
    container.read(viewSizeProvider.notifier).value = const Size(1400, 1400);
  });

  tearDown(() => container.dispose());

  Future<void> pumpThemeView(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          child: Builder(
            builder: (context) {
              final size = MediaQuery.sizeOf(context);
              return prism.MeasureScope(
                measure: prism.Measure.of(context, 1),
                child: prism.ViewScope(
                  size: size,
                  isMobile: getViewMode(size.width) == ViewMode.mobile,
                  child: Localizations.override(
                    context: context,
                    delegates: const [AppUiLocalizations.delegate],
                    child: const ThemeView(),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ThemeProps readTheme() => container.read(themeSettingProvider);

  Future<void> tapChoice(WidgetTester tester, String label) async {
    final choice = find.text(label);
    await tester.scrollUntilVisible(choice, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(choice);
    await tester.pumpAndSettle();
  }

  group('theme mode', () {
    testWidgets('defaults to the system theme', (tester) async {
      await pumpThemeView(tester);

      expect(readTheme().themeMode, ThemeMode.system);
    });

    testWidgets('light and dark choices write the setting', (tester) async {
      await pumpThemeView(tester);

      await tapChoice(tester, 'Light');
      expect(readTheme().themeMode, ThemeMode.light);

      await tapChoice(tester, 'Dark');
      expect(readTheme().themeMode, ThemeMode.dark);
    });
  });

  group('pure black', () {
    testWidgets('choosing the pure black preview keeps dark surfaces black', (
      tester,
    ) async {
      await pumpThemeView(tester);

      expect(readTheme().pureBlack, isFalse);

      await tapChoice(tester, 'Pure black');

      expect(readTheme().pureBlack, isTrue);
    });
  });

  group('color style', () {
    testWidgets('picking a style writes the setting', (tester) async {
      await pumpThemeView(tester);

      expect(readTheme().colorStyle.name, 'vivid');

      final selector = find.text('Color style');
      await tester.scrollUntilVisible(
        selector,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(selector);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Monochrome').last);
      await tester.pumpAndSettle();

      expect(readTheme().colorStyle.name, 'monochrome');
    });
  });

  group('text scale', () {
    testWidgets('choosing custom turns the app scale on', (tester) async {
      await pumpThemeView(tester);

      expect(readTheme().textScale.enable, isFalse);

      final custom = find.text('Custom');
      await tester.scrollUntilVisible(
        custom,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(custom);
      await tester.pumpAndSettle();

      expect(readTheme().textScale.enable, isTrue);
    });
  });
}

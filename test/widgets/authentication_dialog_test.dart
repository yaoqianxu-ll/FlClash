import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/theme.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/config/general.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_profiles.dart';

const _initial = AuthenticationProps(
  enable: true,
  username: 'user',
  password: 'pass',
);

/// `TestApp` with the kit's own strings registered at the app root, as
/// `lib/application.dart` does: a row's input dialog opens on the root
/// navigator, above the page's `PrismPageScope`, and reads them there.
Widget _app(Widget child) {
  return MaterialApp(
    navigatorKey: globalState.navigatorKey,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      AppUiLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.delegate.supportedLocales,
    builder: (context, child) {
      globalState.measure = Measure.of(context, 1);
      globalState.theme = CommonTheme.of(context, 1);
      // ignore: deprecated_member_use
      return MaterialUiCompatibilityBridge(
        child: IconTheme(data: Theme.of(context).iconTheme, child: child!),
      );
    },
    home: child,
  );
}

Future<ProviderContainer> _openDialog(WidgetTester tester, Widget item) async {
  tester.view.physicalSize = const Size(1000, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [profilesProvider.overrideWith(TestProfiles.new)],
  );
  addTearDown(container.dispose);
  globalState.container = container;
  container
      .read(viewSizeProvider.notifier)
      .update((_) => const Size(1000, 900));
  container
      .read(networkSettingProvider.notifier)
      .update((state) => state.copyWith(authentication: _initial));

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: _app(
        PrismPageScope(
          child: Scaffold(body: ListView(children: [item])),
        ),
      ),
    ),
  );
  await tester.pump();

  await tester.tap(find.byWidget(item));
  await tester.pumpAndSettle();
  return container;
}

Future<void> _submit(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(prism.TextFormField), text);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Submit'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('rejects an account that is empty once colons are stripped', (
    tester,
  ) async {
    final container = await _openDialog(
      tester,
      const AuthenticationAccountItem(),
    );

    await _submit(tester, ' :: ');

    expect(find.byType(prism.TextFormField), findsOneWidget);
    expect(container.read(networkSettingProvider).authentication, _initial);
  });

  testWidgets('stores the account with surrounding space and colons removed', (
    tester,
  ) async {
    final container = await _openDialog(
      tester,
      const AuthenticationAccountItem(),
    );

    await _submit(tester, ' na:me ');

    expect(find.byType(prism.TextFormField), findsNothing);
    expect(
      container.read(networkSettingProvider).authentication.username,
      'name',
    );
  });

  testWidgets('rejects a whitespace-only password', (tester) async {
    final container = await _openDialog(
      tester,
      const AuthenticationPasswordItem(),
    );

    await _submit(tester, '   ');

    expect(find.byType(prism.TextFormField), findsOneWidget);
    expect(container.read(networkSettingProvider).authentication, _initial);
  });
}

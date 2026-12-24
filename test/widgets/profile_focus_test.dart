import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/theme.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:fl_clash/views/profiles/profiles.dart';
import 'package:fl_clash/widgets/widgets.dart' hide ListItem;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_profiles.dart';

Profile urlProfile(String label) =>
    Profile.normal(label: label, url: 'https://example.com/sub').copyWith(
      subscriptionInfo: const SubscriptionInfo(
        upload: 1024,
        download: 2048,
        total: 4096,
        expire: 1234567890,
      ),
    );

Future<ProviderContainer> pumpProfiles(
  WidgetTester tester, {
  required List<Profile> profiles,
}) async {
  tester.view.physicalSize = const Size(900, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [
      profilesProvider.overrideWith(() => TestProfiles(profiles)),
      currentProfileIdProvider.overrideWithBuild((_, _) => profiles.first.id),
    ],
  );
  addTearDown(container.dispose);
  globalState.container = container;
  container.read(viewSizeProvider.notifier).value = const Size(900, 800);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.delegate.supportedLocales,
        builder: (context, child) {
          globalState.measure = Measure.of(context, 1);
          globalState.theme = CommonTheme.of(context, 1);
          return child!;
        },
        home: const ProfilesView(),
      ),
    ),
  );
  await tester.pump();
  return container;
}

void main() {
  int? focusedCardId() {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null ||
        context.findAncestorWidgetOfExactType<prism.Card>() == null) {
      return null;
    }
    final items = find
        .descendant(
          of: find.byElementPredicate((element) => element == context),
          matching: find.byType(ListItem),
        )
        .evaluate();
    if (items.isEmpty) {
      return null;
    }
    final key = (items.first.widget as ListItem).key;
    return key is ValueKey<String> ? int.tryParse(key.value) : null;
  }

  Future<void> focusCard(WidgetTester tester, int id) async {
    for (var tab = 0; tab < 60; tab++) {
      if (focusedCardId() == id) {
        return;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    fail('Profile card $id was not reachable');
  }

  testWidgets('the context menu key opens the focused profile card menu', (
    tester,
  ) async {
    final profiles = [
      urlProfile('url 1'),
      Profile.normal(label: 'file 1'),
      urlProfile('url 2'),
    ];
    await pumpProfiles(tester, profiles: profiles);

    for (final profile in profiles) {
      await focusCard(tester, profile.id);

      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      await tester.pumpAndSettle();

      expect(find.text(currentAppLocalizations.edit), findsOneWidget);
      expect(
        find.text(currentAppLocalizations.sync),
        profile.type == ProfileType.url ? findsOneWidget : findsNothing,
      );

      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('subscription menu item opens the usage dialog', (tester) async {
    final profile = urlProfile('url');
    await pumpProfiles(tester, profiles: [profile]);

    await focusCard(tester, profile.id);
    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await tester.pumpAndSettle();

    await tester.tap(find.text(currentAppLocalizations.more));
    await tester.pumpAndSettle();
    await tester.tap(find.text(currentAppLocalizations.subscriptionInfo));
    await tester.pumpAndSettle();

    expect(find.byType(prism.AlertDialog), findsOneWidget);
    expect(find.byType(SubscriptionInfoDetailView), findsOneWidget);
    expect(find.text(currentAppLocalizations.subscriptionInfo), findsOneWidget);
  });

  testWidgets('right-click and long press open the whole-card menu', (
    tester,
  ) async {
    final profile = urlProfile('url');
    await pumpProfiles(tester, profiles: [profile]);
    final profileItem = find.byKey(Key(profile.id.toString())).first;

    await tester.tap(profileItem, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text(currentAppLocalizations.edit), findsOneWidget);

    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    await tester.longPress(profileItem);
    await tester.pumpAndSettle();
    expect(find.text(currentAppLocalizations.edit), findsOneWidget);
  });
}

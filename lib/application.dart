import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/window.dart';
import 'package:fl_clash/common/profile_auto_updater.dart';
import 'package:fl_clash/bootstrap.dart';
export 'manager/app_ui_bridge.dart' show buildPageTransitionsTheme;
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/manager/app_ui_bridge.dart';
import 'package:fl_clash/manager/hotkey_manager.dart';
import 'package:fl_clash/manager/manager.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/emoji.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'pages/pages.dart';

Widget buildManagerStack({
  required bool isDesktop,
  required bool isAndroid,
  required Future<void> Function(List<ConnectivityResult> results)
  onConnectivityChanged,
  required Widget child,
}) {
  final platformApp = switch ((isDesktop, isAndroid)) {
    (true, _) => WindowHeaderContainer(child: child),
    (false, _) => VpnManager(child: child),
  };
  final state = AppStateManager(
    child: CoreManager(
      child: ConnectivityManager(
        onConnectivityChanged: onConnectivityChanged,
        child: platformApp,
      ),
    ),
  );
  final platformState = isDesktop
      ? WindowManager(
          child: TrayManager(
            child: HotKeyManager(child: ProxyManager(child: state)),
          ),
        )
      : MobileManager(child: TileManager(child: state));
  return AppEnvManager(
    child: LocaleManager(
      child: ThemeManager(
        child: StatusManager(child: BackManager(child: platformState)),
      ),
    ),
  );
}

class Application extends ConsumerStatefulWidget {
  const Application({super.key});

  @override
  ConsumerState<Application> createState() => ApplicationState();
}

class ApplicationState extends ConsumerState<Application> {
  late final ProfileAutoUpdater _profileAutoUpdater;
  bool _preHasVpn = false;

  @override
  void initState() {
    super.initState();
    _profileAutoUpdater = ProfileAutoUpdater(
      profiles: () => ref.read(profilesProvider),
      update: (profile) =>
          ref.read(profilesActionProvider.notifier).updateProfile(profile),
      onError: (error) => commonPrint.log(compactError(error)),
    );
    ref.listenManual(
      profilesProvider,
      (_, _) => _profileAutoUpdater.reschedule(),
    );
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) async {
      if (globalState.navigatorKey.currentContext != null) {
        await bootstrap.attach();
      } else {
        exit(0);
      }
      if (!mounted) return;
      _profileAutoUpdater.start();
      globalState.isBackground.addListener(_checkProfilesOnResume);
      _initLink();
      unawaited(app?.initShortcuts());
    });
  }

  void _initLink() {
    linkManager.initAppLinksListen((url) async {
      unawaited(window?.show());
      final message = currentAppLocalizations.createProfileFromUrlTip(url);
      final parts = message.split(url);
      final res = await dialogs.showMessage(
        title: currentAppLocalizations.addProfile,
        message: TextSpan(
          children: [
            TextSpan(text: parts.first),
            TextSpan(
              text: url,
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                decoration: TextDecoration.underline,
                decorationColor: Theme.of(context).colorScheme.primary,
              ),
            ),
            if (parts.length > 1) TextSpan(text: parts.last),
          ],
        ),
      );
      if (res != true) return;
      unawaited(
        ref.read(profilesActionProvider.notifier).addProfileFormURL(url),
      );
    });
  }

  void _checkProfilesOnResume() {
    if (!globalState.isBackground.value) {
      unawaited(_profileAutoUpdater.check());
    }
  }

  Future<void> _handleConnectivityChanged(
    List<ConnectivityResult> results,
  ) async {
    commonPrint.log('connectivityChanged ${results.toString()}');
    unawaited(ref.read(systemActionProvider.notifier).updateLocalIp());
    final hasVpn = results.contains(ConnectivityResult.vpn);
    final isStart = ref.read(isStartProvider);
    if (_preHasVpn == hasVpn && !isStart) {
      ref.read(checkIpNumProvider.notifier).add();
    }
    _preHasVpn = hasVpn;
  }

  @override
  Widget build(context) {
    return Consumer(
      builder: (_, ref, child) {
        final locale = ref.watch(
          appSettingProvider.select((state) => state.locale),
        );
        final themeProps = ref.watch(themeSettingProvider);
        final textScale = themeProps.textScale;
        return ValueListenableBuilder<bool>(
          valueListenable: globalState.isBackground,
          builder: (_, isBackground, _) {
            return TickerMode(
              enabled: !isBackground,
              child: prism.PrismApp(
                debugShowCheckedModeBanner: false,
                navigatorKey: globalState.navigatorKey,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  AppUiLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                builder: (context, child) {
                  return buildManagerStack(
                    isDesktop: system.isDesktop,
                    isAndroid: system.isAndroid,
                    onConnectivityChanged: _handleConnectivityChanged,
                    child: AppUiBridge(child: child!),
                  );
                },
                title: appName,
                locale: getLocaleForString(locale),
                supportedLocales: AppLocalizations.delegate.supportedLocales,
                themeMode: switch (themeProps.themeMode) {
                  ThemeMode.system => prism.ThemeMode.system,
                  ThemeMode.light => prism.ThemeMode.light,
                  ThemeMode.dark => prism.ThemeMode.dark,
                },
                theme: watchAppTheme(ref, Brightness.light),
                darkTheme: watchAppTheme(ref, Brightness.dark),
                textScale: textScale.enable ? textScale.scale : null,
                minTextScale: minTextScale,
                maxTextScale: maxTextScale,
                liquidGlass: switch (themeProps.liquidGlass) {
                  LiquidGlassMode.none => null,
                  LiquidGlassMode.ultra => prism.LiquidGlassQuality.ultra,
                  LiquidGlassMode.standard => prism.LiquidGlassQuality.standard,
                },
                emojiFont: (
                  family: FontFamily.twEmoji.value,
                  pattern: emojiPattern,
                ),
                onGenerateRoute: (settings) => prism.HomeRoute<void>(
                  settings: settings,
                  builder: (_) => child!,
                ),
              ),
            );
          },
        );
      },
      child: const HomePage(),
    );
  }

  @override
  void dispose() {
    linkManager.destroy();
    globalState.isBackground.removeListener(_checkProfilesOnResume);
    _profileAutoUpdater.dispose();
    super.dispose();
  }
}

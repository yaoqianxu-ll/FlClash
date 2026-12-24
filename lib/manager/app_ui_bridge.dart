import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/glyph_tones.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

const _tooltipTheme = TooltipThemeData(
  waitDuration: Duration(milliseconds: 500),
);

PageTransitionsTheme buildPageTransitionsTheme({
  required bool predictiveBack,
  required bool isMobile,
}) {
  final pageTransitions = isMobile
      ? commonSharedXPageTransitions
      : commonDesktopFadePageTransitions;
  return PageTransitionsTheme(
    builders: <TargetPlatform, PageTransitionsBuilder>{
      TargetPlatform.android: predictiveBack
          ? const PredictiveBackPageTransitionsBuilder()
          : pageTransitions,
      TargetPlatform.windows: pageTransitions,
      TargetPlatform.linux: pageTransitions,
      TargetPlatform.macOS: pageTransitions,
      TargetPlatform.iOS: pageTransitions,
    },
  );
}

/// The kit's `Theme` paints the app; the pages that still build on
/// `material_ui` read the roles it hands back from the same seed.
class AppUiBridge extends ConsumerWidget {
  const AppUiBridge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = ref.watch(currentBrightnessProvider);
    final themeProps = ref.watch(themeSettingProvider);
    final colorScheme = ref.watch(genColorSchemeProvider(brightness));
    final size = MediaQuery.sizeOf(context);
    final pageTransitionsTheme = buildPageTransitionsTheme(
      predictiveBack: themeProps.predictiveBack,
      isMobile: getViewMode(size.width) == ViewMode.mobile,
    );
    // ignore: deprecated_member_use
    return prism.ViewScope(
      size: size,
      isMobile: getViewMode(size.width) == ViewMode.mobile,
      child: prism.ListLeadingStyle(
        toneOf: themeProps.filledPrefixIcons ? glyphToneOf : null,
        child: Theme(
          data: ThemeData(
            useMaterial3: true,
            pageTransitionsTheme: pageTransitionsTheme,
            colorScheme: colorScheme,
            tooltipTheme: _tooltipTheme,
          ).withAppShapes,
          child: ScaffoldMessenger(
            // ignore: deprecated_member_use
            child: MaterialUiCompatibilityBridge(
              child: Material(type: MaterialType.transparency, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

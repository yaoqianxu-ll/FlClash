import 'package:fl_clash/common/layout.dart';
import 'package:fl_clash/common/ui_localizations.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

/// The scopes a page drawn with the prism kit reads: its text measure, whether
/// the window is a phone, and the kit's own strings.
class PrismPageScope extends StatelessWidget {
  const PrismPageScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return prism.MeasureScope(
      measure: prism.Measure.of(
        context,
        MediaQuery.textScalerOf(context).scale(1).clamp(0.8, 1.4),
      ),
      child: prism.ViewScope(
        size: size,
        isMobile: getViewMode(size.width) == ViewMode.mobile,
        child: Localizations.override(
          context: context,
          delegates: const [AppUiLocalizations.delegate],
          child: child,
        ),
      ),
    );
  }
}

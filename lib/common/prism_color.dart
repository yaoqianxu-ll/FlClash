import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:prism_ui/prism_ui.dart' show ColorStyle, ColorSchemeExtension;

export 'package:prism_ui/prism_ui.dart' show ColorStyle;

/// The kit's own scheme type, named here so `part` files can talk about it
/// without importing the kit alongside `material_ui`.
typedef PrismColorScheme = prism.ColorScheme;

/// The scheme the prism_ui kit paints with, built from the seed and style the
/// theme settings carry.
PrismColorScheme prismColorSchemeOf({
  required Color seedColor,
  required Brightness brightness,
  required ColorStyle style,
  required bool pureBlack,
}) {
  return prism
      .seededColorScheme(
        seedColor: seedColor,
        brightness: brightness,
        style: style,
      )
      .toPureBlack(pureBlack);
}

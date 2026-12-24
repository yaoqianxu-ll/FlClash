import 'package:material_ui/material_ui.dart' as material;
import 'package:prism_ui/prism_ui.dart' as prism;

/// The theme setting is stored as `material_ui` spells it; the kit and the
/// screens built on it name the same three modes of their own.
material.ThemeMode toMaterialThemeMode(prism.ThemeMode mode) => switch (mode) {
  prism.ThemeMode.system => material.ThemeMode.system,
  prism.ThemeMode.light => material.ThemeMode.light,
  prism.ThemeMode.dark => material.ThemeMode.dark,
};

prism.ThemeMode toPrismThemeMode(material.ThemeMode mode) => switch (mode) {
  material.ThemeMode.system => prism.ThemeMode.system,
  material.ThemeMode.light => prism.ThemeMode.light,
  material.ThemeMode.dark => prism.ThemeMode.dark,
};

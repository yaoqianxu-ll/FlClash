import 'package:fl_clash/common/common.dart' hide BuildContextExtension;
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

/// The families the picker offers beside the app's own.
///
/// The upstream build asks the host for every family it resolves; the iOS
/// runner has no native channel for that yet, so this lists the faces the
/// Apple platforms ship and the two the app bundles.
const _builtInFamilies = [
  'JetBrainsMono',
  'Helvetica Neue',
  'Avenir Next',
  'Georgia',
  'Menlo',
  'PingFang SC',
  'Hiragino Sans',
];

class FontFamilyView extends ConsumerWidget {
  const FontFamilyView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = currentAppLocalizations;
    final selected = ref.watch(
      themeSettingProvider.select((state) => state.fontFamily),
    );
    void select(String? family) {
      ref
          .read(themeSettingProvider.notifier)
          .update((state) => state.copyWith(fontFamily: family));
    }

    Widget row(String? family, String label) {
      final isSelected = selected == family;
      return ListItem(
        title: Text(label),
        onTap: () => select(family),
        trailing: isSelected
            ? GlyphIcon(AppGlyphs.check, color: context.colorScheme.primary)
            : null,
      );
    }

    return Scaffold(
      title: appLocalizations.fontFamily,
      body: Builder(
        builder: (context) {
          final colorScheme = context.colorScheme;
          return ListView(
            padding: context.listInsets.page(top: context.appBarInset),
            children: [
              generateGroup([
                row(null, appLocalizations.defaultText),
                for (final family in _builtInFamilies)
                  row(family, family),
              ]),
              Padding(
                padding: const EdgeInsets.only(top: infoSectionContentGap),
                child: Text(
                  appLocalizations.installedFonts,
                  style: AppTextStyle.footnote.of(context).copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

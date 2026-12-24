import 'package:fl_clash/common/common.dart'
    hide
        AppShape,
        AppCorner,
        BuildContextExtension,
        ColorExtension,
        NumExt;
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

class OverlayNetworkLoginItem extends StatelessWidget {
  final String url;

  const OverlayNetworkLoginItem({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    return ListItem(
      leading: const GlyphIcon(AppGlyphs.account),
      title: Text(appLocalizations.needsLogin),
      subtitle: Text(url, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () {
        dialogs.openUrl(url);
      },
      trailing: TonalButton(
        label: appLocalizations.signIn,
        glyph: AppGlyphs.openExternal,
        onPressed: () {
          dialogs.openUrl(url);
        },
      ),
    );
  }
}

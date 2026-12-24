import 'package:fl_clash/common/common.dart'
    hide AppShape, AppCorner, ColorExtension;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart'
    show ActivityIndicator, AppTextStyle, Switch, Tooltip;

import 'card_shell.dart';
import 'layout.dart';
import 'middle_parts.dart';
import 'style.dart';

/// The dashboard's 内网 IP card: the LAN address this device answers on, and
/// the allow-lan switch with the port the core listens on.
class IntranetIpCard extends ConsumerWidget {
  const IntranetIpCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = currentAppLocalizations;
    final localIp = ref.watch(localIpProvider);
    final allowLan = ref.watch(
      patchClashConfigProvider.select((state) => state.allowLan),
    );
    final port = ref.watch(
      patchClashConfigProvider.select((state) => state.mixedPort),
    );
    final mobile = !DashboardDensityScope.of(context).isDesktop;
    final ip = localIp?.isNotEmpty == true ? localIp : null;
    final valueStyle = middleFigure(
      context,
      mobile ? AppTextStyle.title1 : AppTextStyle.title2,
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: mobile ? MainAxisSize.min : MainAxisSize.max,
      children: [
        if (localIp == null)
          const SizedBox(height: 24, child: ActivityIndicator(size: 18))
        else
          Tooltip(
            message: appLocalizations.copy,
            child: GestureDetector(
              onTap: ip == null ? null : () => copyText(context, ip),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  ip ?? appLocalizations.noNetwork,
                  maxLines: 1,
                  style: valueStyle,
                ),
              ),
            ),
          ),
        if (mobile) const SizedBox(height: 8) else const Spacer(),
        MiddleBlock(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 3, 6, 3),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      appLocalizations.allowLan,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.footnote.of(
                        context,
                        emphasized: true,
                      ),
                    ),
                    Text(
                      '${appLocalizations.port} $port',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardText.label(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Switch(
                value: allowLan,
                semanticLabel: appLocalizations.allowLan,
                onChanged: (value) => ref
                    .read(patchClashConfigProvider.notifier)
                    .update((state) => state.copyWith(allowLan: value)),
              ),
            ],
          ),
        ),
      ],
    );
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: mobile ? MainAxisSize.min : MainAxisSize.max,
        children: [
          MiddleCardHeader(
            glyph: AppGlyphs.devices,
            title: appLocalizations.intranetIP,
            trailing: [
              MiddleCardAction(
                glyph: AppGlyphs.copy,
                tooltip: appLocalizations.copy,
                onPressed: ip == null ? null : () => copyText(context, ip),
              ),
            ],
          ),
          SizedBox(height: mobile ? 8 : 4),
          if (mobile) content else Expanded(child: content),
        ],
      ),
    );
  }
}

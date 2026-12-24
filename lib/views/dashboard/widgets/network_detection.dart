import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../prism_cards.dart';
import 'dashboard_action_card.dart';

class NetworkDetection extends ConsumerWidget {
  const NetworkDetection({super.key});

  String _countryCodeToEmoji(String countryCode) {
    final String code = countryCode.toUpperCase();
    if (code.length != 2) {
      return countryCode;
    }
    final int firstLetter = code.codeUnitAt(0) - 0x41 + 0x1F1E6;
    final int secondLetter = code.codeUnitAt(1) - 0x41 + 0x1F1E6;
    return String.fromCharCode(firstLetter) + String.fromCharCode(secondLetter);
  }

  String _getIpText(String ip, bool isIpVisible) {
    if (isIpVisible) {
      return ip;
    }
    if (ip.contains('.')) {
      final parts = ip.split('.');
      if (parts.length == 4) {
        return '${parts[0]}.***.***.***';
      }
    } else if (ip.contains(':')) {
      final parts = ip.split(':');
      if (parts.length >= 2) {
        return '${parts[0]}:${parts[1]}:****:****:****:****:****:****';
      }
    }
    return '***.***.***.***';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = currentAppLocalizations;
    final networkDetection = ref.watch(networkDetectionProvider);
    final ipInfo = networkDetection.ipInfo;
    final isLoading = networkDetection.isLoading;
    final emojiTextStyle = AppTextStyle.title3
        .of(context)
        .copyWith(fontFamily: FontFamily.twEmoji.value, height: 1);
    final titleColor = context.colorScheme.onSurfaceVariant;
    return SizedBox(
      height: getWidgetHeight(1),
      child: DashboardActionCard(
        onPressed: isLoading != true
            ? () => ref.read(checkIpNumProvider.notifier).add()
            : null,
        onLongPress: () => copyText(context, ipInfo?.ip),
        leading: ipInfo != null
            ? SizedBox(
                width: 20,
                child: Text(
                  _countryCodeToEmoji(ipInfo.countryCode),
                  style: emojiTextStyle,
                ),
              )
            : GlyphIcon(AppGlyphs.locate, size: 20, color: titleColor),
        title: appLocalizations.networkDetection,
        actionGlyph: networkDetection.isIpVisible
            ? AppGlyphs.eye
            : AppGlyphs.eyeOff,
        actionTooltip: networkDetection.isIpVisible
            ? appLocalizations.hide
            : appLocalizations.show,
        onActionPressed: ipInfo != null
            ? ref.read(networkDetectionProvider.notifier).toggleIpVisibility
            : null,
        child: SizedBox(
          height: 24,
          child: FadeThroughBox(
            child: ipInfo != null
                ? Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TooltipText(
                      text: Text(
                        _getIpText(ipInfo.ip, networkDetection.isIpVisible),
                        style: dashboardCardValueOf(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                : isLoading == false && ipInfo == null
                ? Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      appLocalizations.timeout,
                      style: dashboardCardValueOf(
                        context,
                      ).copyWith(color: context.colorScheme.error),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  )
                : const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ActivityIndicator(size: 18),
                  ),
          ),
        ),
      ),
    );
  }
}

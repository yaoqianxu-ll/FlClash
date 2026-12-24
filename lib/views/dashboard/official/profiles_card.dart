import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart'
    hide AppShape, AppCorner, ColorExtension;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart'
    show ActivityIndicator, AppTextStyle, Tooltip;

import 'card_shell.dart';
import 'layout.dart';
import 'middle_parts.dart';
import 'style.dart';

/// The dashboard's 配置 card: the profile in use and, when its subscription
/// says so, how much traffic it has left and when it expires.
class ProfilesCard extends ConsumerWidget {
  const ProfilesCard({super.key});

  static const _soonDays = 7;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = currentAppLocalizations;
    final profile = ref.watch(currentProfileProvider);
    final updating =
        profile != null && ref.watch(isUpdatingProvider(profile.updatingKey));
    final mobile = !DashboardDensityScope.of(context).isDesktop;
    final subscription = profile?.type == ProfileType.url
        ? profile?.subscriptionInfo
        : null;
    final usage = _usageOf(subscription);
    final expiry = _expiryOf(subscription);
    void openProfiles() =>
        ref.read(currentPageLabelProvider.notifier).toProfiles();
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: mobile ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                profile?.realLabel ?? appLocalizations.addProfile,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: middleFigure(
                  context,
                  mobile ? AppTextStyle.title3 : AppTextStyle.headline,
                ),
              ),
            ),
            if (expiry != null) ...[
              const SizedBox(width: 8),
              Tooltip(
                message: expiry.at,
                child: Text(
                  expiry.text,
                  maxLines: 1,
                  style: expiry.warn
                      ? DashboardText.label(
                          context,
                          color: DashboardColors.of(context).warn,
                        )
                      : DashboardText.label(context),
                ),
              ),
            ],
          ],
        ),
        if (mobile) const SizedBox(height: 10) else const Spacer(),
        if (usage != null)
          _UsageMeter(usage: usage, gap: mobile ? 8 : 6)
        else
          Text(
            profile?.lastUpdateDate?.getLastUpdateTimeDesc(context) ??
                appLocalizations.unknown,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashboardText.label(context),
          ),
      ],
    );
    return DashboardCard(
      onTap: openProfiles,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: mobile ? MainAxisSize.min : MainAxisSize.max,
        children: [
          MiddleCardHeader(
            glyph: AppGlyphs.profiles,
            title: appLocalizations.profile,
            trailing: [
              if (profile != null && profile.type == ProfileType.url)
                updating
                    ? const SizedBox.square(
                        dimension: MiddleCardAction.size,
                        child: Center(child: ActivityIndicator(size: 14)),
                      )
                    : MiddleCardAction(
                        glyph: AppGlyphs.sync,
                        tooltip: appLocalizations.update,
                        onPressed: () => unawaited(
                          ref
                              .read(profilesActionProvider.notifier)
                              .updateProfile(profile, showLoading: true),
                        ),
                      ),
              MiddleCardAction(
                glyph: AppGlyphs.chevronForward,
                tooltip: appLocalizations.profile,
                onPressed: openProfiles,
              ),
            ],
          ),
          SizedBox(height: mobile ? 12 : 8),
          if (mobile) content else Expanded(child: content),
        ],
      ),
    );
  }
}

typedef _Usage = ({int used, int total, double share});

_Usage? _usageOf(SubscriptionInfo? info) {
  if (info == null || info.total <= 0) {
    return null;
  }
  final used = info.upload + info.download;
  return (
    used: used,
    total: info.total,
    share: (used / info.total).clamp(0.0, 1.0),
  );
}

({String text, String at, bool warn})? _expiryOf(SubscriptionInfo? info) {
  if (info == null) {
    return null;
  }
  if (info.expire <= 0) {
    return (
      text: currentAppLocalizations.infiniteTime,
      at: currentAppLocalizations.infiniteTime,
      warn: false,
    );
  }
  final date = DateTime.fromMillisecondsSinceEpoch(info.expire * 1000);
  final left = date.difference(DateTime.now());
  if (left.isNegative) {
    return (text: '已过期', at: date.show, warn: true);
  }
  final days = left.inDays;
  return (
    text: '剩余 $days 天',
    at: date.show,
    warn: days <= ProfilesCard._soonDays,
  );
}

class _UsageMeter extends StatelessWidget {
  const _UsageMeter({required this.usage, required this.gap});

  final _Usage usage;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final used = usage.share >= 0.9
        ? DashboardColors.of(context).warn
        : context.colorScheme.primary;
    final percent = middleFigure(context, AppTextStyle.footnote);
    final unit = DashboardText.unit(context, AppTextStyle.caption1);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${(usage.share * 100).round()}%',
                    style: percent,
                  ),
                  TextSpan(
                    text: ' ${currentAppLocalizations.usedTraffic}',
                    style: unit,
                  ),
                ],
              ),
              maxLines: 1,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${dashboardTraffic(usage.used)} / ${dashboardTraffic(usage.total)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: unit,
              ),
            ),
          ],
        ),
        SizedBox(height: gap),
        SizedBox(
          height: 12,
          child: CustomPaint(
            painter: _WavyProgressPainter(
              value: usage.share,
              active: used,
              track: DashboardColors.of(context).tone2,
            ),
          ),
        ),
      ],
    );
  }
}

/// The wavy linear usage indicator: a wave up to [value], a gap, then a flat
/// track ending in its stop dot.
class _WavyProgressPainter extends CustomPainter {
  const _WavyProgressPainter({
    required this.value,
    required this.active,
    required this.track,
  });

  static const _stroke = 4.0;
  static const _amplitude = 3.0;
  static const _wavelength = 12.0;
  static const _gap = 6.0;
  static const _stop = 4.0;

  final double value;
  final Color active;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2;
    const start = _stroke / 2;
    final end = size.width - _stroke / 2;
    final split = start + (end - start) * value;
    final paint = Paint()
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (value > 0) {
      final wave = Path()..moveTo(start, mid);
      for (var x = start; x <= split; x += 1) {
        wave.lineTo(
          x,
          mid + _amplitude * math.sin((x - start) / _wavelength * 2 * math.pi),
        );
      }
      canvas.drawPath(wave, paint..color = active);
    }
    final trackStart = value > 0 ? split + _gap + _stroke : start;
    if (trackStart < end - _stop - _gap) {
      canvas.drawLine(
        Offset(trackStart, mid),
        Offset(end - _stop - _gap, mid),
        paint..color = track,
      );
    }
    if (value < 1) {
      canvas.drawCircle(
        Offset(end - _stop / 2, mid),
        _stop / 2,
        Paint()..color = active,
      );
    }
  }

  @override
  bool shouldRepaint(_WavyProgressPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.active != active ||
      oldDelegate.track != track;
}

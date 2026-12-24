import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' hide commonDuration;
import 'package:prism_ui/shapes/shapes.dart';

import 'card_shell.dart';
import 'layout.dart';
import 'style.dart';

final _stampPath = MaterialShapes.cookie12Sided.toPath();

typedef _StatusMetrics = ({
  EdgeInsetsDirectional padding,
  double gap,
  double heroTop,
  double cellGap,
  double badgeSize,
  double buttonSize,
  double buttonSlot,
  double buttonEnd,
  AppTextStyle ip,
});

_StatusMetrics _metricsOf(DashboardDensity density) => switch (density) {
  DashboardDensity.standard => (
    padding: const EdgeInsetsDirectional.fromSTEB(22, 20, 0, 20),
    gap: 12,
    heroTop: 10,
    cellGap: 28,
    badgeSize: 48,
    buttonSize: 104,
    buttonSlot: 120,
    buttonEnd: 22,
    ip: AppTextStyle.title1,
  ),
  DashboardDensity.compact => (
    padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 0, 16),
    gap: 12,
    heroTop: 8,
    cellGap: 22,
    badgeSize: 40,
    buttonSize: 84,
    buttonSlot: 100,
    buttonEnd: 20,
    ip: AppTextStyle.title2,
  ),
  DashboardDensity.mobile => (
    padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 0, 18),
    gap: 10,
    heroTop: 12,
    cellGap: 24,
    badgeSize: 48,
    buttonSize: 88,
    buttonSlot: 88,
    buttonEnd: 16,
    ip: AppTextStyle.title2,
  ),
};

String _maskIp(String ip, bool visible) {
  if (visible) {
    return ip;
  }
  if (ip.contains('.')) {
    final parts = ip.split('.');
    if (parts.length == 4) {
      return '${parts[0]}.***.***.${parts[3]}';
    }
  }
  return '***.***.***.***';
}

String _countryCodeToEmoji(String countryCode) {
  final code = countryCode.toUpperCase();
  if (code.length != 2) {
    return countryCode;
  }
  final first = code.codeUnitAt(0) - 0x41 + 0x1F1E6;
  final second = code.codeUnitAt(1) - 0x41 + 0x1F1E6;
  return String.fromCharCode(first) + String.fromCharCode(second);
}

/// The desktop dashboard's first card: whether the tunnel runs, the exit
/// address when detection found one, and the start/stop stamp.
///
/// The exit's quality tags and organization need an exit probe this fork does
/// not run, so they read as absent instead of showing made up values.
class StatusCard extends ConsumerWidget {
  const StatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final density = DashboardDensityScope.of(context);
    final metrics = _metricsOf(density);
    final running = ref.watch(isStartProvider);
    final suspended = running && ref.watch(suspendProvider);
    final detection = ref.watch(networkDetectionProvider);
    final info = detection.ipInfo;
    final ipText = info == null ? '—' : _maskIp(info.ip, detection.isIpVisible);
    return DashboardCard(
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: metrics.padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StatusHeader(running: running, suspended: suspended),
                  SizedBox(height: metrics.heroTop),
                  Row(
                    spacing: metrics.gap,
                    children: [
                      _FlagBadge(
                        countryCode: info?.countryCode,
                        size: metrics.badgeSize,
                      ),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            ipText,
                            maxLines: 1,
                            style: DashboardText.figure(context, metrics.ip),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    spacing: metrics.cellGap,
                    children: [
                      _Cell(
                        label: '运行时长',
                        child: Text(
                          getTimeText(ref.watch(runTimeProvider)),
                          maxLines: 1,
                          style: _cellValueStyle(context),
                        ),
                      ),
                      Flexible(
                        child: _Cell(
                          label: '组织',
                          child: Text(
                            '—',
                            maxLines: 1,
                            style: _cellValueStyle(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: metrics.gap,
              end: metrics.buttonEnd,
            ),
            child: SizedBox(
              width: metrics.buttonSlot,
              child: Center(
                child: _StampButton(
                  size: metrics.buttonSize,
                  running: running,
                  suspended: suspended,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

TextStyle _cellValueStyle(BuildContext context) =>
    AppTextStyle.subheadline.of(context, emphasized: true).toTabular;

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.running, required this.suspended});

  final bool running;
  final bool suspended;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    final (label, tone) = suspended
        ? (appLocalizations.suspended, _ChipTone.warn)
        : running
        ? ('运行中', _ChipTone.ok)
        : (appLocalizations.stopped, _ChipTone.idle);
    return Row(
      spacing: 8,
      children: [
        GlyphIcon(
          AppGlyphs.status,
          size: 18,
          color: context.colorScheme.onSurfaceVariant,
        ),
        Flexible(
          child: Text(
            appLocalizations.status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashboardText.cardTitle(context),
          ),
        ),
        _Chip(label: label, tone: tone, dot: running),
      ],
    );
  }
}

enum _ChipTone { idle, ok, warn }

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    this.tone = _ChipTone.idle,
    this.dot = false,
  });

  final String label;
  final _ChipTone tone;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final (background, foreground) = switch (tone) {
      _ChipTone.idle => (colors.tone, colorScheme.onSurfaceVariant),
      _ChipTone.ok => (colors.okFill, colors.onOkFill),
      _ChipTone.warn => (colors.warnFill, colors.onWarnFill),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: ShapeDecoration(color: background, shape: AppShape.full),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          if (dot)
            DecoratedBox(
              decoration: ShapeDecoration(
                color: foreground,
                shape: AppShape.circle,
              ),
              child: const SizedBox.square(dimension: 6),
            ),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .toTabular
                  .copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

class _FlagBadge extends StatelessWidget {
  const _FlagBadge({required this.countryCode, required this.size});

  final String? countryCode;
  final double size;

  @override
  Widget build(BuildContext context) {
    final code = countryCode;
    final emoji = code == null || code.isEmpty
        ? null
        : _countryCodeToEmoji(code);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: DashboardColors.of(context).tone,
        shape: AppShape.circle,
      ),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: emoji == null
              ? GlyphIcon(
                  AppGlyphs.locate,
                  size: size * 0.45,
                  color: context.colorScheme.onSurfaceVariant,
                )
              : Text(
                  emoji,
                  maxLines: 1,
                  style: AppTextStyle.title2
                      .of(context)
                      .copyWith(
                        fontFamily: FontFamily.twEmoji.value,
                        height: 1,
                      ),
                ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DashboardText.label(context),
        ),
        const SizedBox(height: 2),
        child,
      ],
    );
  }
}

/// The card's start/stop stamp: the classic style's lobed cookie, tinted past
/// the card while the tunnel runs.
class _StampButton extends ConsumerWidget {
  const _StampButton({
    required this.size,
    required this.running,
    required this.suspended,
  });

  final double size;
  final bool running;
  final bool suspended;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = currentAppLocalizations;
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final label = suspended
        ? appLocalizations.suspended
        : running
        ? appLocalizations.stop
        : appLocalizations.start;
    final ink = running ? colorScheme.onPrimary : colorScheme.onSurfaceVariant;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: PressRegion(
          onTap: () => ref.read(commonActionProvider.notifier).toggleRunning(),
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (running)
                CustomPaint(
                  size: Size.square(size * 1.28),
                  painter: _ShapePainter(
                    path: _stampPath,
                    color: colorScheme.primary.withValues(alpha: 0.1),
                  ),
                ),
              CustomPaint(
                size: Size.square(size),
                painter: _ShapePainter(
                  path: _stampPath,
                  color: running ? colorScheme.primary : colors.tone,
                ),
                child: SizedBox.square(
                  dimension: size,
                  child: Center(
                    child: GlyphIcon(
                      running ? AppGlyphs.power : AppGlyphs.playPause(0),
                      size: size * 0.34,
                      color: ink,
                      fill: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paints a [RoundedPolygon] path laid out in the unit square.
class _ShapePainter extends CustomPainter {
  const _ShapePainter({required this.path, required this.color});

  final Path path;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width, size.height)
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..isAntiAlias = true,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ShapePainter oldDelegate) =>
      oldDelegate.path != path || oldDelegate.color != color;
}

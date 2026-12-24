import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' hide commonDuration;
import 'package:prism_ui/shapes/shapes.dart';

import 'card_shell.dart';
import 'layout.dart';
import 'style.dart';

final _cookieShape = MaterialShapes.cookie6Sided.toPath();
final _circleShape = MaterialShapes.circle.toPath();

enum TakeoverSwitch { systemProxy, tun }

class NetworkTakeoverTile extends ConsumerWidget {
  const NetworkTakeoverTile(this.kind, {super.key});

  final TakeoverSwitch kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = currentAppLocalizations;
    final density = DashboardDensityScope.of(context);
    final compact = density.isCompact;
    final systemProxy = kind == TakeoverSwitch.systemProxy;
    final title = systemProxy
        ? appLocalizations.systemProxy
        : appLocalizations.tun;
    final glyph = systemProxy ? AppGlyphs.shuffle : AppGlyphs.vpn;
    final value = systemProxy
        ? ref.watch(networkSettingProvider.select((state) => state.systemProxy))
        : ref.watch(
            patchClashConfigProvider.select((state) => state.tun.enable),
          );
    void change(bool next) {
      if (systemProxy) {
        ref
            .read(networkSettingProvider.notifier)
            .update((state) => state.copyWith(systemProxy: next));
        return;
      }
      ref
          .read(patchClashConfigProvider.notifier)
          .update((state) => state.copyWith.tun(enable: next));
    }

    return DashboardCard(
      padding: EdgeInsets.zero,
      onTap: () => change(!value),
      child: Padding(
        padding: compact
            ? const EdgeInsetsDirectional.fromSTEB(10, 0, 12, 0)
            : const EdgeInsetsDirectional.fromSTEB(12, 0, 16, 0),
        child: Row(
          spacing: 12,
          children: [
            _IconBadge(glyph: glyph, value: value, size: compact ? 36 : 40),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashboardText.rowTitle(context),
                  ),
                  if (!compact)
                    Text(
                      value
                          ? appLocalizations.enabledText
                          : appLocalizations.disabledText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardText.label(context),
                    ),
                ],
              ),
            ),
            _TrackSwitch(value: value, semanticLabel: title, onChanged: change),
          ],
        ),
      ),
    );
  }
}

/// A switch laid out past its track, which would otherwise set the row's
/// height.
class _TrackSwitch extends StatelessWidget {
  const _TrackSwitch({
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: Switch.trackWidth,
      height: Switch.trackHeight,
      child: OverflowBox(
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: Switch(
          value: value,
          onChanged: onChanged,
          semanticLabel: semanticLabel,
        ),
      ),
    );
  }
}

/// The row's icon: the six-lobed cookie filled primary while the setting is
/// on, a muted disc while it is off.
class _IconBadge extends StatelessWidget {
  const _IconBadge({
    required this.glyph,
    required this.value,
    required this.size,
  });

  final Glyph glyph;
  final bool value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _ShapePainter(
        path: value ? _cookieShape : _circleShape,
        color: value ? colorScheme.primary : DashboardColors.of(context).tone,
      ),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: GlyphIcon(
            glyph,
            size: size * 0.5,
            color: value ? colorScheme.onPrimary : colorScheme.onSurfaceVariant,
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

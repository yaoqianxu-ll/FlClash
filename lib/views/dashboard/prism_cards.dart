import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/card.dart' show CardPressOverride;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

const EdgeInsets dashboardCardPadding = EdgeInsets.symmetric(
  horizontal: 16,
  vertical: 12,
);

/// The glyph a card's action shows.
const dashboardCardActionGlyphSize = 18.0;

/// The least tap target a card's action stands in.
const dashboardCardActionTapTarget = 48.0;

/// The height of the header line a card's action stands on.
const dashboardCardActionLineHeight = 20.0;

/// The room a header row leaves at its end for a card action.
const dashboardCardActionRoom =
    dashboardCardActionTapTarget -
    (dashboardCardActionTapTarget - dashboardCardActionGlyphSize) / 2;

/// How far a card action's tap target stands past the row's end, so the
/// glyph's ink lands on the card's content inset.
const dashboardCardActionOverhang =
    -(dashboardCardActionTapTarget - dashboardCardActionGlyphSize) / 2;

TextStyle dashboardCardTitleOf(BuildContext context) => AppTextStyle.footnote
    .of(context, emphasized: true)
    .copyWith(color: context.colorScheme.onSurfaceVariant);

TextStyle dashboardCardValueOf(BuildContext context) =>
    AppTextStyle.subheadline.of(context, emphasized: true);

TextStyle dashboardCardNoteOf(BuildContext context) => AppTextStyle.caption1
    .of(context)
    .copyWith(color: context.colorScheme.onSurfaceVariant);

class DashboardCard extends StatelessWidget {
  const DashboardCard({
    super.key,
    this.onPressed,
    this.onLongPress,
    this.padding,
    this.radius,
    required this.child,
  });

  final void Function()? onPressed;
  final void Function()? onLongPress;
  final EdgeInsets? padding;
  final double? radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pressOverride = CardPressOverride.maybeOf(context);
    final pressed = pressOverride?.onPressed ?? onPressed;
    final card = Card(
      onPressed: pressed,
      inert: pressed == null,
      padding: padding ?? dashboardCardPadding,
      radius: radius ?? AppCorner.xl,
      child: child,
    );
    final onLongPress = this.onLongPress;
    final pressable = onLongPress == null
        ? card
        : GestureDetector(onLongPress: onLongPress, child: card);
    final focusNode = pressOverride?.focusNode;
    if (focusNode == null) {
      return pressable;
    }
    return Actions(
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => pressed?.call(),
        ),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: (_) => pressed?.call(),
        ),
      },
      child: Focus(
        focusNode: focusNode,
        child: ExcludeFocus(child: pressable),
      ),
    );
  }
}

/// A card header's action. It stands over the row's end, its room reserved,
/// so a 48 tap target never grows the header line it sits on.
class DashboardCardAction extends StatelessWidget {
  const DashboardCardAction({
    super.key,
    required this.glyph,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  final Glyph glyph;
  final String? tooltip;
  final void Function()? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colorScheme.onSurfaceVariant;
    return SizedBox(
      width: dashboardCardActionRoom,
      height: dashboardCardActionLineHeight,
      child: SizedBox.shrink(
        child: Stack(
          alignment: AlignmentDirectional.center,
          clipBehavior: Clip.none,
          children: [
            PositionedDirectional(
              end: dashboardCardActionOverhang,
              child: IconButton(
                tooltip: tooltip,
                onPressed: onPressed,
                style: ButtonStyle.from(
                  foregroundColor: color,
                  tapTargetSize: TapTargetSize.padded,
                ),
                icon: GlyphIcon(
                  glyph,
                  size: dashboardCardActionGlyphSize,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardCardHeader extends StatelessWidget {
  const DashboardCardHeader({
    super.key,
    required this.title,
    this.glyph,
    this.actions = const [],
    this.trailing,
  });

  final String title;
  final Glyph? glyph;
  final List<IconButtonData> actions;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final color = context.colorScheme.onSurfaceVariant;
    return Row(
      children: [
        if (glyph != null) ...[
          GlyphIcon(glyph!, size: 20, color: context.colorScheme.primary),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: TooltipText(
            text: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: dashboardCardTitleOf(context),
            ),
          ),
        ),
        ?trailing,
        for (final action in actions)
          DashboardCardAction(
            glyph: action.resolveGlyph(),
            tooltip: action.tooltip,
            onPressed: action.onPressed,
            color: color,
          ),
      ],
    );
  }
}

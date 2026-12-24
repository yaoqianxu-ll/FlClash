import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../prism_cards.dart';

class DashboardActionCard extends StatelessWidget {
  const DashboardActionCard({
    super.key,
    required this.leading,
    required this.title,
    required this.actionGlyph,
    required this.actionTooltip,
    required this.onActionPressed,
    this.onPressed,
    this.onLongPress,
    this.expandChild = false,
    required this.child,
  });

  final Widget leading;
  final String title;
  final Glyph actionGlyph;
  final String actionTooltip;
  final void Function()? onActionPressed;
  final void Function()? onPressed;
  final void Function()? onLongPress;
  final bool expandChild;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = context.colorScheme.onSurfaceVariant;
    return DashboardCard(
      onPressed: onPressed,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: expandChild
            ? MainAxisAlignment.start
            : MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
              const SizedBox(width: 8),
              Expanded(
                child: TooltipText(
                  text: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: dashboardCardTitleOf(context),
                  ),
                ),
              ),
              DashboardCardAction(
                glyph: actionGlyph,
                tooltip: actionTooltip,
                onPressed: onActionPressed,
                color: color,
              ),
            ],
          ),
          if (expandChild)
            Expanded(child: child)
          else
            Flexible(child: child),
        ],
      ),
    );
  }
}

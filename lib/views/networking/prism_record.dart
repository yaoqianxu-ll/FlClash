import 'package:fl_clash/common/context.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' hide BuildContextExtension;
import 'package:prism_ui/prism_ui.dart' as prism show BuildContextExtension;

/// Reports a failed action on a prism page. Material's ScaffoldMessenger has
/// no scaffold to present to under a prism page, so the message goes through
/// the status manager the app mounts above every page instead.
void prismShowError(BuildContext context, String message) {
  BuildContextExtension(
    context,
  ).showNotifier(message, level: MessageLevel.error);
}

class PrismRecordText {
  const PrismRecordText._();

  static TextStyle titleOf(BuildContext context) => AppTextStyle.subheadline
      .of(context, emphasized: true)
      .copyWith(color: prism.BuildContextExtension(context).colorScheme.onSurface);

  static TextStyle primaryOf(BuildContext context) =>
      AppTextStyle.subheadline.of(context).copyWith(
        color: prism.BuildContextExtension(context).colorScheme.onSurface,
      );

  static TextStyle secondaryOf(BuildContext context) =>
      AppTextStyle.footnote.of(context).copyWith(
        color: prism
            .BuildContextExtension(context)
            .colorScheme
            .onSurfaceVariant,
      );
}

class PrismRecordTime extends StatelessWidget {
  const PrismRecordTime(this.dateTime, {super.key});

  final String dateTime;

  @override
  Widget build(BuildContext context) {
    final split = dateTime.lastIndexOf(' ');
    final style = PrismRecordText.secondaryOf(context);
    return Text.rich(
      TextSpan(
        children: [
          if (split > 0)
            TextSpan(
              text: dateTime.substring(0, split + 1),
              style: TextStyle(
                color: prism.BuildContextExtension(context).colorScheme.outline,
              ),
            ),
          TextSpan(text: split > 0 ? dateTime.substring(split + 1) : dateTime),
        ],
      ),
      maxLines: 1,
      style: style,
    );
  }
}

class PrismRecordTag extends StatelessWidget {
  const PrismRecordTag({
    super.key,
    required this.label,
    this.tone = RecordTone.neutral,
    this.onPressed,
  });

  final String label;
  final RecordTone tone;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = prism.BuildContextExtension(context).colorScheme;
    final container = switch (tone) {
      RecordTone.muted => colors.surfaceContainerHigh,
      RecordTone.warning => colors.tertiaryContainer,
      RecordTone.error => colors.errorContainer,
      RecordTone.neutral => colors.surfaceContainerHigh,
    };
    final foreground = switch (tone) {
      RecordTone.muted => colors.outline,
      RecordTone.warning => colors.onTertiaryContainer,
      RecordTone.error => colors.onErrorContainer,
      RecordTone.neutral => colors.onSurfaceVariant,
    };
    return TonalChip(
      label: label,
      color: container,
      foregroundColor: foreground,
      onPressed: onPressed,
    );
  }
}

class PrismRecordHeader extends StatelessWidget {
  const PrismRecordHeader({super.key, required this.children, this.trailing});

  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    return DefaultTextStyle.merge(
      style: PrismRecordText.secondaryOf(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: children,
            ),
          ),
          if (trailing != null) const SizedBox(width: 12),
          ?trailing,
        ],
      ),
    );
  }
}

class PrismRecordRow extends StatelessWidget {
  const PrismRecordRow({
    super.key,
    required this.header,
    required this.body,
    this.leading,
    this.trailing,
    this.tone = RecordTone.neutral,
    this.onTap,
  });

  final Widget? leading;
  final Widget header;
  final Widget body;
  final Widget? trailing;
  final RecordTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = prism.BuildContextExtension(context).colorScheme;
    final accent = switch (tone) {
      RecordTone.warning => colors.tertiary,
      RecordTone.error => colors.error,
      RecordTone.muted || RecordTone.neutral => null,
    };
    final tint = switch (tone) {
      RecordTone.warning => colors.tertiaryContainer.withValues(alpha: 0.18),
      RecordTone.error => colors.errorContainer.withValues(alpha: 0.18),
      RecordTone.muted || RecordTone.neutral => null,
    };
    Widget row = ListItem(
      leading: leading,
      alignment: ListRowAlignment.top,
      minTileHeight: 0,
      minVerticalPadding: 10,
      title: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 4),
          body,
        ],
      ),
      trailing: trailing,
      onTap: onTap,
    );
    if (accent != null) {
      row = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: accent, width: 3)),
        ),
        child: row,
      );
    }
    if (tint != null) {
      row = ColoredBox(color: tint, child: row);
    }
    return row;
  }
}

import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' hide commonDuration;

import '../prism_cards.dart';

Glyph outboundModeGlyphOf(Mode mode) => switch (mode) {
  Mode.rule => AppGlyphs.rules,
  Mode.global => AppGlyphs.proxies,
  Mode.direct => AppGlyphs.target,
};

void _changeMode(Mode mode, WidgetRef ref) {
  if (ref.read(patchClashConfigProvider).mode == mode) {
    return;
  }
  ref.read(setupActionProvider.notifier).changeMode(mode);
}

class OutboundMode extends ConsumerWidget {
  const OutboundMode({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = currentAppLocalizations;
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    return SizedBox(
      height: getWidgetHeight(2),
      child: DashboardCard(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: DashboardCardHeader(
                glyph: AppGlyphs.split,
                title: appLocalizations.outboundMode,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in Mode.values)
                    Expanded(
                      child: ListItem<void>(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        leading: GlyphIcon(
                          outboundModeGlyphOf(item),
                          size: 20,
                          color: item == mode
                              ? context.colorScheme.primary
                              : context.colorScheme.onSurfaceVariant,
                        ),
                        title: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.subheadline.of(
                            context,
                            emphasized: item == mode,
                          ),
                        ),
                        trailing: item == mode
                            ? GlyphIcon(
                                AppGlyphs.check,
                                size: 18,
                                color: context.colorScheme.primary,
                              )
                            : null,
                        onTap: () => _changeMode(item, ref),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OutboundModeV2 extends ConsumerWidget {
  const OutboundModeV2({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = currentAppLocalizations;
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    final tone = SurfaceLevel.block.colorOf(context.colorScheme);
    final style = AppTextStyle.footnote.of(context, emphasized: true);
    return SizedBox(
      height: getWidgetHeight(1),
      child: DashboardCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          spacing: 12,
          children: [
            GlyphIcon(
              AppGlyphs.split,
              size: 18,
              color: context.colorScheme.onSurfaceVariant,
            ),
            Flexible(
              child: TooltipText(
                text: Text(
                  appLocalizations.outboundMode,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashboardCardTitleOf(context),
                ),
              ),
            ),
            Expanded(
              child: ConnectedButtonGroup(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, item) in Mode.values.indexed)
                    Expanded(
                      child: ConnectedButton(
                        selected: item == mode,
                        first: index == 0,
                        last: index == Mode.values.length - 1,
                        outer: AppCorner.lg - 8,
                        inner: 8,
                        background: tone,
                        semanticLabel: item.label,
                        onTap: () => _changeMode(item, ref),
                        builder: (foreground) => Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 6,
                          children: [
                            GlyphIcon(
                              outboundModeGlyphOf(item),
                              size: 16,
                              color: foreground,
                            ),
                            Flexible(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: style.copyWith(color: foreground),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

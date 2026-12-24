import 'package:fl_clash/common/common.dart' hide AppCorner, AppShape;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/text.dart' show EmojiText;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart'
    show AppShape, AppTextStyle, PressSurface, PrismListView;

import 'card_shell.dart';
import 'layout.dart';
import 'style.dart';

const _headerHeight = 24.0;
const _listGap = 6.0;
const _tileCorner = 10.0;
const _rowInset = 10.0;
const _tileScale = 0.56;

double _rowHeightOf(DashboardDensity density) => density.isCompact ? 44 : 50;

String _initialOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '?';
  return String.fromCharCode(trimmed.runes.first).toUpperCase();
}

/// The decoder's groups, each with the node it currently selects, as rows of
/// soft-filled tiles; a tap opens the proxies page on that group.
class ProxyGroupsCard extends ConsumerWidget {
  const ProxyGroupsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final density = DashboardDensityScope.of(context);
    final scale = DashboardDensityScope.scaleOf(context);
    final padding = dashboardCardPadding(density);
    final groups = ref.watch(currentGroupsStateProvider).value;
    return DashboardCard(
      padding: padding.copyWith(bottom: 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(
            context,
            ref,
            count: groups.length,
            height: _headerHeight * scale,
          ),
          const SizedBox(height: 12),
          Expanded(
            child: groups.isEmpty
                ? ClipRect(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: padding.bottom),
                        child: Text(
                          context.appLocalizations.proxyGroupEmpty,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DashboardText.label(context),
                        ),
                      ),
                    ),
                  )
                : ClipRect(
                    child: PrismListView(
                      padding: EdgeInsets.only(bottom: padding.bottom),
                      itemExtent: _rowHeightOf(density) * scale,
                      gap: _listGap,
                      itemCount: groups.length,
                      itemBuilder: (_, index) {
                        final group = groups[index];
                        return _GroupRow(
                          group: group,
                          height: _rowHeightOf(density) * scale,
                          onTap: () => _openProxies(ref, group.name),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _header(
    BuildContext context,
    WidgetRef ref, {
    required int count,
    required double height,
  }) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final muted = colorScheme.onSurfaceVariant;
    return SizedBox(
      height: height,
      child: Row(
        children: [
          GlyphIcon(AppGlyphs.nodeGroup, size: 16, color: muted),
          const SizedBox(width: 6),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    appLocalizations.proxyGroup,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashboardText.cardTitle(context),
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: 8),
                  _CountBadge(count: count),
                ],
              ],
            ),
          ),
          if (count > 0)
            Semantics(
              button: true,
              label: appLocalizations.proxies,
              child: PressSurface(
                fill: const Color(0x00000000),
                shape: AppShape.full,
                onPressed: () => _openProxies(ref, null),
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: Center(
                    child: GlyphIcon(
                      AppGlyphs.chevronForward,
                      size: 16,
                      color: muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

void _openProxies(WidgetRef ref, String? groupName) {
  if (groupName != null) {
    ref.read(queryProvider(QueryTag.proxies).notifier).value = '';
    ref.read(proxyFocusProvider.notifier).value = (
      groupName: groupName,
      proxyName: null,
    );
    final actions = ref.read(proxiesActionProvider.notifier);
    actions.updateCurrentGroupName(groupName);
    actions.updateCurrentUnfoldSet({...ref.read(unfoldSetProvider), groupName});
  }
  ref.read(currentPageLabelProvider.notifier).toPage(PageLabel.proxies);
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: ShapeDecoration(
        color: DashboardColors.of(context).tone,
        shape: AppShape.full,
      ),
      child: Text(
        dashboardCount(count),
        maxLines: 1,
        style: AppTextStyle.caption1
            .of(context, emphasized: true)
            .copyWith(color: colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _GroupRow extends ConsumerWidget {
  const _GroupRow({
    required this.group,
    required this.height,
    required this.onTap,
  });

  final Group group;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = DashboardColors.of(context);
    final selected = ref.watch(selectedProxyNameProvider(group.name)) ?? '';
    final tile = height * _tileScale;
    return PressSurface(
      fill: colors.tone,
      shape: AppShape.all(DashboardCorner.block),
      onPressed: onTap,
      childFills: true,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _rowInset),
          child: Row(
            spacing: 10,
            children: [
              Container(
                width: tile,
                height: tile,
                decoration: ShapeDecoration(
                  color: colors.tone2,
                  shape: AppShape.all(_tileCorner),
                ),
                child: Center(
                  child: Text(
                    _initialOf(group.name),
                    maxLines: 1,
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: context.colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EmojiText(
                      group.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardText.rowTitle(context),
                    ),
                    EmojiText(
                      selected.isEmpty ? '—' : selected,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardText.label(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

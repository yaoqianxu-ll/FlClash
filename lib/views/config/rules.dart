import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/features.dart';
import 'package:fl_clash/models/clash_config.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' hide BuildContextExtension;

class AddedRulesView extends ConsumerStatefulWidget {
  const AddedRulesView({super.key});

  @override
  ConsumerState<AddedRulesView> createState() => _AddedRulesViewState();
}

class _AddedRulesViewState extends ConsumerState<AddedRulesView> {
  final _key = uniqueId;

  Future<void> _handleAddOrUpdate([Rule? rule]) async {
    final res = await dialogs.showCommonDialog<Rule>(
      child: AddOrEditRuleDialog(rule: rule),
    );
    if (res == null) {
      return;
    }
    ref.read(globalRulesProvider.notifier).put(res);
  }

  void _handleSelected(int ruleId) {
    ref.read(itemsProvider(_key).notifier).update((selectedRules) {
      final newSelectedRules = Set<int>.from(selectedRules)
        ..addOrRemove(ruleId);
      return newSelectedRules;
    });
  }

  void _handleSelectAll() {
    final ids =
        ref.read(globalRulesProvider).value?.map((item) => item.id).toSet() ??
        {};
    ref.read(itemsProvider(_key).notifier).update((selected) {
      return selected.containsAll(ids) ? {} : ids;
    });
  }

  Future<void> _handleDelete() async {
    final appLocalizations = context.appLocalizations;
    final res = await dialogs.showMessage(
      title: appLocalizations.tip,
      message: TextSpan(
        text: appLocalizations.deleteMultipTip(appLocalizations.rule),
      ),
    );
    if (res != true) {
      return;
    }
    final selectedRules = ref.read(itemsProvider(_key));
    ref.read(globalRulesProvider.notifier).delAll(selectedRules.cast<int>());
    ref.read(itemsProvider(_key).notifier).value = {};
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final rules = ref.watch(globalRulesProvider).value ?? [];
    final selectedRules = ref.watch(itemsProvider(_key));
    return PrismPageScope(
      child: PopGuard(
        onPop: (_) {
          if (selectedRules.isNotEmpty) {
            ref.read(itemsProvider(_key).notifier).value = {};
            return false;
          }
          Navigator.of(context).pop();
          return false;
        },

        child: Scaffold(
          title: appLocalizations.addedRules,
          actions: [
            IconButton(
              tooltip: appLocalizations.add,
              onPressed: selectedRules.isEmpty ? _handleAddOrUpdate : null,
              icon: const GlyphIcon(AppGlyphs.addCircle),
            ),
          ],
          selectionActions: selectedRules.isNotEmpty
              ? [
                  IconButtonData(
                    glyph: AppGlyphs.delete,
                    tooltip: appLocalizations.delete,
                    onPressed: _handleDelete,
                  ),
                  IconButtonData(
                    glyph: AppGlyphs.selectAll,
                    tooltip: appLocalizations.selectAll,
                    onPressed: _handleSelectAll,
                  ),
                ]
              : const [],
          body: Builder(
            builder: (context) => NullStatusSwitcher(
              isEmpty: rules.isEmpty,
              nullStatus: NullStatus(
                label: appLocalizations.nullTip(appLocalizations.rule),
                illustration: Illustration.search,
              ),
              child: PrismReorderableListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  (FloatingBarScope.of(context) ?? 0) + appBarContentGap,
                  16,
                  16 + MediaQuery.viewPaddingOf(context).bottom,
                ),
                itemBuilder: (context, index) {
                  final rule = rules[index];
                  final position = ItemPosition.get(index, rules.length);
                  return ReorderDragStartListener(
                    key: ObjectKey(rule),
                    index: index,
                    child: ItemPositionProvider(
                      position: position,
                      child: RuleItem(
                        hasMatch: true,
                        isEditing: selectedRules.isNotEmpty,
                        rule: rule,
                        isSelected: selectedRules.contains(rule.id),
                        onSelected: () {
                          _handleSelected(rule.id);
                        },
                        onEdit: (Rule rule) {
                          _handleAddOrUpdate(rule);
                        },
                      ),
                    ),
                  );
                },
                proxyDecorator: (child, index, animation) {
                  final rule = rules[index];
                  final position = ItemPosition.get(index, rules.length);
                  return commonProxyDecorator(
                    ItemPositionProvider(
                      position: position,
                      child: RuleItem(
                        hasMatch: true,
                        isEditing: selectedRules.isNotEmpty,
                        rule: rule,
                        isSelected: selectedRules.contains(rule.id),
                        onSelected: () {
                          _handleSelected(rule.id);
                        },
                        onEdit: (Rule rule) {
                          _handleAddOrUpdate(rule);
                        },
                      ),
                    ),
                    index,
                    animation,
                  );
                },
                itemExtent: ruleItemHeight,
                itemCount: rules.length,
                onReorderItem: ref.read(globalRulesProvider.notifier).order,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

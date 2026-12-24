import 'package:fl_clash/common/added_rule_match.dart';
import 'package:fl_clash/common/common.dart'
    hide
        AppShape,
        AppCorner,
        BuildContextExtension,
        ColorExtension,
        NumExt,
        commonDuration;
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart'
    hide IconButtonData, AppBarSearchState;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:fl_clash/ui/null_status_illustration.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:fl_clash/views/config/rules.dart';
import 'package:fl_clash/views/networking/prism_record.dart';
import 'package:fl_clash/views/profiles/overwrite/overwrite.dart';
import 'package:fl_clash/widgets/active_polling.dart';
import 'package:fl_clash/widgets/inherited.dart';
import 'package:fl_clash/widgets/loading.dart';
import 'package:fl_clash/widgets/scroll.dart';
import 'package:fl_clash/widgets/sheet.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart'
    hide
        BaseNavigator,
        BottomInsetScope,
        FloatingScrollbar,
        NextClampingScrollPhysics,
        ScrollToEndBox,
        showExtend;
import 'package:super_sliver_list/super_sliver_list.dart';

import 'proxy_chain.dart';
import 'query.dart';

class RulesView extends ConsumerStatefulWidget {
  const RulesView({super.key});

  @override
  ConsumerState<RulesView> createState() => _RulesViewState();
}

class _RulesViewState extends ConsumerState<RulesView>
    with WidgetsBindingObserver, ActivePollingMixin<RulesView> {
  final _scrollController = ScrollController();
  final _pendingRules = <int, CoreRule>{};
  final _mutationScheduler = SerialTaskScheduler();
  List<CoreRule>? _rules;
  Object? _operation;
  Object? _refreshOperation;
  String? _error;
  Object _providerSession = Object();
  String _query = '';
  bool _useRegex = false;

  CoreController get _core => ref.read(coreHandlerProvider);

  bool get _connected => ref.read(coreStatusProvider) == CoreStatus.connected;

  @override
  Duration get pollInterval => const Duration(seconds: 1);

  @override
  bool get canPoll => super.canPoll && _connected;

  @override
  void initState() {
    super.initState();
    ref.listenManual(coreStatusProvider, (_, _) {
      _providerSession = Object();
      _cancelPendingRules();
      setState(() {
        _operation = null;
        _refreshOperation = null;
        _rules = null;
        _error = null;
      });
      restartPolling();
    });
  }

  @override
  void dispose() {
    _cancelPendingRules();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Future<void> poll(PollGuard isCurrent) => _refresh(isCurrent: isCurrent);

  Future<void> _updateProvider(ExternalProvider provider) async {
    if (!_connected || ref.read(isUpdatingProvider(provider.updatingKey))) {
      return;
    }
    final session = _providerSession;
    final l10n = currentAppLocalizations;
    bool current() => mounted && identical(session, _providerSession);
    setState(() => _error = null);
    try {
      final message = await ref
          .read(proxiesActionProvider.notifier)
          .updateProvider(provider, showLoading: true);
      if (!current()) return;
      if (message.isNotEmpty) throw MessageException(message);
      await _refresh();
    } catch (error) {
      if (current()) {
        setState(() => _error = userFacingErrorMessage(error, l10n));
      }
    }
  }

  Future<void> _refresh({PollGuard? isCurrent}) async {
    if (!_connected || _operation != null || _pendingRules.isNotEmpty) {
      return;
    }

    final operation = Object();
    _refreshOperation = operation;
    final background = isCurrent != null && _rules != null;
    if (!background) {
      setState(() {
        _operation = operation;
      });
    }

    bool current() =>
        mounted &&
        identical(_refreshOperation, operation) &&
        (isCurrent?.call() ?? true);

    try {
      final rules = await _core.getRules();
      if (!current()) {
        return;
      }

      setState(() {
        _rules = rules;
        _error = null;
      });
    } catch (error) {
      if (current()) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (identical(_refreshOperation, operation)) {
        _refreshOperation = null;
      }
      if (mounted && identical(_operation, operation)) {
        setState(() {
          _operation = null;
        });
      }
    }
  }

  void _cancelPendingRules() {
    for (final index in _pendingRules.keys) {
      debouncer.cancel((this, index));
    }
    _pendingRules.clear();
  }

  void _scheduleEnabled(CoreRule rule, bool enabled) {
    final pending = rule.copyWith(disabled: !enabled);
    setState(() {
      _pendingRules[rule.index] = pending;
      _refreshOperation = null;
    });
    debouncer.call((this, rule.index), () {
      return _mutationScheduler.run(() async {
        if (!mounted || !identical(_pendingRules[rule.index], pending)) {
          return;
        }
        try {
          await _setEnabled(rule, enabled);
        } finally {
          if (mounted && identical(_pendingRules[rule.index], pending)) {
            setState(() => _pendingRules.remove(rule.index));
          }
        }
      });
    });
  }

  Future<void> _setEnabled(CoreRule rule, bool enabled) async {
    if (!_connected) {
      return;
    }

    final operation = Object();
    final failure = currentAppLocalizations.ruleUpdateFailed;

    setState(() {
      _operation = operation;
      _refreshOperation = null;
      _error = null;
    });

    bool current() => mounted && identical(_operation, operation);

    try {
      final applied = await _core.setRuleDisabled(
        rule.toDisabledParams(!enabled),
      );
      if (!current()) {
        return;
      }

      if (!applied) {
        setState(() {
          _error = failure;
        });
      }

      final rules = await _core.getRules();
      if (current()) {
        setState(() {
          _rules = rules;
        });
      }
    } catch (error) {
      if (current()) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (current()) {
        setState(() {
          _operation = null;
        });
      }
    }
  }

  @override

  @override
  Widget build(BuildContext context) {
    final l10n = currentAppLocalizations;
    final connected = ref.watch(coreStatusProvider) == CoreStatus.connected;
    final profile = ref.watch(currentProfileProvider);
    final addedRules = profile?.overwriteType == OverwriteType.standard
        ? ref.watch(addedRulesStreamProvider(profile!.id)).value ??
              const <Rule>[]
        : const <Rule>[];
    final profileRules = profile?.overwriteType == OverwriteType.standard
        ? ref.watch(profileAddedRulesProvider(profile!.id)).value
        : null;
    final matcher = SearchMatcher(_query.trim(), useRegex: _useRegex);
    final configuredMatchTarget = profile?.matchTarget?.trim();
    final matchTarget = configuredMatchTarget?.isNotEmpty == true
        ? configuredMatchTarget
        : _rules
              ?.where(
                (rule) =>
                    rule.index >= addedRules.length && rule.type == 'Match',
              )
              .lastOrNull
              ?.proxy;
    final rules = [
      for (final rule in _rules ?? const <CoreRule>[])
        if (matcher.hasAnyMatch(rule.searchFields)) rule,
    ];
    final busy = _operation != null;

    return PrismPageScope(
      child: Scaffold(
        title: l10n.rules,
        isLoading: busy && _rules == null,
        searchState: AppBarSearchState(
          onSearch: (value) {
            setState(() {
              _query = value;
            });
          },
        ),
        selectionActions: [
          IconButtonData(
            glyph: AppGlyphs.regex,
            tooltip: l10n.regexSearch,
            isSelected: _useRegex,
            onPressed: () {
              setState(() {
                _useRegex = !_useRegex;
              });
            },
          ),
        ],
        iconActions: [
          IconButtonData(
            glyph: AppGlyphs.send,
            tooltip: l10n.queryRule,
            onPressed: connected
                ? () => dialogs.showCommonDialog<void>(
                    child: RuleQueryDialog(onQuery: _core.queryRule),
                  )
                : null,
          ),
        ],
        body: Column(
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Container(
                  decoration: ShapeDecoration(
                    color: context.colorScheme.errorContainer,
                    shape: AppShape.md,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    spacing: 12,
                    children: [
                      GlyphIcon(
                        AppGlyphs.error,
                        color: context.colorScheme.onErrorContainer,
                      ),
                      Expanded(
                        child: Text(
                          _error!,
                          style: AppTextStyle.subheadline
                              .of(context)
                              .copyWith(
                                color: context.colorScheme.onErrorContainer,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: Builder(
                builder: (context) => _buildRulesContent(
                  context,
                  rules: rules,
                  addedRules: addedRules,
                  matchTarget: matchTarget,
                  onOpenAddedRule: profileRules == null || profile == null
                      ? null
                      : (rule) => BaseNavigator.push(
                          context,
                          profileRules.any((item) => item.id == rule.id)
                              ? OverwriteView(profileId: profile.id)
                              : const AddedRulesView(),
                        ),
                  connected: connected,
                  busy: busy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRulesContent(
    BuildContext context, {
    required List<CoreRule> rules,
    required List<Rule> addedRules,
    required String? matchTarget,
    required ValueChanged<Rule>? onOpenAddedRule,
    required bool connected,
    required bool busy,
  }) {
    final l10n = currentAppLocalizations;

    if (!connected) {
      return NullStatus(
        label: l10n.disconnected,
        illustration: NullStatusIllustration.rules,
      );
    }

    if (_rules == null && busy) {
      return const Center(child: CommonCircleLoading());
    }

    return NullStatusSwitcher(
      isEmpty: rules.isEmpty,
      nullStatus: NullStatus(
        label: l10n.nullTip(l10n.rules),
        illustration: NullStatusIllustration.rules,
      ),
      child: FloatingScrollbar(
        controller: _scrollController,
        hintBuilder: (fraction) {
          if (rules.isEmpty) {
            return '';
          }

          final index = (fraction * (rules.length - 1)).round();
          return '#${rules[index].index + 1}';
        },
        child: SuperListView.separated(
          controller: _scrollController,
          physics: const NextClampingScrollPhysics(),
          padding: EdgeInsets.only(
            top: context.contentTopPadding,
            bottom: 16 + context.bottomInset,
          ),
          itemCount: rules.length,
          separatorBuilder: (_, _) => const Divider(height: 0),
          itemBuilder: (_, index) {
            final rule = rules[index];
            final isAdded = matchesAddedRule(
              rule,
              addedRules,
              matchTarget: matchTarget,
            );

            return _RuleItem(
              rule: _pendingRules[rule.index] ?? rule,
              isAdded: isAdded,
              onOpenAddedRule: !isAdded || onOpenAddedRule == null
                  ? null
                  : () => onOpenAddedRule(addedRules[rule.index]),
              onChanged: (value) => _scheduleEnabled(rule, value),
              onUpdate: _updateProvider,
            );
          },
        ),
      ),
    );
  }
}

class _RuleItem extends ConsumerWidget {
  final CoreRule rule;
  final bool isAdded;
  final VoidCallback? onOpenAddedRule;
  final ValueChanged<bool>? onChanged;
  final ValueChanged<ExternalProvider> onUpdate;

  const _RuleItem({
    required this.rule,
    required this.isAdded,
    required this.onOpenAddedRule,
    required this.onChanged,
    required this.onUpdate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = currentAppLocalizations;
    final styles = PrismRecordText.secondaryOf(context);
    final payload = rule.payload.isEmpty ? rule.type : rule.payload;
    final provider = rule.type == 'RuleSet'
        ? ref
              .watch(providersProvider)
              .where(
                (provider) =>
                    provider.name == rule.payload &&
                    provider.type == 'Rule' &&
                    provider.vehicleType == 'HTTP',
              )
              .firstOrNull
        : null;
    final updating =
        provider != null && ref.watch(isUpdatingProvider(provider.updatingKey));

    void closeRules() {
      final route = ModalRoute.of(context);
      if (route != null && !route.isFirst) Navigator.of(context).pop();
    }

    return PrismRecordRow(
      tone: rule.disabled ? RecordTone.muted : RecordTone.neutral,
      onTap: () => showExtend(
        context,
        builder: (_) => AdaptiveSheetScaffold(
          sheetTransparentToolBar: true,
          title: l10n.details(l10n.rule),
          body: _RuleDetails(rule: rule),
        ),
      ),
      header: PrismRecordHeader(
        trailing: Expanded(
          child: Text(
            '${l10n.ruleHits} ${rule.hitCount} · ${l10n.ruleMisses} ${rule.missCount}',
            textAlign: TextAlign.end,
            style: styles,
          ),
        ),
        children: [
          Text('#${rule.index + 1}'),
          if (isAdded)
            PrismRecordTag(
              label: l10n.addedRules,
              onPressed: onOpenAddedRule,
              tone: RecordTone.warning,
            ),
          if (rule.disabled)
            PrismRecordTag(label: l10n.ruleDisabled, tone: RecordTone.muted),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (provider != null)
            IconButton(
              // Disabling the button that took the press rebuilds the kit's
              // press surface while its states notify listeners; a fresh
              // element for the pending state keeps that out of the build.
              key: ValueKey(updating),
              tooltip: '${l10n.sync}: ${provider.name}',
              onPressed: updating ? null : () => onUpdate(provider),
              icon: updating
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CommonCircleLoading(),
                    )
                  : const GlyphIcon(AppGlyphs.sync),
            ),
          Semantics(
            label: '${l10n.ruleEnabled}: $payload',
            child: Switch(value: !rule.disabled, onChanged: onChanged),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            rule.payload.isEmpty
                ? TextSpan(text: rule.type)
                : TextSpan(
                    children: [
                      TextSpan(text: '${rule.type}('),
                      TextSpan(
                        text: rule.payload,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      const TextSpan(text: ')'),
                    ],
                  ),
            style: PrismRecordText.primaryOf(context),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          RuleProxyChain(target: rule.proxy, onNavigate: closeRules),
        ],
      ),
    );
  }
}

class _RuleDetails extends StatelessWidget {
  final CoreRule rule;

  const _RuleDetails({required this.rule});

  @override
  Widget build(BuildContext context) {
    final l10n = currentAppLocalizations;

    return ListView(
      padding: context.listInsets.page(
        top: context.contentTopPadding,
        bottom: 20 + context.bottomInset,
      ),
      children: [
        generateSection(
          title: l10n.basicInfo,
          items: [
            for (final (title, value) in [
              (l10n.rule, '#${rule.index + 1}'),
              (l10n.ruleType, rule.type),
              (l10n.content, rule.payload),
              (l10n.ruleTarget, rule.proxy),
              (
                l10n.status,
                rule.disabled ? l10n.ruleDisabled : l10n.ruleEnabled,
              ),
              if (rule.size >= 0) (l10n.rules, l10n.rulesCount(rule.size)),
              (l10n.ruleHits, '${rule.hitCount}'),
              (l10n.ruleMisses, '${rule.missCount}'),
              if (rule.hitAt != null)
                (l10n.ruleLastHit, rule.hitAt!.toLocal().showFull),
              if (rule.missAt != null)
                (l10n.ruleLastMiss, rule.missAt!.toLocal().showFull),
            ])
              ListItem(
                title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(
                  value,
                  style: context.listValueStyle.toTabular,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

import 'dart:async';

import 'package:fl_clash/common/common.dart'
    hide
        AppShape,
        AppCorner,
        BuildContextExtension,
        ColorExtension,
        NumExt;
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/models/models.dart'
    hide IconButtonData, AppBarSearchState;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:fl_clash/ui/null_status_illustration.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:fl_clash/views/networking/easytier.dart';
import 'package:fl_clash/views/networking/prism_record.dart';
import 'package:fl_clash/views/networking/tailscale.dart';
import 'package:fl_clash/views/networking/zerotier.dart';
import 'package:fl_clash/widgets/active_polling.dart';
import 'package:fl_clash/widgets/inherited.dart';
import 'package:fl_clash/widgets/loading.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart' show RefreshIndicator;
import 'package:prism_ui/prism_ui.dart'
    hide commonDuration, NextClampingScrollPhysics, PageActivityScope;

typedef _NetworkingProxy = ({String name, String type});

class NetworkingView extends ConsumerStatefulWidget {
  const NetworkingView({super.key});

  @override
  ConsumerState<NetworkingView> createState() => _NetworkingViewState();
}

class _NetworkingViewState extends ConsumerState<NetworkingView>
    with WidgetsBindingObserver, ActivePollingMixin<NetworkingView> {
  final Map<String, OverlayNetworkStatus> _statuses = {};
  final Map<String, Object> _requestErrors = {};
  final Set<String> _summariesLoaded = {};
  final Set<String> _detailsLoaded = {};
  final Set<String> _loading = {};
  final Set<String> _activating = {};
  final Set<String> _loggingOut = {};
  final Set<String> _expanded = {};
  Future<void>? _summaryLoad;
  int _expansionGeneration = 0;
  bool _pageActive = false;
  bool _summaryRefreshScheduled = false;
  bool _forceSummaryRefresh = false;

  CoreController get _core => ref.read(coreHandlerProvider);

  @override
  Duration get pollInterval => const Duration(seconds: 1);

  @override
  bool get canPoll => super.canPoll && _expanded.isNotEmpty;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pageActive = PageActivityScope.isActiveOf(context);
    if (pageActive && !_pageActive) {
      _scheduleSummaryRefresh(force: true);
    }
    _pageActive = pageActive;
  }

  @override
  Future<void> poll(PollGuard isCurrent) async {
    final proxies = _configuredProxies(ref.read(groupsProvider));
    final proxyKeys = proxies.map(_key).toSet();
    _expanded.retainWhere(proxyKeys.contains);
    if (_expanded.isEmpty) {
      stopPolling();
      return;
    }
    await _loadDetails(
      [
        for (final proxy in proxies)
          if (_expanded.contains(_key(proxy))) proxy,
      ],
      force: true,
      isCurrent: isCurrent,
    );
  }

  String _key(_NetworkingProxy proxy) => '${proxy.type}\u0000${proxy.name}';

  String _statusKey(OverlayNetworkStatus status) {
    return '${status.kind.name}\u0000${status.name}';
  }

  OverlayNetworkKind _kind(_NetworkingProxy proxy) {
    return switch (proxy.type) {
      'tailscale' => OverlayNetworkKind.tailscale,
      'zerotier' => OverlayNetworkKind.zerotier,
      'easytier' => OverlayNetworkKind.easytier,
      _ => throw StateError('Unsupported overlay network: ${proxy.type}'),
    };
  }

  OverlayNetworkTarget _target(
    _NetworkingProxy proxy,
    OverlayNetworkDetailLevel level,
  ) {
    return OverlayNetworkTarget(
      name: proxy.name,
      kind: _kind(proxy),
      level: level,
    );
  }

  void _scheduleSummaryRefresh({bool force = false}) {
    _forceSummaryRefresh = _forceSummaryRefresh || force;
    if (_summaryRefreshScheduled) {
      return;
    }
    _summaryRefreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _summaryRefreshScheduled = false;
      final shouldForce = _forceSummaryRefresh;
      _forceSummaryRefresh = false;
      if (!mounted || !PageActivityScope.isActiveOf(context)) {
        return;
      }
      unawaited(
        _loadSummaries(
          _configuredProxies(ref.read(groupsProvider)),
          force: shouldForce,
        ),
      );
    });
  }

  List<_NetworkingProxy> _configuredProxies(List<Group> groups) {
    final proxies = <String, _NetworkingProxy>{};
    for (final group in groups) {
      for (final proxy in group.all) {
        final type = proxy.type.toLowerCase();
        if (type != 'tailscale' && type != 'zerotier' && type != 'easytier') {
          continue;
        }
        final item = (name: proxy.name, type: type);
        proxies[_key(item)] = item;
      }
    }
    return proxies.values.toList()..sort((a, b) {
      final name = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return name != 0 ? name : a.type.compareTo(b.type);
    });
  }

  Future<void> _loadSummaries(
    List<_NetworkingProxy> proxies, {
    bool force = false,
  }) async {
    final activeLoad = _summaryLoad;
    if (activeLoad != null) {
      await activeLoad;
      return;
    }
    final targets = [
      for (final proxy in proxies)
        if (force || !_summariesLoaded.contains(_key(proxy))) proxy,
    ];
    if (targets.isEmpty) {
      return;
    }
    final load = _fetchSummaries(targets);
    _summaryLoad = load;
    if (mounted) {
      setState(() {});
    }
    try {
      await load;
    } finally {
      if (identical(_summaryLoad, load)) {
        _summaryLoad = null;
      }
      if (mounted) {
        setState(() {});
      }
    }
  }

  Future<void> _fetchSummaries(List<_NetworkingProxy> proxies) async {
    List<OverlayNetworkStatus>? statuses;
    Object? requestError;
    try {
      statuses = await _core.getOverlayNetworkStatus(
        GetOverlayNetworkStatusParams(
          targets: [
            for (final proxy in proxies)
              _target(proxy, OverlayNetworkDetailLevel.summary),
          ],
        ),
      );
    } catch (value) {
      requestError = value;
    }
    if (!mounted) {
      return;
    }
    final statusesByKey = {
      for (final status in statuses ?? const <OverlayNetworkStatus>[])
        _statusKey(status): status,
    };
    setState(() {
      for (final proxy in proxies) {
        final key = _key(proxy);
        _summariesLoaded.add(key);
        if (requestError != null) {
          _requestErrors[key] = requestError;
          continue;
        }
        final status = statusesByKey[key];
        if (status == null) {
          _requestErrors[key] = 'Missing overlay network status';
          continue;
        }
        final previous = _statuses[key];
        _statuses[key] = previous == null
            ? status
            : status.retainDetailsFrom(previous);
        _requestErrors.remove(key);
      }
    });
  }

  Future<void> _loadDetails(
    List<_NetworkingProxy> proxies, {
    bool force = false,
    PollGuard? isCurrent,
  }) async {
    final targets = [
      for (final proxy in proxies)
        if (!_loading.contains(_key(proxy)) &&
            (force || !_detailsLoaded.contains(_key(proxy))))
          proxy,
    ];
    if (targets.isEmpty) {
      return;
    }
    setState(() {
      for (final proxy in targets) {
        _loading.add(_key(proxy));
        _requestErrors.remove(_key(proxy));
      }
    });
    List<OverlayNetworkStatus>? statuses;
    Object? requestError;
    try {
      final summaryLoad = _summaryLoad;
      if (summaryLoad != null) {
        await summaryLoad;
      }
      statuses = await _core.getOverlayNetworkStatus(
        GetOverlayNetworkStatusParams(
          targets: [
            for (final proxy in targets)
              _target(proxy, OverlayNetworkDetailLevel.details),
          ],
        ),
      );
    } catch (value) {
      requestError = value;
    }
    if (!mounted) {
      return;
    }
    final shouldApply = isCurrent?.call() ?? true;
    final statusesByKey = {
      for (final status in statuses ?? const <OverlayNetworkStatus>[])
        _statusKey(status): status,
    };
    setState(() {
      for (final proxy in targets) {
        _loading.remove(_key(proxy));
      }
      if (!shouldApply) {
        return;
      }
      for (final proxy in targets) {
        final key = _key(proxy);
        if (requestError != null) {
          _requestErrors[key] = requestError;
          continue;
        }
        final status = statusesByKey[key];
        if (status == null) {
          _requestErrors[key] = 'Missing overlay network status';
          continue;
        }
        final previous = _statuses[key];
        _statuses[key] = previous == null
            ? status
            : status.retainDetailsFrom(previous);
        if (status.hasDetails) {
          _detailsLoaded.add(key);
        }
        _requestErrors.remove(key);
      }
    });
  }

  Future<void> _refreshStatuses() async {
    final proxies = _configuredProxies(ref.read(groupsProvider));
    await _loadSummaries(proxies, force: true);
    await _loadDetails([
      for (final proxy in proxies)
        if (_detailsLoaded.contains(_key(proxy))) proxy,
    ], force: true);
  }

  void _toggleAll(List<_NetworkingProxy> proxies) {
    final shouldExpand = proxies.every(
      (proxy) => !_expanded.contains(_key(proxy)),
    );
    setState(() {
      _expanded.clear();
      if (shouldExpand) {
        _expanded.addAll(proxies.map(_key));
      }
      _expansionGeneration++;
    });
    if (shouldExpand) {
      startPolling();
      unawaited(_loadDetails(proxies));
    } else {
      stopPolling();
    }
  }

  Future<void> _activateNetwork(_NetworkingProxy proxy) async {
    final key = _key(proxy);
    if (_activating.contains(key)) {
      return;
    }
    setState(() {
      _activating.add(key);
      _requestErrors.remove(key);
    });
    try {
      final status = await _core.activateOverlayNetwork(
        proxy.name,
        _kind(proxy),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        final previous = _statuses[key];
        _statuses[key] = previous == null
            ? status
            : status.retainDetailsFrom(previous);
        _requestErrors.remove(key);
      });
      await _loadDetails([proxy], force: true);
    } catch (error) {
      if (mounted) {
        prismShowError(context, error.toString());
      }
    } finally {
      if (mounted) {
        setState(() {
          _activating.remove(key);
        });
      }
    }
  }

  Future<void> _logoutTailscale(String name) async {
    final proxy = (name: name, type: 'tailscale');
    final key = _key(proxy);
    if (_loggingOut.contains(key)) {
      return;
    }
    setState(() {
      _loggingOut.add(key);
    });
    try {
      await _core.logoutTailscale(name);
      await _loadDetails([proxy], force: true);
    } catch (error) {
      if (mounted) {
        prismShowError(context, error.toString());
      }
    } finally {
      if (mounted) {
        setState(() {
          _loggingOut.remove(key);
        });
      }
    }
  }

  String _stateLabel(BuildContext context, OverlayNetworkStatus status) {
    final appLocalizations = currentAppLocalizations;
    return switch (status.state) {
      OverlayNetworkState.uninitialized => appLocalizations.uninitialized,
      OverlayNetworkState.starting => appLocalizations.connecting,
      OverlayNetworkState.connected => appLocalizations.connected,
      OverlayNetworkState.needsLogin => appLocalizations.needsLogin,
      OverlayNetworkState.needsApproval =>
        appLocalizations.tailscaleNeedsMachineAuth,
      OverlayNetworkState.stopped => appLocalizations.stopped,
      OverlayNetworkState.error => switch (status.rawState) {
        'access-denied' => appLocalizations.accessDenied,
        'not-found' => appLocalizations.networkNotFound,
        _ => appLocalizations.networkingError,
      },
      OverlayNetworkState.unknown =>
        status.rawState.isNotEmpty ? status.rawState : appLocalizations.status,
    };
  }

  String _summary(BuildContext context, OverlayNetworkStatus status) {
    return [
      _stateLabel(context, status),
      if (status.state != OverlayNetworkState.uninitialized &&
          status.networkName.isNotEmpty)
        status.networkName,
    ].join(' · ');
  }

  Widget? _statusErrorItem(BuildContext context, OverlayNetworkStatus status) {
    if (status.error.isEmpty) {
      return null;
    }
    final label = _stateLabel(context, status);
    return ListItem(
      leading: GlyphIcon(
        AppGlyphs.error,
        color: context.colorScheme.error,
      ),
      title: Text(label),
      subtitle: status.error == label ? null : Text(status.error),
    );
  }

  List<Widget> _proxyChildren(BuildContext context, _NetworkingProxy proxy) {
    final key = _key(proxy);
    if (_loading.contains(key) && !_detailsLoaded.contains(key)) {
      return const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CommonCircleLoading()),
        ),
      ];
    }
    final error = _requestErrors[key];
    if (error != null) {
      return [
        generateSection(
          items: [
            ListItem(
              leading: GlyphIcon(
                AppGlyphs.error,
                color: context.colorScheme.error,
              ),
              title: Text(
                userFacingErrorMessage(error, currentAppLocalizations),
              ),
            ),
          ],
        ),
      ];
    }
    final status = _statuses[key];
    final statusErrorItem = status == null
        ? null
        : _statusErrorItem(context, status);
    final activationItem =
        status != null &&
            const {
              OverlayNetworkState.uninitialized,
              OverlayNetworkState.stopped,
            }.contains(status.state)
        ? ListItem(
            leading: GlyphIcon(
              AppGlyphs.power,
              color: context.colorScheme.onSurfaceVariant,
            ),
            title: Text(_stateLabel(context, status)),
            trailing: _activating.contains(key)
                ? const SizedBox.square(
                    dimension: 18,
                    child: CommonCircleLoading(),
                  )
                : TonalButton(
                    label: currentAppLocalizations.initialize,
                    glyph: AppGlyphs.playPause(0),
                    onPressed: () => _activateNetwork(proxy),
                  ),
          )
        : null;
    if (status?.state == OverlayNetworkState.uninitialized &&
        activationItem != null) {
      return [
        generateSection(items: [activationItem]),
      ];
    }
    final tailscaleDetails = status?.tailscaleDetails;
    if (status != null && tailscaleDetails != null) {
      return [
        ...buildTailscaleChildren(
          context: context,
          controller: _core,
          status: status,
          details: tailscaleDetails,
          loggingOut: _loggingOut.contains(
            _key((name: status.name, type: 'tailscale')),
          ),
          onLogout: () => _logoutTailscale(status.name),
          statusErrorItem: statusErrorItem,
          activationItem: activationItem,
        ),
      ];
    }
    final easyTierDetails = status?.easyTierDetails;
    if (status != null && easyTierDetails != null) {
      return buildEasyTierChildren(
        context: context,
        status: status,
        details: easyTierDetails,
        statusErrorItem: statusErrorItem,
        activationItem: activationItem,
      );
    }
    final zeroTierDetails = status?.zeroTierDetails;
    if (status != null && zeroTierDetails != null) {
      return [
        ...buildZeroTierChildren(
          context: context,
          status: status,
          details: zeroTierDetails,
          statusErrorItem: statusErrorItem,
          activationItem: activationItem,
        ),
      ];
    }
    return statusErrorItem == null && activationItem == null
        ? const []
        : [
            generateSection(items: [?statusErrorItem, ?activationItem]),
          ];
  }

  Widget _buildProxy(BuildContext context, _NetworkingProxy proxy) {
    final key = _key(proxy);
    final status = _statuses[key];
    final error = _requestErrors[key];
    final expanded = _expanded.contains(key);
    final protocol = switch (_kind(proxy)) {
      OverlayNetworkKind.tailscale => 'Tailscale',
      OverlayNetworkKind.zerotier => 'ZeroTier',
      OverlayNetworkKind.easytier => 'EasyTier',
    };
    final summary = status == null ? null : _summary(context, status);
    return Column(
      key: PageStorageKey('$key\u0000$_expansionGeneration'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListItem(
          leading: error != null || status?.state == OverlayNetworkState.error
              ? GlyphIcon(
                  AppGlyphs.error,
                  color: context.colorScheme.error,
                )
              : SvgPicture.asset(
                  'assets/images/networking/${proxy.type}.svg',
                  key: ValueKey('networking-${proxy.type}-icon'),
                  width: 24,
                  height: 24,
                  colorFilter: ColorFilter.mode(
                    context.colorScheme.primary,
                    BlendMode.srcIn,
                  ),
                ),
          title: Text(
            proxy.name,
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: context.colorScheme.onSurface),
          ),
          subtitle: Text([protocol, ?summary].join(' · ')),
          trailing: GlyphIcon(
            expanded ? AppGlyphs.chevronDown : AppGlyphs.chevronForward,
            color: context.colorScheme.onSurfaceVariant,
          ),
          onTap: () {
            setState(() {
              if (expanded) {
                _expanded.remove(key);
              } else {
                _expanded.add(key);
              }
            });
            if (expanded) {
              if (_expanded.isEmpty) {
                stopPolling();
              }
            } else {
              startPolling();
              _loadDetails([proxy]);
            }
          },
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _proxyChildren(context, proxy),
            ),
          ),
      ],
    );
  }

  Widget _buildBody(BuildContext context, List<_NetworkingProxy> proxies) {
    return NullStatusSwitcher(
      isEmpty: proxies.isEmpty,
      nullStatus: NullStatus(
        label: currentAppLocalizations.networkingNoOutbounds,
        illustration: NullStatusIllustration.connections,
      ),
      child: RefreshIndicator(
        onRefresh: _refreshStatuses,
        child: ListView.builder(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 16 + context.bottomInset,
          ),
          itemCount: proxies.length,
          itemBuilder: (_, index) => _buildProxy(context, proxies[index]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    final proxies = _configuredProxies(ref.watch(groupsProvider));
    if (_pageActive &&
        proxies.any(
          (proxy) =>
              !_summariesLoaded.contains(_key(proxy)) && _summaryLoad == null,
        )) {
      _scheduleSummaryRefresh();
    }
    final allCollapsed = proxies.every(
      (proxy) => !_expanded.contains(_key(proxy)),
    );
    return PrismPageScope(
      child: Scaffold(
        title: appLocalizations.networking,
        iconActions: [
          if (proxies.isNotEmpty)
            IconButtonData(
              glyph: allCollapsed
                  ? AppGlyphs.chevronDown
                  : AppGlyphs.chevronUp,
              tooltip: allCollapsed
                  ? appLocalizations.expand
                  : appLocalizations.collapse,
              onPressed: () => _toggleAll(proxies),
            ),
        ],
        body: _buildBody(context, proxies),
      ),
    );
  }
}

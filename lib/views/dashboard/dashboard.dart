import 'dart:math' as math;

import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:fl_clash/widgets/inherited.dart' show PageActivityScope;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' hide commonDuration, PageActivityScope;
import 'package:prism_ui/prism_ui.dart' as prism show PageActivityScope;

import 'official/connection_stats_card.dart';
import 'official/intranet_ip_card.dart';
import 'official/layout.dart';
import 'official/memory_info_card.dart';
import 'official/network_takeover.dart';
import 'official/outbound_mode_bar.dart';
import 'official/profiles_card.dart';
import 'official/proxy_groups_card.dart';
import 'official/service_status_card.dart';
import 'official/speed_cards.dart';
import 'official/status_card.dart';
import 'official/style.dart';

const _maxColumnWidth = 440.0;
const _maxColumns = 4;
const _gap = 14.0;

class DashboardView extends ConsumerStatefulWidget {
  const DashboardView({super.key});

  @override
  ConsumerState<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends ConsumerState<DashboardView> {
  var _isEdit = false;

  void _enterEdit() {
    if (_isEdit) {
      return;
    }
    setState(() => _isEdit = true);
  }

  void _exitEdit() {
    if (!_isEdit) {
      return;
    }
    setState(() => _isEdit = false);
  }

  List<Widget> _buildActions() {
    final appLocalizations = currentAppLocalizations;
    return [
      IconButton(
        key: ValueKey(_isEdit ? 'save-icon' : 'edit-icon'),
        tooltip: _isEdit ? appLocalizations.save : appLocalizations.edit,
        onPressed: _isEdit ? _exitEdit : _enterEdit,
        icon: GlyphIcon(_isEdit ? AppGlyphs.check : AppGlyphs.edit),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final page = Scaffold(
      backgroundColor: DashboardColors.of(context).page,
      title: currentAppLocalizations.dashboard,
      actions: _buildActions(),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final scale = math.max(
            1.0,
            MediaQuery.textScalerOf(context).scale(1),
          );
          return DashboardDensityScope(
            density: DashboardDensity.of(constraints.biggest / scale),
            scale: scale,
            child: _DashboardGrid(viewport: constraints.biggest),
          );
        },
      ),
    );
    if (!_isEdit) {
      return PrismPageScope(child: page);
    }
    return PrismPageScope(
      child: prism.PageActivityScope(
        isActive: PageActivityScope.isActiveOf(context),
        child: BackLayerScope(
          onBack: _exitEdit,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): _exitEdit,
            },
            child: Focus(autofocus: true, child: page),
          ),
        ),
      ),
    );
  }
}

/// The dashboard's grid: four columns while the window holds them, folding
/// into two or one under that, on the row heights the design gives them.
class _DashboardGrid extends StatelessWidget {
  const _DashboardGrid({required this.viewport});

  final Size viewport;

  @override
  Widget build(BuildContext context) {
    final density = DashboardDensityScope.of(context);
    final scale = DashboardDensityScope.scaleOf(context);
    final heights = DashboardRowHeights(density, scale);
    final columns = density == DashboardDensity.mobile
        ? 1
        : dashboardColumnsOf(viewport.width);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final top = context.contentTopPadding;
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsetsDirectional.fromSTEB(16, top, 24, 24 + bottom),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final column = columns == _maxColumns
              ? math.min(
                  (width - _gap * (columns - 1)) / columns,
                  _maxColumnWidth * scale,
                )
              : (width - _gap * (columns - 1)) / columns;
          double span(int count) => column * count + _gap * (count - 1);
          Widget card(int count, Widget child) => SizedBox(
            width: span(count),
            child: RepaintBoundary(child: child),
          );
          Widget row(double height, List<Widget> children) => SizedBox(
            height: height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: _gap,
              children: children,
            ),
          );
          final above =
              top +
              24 +
              bottom +
              heights.top +
              heights.control +
              heights.middle +
              _gap * 3;
          final summary = columns == _maxColumns
              ? math.max(heights.summary, viewport.height - above)
              : heights.summary;
          final rows = <Widget>[];
          void addRow(double height, List<Widget> cards) =>
              rows.add(row(height, [for (final child in cards) child]));
          // A card that fills the row takes it whole; otherwise `columns`
          // cards share it.
          void addFilled(double height, List<Widget> cards) {
            for (var index = 0; index < cards.length; index += columns) {
              addRow(height, [
                for (final child in cards.sublist(
                  index,
                  math.min(index + columns, cards.length),
                ))
                  card(1, child),
              ]);
            }
          }

          if (columns == _maxColumns) {
            addRow(heights.top, [
              card(2, const StatusCard()),
              card(1, const SpeedCard(direction: TrafficDirection.upload)),
              card(1, const SpeedCard(direction: TrafficDirection.download)),
            ]);
            addRow(heights.control, [
              card(2, const OutboundModeBar()),
              card(1, const NetworkTakeoverTile(TakeoverSwitch.systemProxy)),
              card(1, const NetworkTakeoverTile(TakeoverSwitch.tun)),
            ]);
            addRow(heights.middle, [
              card(1, const IntranetIpCard()),
              card(1, const ProfilesCard()),
              card(1, const ServiceStatusCard()),
              card(1, const MemoryInfoCard()),
            ]);
            addRow(summary, [
              card(2, const ConnectionStatsCard()),
              card(2, const ProxyGroupsCard()),
            ]);
          } else {
            addRow(heights.top, [card(columns, const StatusCard())]);
            addFilled(heights.top, const [
              SpeedCard(direction: TrafficDirection.upload),
              SpeedCard(direction: TrafficDirection.download),
            ]);
            addRow(heights.control, [card(columns, const OutboundModeBar())]);
            addFilled(heights.control, const [
              NetworkTakeoverTile(TakeoverSwitch.systemProxy),
              NetworkTakeoverTile(TakeoverSwitch.tun),
            ]);
            addFilled(heights.middle, const [
              IntranetIpCard(),
              ProfilesCard(),
              ServiceStatusCard(),
              MemoryInfoCard(),
            ]);
            addRow(summary, [card(columns, const ConnectionStatsCard())]);
            addRow(summary, [card(columns, const ProxyGroupsCard())]);
          }
          return Center(
            child: SizedBox(
              width: span(columns),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: _gap,
                children: rows,
              ),
            ),
          );
        },
      ),
    );
  }
}

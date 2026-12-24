import 'package:defer_pointer/defer_pointer.dart';
import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:fl_clash/widgets/widgets.dart' hide showSheet;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart'
    hide
        ThemeMode,
        ActivateBox,
        BackLayerScope,
        BottomInsetScope,
        AdaptiveSizeExt,
        commonDuration;

import 'widget_registry.dart';
import 'widgets/core_status_button.dart';
import 'widgets/start_button.dart';

typedef _IsEditWidgetBuilder = Widget Function(bool isEdit, bool canAdd);

const _compactCrossAxisCount = 8;
const _mediumCrossAxisCount = 12;
const _maxCrossAxisCount = 16;
const _mediumGridBreakpoint = 480.0;
const _maxGridBreakpoint = 840.0;
const _maxGridWidth = 280.0 * _maxCrossAxisCount / 4;
const _startButtonRoom = 76.0;

class DashboardView extends ConsumerStatefulWidget {
  const DashboardView({super.key});

  @override
  ConsumerState<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends ConsumerState<DashboardView> {
  final key = GlobalKey<SuperGridState>();
  final _isEditNotifier = ValueNotifier<bool>(false);
  final _addedWidgetsNotifier = ValueNotifier<List<GridItem>>([]);
  late final Listenable _state = Listenable.merge([
    _isEditNotifier,
    _addedWidgetsNotifier,
  ]);

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      dashboardStateProvider.select((state) => state.dashboardWidgets),
      (_, dashboardWidgets) => _syncAddedWidgets(dashboardWidgets),
      fireImmediately: true,
    );
  }

  void _syncAddedWidgets(List<DashboardWidget> dashboardWidgets) {
    bool onThisPlatform(DashboardWidget item) =>
        item.platforms.contains(SupportPlatform.currentPlatform);
    final shown = dashboardWidgets
        .where(onThisPlatform)
        .map((item) => item.widget)
        .toSet();
    _addedWidgetsNotifier.value = DashboardWidget.values
        .where((item) => onThisPlatform(item) && !shown.contains(item.widget))
        .map((item) => item.widget)
        .toList();
  }

  @override
  void dispose() {
    _isEditNotifier.dispose();
    _addedWidgetsNotifier.dispose();
    super.dispose();
  }

  Widget _buildIsEdit(_IsEditWidgetBuilder builder) {
    return ListenableBuilder(
      listenable: _state,
      builder: (_, _) => builder(
        _isEditNotifier.value,
        _addedWidgetsNotifier.value.isNotEmpty,
      ),
    );
  }

  List<Widget> _buildActions(bool isEdit, bool canAdd) {
    final appLocalizations = currentAppLocalizations;
    return [
      if (isEdit && canAdd)
        IconButton(
          tooltip: appLocalizations.addWidget,
          onPressed: _showAddWidgetsModal,
          icon: const GlyphIcon(AppGlyphs.addCircle),
        ),
      FadeRotationScaleBox(
        child: isEdit
            ? IconButton(
                key: const ValueKey('save-icon'),
                tooltip: appLocalizations.save,
                onPressed: _handleSaveAndExit,
                icon: const GlyphIcon(AppGlyphs.check),
              )
            : IconButton(
                key: const ValueKey('edit-icon'),
                tooltip: appLocalizations.edit,
                onPressed: _handleEnterEdit,
                icon: const GlyphIcon(AppGlyphs.edit),
              ),
      ),
    ];
  }

  void _showAddWidgetsModal() {
    showSheet<void>(
      context: context,
      builder: (_) {
        return ValueListenableBuilder(
          valueListenable: _addedWidgetsNotifier,
          builder: (_, value, _) {
            return _AddDashboardWidgetModal(
              items: value,
              onAdd: (gridItem) {
                key.currentState?.handleAdd(gridItem);
              },
            );
          },
        );
      },
    );
  }

  void _handleEnterEdit() {
    if (_isEditNotifier.value) {
      return;
    }
    _isEditNotifier.value = true;
  }

  bool _handleBack() {
    if (key.currentState?.cancelHeldMove() == true) {
      return true;
    }
    _handleExitEdit();
    return false;
  }

  void _handleExitEdit() {
    if (!_isEditNotifier.value) {
      return;
    }
    final dashboardWidgets = _getDashboardWidgets(key.currentState);
    if (dashboardWidgets != null) {
      _saveDashboardWidgets(dashboardWidgets);
    }
    _isEditNotifier.value = false;
  }

  Future<void> _handleSaveAndExit() async {
    if (!_isEditNotifier.value) {
      return;
    }
    await _handleSave();
    if (mounted) {
      _isEditNotifier.value = false;
    }
  }

  Future<void> _handleSave() async {
    final currentState = key.currentState;
    if (currentState == null) {
      return;
    }
    if (!mounted || currentState.snapshotChildren.isEmpty) {
      return;
    }
    final transformCompleted = await currentState.isTransformCompleter;
    if (!transformCompleted ||
        !mounted ||
        !currentState.mounted ||
        !identical(key.currentState, currentState)) {
      return;
    }
    final dashboardWidgets = _getDashboardWidgets(currentState);
    if (dashboardWidgets == null) {
      return;
    }
    _saveDashboardWidgets(dashboardWidgets);
  }

  List<DashboardWidget>? _getDashboardWidgets(SuperGridState? currentState) {
    if (currentState == null) {
      return null;
    }
    final children = currentState.snapshotChildren;
    if (children.isEmpty) {
      return null;
    }
    return children.map(dashboardWidgetOf).toList();
  }

  void _saveDashboardWidgets(List<DashboardWidget> dashboardWidgets) {
    ref
        .read(appSettingProvider.notifier)
        .update((state) => state.copyWith(dashboardWidgets: dashboardWidgets));
  }

  Widget _buildGrid(bool isEdit, List<GridItem> children) {
    final spacing = 14.mAp;
    return Builder(
      builder: (context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          context.contentTopPadding,
          16,
          16 + context.bottomInset + _startButtonRoom,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxGridWidth),
            child: LayoutBuilder(
              builder: (_, constraints) {
                final columns = switch (constraints.maxWidth) {
                  < _mediumGridBreakpoint => _compactCrossAxisCount,
                  <= _maxGridBreakpoint => _mediumCrossAxisCount,
                  _ => _maxCrossAxisCount,
                };
                return isEdit
                    ? BackLayerScope(
                        onBack: _handleBack,
                        onDeactivate: _handleExitEdit,
                        child: SuperGrid(
                          key: key,
                          crossAxisCount: columns,
                          crossAxisSpacing: spacing,
                          mainAxisSpacing: spacing,
                          children: children,
                          onUpdate: () {
                            _handleSave();
                          },
                        ),
                      )
                    : Grid(
                        crossAxisCount: columns,
                        crossAxisSpacing: spacing,
                        mainAxisSpacing: spacing,
                        children: children,
                      );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashboardState = ref.watch(dashboardStateProvider);
    final children = [
      ...dashboardState.dashboardWidgets
          .where(
            (item) => item.platforms.contains(SupportPlatform.currentPlatform),
          )
          .map((item) => item.widget),
    ];
    return PrismPageScope(
      child: _buildIsEdit(
        (isEdit, canAdd) => Scaffold(
          backgroundColor: SurfaceLevel.page.colorOf(context.colorScheme),
          title: currentAppLocalizations.dashboard,
          statusActions: [if (!isEdit) const CoreStatusButton()],
          actions: _buildActions(isEdit, canAdd),
          body: Stack(
            children: [
              Positioned.fill(child: _buildGrid(isEdit, children)),
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: 16 + context.bottomInset,
                child: const Center(child: StartButton()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddDashboardWidgetModal extends StatelessWidget {
  final List<GridItem> items;
  final Function(GridItem item) onAdd;

  const _AddDashboardWidgetModal({required this.items, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return DeferredPointerHandler(
      child: PrismPageScope(
        child: Scaffold(
          backgroundColor: SurfaceLevel.page.colorOf(context.colorScheme),
          title: currentAppLocalizations.add,
          body: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              context.contentTopPadding,
              16,
              16 + context.bottomInset,
            ),
            child: Grid(
              crossAxisCount: 8,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              children: items
                  .map(
                    (item) => item.wrap(
                      builder: (child) {
                        return _AddedContainer(
                          onAdd: () {
                            onAdd(item);
                          },
                          child: child,
                        );
                      },
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddedContainer extends StatefulWidget {
  final Widget child;
  final VoidCallback onAdd;

  const _AddedContainer({required this.child, required this.onAdd});

  @override
  State<_AddedContainer> createState() => _AddedContainerState();
}

class _AddedContainerState extends State<_AddedContainer> {
  bool _adding = false;

  @override
  void didUpdateWidget(_AddedContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.child != widget.child) {
      _adding = false;
    }
  }

  void _handleAdd() {
    if (_adding) {
      return;
    }
    _adding = true;
    widget.onAdd();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CardPressOverride(
          onPressed: _handleAdd,
          child: ActivateBox(child: widget.child),
        ),
        Positioned(
          top: -8,
          right: -8,
          child: DeferPointer(
            child: ExcludeFocus(
              child: IconButton.filled(
                tooltip: currentAppLocalizations.add,
                onPressed: _handleAdd,
                iconSize: 16,
                padding: const EdgeInsets.all(4),
                icon: const GlyphIcon(AppGlyphs.add),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

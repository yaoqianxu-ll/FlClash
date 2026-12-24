import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

const _morphDuration = Duration(milliseconds: 260);

TextStyle _runTimeTextStyle(BuildContext context) => AppTextStyle.subheadline
    .of(context, emphasized: true)
    .copyWith(color: context.colorScheme.onPrimary);

class RunTimeText extends StatelessWidget {
  final int? timeStamp;

  const RunTimeText({super.key, required this.timeStamp});

  @override
  Widget build(BuildContext context) {
    return Text(
      getTimeText(timeStamp),
      maxLines: 1,
      overflow: TextOverflow.visible,
      style: _runTimeTextStyle(context),
    );
  }
}

class StartButton extends ConsumerStatefulWidget {
  const StartButton({super.key});

  @override
  ConsumerState<StartButton> createState() => _StartButtonState();
}

class _StartButtonState extends ConsumerState<StartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int? _displayRunTime;

  @override
  void initState() {
    super.initState();
    _displayRunTime = ref.read(runTimeProvider);
    _controller = AnimationController(
      vsync: this,
      value: ref.read(isStartProvider) ? 1 : 0,
      duration: _morphDuration,
    );
    ref.listenManual(runTimeProvider, (_, next) {
      _updateDisplayRunTime(next);
    });
    ref.listenManual(isStartProvider, (_, next) {
      _updateController(next);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = context.motionDuration(_morphDuration);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _updateDisplayRunTime(int? runTime) {
    if (!mounted ||
        _displayRunTime == runTime ||
        (runTime == null && !_controller.isDismissed)) {
      return;
    }
    setState(() => _displayRunTime = runTime);
  }

  void _updateController(bool isStart) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (isStart) {
        _controller.forward();
        return;
      }
      _controller.reverse().whenCompleteOrCancel(() {
        if (mounted && _controller.isDismissed) {
          _updateDisplayRunTime(ref.read(runTimeProvider));
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasProfile = ref.watch(
      profilesProvider.select((state) => state.isNotEmpty),
    );
    if (!hasProfile) {
      return const SizedBox.shrink();
    }
    final isStart = ref.watch(isStartProvider);
    final suspend = ref.watch(suspendProvider);
    final colorScheme = context.colorScheme;
    final appLocalizations = currentAppLocalizations;
    final fill = suspend ? colorScheme.outline : colorScheme.primary;
    final ink = suspend ? colorScheme.surface : colorScheme.onPrimary;
    return RepaintBoundary(
      child: Tooltip(
        message: isStart ? appLocalizations.stop : appLocalizations.start,
        child: PressSurface(
          fill: fill,
          shape: AppShape.all(AppCorner.full),
          inkColor: ink,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          onPressed: () =>
              ref.read(commonActionProvider.notifier).toggleRunning(),
          child: Semantics(
            button: true,
            label: isStart ? appLocalizations.stop : appLocalizations.start,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _controller,
                  builder: (_, _) => GlyphIcon(
                    suspend
                        ? AppGlyphs.wifiOff
                        : AppGlyphs.playPause(_controller.value),
                    size: 22,
                    color: ink,
                    fill: 1,
                  ),
                ),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (_, child) => ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: _controller.value,
                      heightFactor: 1,
                      child: child,
                    ),
                  ),
                  child: ExcludeSemantics(
                    excluding: !isStart,
                    child: AnimatedSize(
                      duration: context.motionDuration(_morphDuration),
                      curve: Easing.standardDecelerate,
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 10),
                        child: suspend
                            ? Text(
                                appLocalizations.suspended,
                                maxLines: 1,
                                style: _runTimeTextStyle(
                                  context,
                                ).copyWith(color: ink),
                              )
                            : RunTimeText(timeStamp: _displayRunTime),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' hide commonDuration;

class CoreStatusButton extends ConsumerStatefulWidget {
  const CoreStatusButton({super.key});

  @override
  ConsumerState<CoreStatusButton> createState() => _CoreStatusButtonState();
}

class _CoreStatusButtonState extends ConsumerState<CoreStatusButton> {
  static const _holdDuration = Duration(milliseconds: 600);

  Timer? _holdTimer;
  CoreStatus _status = CoreStatus.disconnected;

  @override
  void initState() {
    super.initState();
    _status = ref.read(coreStatusProvider);
    ref.listenManual(coreStatusProvider, (_, next) {
      _onStatusChanged(next);
    });
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  void _onStatusChanged(CoreStatus next) {
    setState(() {
      _status = next;
      switch (next) {
        case CoreStatus.connecting:
          _holdTimer ??= Timer(_holdDuration, () {
            if (mounted) {
              setState(() {
                _holdTimer = null;
              });
            }
          });
          break;
        case CoreStatus.disconnected:
          _holdTimer?.cancel();
          _holdTimer = null;
          break;
        case CoreStatus.connected:
          break;
      }
    });
  }

  Future<void> _handleConnection() async {
    if (_holdTimer != null) {
      return;
    }
    final coreStatus = ref.read(coreStatusProvider);
    if (coreStatus == CoreStatus.connecting) {
      return;
    }
    final tip = coreStatus == CoreStatus.connected
        ? currentAppLocalizations.forceRestartCoreTip
        : currentAppLocalizations.restartCoreTip;
    final res = await dialogs.showMessage(message: TextSpan(text: tip));
    if (res != true) {
      return;
    }
    try {
      await ref.read(coreActionProvider.notifier).restartCore();
    } catch (error) {
      dialogs.showNotifier(error.toString(), level: MessageLevel.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final coreStatus = _holdTimer != null ? CoreStatus.connecting : _status;
    final appLocalizations = currentAppLocalizations;
    final colorScheme = context.colorScheme;
    final (fill, ink, glyph) = switch (coreStatus) {
      CoreStatus.connecting => (
        colorScheme.surfaceContainerHighest,
        colorScheme.onSurfaceVariant,
        AppGlyphs.refresh,
      ),
      CoreStatus.connected => (
        colorScheme.primary,
        colorScheme.onPrimary,
        AppGlyphs.check,
      ),
      CoreStatus.disconnected => (
        colorScheme.error,
        colorScheme.onError,
        AppGlyphs.refresh,
      ),
    };
    return Semantics(
      button: true,
      label: switch (coreStatus) {
        CoreStatus.connecting => appLocalizations.connecting,
        CoreStatus.connected => appLocalizations.connected,
        CoreStatus.disconnected => appLocalizations.disconnected,
      },
      child: IconButton.filled(
        tooltip: appLocalizations.coreStatus,
        onPressed: _handleConnection,
        style: ButtonStyle.from(
          backgroundColor: fill,
          foregroundColor: ink,
          tapTargetSize: TapTargetSize.padded,
        ),
        icon: coreStatus == CoreStatus.connecting
            ? const ActivityIndicator(size: 18)
            : GlyphIcon(glyph, size: 18, color: ink),
      ),
    );
  }
}

import 'dart:async';

import 'package:fl_clash/common/common.dart'
    hide
        AppShape,
        AppCorner,
        BuildContextExtension,
        ColorExtension,
        NumExt;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

class DeveloperView extends ConsumerStatefulWidget {
  const DeveloperView({super.key});

  @override
  ConsumerState<DeveloperView> createState() => _DeveloperViewState();
}

class _DeveloperViewState extends ConsumerState<DeveloperView> {
  bool _isLoading = false;

  Future<void> _runLoading(Future<void> Function() action) async {
    if (_isLoading) {
      return;
    }
    setState(() {
      _isLoading = true;
    });
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  List<Widget> _buildOptionItems(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    final errorColor = context.colorScheme.error;
    return [
      ListItem(
        leading: const GlyphIcon(AppGlyphs.sparkle),
        title: Text(appLocalizations.messageTest),
        onTap: () {
          for (final level in MessageLevel.values) {
            dialogs.showNotifier(
              '${level.name}: ${appLocalizations.messageTestTip}',
              level: level,
            );
          }
        },
      ),
      ListItem(
        leading: const GlyphIcon(AppGlyphs.logs),
        title: Text(appLocalizations.logsTest),
        onTap: () {
          for (int i = 0; i < 1000; i++) {
            ref
                .read(logsProvider.notifier)
                .add(
                  Log.app(
                    '[$i]${generateRandomString(maxLength: 200, minLength: 20)}',
                  ).copyWith(logLevel: LogLevel.error),
                );
          }
        },
      ),
      if (globalState.canCrashCore)
        ListItem(
          leading: GlyphIcon(AppGlyphs.warning, color: errorColor),
          title: Text(
            appLocalizations.crashTest,
            style: TextStyle(color: errorColor),
          ),
          onTap: () async {
            final coreAction = ref.read(coreActionProvider.notifier);
            final res = await dialogs.showMessage(
              title: appLocalizations.crashTest,
              message: TextSpan(text: appLocalizations.confirmForceCrashCore),
            );
            if (res != true) {
              return;
            }
            unawaited(coreAction.crash());
          },
        ),
      ListItem(
        leading: GlyphIcon(AppGlyphs.delete, color: errorColor),
        title: Text(
          appLocalizations.clearData,
          style: TextStyle(color: errorColor),
        ),
        onTap: () async {
          final storeAction = ref.read(storeActionProvider.notifier);
          final res = await dialogs.showMessage(
            title: appLocalizations.clearData,
            message: TextSpan(text: appLocalizations.confirmClearAllData),
          );
          if (res != true) {
            return;
          }
          await _runLoading(storeAction.handleClear);
        },
      ),
      ListItem(
        leading: const GlyphIcon(AppGlyphs.broom),
        title: Text(appLocalizations.pruneCache),
        onTap: () => _runLoading(
          () => ref.read(storeActionProvider.notifier).shakingStore(),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    final enable = ref.watch(
      appSettingProvider.select((state) => state.developerMode),
    );
    return PrismPageScope(
      child: Scaffold(
        title: appLocalizations.developerMode,
        isLoading: _isLoading,
        body: SectionsView(
          bottom: 20,
          children: [
            generateSection(
              items: [
                ListItem.toggle(
                  leading: const GlyphIcon(AppGlyphs.code),
                  title: Text(appLocalizations.developerMode),
                  value: enable,
                  onChanged: (value) {
                    ref
                        .read(appSettingProvider.notifier)
                        .update((state) => state.copyWith(developerMode: value));
                  },
                ),
              ],
            ),
            generateSection(
              title: appLocalizations.options,
              items: _buildOptionItems(context),
            ),
          ],
        ),
      ),
    );
  }
}

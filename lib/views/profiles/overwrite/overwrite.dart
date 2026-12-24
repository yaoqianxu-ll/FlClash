import 'dart:async';

import 'package:fl_clash/common/common.dart'
    hide AppShape, BuildContextExtension, ColorExtension, AppCorner,
        TextStyleExtension;
import 'package:fl_clash/enum/enum.dart' hide ItemPosition;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/profile_id.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:fl_clash/views/profiles/preview.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart'
    hide AdaptiveSizeExt, BaseNavigator, commonDuration;

import 'custom/custom.dart';
import 'script.dart';
import 'standard.dart';

class OverwriteView extends ConsumerStatefulWidget {
  final int profileId;

  const OverwriteView({super.key, required this.profileId});

  @override
  ConsumerState<OverwriteView> createState() => _OverwriteViewState();
}

class _OverwriteViewState extends ConsumerState<OverwriteView> {
  late SetupAction _setupAction;

  @override
  void initState() {
    super.initState();
    _setupAction = ref.read(setupActionProvider.notifier);
    ref.listenManual(clashConfigProvider(widget.profileId), (_, _) {});
  }

  Future<void> _handlePreview() async {
    final profile = ref.read(profileProvider(widget.profileId));
    if (profile == null) {
      return;
    }
    unawaited(
      BaseNavigator.push<String>(context, PreviewProfileView(profile: profile)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    return PrismPageScope(
      child: ProfileIdProvider(
        profileId: widget.profileId,
        child: Scaffold(
          title: appLocalizations.override,
          primaryAction: IconButtonData(
            glyph: AppGlyphs.eye,
            tooltip: appLocalizations.preview,
            onPressed: _handlePreview,
          ),
          body: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
              const _Title(),
              const _Content(),
              SliverToBoxAdapter(
                child: SizedBox(height: 16 + context.bottomInset),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _setupAction.autoApplyProfile();
    super.dispose();
  }
}

class _Title extends ConsumerWidget {
  const _Title();

  String _getTitle(BuildContext context, OverwriteType type) {
    return switch (type) {
      OverwriteType.standard => currentAppLocalizations.standard,
      OverwriteType.script => currentAppLocalizations.script,
      OverwriteType.custom => currentAppLocalizations.overwriteTypeCustom,
    };
  }

  String _getDesc(BuildContext context, OverwriteType type) {
    return switch (type) {
      OverwriteType.standard => currentAppLocalizations.standardModeDesc,
      OverwriteType.script => currentAppLocalizations.scriptModeDesc,
      OverwriteType.custom => currentAppLocalizations.overwriteTypeCustomDesc,
    };
  }

  void _handleChangeType(WidgetRef ref, int profileId, OverwriteType type) {
    ref.read(profilesProvider.notifier).updateProfile(profileId, (state) {
      return state.copyWith(overwriteType: type);
    });
  }

  @override
  Widget build(context, ref) {
    final appLocalizations = currentAppLocalizations;
    final profileId = ProfileIdProvider.of(context)!.profileId;
    final overwriteType = ref.watch(overwriteTypeProvider(profileId));
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoHeader(
            info: Info(
              label: appLocalizations.overrideMode,
              glyph: AppGlyphs.layers,
            ),
          ),
          Padding(
            padding: context.listInsets.page(top: infoSectionContentGap),
            child: SegmentedControl<OverwriteType>(
              segments: [
                for (final type in OverwriteType.values)
                  (type, _getTitle(context, type)),
              ],
              value: overwriteType,
              onChanged: (type) => _handleChangeType(ref, profileId, type),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: context.listInsets.page(),
            child: Text(
              _getDesc(context, overwriteType),
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: context.colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content();

  @override
  Widget build(BuildContext context, ref) {
    final profileId = ProfileIdProvider.of(context)!.profileId;
    final overwriteType = ref.watch(overwriteTypeProvider(profileId));
    return switch (overwriteType) {
      OverwriteType.standard => const StandardContent(),
      OverwriteType.script => const ScriptContent(),
      OverwriteType.custom => const CustomContent(),
    };
  }
}

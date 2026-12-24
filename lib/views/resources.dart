import 'dart:async';
import 'dart:io';

import 'package:fl_clash/common/common.dart'
    hide
        AppShape,
        AppCorner,
        BuildContextExtension,
        ColorExtension;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart' hide IconButtonData;
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:fl_clash/views/networking/prism_record.dart';
import 'package:fl_clash/widgets/fade_box.dart';
import 'package:fl_clash/widgets/input.dart';
import 'package:fl_clash/widgets/loading.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart'
    hide IconButton, Scaffold;
import 'package:path/path.dart' hide context;
import 'package:prism_ui/prism_ui.dart'
    show
        AppTextStyle,
        BuildContextExtension,
        IconButton,
        IconButtonData,
        SectionsView,
        generateSection;

class ResourcesView extends ConsumerWidget {
  const ResourcesView({super.key});

  Future<void> _updateInterval(WidgetRef ref, int updateInterval) async {
    final appLocalizations = currentAppLocalizations;
    final value = await dialogs.showCommonDialog<String>(
      child: InputDialog(
        title: appLocalizations.geoAutoUpdateInterval,
        value: updateInterval.toString(),
        suffixText: appLocalizations.hours,
        keyboardType: TextInputType.number,
        validator: (value) {
          if (value == null || value.isEmpty) {
            return appLocalizations.emptyTip(
              appLocalizations.geoAutoUpdateInterval,
            );
          }
          final interval = int.tryParse(value);
          if (interval == null) {
            return appLocalizations.numberTip(
              appLocalizations.geoAutoUpdateInterval,
            );
          }
          if (interval <= 0) {
            return appLocalizations.geoAutoUpdateIntervalTip;
          }
          return null;
        },
      ),
    );
    final interval = int.tryParse(value ?? '');
    if (interval == null || interval <= 0) {
      return;
    }
    ref
        .read(patchClashConfigProvider.notifier)
        .update((state) => state.copyWith(geoUpdateInterval: interval));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const geoResources = GeoResource.values;
    final appLocalizations = currentAppLocalizations;
    final geoSetting = ref.watch(
      patchClashConfigProvider.select(
        (state) => (
          autoUpdate: state.geoAutoUpdate,
          updateInterval: state.geoUpdateInterval,
        ),
      ),
    );
    final isUpdating = [
      for (final geoResource in geoResources)
        ref.watch(isUpdatingProvider(geoResource.updatingKey)),
    ].any((value) => value);

    void updateAutoUpdate(bool value) {
      ref
          .read(patchClashConfigProvider.notifier)
          .update((state) => state.copyWith(geoAutoUpdate: value));
    }

    return PrismPageScope(
      child: Scaffold(
        title: appLocalizations.resources,
        iconActions: [
          IconButtonData(
            glyph: AppGlyphs.sync,
            tooltip: appLocalizations.sync,
            isLoading: isUpdating,
            onPressed: isUpdating
                ? null
                : () async {
                    await globalState.safeRun<void>(
                      ref
                          .read(geoResourceActionProvider.notifier)
                          .updateAllGeoResources,
                      silence: false,
                    );
                  },
          ),
        ],
        body: SectionsView(
          bottom: 20,
          children: [
            generateSection(
              title: appLocalizations.geoOptions,
              items: [
                ListItem.toggle(
                  leading: const GlyphIcon(AppGlyphs.autoCheckUpdate),
                  title: Text(appLocalizations.geoAutoUpdate),
                  value: geoSetting.autoUpdate,
                  onChanged: updateAutoUpdate,
                ),
                ListItem(
                  leading: const GlyphIcon(AppGlyphs.clock),
                  title: Text(appLocalizations.geoAutoUpdateInterval),
                  trailing: Text(
                    appLocalizations.hoursCount(geoSetting.updateInterval),
                    style: AppTextStyle.subheadline
                        .of(context)
                        .copyWith(color: context.colorScheme.onSurfaceVariant),
                  ),
                  onTap: () {
                    _updateInterval(ref, geoSetting.updateInterval);
                  },
                ),
              ],
            ),
            generateSection(
              title: appLocalizations.geoResources,
              items: [
                for (final geoResource in geoResources)
                  _GeoResourceListItem(geoResource),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GeoResourceListItem extends ConsumerStatefulWidget {
  final GeoResource type;

  const _GeoResourceListItem(this.type);

  @override
  ConsumerState<_GeoResourceListItem> createState() =>
      _GeoResourceListItemState();
}

class _GeoResourceListItemState extends ConsumerState<_GeoResourceListItem> {
  late Future<FileInfo?> _fileInfoFuture;

  String get fileName {
    return switch (widget.type) {
      GeoResource.MMDB => MMDB,
      GeoResource.ASN => ASN,
      GeoResource.GEOIP => GEOIP,
      GeoResource.GEOSITE => GEOSITE,
    };
  }

  @override
  void initState() {
    super.initState();
    _fileInfoFuture = _getGeoFileInfo(fileName);
  }

  @override
  void didUpdateWidget(covariant _GeoResourceListItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.type != widget.type) {
      _fileInfoFuture = _getGeoFileInfo(fileName);
    }
  }

  Future<void> _updateUrl(String url) async {
    final newUrl = await dialogs.showCommonDialog<String>(
      child: UpdateGeoUrlFormDialog(
        title: widget.type.name,
        url: url,
        defaultValue: defaultGeoXUrl[widget.type],
      ),
    );
    if (newUrl != null && newUrl != url && mounted) {
      try {
        ref
            .read(geoResourceActionProvider.notifier)
            .updateGeoResourceUrl(widget.type, newUrl);
      } catch (e) {
        unawaited(
          dialogs.showMessage(
            title: widget.type.name,
            message: TextSpan(text: e.toString()),
          ),
        );
      }
    }
  }

  Future<FileInfo?> _getGeoFileInfo(String fileName) async {
    final homePath = await appPath.homeDirPath;
    final file = File(join(homePath, fileName));
    return file.getFileInfo();
  }

  Future<void> _handleUpdateGeoDataItem() {
    return globalState.safeRun<void>(() async {
      await ref
          .read(geoResourceActionProvider.notifier)
          .updateGeoResource(widget.type);
    }, silence: false);
  }

  void _refreshFileInfo() {
    setState(() {
      _fileInfoFuture = _getGeoFileInfo(fileName);
    });
  }

  @override
  Widget build(BuildContext context) {
    final updatingKey = widget.type.updatingKey;
    ref.listen(isUpdatingProvider(updatingKey), (previous, next) {
      if (previous == true && !next) {
        _refreshFileInfo();
      }
    });
    final isUpdating = ref.watch(isUpdatingProvider(updatingKey));
    final url = ref.watch(
      patchClashConfigProvider.select((state) => state.geoXUrl[widget.type]),
    );
    return FutureBuilder<FileInfo?>(
      future: _fileInfoFuture,
      builder: (context, snapshot) {
        final fileInfo = snapshot.data;
        return ListItem(
          onTap: url == null
              ? null
              : () {
                  _updateUrl(url);
                },
          title: Row(
            children: [
              Text(widget.type.name),
              if (url != null) ...[
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: context.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ],
          ),
          subtitle: fileInfo == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      PrismRecordTag(label: fileInfo.size.traffic.show),
                      PrismRecordTag(
                        label:
                            fileInfo.lastModified?.getLastUpdateTimeDesc(
                              context,
                            ) ??
                            currentAppLocalizations.unknown,
                      ),
                    ],
                  ),
                ),
          trailing: SizedBox.square(
            dimension: kMinInteractiveDimension,
            child: FadeThroughBox(
              alignment: Alignment.center,
              child: isUpdating
                  ? const SizedBox.square(
                      key: ValueKey('loading'),
                      dimension: kMinInteractiveDimension,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CommonCircleLoading(),
                      ),
                    )
                  : IconButton(
                      tooltip: currentAppLocalizations.sync,
                      onPressed: _handleUpdateGeoDataItem,
                      icon: const GlyphIcon(AppGlyphs.sync),
                    ),
            ),
          ),
        );
      },
    );
  }
}

class UpdateGeoUrlFormDialog extends StatelessWidget {
  final String title;
  final String url;
  final String? defaultValue;

  const UpdateGeoUrlFormDialog({
    super.key,
    required this.title,
    required this.url,
    this.defaultValue,
  });

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    return InputDialog(
      autovalidateMode: AutovalidateMode.onUserInteraction,
      title: title,
      value: url,
      resetValue: defaultValue,
      inputFormatters: TextInputLimits.limit(TextInputLimits.url),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return appLocalizations.emptyTip('').trim();
        }
        if (!value.isUrl) {
          return appLocalizations.urlTip('').trim();
        }
        return null;
      },
    );
  }
}

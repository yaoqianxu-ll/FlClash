import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/common.dart'
    hide AppShape, BuildContextExtension, ColorExtension, AppCorner,
        TextStyleExtension;
import 'package:fl_clash/enum/enum.dart' hide ItemPosition;
import 'package:fl_clash/models/models.dart' hide IconButtonData;
import 'package:fl_clash/pages/editor.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:prism_ui/prism_ui.dart'
    hide AdaptiveSizeExt, BaseNavigator, commonDuration;

import 'age_key_generator.dart';

class EditProfileView extends ConsumerStatefulWidget {
  final Profile profile;
  final BuildContext context;

  const EditProfileView({
    super.key,
    required this.context,
    required this.profile,
  });

  @override
  ConsumerState<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends ConsumerState<EditProfileView> {
  late final TextEditingController _labelController;
  late final TextEditingController _urlController;
  late final TextEditingController _autoUpdateDurationController;
  late final TextEditingController _ageSecretKeyController;
  late bool _autoUpdate;
  bool _obscureAgeSecretKey = true;
  String? _rawText;
  final GlobalKey<mui.FormState> _formKey = GlobalKey<mui.FormState>();
  final _fileInfoNotifier = ValueNotifier<FileInfo?>(null);
  late SetupAction _setupAction;
  Uint8List? _fileData;

  @override
  void initState() {
    super.initState();
    _labelController = TextEditingController(text: widget.profile.label);
    _urlController = TextEditingController(text: widget.profile.url);
    _autoUpdate = widget.profile.autoUpdate;
    _autoUpdateDurationController = TextEditingController(
      text: widget.profile.autoUpdateDuration.inMinutes.toString(),
    );
    _ageSecretKeyController = TextEditingController(
      text: widget.profile.ageSecretKey,
    );
    _setupAction = ref.read(setupActionProvider.notifier);
    _updateFileInfo();
  }

  Future<void> _updateFileInfo() async {
    final file = await widget.profile.file;
    final fileInfo = await file.getFileInfo();
    if (!mounted) {
      return;
    }
    _fileInfoNotifier.value = fileInfo;
  }

  Future<void> _handleConfirm() async {
    if (!_formKey.currentState!.validate()) return;
    var profile = widget.profile.copyWith(
      url: _urlController.text,
      label: _labelController.text,
      autoUpdate: _autoUpdate,
      autoUpdateDuration: Duration(
        minutes: int.parse(_autoUpdateDurationController.text),
      ),
      ageSecretKey: _ageSecretKeyController.text.trim().isEmpty
          ? null
          : _ageSecretKeyController.text.trim(),
    );
    final profilesAction = ref.read(profilesActionProvider.notifier);
    final hasUpdate = widget.profile.url != profile.url;
    if (_fileData != null) {
      if (profile.type == ProfileType.url && _autoUpdate) {
        final appLocalizations = currentAppLocalizations;
        final res = await dialogs.showMessage(
          title: appLocalizations.tip,
          message: TextSpan(text: appLocalizations.profileHasUpdate),
        );
        if (res == true) {
          profile = profile.copyWith(autoUpdate: false);
        }
      }
      final savedProfile = await globalState.safeRun(
        () => profile.saveFile(
          _fileData!,
          prepare: profilesAction.prepareProfileConfig,
        ),
      );
      if (savedProfile == null) {
        return;
      }
      profilesAction.putProfile(savedProfile);
    } else if (!hasUpdate) {
      profilesAction.putProfile(profile);
    } else {
      unawaited(
        globalState.safeRun(() async {
          await Future.delayed(commonDuration);
          if (hasUpdate) {
            await profilesAction.updateProfile(profile);
          }
        }),
      );
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _setAutoUpdate(bool value) {
    if (_autoUpdate == value) return;
    setState(() {
      _autoUpdate = value;
    });
  }

  Future<void> _handleSaveEdit(BuildContext context, String data) async {
    final message = await globalState.safeRun<String>(() async {
      final message = await ref
          .read(profilesActionProvider.notifier)
          .validateConfigWithData(data);
      return message;
    }, silence: false);
    if (message?.isNotEmpty == true) {
      unawaited(
        dialogs.showMessage(
          title: currentAppLocalizations.tip,
          message: TextSpan(text: message),
        ),
      );
      return;
    }
    if (context.mounted) {
      Navigator.of(context).pop(data);
    }
  }

  Future<void> _editProfileFile() async {
    if (_rawText == null) {
      final profilePath = await appPath.getProfilePath(
        widget.profile.id.toString(),
      );
      final file = File(profilePath);
      if (await file.exists()) {
        _rawText = await file.readAsString();
      }
    }
    if (!mounted) return;
    final title = widget.profile.label.takeFirstValid([
      widget.profile.id.toString(),
    ]);
    final editorPage = EditorPage(
      title: title,
      content: _rawText!,
      onSave: (context, _, content) {
        _handleSaveEdit(context, content);
      },
      onPop: (context, _, content) async {
        if (content == _rawText) {
          return true;
        }
        final res = await dialogs.showMessage(
          title: title,
          message: TextSpan(text: currentAppLocalizations.hasCacheChange),
        );
        if (res == true && context.mounted) {
          unawaited(_handleSaveEdit(context, content));
        } else {
          return true;
        }
        return false;
      },
    );
    final data = await BaseNavigator.push<String>(context, editorPage);
    if (!mounted || data == null) {
      return;
    }
    setState(() {
      _rawText = data;
      _fileData = Uint8List.fromList(utf8.encode(data));
    });
    _fileInfoNotifier.value = _fileInfoNotifier.value?.copyWith(
      size: _fileData?.length ?? 0,
      lastModified: DateTime.now(),
    );
  }

  Future<void> _uploadProfileFile() async {
    final platformFile = await globalState.safeRun(picker.pickerFile);
    if (platformFile == null) return;
    final fileData = await platformFile.readBytes();
    if (!mounted) {
      return;
    }
    setState(() {
      _fileData = fileData;
    });
    _fileInfoNotifier.value = _fileInfoNotifier.value?.copyWith(
      size: _fileData?.length ?? 0,
      lastModified: DateTime.now(),
    );
  }

  Future<void> _handleBack() async {
    final appLocalizations = currentAppLocalizations;
    final res = await dialogs.showMessage(
      title: appLocalizations.tip,
      message: TextSpan(text: appLocalizations.fileIsUpdate),
    );
    if (res == true) {
      unawaited(_handleConfirm());
    } else {
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    _urlController.dispose();
    _fileInfoNotifier.dispose();
    _autoUpdateDurationController.dispose();
    _ageSecretKeyController.dispose();
    super.dispose();
    _setupAction.autoApplyProfile();
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    final isUrl = widget.profile.type == ProfileType.url;
    final sections = [
      generateSection(
        items: [
          _ProfileFormRow(
            title: appLocalizations.name,
            trailing: _ProfileFormField(
              controller: _labelController,
              textInputAction: TextInputAction.next,
              inputFormatters: TextInputLimits.limit(TextInputLimits.name),
              validator: (String? value) {
                if (value == null || value.isEmpty) {
                  return appLocalizations.profileNameNullValidationDesc;
                }
                return null;
              },
            ),
          ),
          if (isUrl) ...[
            _ProfileFormRow(
              title: appLocalizations.url,
              trailing: _ProfileFormField(
                controller: _urlController,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                inputFormatters: TextInputLimits.limit(TextInputLimits.url),
                validator: (String? value) {
                  if (value == null || value.isEmpty) {
                    return appLocalizations.profileUrlNullValidationDesc;
                  }
                  if (!value.isUrl) {
                    return appLocalizations.profileUrlInvalidValidationDesc;
                  }
                  return null;
                },
              ),
            ),
            _ProfileFormRow(
              title: appLocalizations.ageSecretKeyOptional,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Flexible(
                    child: _ProfileFormField(
                      controller: _ageSecretKeyController,
                      obscureText: _obscureAgeSecretKey,
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value?.isNotEmpty == true &&
                            !value!.startsWith('AGE-SECRET-KEY-')) {
                          return appLocalizations
                              .ageSecretKeyInvalidValidationDesc;
                        }
                        return null;
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: _obscureAgeSecretKey
                        ? appLocalizations.showPassword
                        : appLocalizations.hidePassword,
                    onPressed: () {
                      setState(() {
                        _obscureAgeSecretKey = !_obscureAgeSecretKey;
                      });
                    },
                    icon: GlyphIcon(
                      _obscureAgeSecretKey
                          ? AppGlyphs.eye
                          : AppGlyphs.eyeOff,
                    ),
                  ),
                ],
              ),
            ),
            ListItem.toggle(
              title: Text(appLocalizations.autoUpdate),
              value: _autoUpdate,
              onChanged: _setAutoUpdate,
            ),
            if (_autoUpdate)
              _ProfileFormRow(
                title: appLocalizations.autoUpdateInterval,
                trailing: _ProfileFormField(
                  controller: _autoUpdateDurationController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  inputFormatters: TextInputLimits.digitsOnly(
                    TextInputLimits.interval,
                  ),
                  validator: (String? value) {
                    if (value == null || value.isEmpty) {
                      return appLocalizations
                          .profileAutoUpdateIntervalNullValidationDesc;
                    }
                    try {
                      int.parse(value);
                    } catch (_) {
                      return appLocalizations
                          .profileAutoUpdateIntervalInvalidValidationDesc;
                    }
                    return null;
                  },
                ),
              ),
          ],
        ],
      ),
      generateSection(
        items: [
          _ProfileFileItem(
            fileInfoNotifier: _fileInfoNotifier,
            onEdit: _editProfileFile,
            onUpload: _uploadProfileFile,
          ),
        ],
      ),
    ];
    return PrismPageScope(
      child: FocusTraversalGroup(
        policy: PageTraversalPolicy(),
        child: PageFocusScope(
          child: PopGuard(
            onPop: _fileData == null
                ? null
                : (_) {
                    _handleBack();
                    return false;
                  },
            child: Scaffold(
              title: appLocalizations.edit,
              iconActions: [
                IconButtonData(
                  glyph: AppGlyphs.key,
                  tooltip: appLocalizations.ageKeyGenerateTitle,
                  onPressed: () {
                    dialogs.showCommonDialog<void>(
                      child: const AgeKeyGeneratorDialog(),
                    );
                  },
                ),
              ],
              confirmationAction: IconButtonData(
                glyph: AppGlyphs.check,
                tooltip: appLocalizations.save,
                onPressed: _handleConfirm,
              ),
              body: mui.Form(
                key: _formKey,
                child: SectionsView(bottom: 20, children: sections),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileFormRow extends StatelessWidget {
  static const _spacing = 16.0;

  final String title;
  final Widget? trailing;

  const _ProfileFormRow({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    return DecorationListItem(
      minVerticalPadding: trailing == null ? null : 0,
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: _spacing,
        children: [
          Flexible(
            flex: 2,
            child: TooltipLabel(
              title,
              style: context.listTitleStyle,
              maxLines: 2,
            ),
          ),
          if (trailing != null)
            Flexible(
              child: SizedBox(
                height: context.listRowHeight,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: trailing,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProfileFormField extends StatelessWidget {
  final TextEditingController controller;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final FormFieldValidator<String>? validator;

  const _ProfileFormField({
    required this.controller,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return mui.TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      inputFormatters: inputFormatters,
      obscureText: obscureText,
      validator: validator,
      textAlign: TextAlign.end,
      cursorWidth: 2,
      style: context.listTitleStyle,
      decoration: const mui.InputDecoration.collapsed(
        hintText: null,
        border: mui.InputBorder.none,
      ),
    );
  }
}

class _ProfileFileItem extends StatelessWidget {
  const _ProfileFileItem({
    required this.fileInfoNotifier,
    required this.onEdit,
    required this.onUpload,
  });

  final ValueNotifier<FileInfo?> fileInfoNotifier;
  final VoidCallback onEdit;
  final VoidCallback onUpload;

  Widget _buildSubtitle(BuildContext context, FileInfo fileInfo) {
    return Text(
      fileInfo.getDesc(context),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.listCaptionStyle,
    );
  }

  List<PopupMenuItem> _menuItems(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    return [
      PopupMenuItem(
        glyph: AppGlyphs.edit,
        label: appLocalizations.edit,
        onPressed: onEdit,
      ),
      PopupMenuItem(
        glyph: AppGlyphs.upload,
        label: appLocalizations.upload,
        onPressed: onUpload,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    return ValueListenableBuilder<FileInfo?>(
      valueListenable: fileInfoNotifier,
      builder: (context, fileInfo, _) {
        return FadeThroughBox(
          alignment: Alignment.centerLeft,
          child: fileInfo == null
              ? const SizedBox.shrink()
              : DecorationListItem(
                  title: Text(appLocalizations.profile),
                  subtitle: _buildSubtitle(context, fileInfo),
                  trailing: PopupAnchor(
                    placement: PopupPlacement.overAnchorEnd,
                    targetBuilder: (open) => IconButton(
                      tooltip: appLocalizations.more,
                      onPressed: open,
                      icon: const GlyphIcon(AppGlyphs.more),
                    ),
                    popupBuilder: (_) => PopupMenu(items: _menuItems(context)),
                  ),
                  onPressed: onEdit,
                ),
        );
      },
    );
  }
}

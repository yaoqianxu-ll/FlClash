import 'dart:async';
import 'dart:convert';

import 'package:fl_clash/common/common.dart'
    hide AppShape, BuildContextExtension, ColorExtension, AppCorner,
        TextStyleExtension;
import 'package:fl_clash/models/models.dart' hide IconButtonData;
import 'package:fl_clash/pages/editor.dart';
import 'package:fl_clash/pages/scan.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:fl_clash/views/profiles/age_key_generator.dart';
import 'package:fl_clash/widgets/input.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:prism_ui/prism_ui.dart'
    hide AdaptiveSizeExt, BaseNavigator, InputDialog, commonDuration;

class AddProfileView extends ConsumerWidget {
  final BuildContext context;
  final BuildContext? editorContext;

  const AddProfileView({super.key, required this.context, this.editorContext});

  Future<void> _handleAddProfileFormFile(WidgetRef ref) async {
    unawaited(ref.read(profilesActionProvider.notifier).addProfileFormFile());
  }

  Future<void> _toScan(WidgetRef ref) async {
    final profilesAction = ref.read(profilesActionProvider.notifier);
    if (system.isDesktop) {
      unawaited(profilesAction.addProfileFormQrCode());
      return;
    }
    final url = await BaseNavigator.push(context, const ScanPage());
    if (url != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(profilesAction.addProfileFormURL(url));
      });
    }
  }

  Future<void> _toAdd(WidgetRef ref) async {
    final profilesAction = ref.read(profilesActionProvider.notifier);
    final result = await dialogs
        .showCommonDialog<({String url, String? ageSecretKey})>(
          child: const URLFormDialog(),
        );
    if (result != null) {
      unawaited(
        profilesAction.addProfileFormURL(
          result.url,
          ageSecretKey: result.ageSecretKey,
        ),
      );
    }
  }

  Future<void> _createProfile(BuildContext context, WidgetRef ref) async {
    final appLocalizations = currentAppLocalizations;
    final profilesAction = ref.read(profilesActionProvider.notifier);
    final name = await dialogs.showCommonDialog<String>(
      child: InputDialog(
        autofocus: true,
        title: appLocalizations.newProfile,
        value: '',
        labelText: appLocalizations.name,
        inputFormatters: TextInputLimits.limit(TextInputLimits.name),
        validator: (value) => value == null || value.trim().isEmpty
            ? appLocalizations.profileNameNullValidationDesc
            : null,
      ),
    );
    if (name == null || !context.mounted) return;
    final navigationContext = editorContext ?? context;
    if (!navigationContext.mounted) return;
    if (editorContext != null) {
      Navigator.of(context).pop();
    }
    final profile = Profile.normal(label: name.trim());
    var saving = false;

    Future<void> save(BuildContext editorContext, String content) async {
      if (saving) return;
      saving = true;
      try {
        final saved = await globalState.safeRun(
          () => profile.saveFile(
            Uint8List.fromList(utf8.encode(content)),
            prepare: profilesAction.prepareProfileConfig,
          ),
          title: appLocalizations.newProfile,
        );
        if (saved == null) return;
        profilesAction.putProfile(saved);
        if (editorContext.mounted) {
          Navigator.of(editorContext).pop();
        }
      } finally {
        saving = false;
      }
    }

    await BaseNavigator.push<void>(
      navigationContext,
      EditorPage(
        title: profile.label,
        content: '',
        onSave: (context, _, content) => save(context, content),
        onPop: (context, _, content) async {
          if (saving) return false;
          if (content.isEmpty) return true;
          final result = await dialogs.showMessage(
            title: profile.label,
            message: TextSpan(text: appLocalizations.hasCacheChange),
          );
          if (result != true) return true;
          if (context.mounted) await save(context, content);
          return false;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = currentAppLocalizations;
    return ListView(
      padding: EdgeInsets.only(
        top: context.contentTopPadding,
        bottom: 16 + context.bottomInset,
      ),
      children: [
        ListItem(
          leading: const GlyphIcon(AppGlyphs.qrCode),
          title: Text(appLocalizations.qrcode),
          subtitle: Text(appLocalizations.qrcodeDesc),
          onTap: () => _toScan(ref),
        ),
        ListItem(
          leading: const GlyphIcon(AppGlyphs.listAdd),
          title: Text(appLocalizations.newProfile),
          subtitle: Text(appLocalizations.newProfileDesc),
          onTap: () => _createProfile(context, ref),
        ),
        ListItem(
          leading: const GlyphIcon(AppGlyphs.importFile),
          title: Text(appLocalizations.file),
          subtitle: Text(appLocalizations.fileDesc),
          onTap: () => _handleAddProfileFormFile(ref),
        ),
        ListItem(
          leading: const GlyphIcon(AppGlyphs.cloudDownload),
          title: Text(appLocalizations.url),
          subtitle: Text(appLocalizations.urlDesc),
          onTap: () => _toAdd(ref),
        ),
      ],
    );
  }
}

class URLFormDialog extends StatefulWidget {
  const URLFormDialog({super.key});

  @override
  State<URLFormDialog> createState() => _URLFormDialogState();
}

class _URLFormDialogState extends State<URLFormDialog> {
  final _urlController = TextEditingController();
  final _ageSecretKeyController = TextEditingController();
  final _formKey = GlobalKey<mui.FormState>();
  bool _obscureAgeSecretKey = true;

  void _handleAddProfileFormURL() {
    if (!_formKey.currentState!.validate()) return;
    final ageSecretKey = _ageSecretKeyController.text.trim();
    Navigator.of(context).pop<({String url, String? ageSecretKey})>((
      url: _urlController.text.trim(),
      ageSecretKey: ageSecretKey.isEmpty ? null : ageSecretKey,
    ));
  }

  Future<void> _showAgeKeyGenerator() async {
    await dialogs.showCommonDialog<void>(child: const AgeKeyGeneratorDialog());
  }

  Future<void> _pasteUrlFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    var text = data?.text?.trim() ?? '';
    if (text.isEmpty || !mounted) return;
    if (text.length > TextInputLimits.url) {
      text = text.substring(0, TextInputLimits.url);
    }
    _urlController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    _ageSecretKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    return PrismPageScope(
      child: AlertDialog(
        title: appLocalizations.importFromURL,
      actions: [
        IconButton(
          tooltip: appLocalizations.ageKeyGenerateTitle,
          onPressed: _showAgeKeyGenerator,
          icon: const GlyphIcon(AppGlyphs.key),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(appLocalizations.cancel),
        ),
        TextButton(
          onPressed: _handleAddProfileFormURL,
          child: Text(appLocalizations.submit),
        ),
      ],
      // The form is still a Material one, whose TextField needs a Material
      // ancestor the prism dialog has not.
      child: mui.Material(
        type: mui.MaterialType.transparency,
        child: SizedBox(
          width: 300,
          child: mui.Form(
          key: _formKey,
          child: Wrap(
            runSpacing: 16,
            children: [
              mui.TextFormField(
                autofocus: true,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _handleAddProfileFormURL(),
                minLines: 1,
                maxLines: 5,
                inputFormatters: TextInputLimits.limit(TextInputLimits.url),
                controller: _urlController,
                decoration: mui.InputDecoration(
                  labelText: appLocalizations.url,
                  suffixIcon: mui.IconButton(
                    tooltip: appLocalizations.paste,
                    onPressed: _pasteUrlFromClipboard,
                    icon: const mui.Icon(Symbols.content_paste),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return appLocalizations.emptyTip('').trim();
                  }
                  if (!value.isUrl) {
                    return appLocalizations.urlTip('').trim();
                  }
                  return null;
                },
              ),
              mui.TextFormField(
                controller: _ageSecretKeyController,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _handleAddProfileFormURL(),
                obscureText: _obscureAgeSecretKey,
                decoration: mui.InputDecoration(
                  labelText: appLocalizations.ageSecretKeyOptional,
                  suffixIcon: mui.IconButton(
                    tooltip: _obscureAgeSecretKey
                        ? appLocalizations.showPassword
                        : appLocalizations.hidePassword,
                    onPressed: () {
                      setState(() {
                        _obscureAgeSecretKey = !_obscureAgeSecretKey;
                      });
                    },
                    icon: mui.Icon(
                      _obscureAgeSecretKey
                          ? Symbols.visibility
                          : Symbols.visibility_off,
                    ),
                  ),
                ),
                validator: (value) {
                  if (value?.isNotEmpty == true &&
                      !value!.startsWith('AGE-SECRET-KEY-')) {
                    return appLocalizations.ageSecretKeyInvalidValidationDesc;
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      ),
    ),
    );
  }
}

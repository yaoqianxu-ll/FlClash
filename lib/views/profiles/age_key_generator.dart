import 'package:fl_clash/common/common.dart'
    hide AppShape, BuildContextExtension, ColorExtension, AppCorner,
        TextStyleExtension;
import 'package:fl_clash/core/method.dart';
import 'package:fl_clash/providers/core.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart'
    hide AdaptiveSizeExt, BaseNavigator, commonDuration;

class AgeKeyGeneratorDialog extends ConsumerStatefulWidget {
  const AgeKeyGeneratorDialog({super.key});

  @override
  ConsumerState<AgeKeyGeneratorDialog> createState() =>
      _AgeKeyGeneratorDialogState();
}

class _AgeKeyGeneratorDialogState extends ConsumerState<AgeKeyGeneratorDialog> {
  late final TextEditingController _privateKeyController;
  late final TextEditingController _publicKeyController;
  bool _generateFromPrivateKey = false;
  String? _helperText;
  bool _isGenerating = false;

  @override
  void initState() {
    super.initState();
    _privateKeyController = TextEditingController();
    _publicKeyController = TextEditingController();
  }

  @override
  void dispose() {
    _privateKeyController.dispose();
    _publicKeyController.dispose();
    super.dispose();
  }

  Future<void> _pastePrivateKeyFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty || !mounted) return;
    setState(() {
      _privateKeyController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      _helperText = null;
    });
  }

  Future<void> _handleGenerate() async {
    final appLocalizations = currentAppLocalizations;
    setState(() {
      _helperText = null;
      _isGenerating = true;
    });

    try {
      final privateKey = _privateKeyController.text.trim();
      if (_generateFromPrivateKey) {
        if (privateKey.isEmpty || !privateKey.startsWith('AGE-SECRET-KEY-')) {
          setState(() {
            _helperText = appLocalizations.agePrivateKeyRequired;
          });
          return;
        }
        final publicKey = await ref
            .read(coreHandlerProvider)
            .convertAgeSecretKeyToPublicKey(privateKey);
        if (!mounted) {
          return;
        }
        if (publicKey.isNotEmpty) {
          setState(() {
            _publicKeyController.text = publicKey;
          });
        } else {
          setState(() {
            _helperText = appLocalizations.agePrivateKeyRequired;
          });
        }
        return;
      }

      final keyPair = await ref.read(coreHandlerProvider).generateAgeKeyPair();
      if (!mounted) {
        return;
      }
      final secretKey = keyPair['secret-key'] ?? '';
      final publicKey = keyPair['public-key'] ?? '';
      if (secretKey.isNotEmpty && publicKey.isNotEmpty) {
        setState(() {
          _privateKeyController.text = secretKey;
          _publicKeyController.text = publicKey;
          _helperText = appLocalizations.ageKeyPairGeneratedSuccess;
        });
      }
    } on CoreMethodException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _helperText = e.message;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _helperText = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isGenerating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    final isError = _helperText == appLocalizations.agePrivateKeyRequired;
    final isSuccess =
        _helperText == appLocalizations.ageKeyPairGeneratedSuccess;
    return PrismPageScope(
      child: AlertDialog(
        title: appLocalizations.ageKeyGenerateTitle,
        hasFields: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(appLocalizations.cancel),
          ),
          TextButton(
            onPressed: _isGenerating ? null : _handleGenerate,
            child: Text(appLocalizations.generateSecret),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            _AgeKeyField(
              label: appLocalizations.agePrivateKeyLabel,
              controller: _privateKeyController,
              suffix: IconButton(
                tooltip: _generateFromPrivateKey
                    ? appLocalizations.paste
                    : appLocalizations.copy,
                icon: GlyphIcon(
                  _generateFromPrivateKey ? AppGlyphs.paste : AppGlyphs.copy,
                ),
                onPressed: _generateFromPrivateKey
                    ? _pastePrivateKeyFromClipboard
                    : () => copyText(context, _privateKeyController.text),
              ),
              onChanged: (_) {
                if (_helperText != null) {
                  setState(() {
                    _helperText = null;
                  });
                }
              },
            ),
            const SizedBox(height: 16),
            _AgeKeyField(
              label: appLocalizations.agePublicKeyLabel,
              controller: _publicKeyController,
              readOnly: true,
              helperText: _helperText,
              helperColor: isError
                  ? context.colorScheme.error
                  : isSuccess
                  ? context.colorScheme.primary
                  : null,
              suffix: IconButton(
                tooltip: appLocalizations.copy,
                icon: const GlyphIcon(AppGlyphs.copy),
                onPressed: () => copyText(context, _publicKeyController.text),
              ),
            ),
            const SizedBox(height: 8),
            ListItem.checkbox(
              title: Text(appLocalizations.generateFromPrivateKey),
              value: _generateFromPrivateKey,
              onChanged: (value) {
                setState(() {
                  _generateFromPrivateKey = value ?? false;
                  _helperText = null;
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AgeKeyField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final Widget? suffix;
  final bool readOnly;
  final String? helperText;
  final Color? helperColor;
  final ValueChanged<String>? onChanged;

  const _AgeKeyField({
    required this.label,
    required this.controller,
    this.suffix,
    this.readOnly = false,
    this.helperText,
    this.helperColor,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final helper = helperText;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          label,
          style: AppTextStyle.footnote
              .of(context)
              .copyWith(color: colorScheme.onSurfaceVariant),
        ),
        TextField(
          controller: controller,
          readOnly: readOnly,
          onChanged: onChanged,
          style: AppTextStyle.subheadline.of(context),
          decoration: InputDecoration(
            filled: true,
            fillColor: colorScheme.surfaceContainerHigh,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            suffixIcon: suffix,
            enabledBorder: const NoInputBorder(),
          ),
        ),
        if (helper != null)
          Text(
            helper,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.footnote.of(context).copyWith(
              color: helperColor ?? colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

part of '../general.dart';

const _defaultUaValue = '';
const _customUaValue = '__custom_ua__';
const _presetUas = ['clash-verge/v2.4.2', 'ClashforWindows/0.19.23'];

class _UaDialogResult {
  final String value;
  final bool isCustom;

  const _UaDialogResult({required this.value, required this.isCustom});
}

class _UaDialog extends StatefulWidget {
  final String? value;
  final String customValue;

  const _UaDialog({this.value, required this.customValue});

  @override
  State<_UaDialog> createState() => _UaDialogState();
}

class _UaDialogState extends State<_UaDialog> {
  late final TextEditingController _customController;
  final _customFocusNode = FocusNode();
  late String _groupValue;

  @override
  void initState() {
    super.initState();
    final value = widget.value ?? _defaultUaValue;
    _groupValue = _presetUas.contains(value) || value.isEmpty
        ? value
        : _customUaValue;
    _customController = TextEditingController(
      text: _groupValue == _customUaValue ? value : widget.customValue,
    );
  }

  void _handleChanged(String? value) {
    if (value == null) {
      return;
    }
    if (value == _customUaValue) {
      setState(() {
        _groupValue = value;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _customFocusNode.requestFocus();
        }
      });
      return;
    }
    Navigator.of(context).pop(_UaDialogResult(value: value, isCustom: false));
  }

  void _handleSubmit() {
    if (_validateCustom(context.appLocalizations) != null) {
      return;
    }
    Navigator.of(context).pop(
      _UaDialogResult(
        value: _groupValue == _customUaValue
            ? _customController.text
            : _groupValue,
        isCustom: _groupValue == _customUaValue,
      ),
    );
  }

  @override
  void dispose() {
    _customController.dispose();
    _customFocusNode.dispose();
    super.dispose();
  }

  String? _validateCustom(AppLocalizations appLocalizations) {
    if (_groupValue != _customUaValue) {
      return null;
    }
    return _customController.text.trim().isEmpty
        ? appLocalizations.emptyTip(appLocalizations.userAgent)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return AlertDialog(
      title: appLocalizations.userAgent,
      hasFields: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(appLocalizations.cancel),
        ),
        TextButton(
          onPressed: _handleSubmit,
          child: Text(appLocalizations.submit),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          SegmentedControl<String>(
            value: _groupValue,
            segments: [
              (_defaultUaValue, appLocalizations.defaultText),
              for (final ua in _presetUas) (ua, ua),
              (_customUaValue, appLocalizations.custom),
            ],
            onChanged: _handleChanged,
          ),
          if (_groupValue == _customUaValue)
            ConfigDialogField(
              controller: _customController,
              focusNode: _customFocusNode,
              hintText: appLocalizations.custom,
              keyboardType: TextInputType.url,
              maxLength: TextInputLimits.userAgent,
              inputFormatters: TextInputLimits.limit(TextInputLimits.userAgent),
              autofocus: true,
              errorText: _validateCustom(appLocalizations),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _handleSubmit(),
            ),
        ],
      ),
    );
  }
}

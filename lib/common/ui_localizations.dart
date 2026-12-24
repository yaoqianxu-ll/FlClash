import 'package:fl_clash/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/l10n.dart';

/// The kit's own strings — dialogs, search fields, text selection menus — read
/// from the app's translations.
class AppUiLocalizations extends UiLocalizations {
  AppUiLocalizations(this._l10n);

  final AppLocalizations _l10n;

  static const LocalizationsDelegate<UiLocalizations> delegate =
      _AppUiLocalizationsDelegate();

  @override
  String get back => _l10n.back;

  @override
  String get cancel => _l10n.cancel;

  @override
  String get clearSearch => _l10n.clearSearch;

  @override
  String get close => _l10n.close;

  @override
  String get copy => _l10n.copy;

  @override
  String get cut => _l10n.cut;

  @override
  String get dialog => _l10n.close;

  @override
  String get hidePassword => _l10n.hidePassword;

  @override
  String get more => _l10n.more;

  @override
  String get noSearchResults => _l10n.search;

  @override
  String get paste => _l10n.paste;

  @override
  String get reset => _l10n.reset;

  @override
  String get search => _l10n.search;

  @override
  String get select => _l10n.selectAll;

  @override
  String get selectAll => _l10n.selectAll;

  @override
  String get showLess => _l10n.showLess;

  @override
  String get showMore => _l10n.showMore;

  @override
  String get showPassword => _l10n.showPassword;

  @override
  String get sort => _l10n.sort;

  @override
  String get submit => _l10n.submit;
}

class _AppUiLocalizationsDelegate
    extends LocalizationsDelegate<UiLocalizations> {
  const _AppUiLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.delegate.isSupported(locale);

  @override
  Future<UiLocalizations> load(Locale locale) async {
    final l10n = await AppLocalizations.delegate.load(locale);
    return AppUiLocalizations(l10n);
  }

  @override
  bool shouldReload(_AppUiLocalizationsDelegate old) => false;
}

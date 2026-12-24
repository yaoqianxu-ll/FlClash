import 'package:fl_clash/enum/enum.dart' show FontFamily;
import 'package:flutter/widgets.dart';

export 'package:fl_clash/enum/enum.dart' show FontFamily;

extension FontFamilyTextStyle on TextStyle {
  TextStyle get toJetBrainsMono =>
      copyWith(fontFamily: FontFamily.jetBrainsMono.value);
}

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The app's language, chosen in the settings: 'ar' (default) or 'fr'.
/// The whole app is rebuilt when it changes.
final language = ValueNotifier<String>('ar');

const languages = {'ar': 'العربية', 'fr': 'Français'};

String get lang => language.value;
bool get isRtl => lang != 'fr';
TextDirection get textDir => isRtl ? TextDirection.rtl : TextDirection.ltr;

/// Each text is written in both languages where it is used.
String tr(String ar, String fr) => lang == 'fr' ? fr : ar;

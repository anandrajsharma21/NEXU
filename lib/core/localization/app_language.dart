import 'package:flutter/material.dart';

enum AppLanguage {
  english('en', 'English'),
  assamese('as', 'অসমীয়া'),
  bengali('bn', 'বাংলা'),
  bodo('brx', 'बर’'),
  dogri('doi', 'डोगरी'),
  gujarati('gu', 'ગુજરાતી'),
  hindi('hi', 'हिन्दी'),
  kannada('kn', 'ಕನ್ನಡ'),
  kashmiri('ks', 'کٲشُر', script: 'Arab'),
  konkani('kok', 'कोंकणी'),
  maithili('mai', 'मैथिली'),
  malayalam('ml', 'മലയാളം'),
  manipuri('mni', 'ꯃꯤꯇꯩ ꯂꯣꯟ', script: 'Mtei'),
  marathi('mr', 'मराठी'),
  nepali('ne', 'नेपाली'),
  odia('or', 'ଓଡ଼ିଆ'),
  punjabi('pa', 'ਪੰਜਾਬੀ'),
  sanskrit('sa', 'संस्कृतम्'),
  santali('sat', 'ᱥᱟᱱᱛᱟᱲᱤ', script: 'Olck'),
  sindhi('sd', 'سنڌي', script: 'Arab'),
  tamil('ta', 'தமிழ்'),
  telugu('te', 'తెలుగు'),
  urdu('ur', 'اردو'),
  arabic('ar', 'العربية'),
  chinese('zh', '简体中文', script: 'Hans'),
  french('fr', 'Français'),
  german('de', 'Deutsch'),
  indonesian('id', 'Bahasa Indonesia'),
  italian('it', 'Italiano'),
  japanese('ja', '日本語'),
  korean('ko', '한국어'),
  portuguese('pt', 'Português'),
  russian('ru', 'Русский'),
  spanish('es', 'Español'),
  thai('th', 'ไทย'),
  turkish('tr', 'Türkçe'),
  vietnamese('vi', 'Tiếng Việt');

  const AppLanguage(this.code, this.nativeName, {this.script});

  final String code;
  final String nativeName;
  final String? script;

  Locale get locale =>
      Locale.fromSubtags(languageCode: code, scriptCode: script);

  static AppLanguage? fromCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return null;
  }
}

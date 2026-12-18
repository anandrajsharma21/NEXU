import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_language.dart';

enum AppText {
  home,
  finance,
  sales,
  stock,
  more,
  workspace,
  appearance,
  language,
  systemLanguage,
}

class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;

  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings) ??
      const AppStrings(AppLanguage.english);

  static final supportedLocales = [
    for (final language in AppLanguage.values) language.locale,
  ];

  static const delegates = <LocalizationsDelegate<dynamic>>[
    _AppStringsDelegate(),
    _AppDirectionDelegate(),
    ...GlobalMaterialLocalizations.delegates,
    _EnglishFallback<MaterialLocalizations>(DefaultMaterialLocalizations()),
    _EnglishFallback<CupertinoLocalizations>(DefaultCupertinoLocalizations()),
  ];

  String text(AppText key) => _strings[language]![key.index];
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLanguage.fromCode(locale.languageCode) != null;

  @override
  Future<AppStrings> load(Locale locale) => SynchronousFuture(
    AppStrings(
      AppLanguage.fromCode(locale.languageCode) ?? AppLanguage.english,
    ),
  );

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}

class _AppDirectionDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const _AppDirectionDelegate();

  static const _rtlLanguages = {'ar', 'ks', 'sd', 'ur'};

  @override
  bool isSupported(Locale locale) =>
      (_rtlLanguages.contains(locale.languageCode) &&
          !const {'ar', 'ur'}.contains(locale.languageCode)) ||
      !GlobalWidgetsLocalizations.delegate.isSupported(locale);

  @override
  Future<WidgetsLocalizations> load(Locale locale) => SynchronousFuture(
    _AppDirection(
      _rtlLanguages.contains(locale.languageCode)
          ? TextDirection.rtl
          : TextDirection.ltr,
    ),
  );

  @override
  bool shouldReload(_AppDirectionDelegate old) => false;
}

class _AppDirection extends DefaultWidgetsLocalizations {
  const _AppDirection(this.textDirection);

  @override
  final TextDirection textDirection;
}

// Some NEXU languages do not have Flutter framework translations yet.
class _EnglishFallback<T> extends LocalizationsDelegate<T> {
  const _EnglishFallback(this.value);

  final T value;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) => SynchronousFuture(value);

  @override
  bool shouldReload(_EnglishFallback<T> old) => false;
}

// Values follow the order of AppText.
const _strings = <AppLanguage, List<String>>{
  AppLanguage.english: [
    'Home',
    'Finance',
    'Sales',
    'Stock',
    'More',
    'WORKSPACE',
    'Appearance',
    'Language',
    'Use device language',
  ],
  AppLanguage.assamese: [
    'মুখ্য পৃষ্ঠা',
    'বিত্ত',
    'বিক্ৰী',
    'মজুত',
    'অধিক',
    'কৰ্মক্ষেত্ৰ',
    'ৰূপসজ্জা',
    'ভাষা',
    'ডিভাইচৰ ভাষা',
  ],
  AppLanguage.bengali: [
    'হোম',
    'অর্থ',
    'বিক্রি',
    'মজুত',
    'আরও',
    'কর্মক্ষেত্র',
    'চেহারা',
    'ভাষা',
    'ডিভাইসের ভাষা',
  ],
  AppLanguage.bodo: [
    'गाहाय बिलाइ',
    'रांखान्थि',
    'फाननाय',
    'मजुत',
    'गोबां',
    'खामानि जायगा',
    'महर',
    'राव',
    'डिभाइसनि राव',
  ],
  AppLanguage.dogri: [
    'घर',
    'वित्त',
    'बिक्री',
    'भंडार',
    'होर',
    'कम्म थाह्र',
    'दिक्ख',
    'भाशा',
    'उपकरण दी भाशा',
  ],
  AppLanguage.gujarati: [
    'મુખપૃષ્ઠ',
    'નાણાં',
    'વેચાણ',
    'જથ્થો',
    'વધુ',
    'કાર્યક્ષેત્ર',
    'દેખાવ',
    'ભાષા',
    'ઉપકરણની ભાષા',
  ],
  AppLanguage.hindi: [
    'होम',
    'वित्त',
    'बिक्री',
    'स्टॉक',
    'अधिक',
    'कार्यक्षेत्र',
    'दिखावट',
    'भाषा',
    'डिवाइस की भाषा',
  ],
  AppLanguage.kannada: [
    'ಮುಖಪುಟ',
    'ಹಣಕಾಸು',
    'ಮಾರಾಟ',
    'ದಾಸ್ತಾನು',
    'ಇನ್ನಷ್ಟು',
    'ಕಾರ್ಯಕ್ಷೇತ್ರ',
    'ಗೋಚರಿಕೆ',
    'ಭಾಷೆ',
    'ಸಾಧನದ ಭಾಷೆ',
  ],
  AppLanguage.kashmiri: [
    'گَرٕ',
    'مالیات',
    'فروخت',
    'ذخیرٕ',
    'مزید',
    'کٲم جایہِ',
    'ظاہری شکل',
    'زَبان',
    'آلُک زَبان',
  ],
  AppLanguage.konkani: [
    'मुखेल पान',
    'वित्त',
    'विक्री',
    'साठो',
    'आनीक',
    'कार्यसुवात',
    'दिसप',
    'भास',
    'उपकरणाची भास',
  ],
  AppLanguage.maithili: [
    'मुखपृष्ठ',
    'वित्त',
    'बिक्री',
    'भण्डार',
    'आओर',
    'कार्यक्षेत्र',
    'रूप',
    'भाषा',
    'उपकरणक भाषा',
  ],
  AppLanguage.malayalam: [
    'ഹോം',
    'ധനകാര്യം',
    'വിൽപ്പന',
    'സ്റ്റോക്ക്',
    'കൂടുതൽ',
    'പ്രവർത്തനസ്ഥലം',
    'രൂപഭാവം',
    'ഭാഷ',
    'ഉപകരണത്തിന്റെ ഭാഷ',
  ],
  AppLanguage.manipuri: [
    'ꯍꯣꯝ',
    'ꯁꯦꯟꯃꯤꯠ',
    'ꯌꯣꯟꯕ',
    'ꯁ꯭ꯇꯣꯛ',
    'ꯑꯍꯦꯟꯕ',
    'ꯊꯕꯛꯄꯨꯡ',
    'ꯃꯑꯣꯡ',
    'ꯂꯣꯟ',
    'ꯗꯤꯚꯥꯏꯁꯀꯤ ꯂꯣꯟ',
  ],
  AppLanguage.marathi: [
    'मुखपृष्ठ',
    'वित्त',
    'विक्री',
    'साठा',
    'आणखी',
    'कार्यक्षेत्र',
    'दिसणे',
    'भाषा',
    'उपकरणाची भाषा',
  ],
  AppLanguage.nepali: [
    'गृहपृष्ठ',
    'वित्त',
    'बिक्री',
    'मौज्दात',
    'थप',
    'कार्यक्षेत्र',
    'स्वरूप',
    'भाषा',
    'उपकरणको भाषा',
  ],
  AppLanguage.odia: [
    'ମୁଖ୍ୟ ପୃଷ୍ଠା',
    'ଅର୍ଥ',
    'ବିକ୍ରୟ',
    'ମହଜୁଦ',
    'ଅଧିକ',
    'କାର୍ଯ୍ୟକ୍ଷେତ୍ର',
    'ଦୃଶ୍ୟ',
    'ଭାଷା',
    'ଉପକରଣର ଭାଷା',
  ],
  AppLanguage.punjabi: [
    'ਮੁੱਖ ਪੰਨਾ',
    'ਵਿੱਤ',
    'ਵਿਕਰੀ',
    'ਭੰਡਾਰ',
    'ਹੋਰ',
    'ਕਾਰਜ ਖੇਤਰ',
    'ਦਿੱਖ',
    'ਭਾਸ਼ਾ',
    'ਡਿਵਾਈਸ ਦੀ ਭਾਸ਼ਾ',
  ],
  AppLanguage.sanskrit: [
    'मुखपृष्ठम्',
    'वित्तम्',
    'विक्रयः',
    'संग्रहः',
    'अधिकम्',
    'कार्यक्षेत्रम्',
    'स्वरूपम्',
    'भाषा',
    'यन्त्रस्य भाषा',
  ],
  AppLanguage.santali: [
    'ᱚᱲᱟᱜ',
    'ᱴᱟᱠᱟ',
    'ᱟᱠᱷᱨᱤᱧ',
    'ᱡᱚᱜᱟᱣ',
    'ᱟᱨᱦᱚᱸ',
    'ᱠᱟᱹᱢᱤ ᱴᱷᱟᱶ',
    'ᱧᱮᱞ',
    'ᱯᱟᱹᱨᱥᱤ',
    'ᱰᱤᱵᱷᱟᱭᱤᱥ ᱯᱟᱹᱨᱥᱤ',
  ],
  AppLanguage.sindhi: [
    'مک صفحو',
    'ماليات',
    'وڪرو',
    'ذخيرو',
    'وڌيڪ',
    'ڪم جي جاءِ',
    'ڏيک',
    'ٻولي',
    'اوزار جي ٻولي',
  ],
  AppLanguage.tamil: [
    'முகப்பு',
    'நிதி',
    'விற்பனை',
    'சரக்கு',
    'மேலும்',
    'பணியிடம்',
    'தோற்றம்',
    'மொழி',
    'சாதனத்தின் மொழி',
  ],
  AppLanguage.telugu: [
    'హోమ్',
    'ఆర్థికం',
    'అమ్మకాలు',
    'నిల్వ',
    'మరిన్ని',
    'కార్యస్థలం',
    'రూపం',
    'భాష',
    'పరికర భాష',
  ],
  AppLanguage.urdu: [
    'صفحۂ اول',
    'مالیات',
    'فروخت',
    'ذخیرہ',
    'مزید',
    'کام کی جگہ',
    'ظاہری شکل',
    'زبان',
    'آلے کی زبان',
  ],
  AppLanguage.arabic: [
    'الرئيسية',
    'المالية',
    'المبيعات',
    'المخزون',
    'المزيد',
    'مساحة العمل',
    'المظهر',
    'اللغة',
    'لغة الجهاز',
  ],
  AppLanguage.chinese: [
    '首页',
    '财务',
    '销售',
    '库存',
    '更多',
    '工作区',
    '外观',
    '语言',
    '使用设备语言',
  ],
  AppLanguage.french: [
    'Accueil',
    'Finances',
    'Ventes',
    'Stocks',
    'Plus',
    'Espace de travail',
    'Apparence',
    'Langue',
    'Langue de l’appareil',
  ],
  AppLanguage.german: [
    'Start',
    'Finanzen',
    'Verkäufe',
    'Bestand',
    'Mehr',
    'Arbeitsbereich',
    'Darstellung',
    'Sprache',
    'Gerätesprache verwenden',
  ],
  AppLanguage.indonesian: [
    'Beranda',
    'Keuangan',
    'Penjualan',
    'Stok',
    'Lainnya',
    'Ruang kerja',
    'Tampilan',
    'Bahasa',
    'Gunakan bahasa perangkat',
  ],
  AppLanguage.italian: [
    'Home',
    'Finanze',
    'Vendite',
    'Scorte',
    'Altro',
    'Area di lavoro',
    'Aspetto',
    'Lingua',
    'Usa la lingua del dispositivo',
  ],
  AppLanguage.japanese: [
    'ホーム',
    '財務',
    '売上',
    '在庫',
    'その他',
    'ワークスペース',
    '外観',
    '言語',
    '端末の言語を使う',
  ],
  AppLanguage.korean: [
    '홈',
    '재무',
    '판매',
    '재고',
    '더 보기',
    '작업 공간',
    '모양',
    '언어',
    '기기 언어 사용',
  ],
  AppLanguage.portuguese: [
    'Início',
    'Finanças',
    'Vendas',
    'Estoque',
    'Mais',
    'Área de trabalho',
    'Aparência',
    'Idioma',
    'Usar idioma do dispositivo',
  ],
  AppLanguage.russian: [
    'Главная',
    'Финансы',
    'Продажи',
    'Запасы',
    'Ещё',
    'Рабочая область',
    'Внешний вид',
    'Язык',
    'Язык устройства',
  ],
  AppLanguage.spanish: [
    'Inicio',
    'Finanzas',
    'Ventas',
    'Inventario',
    'Más',
    'Espacio de trabajo',
    'Apariencia',
    'Idioma',
    'Usar el idioma del dispositivo',
  ],
  AppLanguage.thai: [
    'หน้าแรก',
    'การเงิน',
    'ยอดขาย',
    'สินค้าคงคลัง',
    'เพิ่มเติม',
    'พื้นที่ทำงาน',
    'รูปลักษณ์',
    'ภาษา',
    'ใช้ภาษาของอุปกรณ์',
  ],
  AppLanguage.turkish: [
    'Ana sayfa',
    'Finans',
    'Satışlar',
    'Stok',
    'Daha fazla',
    'Çalışma alanı',
    'Görünüm',
    'Dil',
    'Cihaz dilini kullan',
  ],
  AppLanguage.vietnamese: [
    'Trang chủ',
    'Tài chính',
    'Bán hàng',
    'Tồn kho',
    'Thêm',
    'Không gian làm việc',
    'Giao diện',
    'Ngôn ngữ',
    'Dùng ngôn ngữ thiết bị',
  ],
};

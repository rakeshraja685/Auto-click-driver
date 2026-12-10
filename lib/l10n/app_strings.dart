import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'app_language.dart';

/// Lightweight localization for the app's UI strings.
///
/// English is the source text and the fallback: any string missing from
/// [_translations] is shown in English.
class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;

  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('ta'),
    Locale('hi'),
  ];

  static const LocalizationsDelegate<AppStrings> delegate =
      _AppStringsDelegate();

  static AppStrings of(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context);
    return AppStrings(AppLanguageInfo.fromCode(locale?.languageCode));
  }

  /// Translates [english], then fills `{placeholders}` from [args].
  String t(String english, [Map<String, String>? args]) {
    final pair = _translations[english];
    var value = switch (language) {
      AppLanguage.english => english,
      AppLanguage.tamil => pair?[0] ?? english,
      AppLanguage.hindi => pair?[1] ?? english,
    };
    if (args != null) {
      for (final entry in args.entries) {
        value = value.replaceAll('{${entry.key}}', entry.value);
      }
    }
    return value;
  }
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppStrings.supportedLocales.any((l) => l.languageCode == locale.languageCode);

  @override
  Future<AppStrings> load(Locale locale) =>
      SynchronousFuture(AppStrings(AppLanguageInfo.fromCode(locale.languageCode)));

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}

/// English source text -> [Tamil, Hindi].
const Map<String, List<String>> _translations = {
  // Shell / navigation
  'Home': ['முகப்பு', 'होम'],
  'Apps': ['ஆப்கள்', 'ऐप्स'],
  'Practice': ['பயிற்சி', 'अभ्यास'],
  'Settings': ['அமைப்புகள்', 'सेटिंग्स'],
  'Practice Test': ['பயிற்சி சோதனை', 'अभ्यास परीक्षण'],
  'Permissions and alerts': ['அனுமதிகள் மற்றும் எச்சரிக்கைகள்', 'अनुमतियाँ और अलर्ट'],

  // Home
  'Auto-accept running': ['தானியங்கி ஏற்பு இயங்குகிறது', 'ऑटो-स्वीकार चल रहा है'],
  'Ready to start': ['தொடங்க தயார்', 'शुरू करने के लिए तैयार'],
  'Setup required': ['அமைப்பு தேவை', 'सेटअप आवश्यक'],
  'Orders accepted': ['ஏற்கப்பட்ட ஆர்டர்கள்', 'स्वीकार किए गए ऑर्डर'],
  'Start auto-accept': ['தானியங்கி ஏற்பைத் தொடங்கு', 'ऑटो-स्वीकार शुरू करें'],
  'Stop auto-accept': ['தானியங்கி ஏற்பை நிறுத்து', 'ऑटो-स्वीकार रोकें'],
  'Accessibility & overlay active': [
    'அணுகல்தன்மை மற்றும் ஓவர்லே செயலில்',
    'एक्सेसिबिलिटी और ओवरले सक्रिय'
  ],
  'Accessibility or overlay not enabled': [
    'அணுகல்தன்மை அல்லது ஓவர்லே இயக்கப்படவில்லை',
    'एक्सेसिबिलिटी या ओवरले सक्षम नहीं है'
  ],
  'Review': ['மதிப்பாய்வு', 'समीक्षा'],
  'Access needed. Finish setup before starting.': [
    'அணுகல் தேவை. தொடங்கும் முன் அமைப்பை முடிக்கவும்.',
    'एक्सेस आवश्यक है। शुरू करने से पहले सेटअप पूरा करें।'
  ],
  'Configuration & Rules': ['உள்ளமைவு மற்றும் விதிகள்', 'कॉन्फ़िगरेशन और नियम'],
  'Selected apps': ['தேர்ந்தெடுத்த ஆப்கள்', 'चयनित ऐप्स'],
  'No driver apps configured': [
    'டிரைவர் ஆப்கள் எதுவும் அமைக்கப்படவில்லை',
    'कोई ड्राइवर ऐप कॉन्फ़िगर नहीं है'
  ],
  '{n} driver apps configured': [
    '{n} டிரைவர் ஆப்கள் அமைக்கப்பட்டுள்ளன',
    '{n} ड्राइवर ऐप्स कॉन्फ़िगर हैं'
  ],
  'Minimum fare': ['குறைந்தபட்ச கட்டணம்', 'न्यूनतम किराया'],
  'Any amount': ['எந்தத் தொகையும்', 'कोई भी राशि'],
  '{fare} or above': ['{fare} அல்லது அதற்கு மேல்', '{fare} या अधिक'],
  'Tap timing': ['தட்டு நேரம்', 'टैप समय'],
  'Delayed, 200–450 ms': ['தாமதம், 200–450 மி.செ', 'देरी, 200–450 मि.से.'],
  'Instant, no added delay': [
    'உடனடி, கூடுதல் தாமதம் இல்லை',
    'तुरंत, कोई अतिरिक्त देरी नहीं'
  ],
  'Order context guard': ['ஆர்டர் சூழல் காவல்', 'ऑर्डर संदर्भ गार्ड'],
  'Checks for order details before tapping': [
    'தட்டுவதற்கு முன் ஆர்டர் விவரங்களைச் சரிபார்க்கிறது',
    'टैप करने से पहले ऑर्डर विवरण जाँचता है'
  ],
  'No driver apps selected yet': [
    'டிரைவர் ஆப்கள் எதுவும் இன்னும் தேர்ந்தெடுக்கப்படவில்லை',
    'अभी तक कोई ड्राइवर ऐप चयनित नहीं है'
  ],
  '{n} custom app': ['{n} தனிப்பயன் ஆப்', '{n} कस्टम ऐप'],
  '{n} custom apps': ['{n} தனிப்பயன் ஆப்கள்', '{n} कस्टम ऐप्स'],
  'Monitoring {apps}': ['{apps} கண்காணிக்கப்படுகிறது', '{apps} की निगरानी हो रही है'],
  'and': ['மற்றும்', 'और'],

  // Apps tab
  'Installed apps': ['நிறுவப்பட்ட ஆப்கள்', 'इंस्टॉल किए गए ऐप्स'],
  'Scan': ['ஸ்கேன்', 'स्कैन'],
  'Add another app': ['மற்றொரு ஆப்பைச் சேர்', 'दूसरा ऐप जोड़ें'],
  'Apps marked "Not on phone" can still be selected now; the engine uses them once the app is installed.':
      [
    '“ஃபோனில் இல்லை” எனக் குறிக்கப்பட்ட ஆப்களையும் இப்போது தேர்ந்தெடுக்கலாம்; ஆப் நிறுவப்பட்டதும் இயந்திரம் அவற்றைப் பயன்படுத்தும்.',
    '"फ़ोन पर नहीं" चिह्नित ऐप्स अभी भी चुने जा सकते हैं; ऐप इंस्टॉल होने पर इंजन उन्हें उपयोग करेगा।'
  ],
  'Selected': ['தேர்ந்தெடுக்கப்பட்டது', 'चयनित'],
  'Installed': ['நிறுவப்பட்டது', 'इंस्टॉल किया गया'],
  'Not installed': ['நிறுவப்படவில்லை', 'इंस्टॉल नहीं है'],
  'On phone': ['ஃபோனில் உள்ளது', 'फ़ोन पर है'],
  'Not on phone': ['ஃபோனில் இல்லை', 'फ़ोन पर नहीं है'],
  'Custom package': ['தனிப்பயன் தொகுப்பு', 'कस्टम पैकेज'],
  'Remove': ['நீக்கு', 'हटाएँ'],
  '{pkg} · {state}': ['{pkg} · {state}', '{pkg} · {state}'],

  // Settings tab
  'Appearance': ['தோற்றம்', 'रूप-रंग'],
  'Theme': ['தீம்', 'थीम'],
  'Choose light or dark interface appearance': [
    'ஒளி அல்லது இருண்ட தோற்றத்தைத் தேர்வுசெய்க',
    'हल्का या गहरा रूप चुनें'
  ],
  'Language': ['மொழி', 'भाषा'],
  'Choose the language used across the app': [
    'ஆப்பில் பயன்படுத்தப்படும் மொழியைத் தேர்வுசெய்க',
    'ऐप में उपयोग होने वाली भाषा चुनें'
  ],
  'Automation Engine': ['தானியங்கி இயந்திரம்', 'ऑटोमेशन इंजन'],
  'Permissions status': ['அனுமதி நிலை', 'अनुमति स्थिति'],
  'Review accessibility and overlay access': [
    'அணுகல்தன்மை மற்றும் ஓவர்லே அணுகலை மதிப்பாய்வு செய்க',
    'एक्सेसिबिलिटी और ओवरले एक्सेस की समीक्षा करें'
  ],
  'All required active': ['தேவையான அனைத்தும் செயலில்', 'सभी आवश्यक सक्रिय'],
  'Needs setup': ['அமைப்பு தேவை', 'सेटअप आवश्यक'],
  'Wait time before executing tap action': [
    'தட்டு செயலைச் செய்வதற்கு முன் காத்திருக்கும் நேரம்',
    'टैप क्रिया से पहले प्रतीक्षा समय'
  ],
  'Accept matching orders at or above this amount': [
    'இந்தத் தொகை அல்லது அதற்கு மேல் உள்ள ஆர்டர்களை ஏற்கவும்',
    'इस राशि या अधिक के मिलते ऑर्डर स्वीकार करें'
  ],
  'Any fare': ['எந்தக் கட்டணமும்', 'कोई भी किराया'],
  'Targeting & Keywords': ['இலக்கு மற்றும் முக்கியச் சொற்கள்', 'लक्ष्य और कीवर्ड'],
  'Matching button words': ['பொருந்தும் பொத்தான் சொற்கள்', 'मिलते बटन शब्द'],
  'Keywords triggering the auto-clicker': [
    'தானியங்கி கிளிக்கை இயக்கும் முக்கியச் சொற்கள்',
    'ऑटो-क्लिकर चालू करने वाले कीवर्ड'
  ],
  '{n} words': ['{n} சொற்கள்', '{n} शब्द'],
  'Advanced button view IDs': ['மேம்பட்ட பொத்தான் view IDகள்', 'उन्नत बटन व्यू ID'],
  'Target specific Android accessibility nodes': [
    'குறிப்பிட்ட Android அணுகல் முனைகளை இலக்காகக் கொள்',
    'विशिष्ट Android एक्सेसिबिलिटी नोड लक्षित करें'
  ],
  'Default engine': ['இயல்பு இயந்திரம்', 'डिफ़ॉल्ट इंजन'],
  '{n} custom': ['{n} தனிப்பயன்', '{n} कस्टम'],
  'Custom app packages': ['தனிப்பயன் ஆப் தொகுப்புகள்', 'कस्टम ऐप पैकेज'],
  'Add unlisted packages via package name': [
    'பட்டியலில் இல்லாத தொகுப்புகளைப் பெயரால் சேர்க்கவும்',
    'सूची में न हो पैकेज नाम से जोड़ें'
  ],
  'None added': ['எதுவும் சேர்க்கப்படவில்லை', 'कुछ नहीं जोड़ा'],
  '{n} added': ['{n} சேர்க்கப்பட்டது', '{n} जोड़े गए'],
  'Safe practice test': ['பாதுகாப்பான பயிற்சி சோதனை', 'सुरक्षित अभ्यास परीक्षण'],
  'Verify matching rules without real orders': [
    'உண்மையான ஆர்டர்கள் இல்லாமல் பொருந்தும் விதிகளைச் சரிபார்க்கவும்',
    'असली ऑर्डर के बिना मिलान नियम जाँचें'
  ],

  // Editors / common actions
  'Done': ['முடிந்தது', 'हो गया'],
  'System': ['கணினி', 'सिस्टम'],
  'English': ['ஆங்கிலம்', 'अंग्रेज़ी'],
  'Tamil': ['தமிழ்', 'तमिल'],
  'Hindi': ['ஹிந்தி', 'हिन्दी'],
  'System default': ['கணினி இயல்பு', 'सिस्टम डिफ़ॉल्ट'],
  'Follow the phone appearance': [
    'ஃபோனின் தோற்றத்தைப் பின்பற்று',
    'फ़ोन के रूप का पालन करें'
  ],
  'Light': ['ஒளி', 'हल्का'],
  'Always use the light interface': [
    'எப்போதும் ஒளி தோற்றத்தைப் பயன்படுத்து',
    'हमेशा हल्का रूप उपयोग करें'
  ],
  'Dark': ['இருண்ட', 'गहरा'],
  'Always use the dark interface': [
    'எப்போதும் இருண்ட தோற்றத்தைப் பயன்படுத்து',
    'हमेशा गहरा रूप उपयोग करें'
  ],
  'Any price': ['எந்த விலையும்', 'कोई भी कीमत'],
  'All orders accepted': ['அனைத்து ஆர்டர்களும் ஏற்கப்படும்', 'सभी ऑर्डर स्वीकार'],
  'or more': ['அல்லது அதற்கு மேல்', 'या अधिक'],
  'Any': ['ஏதேனும்', 'कोई भी'],
  'Instant': ['உடனடி', 'तुरंत'],
  'Delayed': ['தாமதம்', 'देरी'],
  'No added delay': ['கூடுதல் தாமதம் இல்லை', 'कोई अतिरिक्त देरी नहीं'],
  'Wait 200–450 ms': ['200–450 மி.செ காத்திரு', '200–450 मि.से. प्रतीक्षा करें'],
  'The app taps a button containing one of these words.': [
    'இந்தச் சொற்களில் ஒன்றைக் கொண்ட பொத்தானை ஆப் தட்டும்.',
    'ऐप इनमें से कोई शब्द वाले बटन पर टैप करता है।'
  ],
  'Add word, e.g. Accept': ['சொல்லைச் சேர், எ.கா. Accept', 'शब्द जोड़ें, जैसे Accept'],
  'Optional. Target a specific button instead of matching its text.': [
    'விருப்பம். உரையுடன் பொருத்துவதற்குப் பதிலாக குறிப்பிட்ட பொத்தானை இலக்காகக் கொள்ளுங்கள்.',
    'वैकल्पिक। टेक्स्ट मिलाने के बजाय किसी विशेष बटन को लक्षित करें।'
  ],
  'Add an app ID if your driver app is not in the built-in list.': [
    'உங்கள் டிரைவர் ஆப் உள்ளமைந்த பட்டியலில் இல்லையெனில் ஆப் ID சேர்க்கவும்.',
    'यदि आपका ड्राइवर ऐप अंतर्निहित सूची में नहीं है तो ऐप ID जोड़ें।'
  ],
  'No custom packages added yet.': [
    'தனிப்பயன் தொகுப்புகள் எதுவும் இன்னும் சேர்க்கப்படவில்லை.',
    'अभी तक कोई कस्टम पैकेज नहीं जोड़ा गया।'
  ],
  'Add app': ['ஆப் சேர்', 'ऐप जोड़ें'],
  'Select all': ['அனைத்தையும் தேர்ந்தெடு', 'सभी चुनें'],
  'Clear all': ['அனைத்தையும் அழி', 'सभी हटाएँ'],
  'Button view IDs': ['பொத்தான் view IDகள்', 'बटन व्यू ID'],

  // Permission setup
  'Close': ['மூடு', 'बंद करें'],
  'Setup': ['அமைப்பு', 'सेटअप'],
  'Step 1 of 2': ['படி 1 / 2', 'चरण 1 / 2'],
  '{n} of 2 active': ['{n} / 2 செயலில்', '{n} / 2 सक्रिय'],
  'Set up auto-accept': ['தானியங்கி ஏற்பை அமைக்கவும்', 'ऑटो-स्वीकार सेट करें'],
  'Enable access so AutoClicker Driver can work with your selected apps.': [
    'தேர்ந்தெடுத்த ஆப்களுடன் AutoClicker Driver வேலைசெய்ய அணுகலை இயக்கவும்.',
    'चयनित ऐप्स के साथ AutoClicker Driver काम कर सके इसलिए एक्सेस सक्षम करें।'
  ],
  'Check access again': ['அணுகலை மீண்டும் சரிபார்', 'एक्सेस फिर जाँचें'],
  'Checking access…': ['அணுகல் சரிபார்க்கப்படுகிறது…', 'एक्सेस जाँचा जा रहा है…'],
  'Continue to Home': ['முகப்புக்குத் தொடர்', 'होम पर जारी रखें'],
  'Accessibility access': ['அணுகல்தன்மை அணுகல்', 'एक्सेसिबिलिटी एक्सेस'],
  'Enabled': ['இயக்கப்பட்டது', 'सक्षम'],
  'Try again': ['மீண்டும் முயற்சி', 'फिर कोशिश करें'],
  'Pending': ['நிலுவையில்', 'लंबित'],
  'Required · enabled': ['தேவை · இயக்கப்பட்டது', 'आवश्यक · सक्षम'],
  'Required': ['தேவை', 'आवश्यक'],
  'Recommended': ['பரிந்துரைக்கப்படுகிறது', 'अनुशंसित'],
  'Allows the app to read on-screen content and tap matching order buttons.': [
    'திரையில் உள்ள உள்ளடக்கத்தைப் படித்து பொருந்தும் ஆர்டர் பொத்தான்களைத் தட்ட ஆப்பை அனுமதிக்கிறது.',
    'ऐप को स्क्रीन सामग्री पढ़ने और मिलते ऑर्डर बटन टैप करने देता है।'
  ],
  'Android Accessibility Service': [
    'Android அணுகல்தன்மை சேவை',
    'Android एक्सेसिबिलिटी सेवा'
  ],
  'AutoClicker Driver plugin': [
    'AutoClicker Driver செருகுநிரல்',
    'AutoClicker Driver प्लगइन'
  ],
  'Screen content reader': ['திரை உள்ளடக்க வாசிப்பான்', 'स्क्रीन सामग्री रीडर'],
  'Order button tapper': ['ஆர்டர் பொத்தான் தட்டி', 'ऑर्डर बटन टैपर'],
  'I understand AutoClicker Driver only reads screen content on selected driver apps to tap matching order buttons.':
      [
    'AutoClicker Driver தேர்ந்தெடுத்த டிரைவர் ஆப்களில் திரை உள்ளடக்கத்தை மட்டுமே படித்து பொருந்தும் ஆர்டர் பொத்தான்களைத் தட்டும் என்பதை நான் புரிந்துகொள்கிறேன்.',
    'मैं समझता हूँ कि AutoClicker Driver केवल चयनित ड्राइवर ऐप्स पर स्क्रीन सामग्री पढ़ता है और मिलते ऑर्डर बटन टैप करता है।'
  ],
  'Open accessibility settings': [
    'அணுகல்தன்மை அமைப்புகளைத் திற',
    'एक्सेसिबिलिटी सेटिंग्स खोलें'
  ],
  'Display over other apps': ['மற்ற ஆப்களின் மேல் காட்டு', 'अन्य ऐप्स के ऊपर दिखाएँ'],
  'Keep a floating start and stop control above your app.': [
    'உங்கள் ஆப்பின் மேல் மிதக்கும் தொடங்கு/நிறுத்து கட்டுப்பாட்டை வைத்திருக்கும்.',
    'आपके ऐप के ऊपर तैरता शुरू/रोक नियंत्रण रखें।'
  ],
  'Allow': ['அனுமதி', 'अनुमति दें'],
  'Battery settings': ['பேட்டரி அமைப்புகள்', 'बैटरी सेटिंग्स'],
  'Reduce interruptions while auto-accept is running.': [
    'தானியங்கி ஏற்பு இயங்கும்போது தடங்கல்களைக் குறைக்கும்.',
    'ऑटो-स्वीकार चलते समय रुकावटें कम करें।'
  ],
  'Notifications': ['அறிவிப்புகள்', 'सूचनाएँ'],
  'Show running status and quick controls.': [
    'இயங்கும் நிலை மற்றும் விரைவு கட்டுப்பாடுகளைக் காட்டும்.',
    'चलने की स्थिति और त्वरित नियंत्रण दिखाएँ।'
  ],
  'You can skip recommended settings and change them later.': [
    'பரிந்துரைக்கப்பட்ட அமைப்புகளைத் தவிர்த்து பின்னர் மாற்றலாம்.',
    'अनुशंसित सेटिंग्स छोड़ सकते हैं और बाद में बदल सकते हैं।'
  ],
  'Could not check device access. Try again.': [
    'சாதன அணுகலைச் சரிபார்க்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.',
    'डिवाइस एक्सेस जाँच नहीं सका। फिर कोशिश करें।'
  ],
  'Complete required access to continue.': [
    'தொடர தேவையான அணுகலை முடிக்கவும்.',
    'जारी रखने के लिए आवश्यक एक्सेस पूरा करें।'
  ],
  'Reads screen': ['திரையைப் படிக்கிறது', 'स्क्रीन पढ़ता है'],
  'Taps Accept': ['Accept-ஐ தட்டும்', 'Accept टैप करता है'],
  'Stays private': ['தனியாக இருக்கும்', 'निजी रहता है'],
  'If Android shows "Restricted setting", open App info, tap ⋮ and choose "Allow restricted settings", then try again.':
      [
    'Android "Restricted setting" காட்டினால், App info திறந்து ⋮ தட்டி "Allow restricted settings" தேர்ந்தெடுத்து மீண்டும் முயற்சிக்கவும்.',
    'अगर Android "Restricted setting" दिखाए, तो App info खोलें, ⋮ दबाएँ और "Allow restricted settings" चुनें, फिर फिर कोशिश करें।'
  ],
  'Open app settings': ['ஆப் அமைப்புகளைத் திற', 'ऐप सेटिंग्स खोलें'],

  // Loading
  'Checking your setup…': [
    'உங்கள் அமைப்பு சரிபார்க்கப்படுகிறது…',
    'आपका सेटअप जाँचा जा रहा है…'
  ],
  'Native Kotlin engine': ['Native Kotlin இயந்திரம்', 'Native Kotlin इंजन'],
  'Accessibility service': ['அணுகல்தன்மை சேவை', 'एक्सेसिबिलिटी सेवा'],
  'Needed': ['தேவை', 'आवश्यक'],
  'Checking': ['சரிபார்க்கப்படுகிறது', 'जाँच हो रही है'],
  'Selected driver apps': [
    'தேர்ந்தெடுத்த டிரைவர் ஆப்கள்',
    'चयनित ड्राइवर ऐप्स'
  ],
  'Queued': ['வரிசையில்', 'कतार में'],
  'Ready': ['தயார்', 'तैयार'],
  'Go to Setup': ['அமைப்புக்குச் செல்', 'सेटअप पर जाएँ'],
  'Retry': ['மீண்டும் முயற்சி', 'फिर कोशिश करें'],
  'Could not connect to the device service. Try again.': [
    'சாதன சேவையுடன் இணைக்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.',
    'डिवाइस सेवा से कनेक्ट नहीं हो सका। फिर कोशिश करें।'
  ],

  // Practice sandbox
  'Simulation Rules': ['சிமுலேஷன் விதிகள்', 'सिम्युलेशन नियम'],
  'Instant, no delay': ['உடனடி, தாமதம் இல்லை', 'तुरंत, कोई देरी नहीं'],
  'Validation Cases': ['சரிபார்ப்பு நிகழ்வுகள்', 'सत्यापन केस'],
  'Run all': ['அனைத்தையும் இயக்கு', 'सभी चलाएँ'],
  'Run all cases': ['அனைத்து நிகழ்வுகளையும் இயக்கு', 'सभी केस चलाएँ'],
  'Safe practice simulator. Testing here does not accept real orders.': [
    'பாதுகாப்பான பயிற்சி சிமுலேட்டர். இங்கு சோதனை செய்வது உண்மையான ஆர்டர்களை ஏற்காது.',
    'सुरक्षित अभ्यास सिम्युलेटर। यहाँ परीक्षण असली ऑर्डर स्वीकार नहीं करता।'
  ],
  'Incoming ride card': ['வரும் சவாரி அட்டை', 'आने वाला राइड कार्ड'],
  'Terms & Conditions popup': [
    'விதிமுறைகள் மற்றும் நிபந்தனைகள் பாப்அப்',
    'नियम और शर्तें पॉपअप'
  ],
  'YouTube notification overlay': [
    'YouTube அறிவிப்பு ஓவர்லே',
    'YouTube सूचना ओवरले'
  ],
  '₹120 order vs minimum fare': [
    '₹120 ஆர்டர் vs குறைந்தபட்ச கட்டணம்',
    '₹120 ऑर्डर बनाम न्यूनतम किराया'
  ],
  '₹500 order vs minimum fare': [
    '₹500 ஆர்டர் vs குறைந்தபட்ச கட்டணம்',
    '₹500 ऑर्डर बनाम न्यूनतम किराया'
  ],
  'Allowed driver app + ₹185 • 4.2 km + exact "Accept" button. Expected: the engine would click.':
      [
    'அனுமதிக்கப்பட்ட டிரைவர் ஆப் + ₹185 • 4.2 km + சரியான "Accept" பொத்தான். எதிர்பார்ப்பு: இயந்திரம் தட்டும்.',
    'अनुमत ड्राइवर ऐप + ₹185 • 4.2 km + सही "Accept" बटन। अपेक्षा: इंजन टैप करेगा।'
  ],
  'Same driver app and an "Accept" button, but no ₹ / km / min / pickup / drop on screen. Expected: blocked.':
      [
    'அதே டிரைவர் ஆப் மற்றும் "Accept" பொத்தான், ஆனால் திரையில் ₹ / km / min / pickup / drop இல்லை. எதிர்பார்ப்பு: தடுக்கப்படும்.',
    'वही ड्राइवर ऐप और "Accept" बटन, लेकिन स्क्रीन पर ₹ / km / min / pickup / drop नहीं। अपेक्षा: रोका जाएगा।'
  ],
  'Order text from a non-selected package. Expected: blocked by the app isolation layer.':
      [
    'தேர்ந்தெடுக்காத தொகுப்பிலிருந்து ஆர்டர் உரை. எதிர்பார்ப்பு: ஆப் தனிமைப்படுத்தல் அடுக்கால் தடுக்கப்படும்.',
    'गैर-चयनित पैकेज से ऑर्डर टेक्स्ट। अपेक्षा: ऐप आइसोलेशन परत द्वारा रोका जाएगा।'
  ],
  'Fare filter is off, so any price is accepted. Expected: would click.': [
    'கட்டண வடிகட்டி அணைக்கப்பட்டுள்ளது, எனவே எந்த விலையும் ஏற்கப்படும். எதிர்பார்ப்பு: தட்டும்.',
    'किराया फ़िल्टर बंद है, इसलिए कोई भी कीमत स्वीकार होगी। अपेक्षा: टैप करेगा।'
  ],
  'Allowed app with a {fare} order and your {min} minimum. Expected: {result}.': [
    'அனுமதிக்கப்பட்ட ஆப், {fare} ஆர்டர் மற்றும் உங்கள் {min} குறைந்தபட்சம். எதிர்பார்ப்பு: {result}.',
    'अनुमत ऐप, {fare} ऑर्डर और आपका {min} न्यूनतम। अपेक्षा: {result}।'
  ],
  'would click': ['தட்டும்', 'टैप करेगा'],
  'blocked': ['தடுக்கப்படும்', 'रोका जाएगा'],
  'Case A uses {pkg}. Select it under Apps or Case A will be blocked.': [
    'Case A {pkg} ஐப் பயன்படுத்துகிறது. Apps பகுதியில் அதைத் தேர்ந்தெடுக்கவும், இல்லையெனில் Case A தடுக்கப்படும்.',
    'Case A {pkg} का उपयोग करता है। इसे Apps में चुनें वरना Case A रोका जाएगा।'
  ],
  'Running…': ['இயங்குகிறது…', 'चल रहा है…'],
  'Run validation': ['சரிபார்ப்பை இயக்கு', 'सत्यापन चलाएँ'],
  'NOT RUN': ['இயக்கப்படவில்லை', 'नहीं चला'],
  'PASS · WOULD CLICK': ['வெற்றி · தட்டும்', 'पास · टैप करेगा'],
  'PASS · BLOCKED': ['வெற்றி · தடுக்கப்பட்டது', 'पास · रोका गया'],
  'FAIL · CLICKED': ['தோல்வி · தட்டியது', 'फेल · टैप किया'],
  'FAIL · BLOCKED': ['தோல்வி · தடுக்கப்பட்டது', 'फेल · रोका गया'],

  // Dialogs and messages
  'Add custom package': ['தனிப்பயன் தொகுப்பைச் சேர்', 'कस्टम पैकेज जोड़ें'],
  'Package name': ['தொகுப்பு பெயர்', 'पैकेज नाम'],
  'Cancel': ['ரத்து', 'रद्द करें'],
  'Add': ['சேர்', 'जोड़ें'],
  'Finish setup first (step 1).': [
    'முதலில் அமைப்பை முடிக்கவும் (படி 1).',
    'पहले सेटअप पूरा करें (चरण 1)।'
  ],
  'Finish setup first (step 2).': [
    'முதலில் அமைப்பை முடிக்கவும் (படி 2).',
    'पहले सेटअप पूरा करें (चरण 2)।'
  ],
  'Choose at least one driver app.': [
    'குறைந்தது ஒரு டிரைவர் ஆப்பைத் தேர்ந்தெடுக்கவும்.',
    'कम से कम एक ड्राइवर ऐप चुनें।'
  ],
  'Wrong app ID. Example: com.example.app': [
    'தவறான ஆப் ID. எடுத்துக்காட்டு: com.example.app',
    'गलत ऐप ID। उदाहरण: com.example.app'
  ],
  'This app is already added.': [
    'இந்த ஆப் ஏற்கனவே சேர்க்கப்பட்டுள்ளது.',
    'यह ऐप पहले से जोड़ा गया है।'
  ],
  'Keep at least one button word.': [
    'குறைந்தது ஒரு பொத்தான் சொல்லை வைத்திருக்கவும்.',
    'कम से कम एक बटन शब्द रखें।'
  ],
  'No known driver apps found on this phone.': [
    'இந்த ஃபோனில் தெரிந்த டிரைவர் ஆப்கள் இல்லை.',
    'इस फ़ोन पर कोई ज्ञात ड्राइवर ऐप नहीं मिला।'
  ],
  'Scan finished: {n} installed.': [
    'ஸ்கேன் முடிந்தது: {n} நிறுவப்பட்டது.',
    'स्कैन पूरा: {n} इंस्टॉल।'
  ],
  'Works only on your phone. Nothing is sent anywhere. Use only where your company allows it.':
      [
    'உங்கள் ஃபோனில் மட்டுமே செயல்படும். எங்கும் எதுவும் அனுப்பப்படாது. உங்கள் நிறுவனம் அனுமதிக்கும் இடத்தில் மட்டும் பயன்படுத்தவும்.',
    'केवल आपके फ़ोन पर काम करता है। कहीं कुछ नहीं भेजा जाता। केवल वहीं उपयोग करें जहाँ आपकी कंपनी अनुमति देती है।'
  ],

  // First-run flow and tour
  'Choose your language': ['உங்கள் மொழியைத் தேர்ந்தெடுக்கவும்', 'अपनी भाषा चुनें'],
  'You can change this later in Settings.': [
    'இதைப் பின்னர் அமைப்புகளில் மாற்றலாம்.',
    'इसे बाद में सेटिंग्स में बदल सकते हैं।'
  ],
  'Continue': ['தொடர்', 'जारी रखें'],
  'Select a language to continue.': [
    'தொடர மொழியைத் தேர்ந்தெடுக்கவும்.',
    'जारी रखने के लिए भाषा चुनें।'
  ],
  'App tour': ['ஆப் சுற்றுப்பயணம்', 'ऐप टूर'],
  'Review what each feature does': [
    'ஒவ்வொரு அம்சமும் என்ன செய்கிறது என்பதை மீண்டும் பார்',
    'देखें हर सुविधा क्या करती है'
  ],
  'Welcome to AutoClicker Driver': [
    'AutoClicker Driver-க்கு வரவேற்கிறோம்',
    'AutoClicker Driver में आपका स्वागत है'
  ],
  'A quick tour of what the app can do.': [
    'ஆப் என்ன செய்யும் என்பதற்கான சுருக்கமான சுற்றுப்பயணம்.',
    'ऐप क्या कर सकता है इसका छोटा दौरा।'
  ],
  'Auto-accept control': ['தானியங்கி ஏற்பு கட்டுப்பாடு', 'ऑटो-स्वीकार नियंत्रण'],
  'Start or stop from Home. The floating pill stays above your driver apps, and you can drag it to the edge to keep it out of the way.':
      [
    'முகப்பில் இருந்து தொடங்கு அல்லது நிறுத்து. மிதக்கும் கட்டுப்பாடு உங்கள் டிரைவர் ஆப்களுக்கு மேலே இருக்கும்; வழியை விலக்க அதை ஓரத்திற்கு இழுக்கலாம்.',
    'होम से शुरू या बंद करें। फ़्लोटिंग नियंत्रण आपके ड्राइवर ऐप्स के ऊपर रहता है; रास्ते से हटाने के लिए इसे किनारे पर खींचें।'
  ],
  'Your driver apps': ['உங்கள் டிரைவர் ஆப்கள்', 'आपके ड्राइवर ऐप्स'],
  'Select the apps you work with. Uber, Ola, Rapido, Porter, Swiggy, Zomato, Zepto, Blinkit, Shadowfax, Borzo, Dunzo and BigBasket are built in; add others by package name.':
      [
    'நீங்கள் வேலை செய்யும் ஆப்களைத் தேர்ந்தெடுக்கவும். Uber, Ola, Rapido, Porter, Swiggy, Zomato, Zepto, Blinkit, Shadowfax, Borzo, Dunzo, BigBasket உள்ளமைந்தவை; மற்றவற்றை தொகுப்பு பெயரால் சேர்க்கவும்.',
    'जिन ऐप्स के साथ काम करते हैं उन्हें चुनें। Uber, Ola, Rapido, Porter, Swiggy, Zomato, Zepto, Blinkit, Shadowfax, Borzo, Dunzo और BigBasket पहले से हैं; अन्य को पैकेज नाम से जोड़ें।'
  ],
  'Smart matching rules': ['ஸ்மார்ட் பொருந்தும் விதிகள்', 'स्मार्ट मिलान नियम'],
  'Order context guard, minimum fare and tap timing decide which orders get accepted. Advanced view IDs help when button text is not enough.':
      [
    'ஆர்டர் சூழல் காவல், குறைந்தபட்ச கட்டணம், தட்டு நேரம் எந்த ஆர்டர்கள் ஏற்கப்படும் என்பதை முடிவு செய்கின்றன. பொத்தான் உரை போதாதபோது மேம்பட்ட view IDகள் உதவும்.',
    'ऑर्डर संदर्भ गार्ड, न्यूनतम किराया और टैप समय तय करते हैं कौन से ऑर्डर स्वीकार होंगे। बटन टेक्स्ट पर्याप्त न हो तो उन्नत व्यू ID मदद करते हैं।'
  ],
  'Run the five validation cases to see what would be clicked. Nothing real is accepted.':
      [
    'எந்தப் பொத்தான் தட்டப்படும் என்பதை அறிய ஐந்து சரிபார்ப்பு நிகழ்வுகளை இயக்கவும். உண்மையான ஆர்டர்கள் எதுவும் ஏற்கப்படாது.',
    'पाँच सत्यापन केस चलाएँ और देखें क्या टैप होता। असली ऑर्डर कुछ भी स्वीकार नहीं होता।'
  ],
  'Access and privacy': ['அணுகல் மற்றும் தனியுரிமை', 'एक्सेस और गोपनीयता'],
  'Accessibility reads the screen and the overlay keeps controls visible. Everything runs on your phone and nothing is uploaded.':
      [
    'அணுகல்தன்மை திரையைப் படிக்கிறது, ஓவர்லே கட்டுப்பாடுகளைத் தெரியவைக்கிறது. எல்லாம் உங்கள் ஃபோனில் இயங்கும், எதுவும் பதிவேற்றப்படாது.',
    'एक्सेसिबिलिटी स्क्रीन पढ़ती है और ओवरले नियंत्रण दिखाता है। सब कुछ आपके फ़ोन पर चलता है, कुछ अपलोड नहीं होता।'
  ],
  'Make it yours': ['உங்களுக்கேற்றபடி மாற்றுங்கள்', 'अपने अनुसार बनाएँ'],
  'Change language, theme, keywords, timing and more in Settings whenever you want.':
      [
    'மொழி, தீம், முக்கியச் சொற்கள், நேரம் மற்றும் பலவற்றை எப்போது வேண்டுமானாலும் அமைப்புகளில் மாற்றலாம்.',
    'भाषा, थीम, कीवर्ड, समय और बहुत कुछ सेटिंग्स में कभी भी बदलें।'
  ],
  'Skip': ['தவிர்', 'छोड़ें'],
  'Next': ['அடுத்து', 'आगे'],
  'Get started': ['தொடங்கு', 'शुरू करें'],
};

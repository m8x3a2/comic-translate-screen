/// Languages known to the app: source languages for OCR and target languages
/// for translation. Port of `modules/utils/language_utils.py`,
/// `app/ui/main_window/constants.py` and the bundled fallback of
/// `app/catalog.py` (the original's online catalog refresh is not used).
class Language {
  const Language({
    required this.name,
    required this.code,
    required this.nativeLabel,
    this.rtl = false,
    this.noSpace = false,
    this.vertical = false,
    this.source = false,
    this.target = false,
  });

  /// Canonical English name, stored in settings and sent to translators
  /// (e.g. `Simplified Chinese`).
  final String name;

  /// Language code (`en`, `zh-CN`, `pt-br`, ...), as in the original.
  final String code;

  /// Name in the language itself, for menus.
  final String nativeLabel;

  /// Written right-to-left (Arabic, Hebrew, Persian).
  final bool rtl;

  /// Words are not separated by spaces (Chinese, Japanese, Thai).
  final bool noSpace;

  /// Can be typeset vertically.
  final bool vertical;

  /// Offered as a source language.
  final bool source;

  /// Offered as a target language.
  final bool target;

  @override
  String toString() => name;
}

abstract final class Languages {
  /// Pseudo source language: detect the script automatically.
  static const auto = 'Auto';

  /// Every language: what the original offered, then the ones this project
  /// added (2026: the most used languages of comics, games and the web).
  /// Any of them can be the source: a model that sees pictures reads any
  /// script; the local readers only some ([Language.name]s that
  /// `ppocrLanguageFor` knows, `PluginInfo.readsLanguage`).
  static const all = <Language>[
    Language(name: 'English', code: 'en', nativeLabel: 'English', source: true, target: true),
    Language(name: 'Korean', code: 'ko', nativeLabel: '한국어', source: true, target: true),
    Language(name: 'Japanese', code: 'ja', nativeLabel: '日本語', noSpace: true, vertical: true, source: true, target: true),
    Language(name: 'French', code: 'fr', nativeLabel: 'Français', source: true, target: true),
    Language(name: 'Chinese', code: 'zh', nativeLabel: '中文', noSpace: true, source: true),
    Language(name: 'Simplified Chinese', code: 'zh-CN', nativeLabel: '简体中文', noSpace: true, vertical: true, target: true),
    Language(name: 'Traditional Chinese', code: 'zh-TW', nativeLabel: '繁體中文', noSpace: true, vertical: true, target: true),
    Language(name: 'Russian', code: 'ru', nativeLabel: 'Русский', source: true, target: true),
    Language(name: 'German', code: 'de', nativeLabel: 'Deutsch', source: true, target: true),
    Language(name: 'Dutch', code: 'nl', nativeLabel: 'Nederlands', source: true, target: true),
    Language(name: 'Spanish', code: 'es', nativeLabel: 'Español', source: true, target: true),
    Language(name: 'Italian', code: 'it', nativeLabel: 'Italiano', source: true, target: true),
    Language(name: 'Turkish', code: 'tr', nativeLabel: 'Türkçe', source: true, target: true),
    Language(name: 'Polish', code: 'pl', nativeLabel: 'Polski', source: true, target: true),
    Language(name: 'Portuguese', code: 'pt', nativeLabel: 'Português', source: true, target: true),
    Language(name: 'Brazilian Portuguese', code: 'pt-br', nativeLabel: 'Português (Brasil)', target: true),
    Language(name: 'Thai', code: 'th', nativeLabel: 'ไทย', noSpace: true, source: true, target: true),
    Language(name: 'Vietnamese', code: 'vi', nativeLabel: 'Tiếng Việt', source: true, target: true),
    Language(name: 'Hungarian', code: 'hu', nativeLabel: 'Magyar', source: true, target: true),
    Language(name: 'Indonesian', code: 'id', nativeLabel: 'Bahasa Indonesia', source: true, target: true),
    Language(name: 'Finnish', code: 'fi', nativeLabel: 'Suomi', source: true, target: true),
    Language(name: 'Arabic', code: 'ar', nativeLabel: 'العربية', rtl: true, source: true, target: true),
    Language(name: 'Hebrew', code: 'he', nativeLabel: 'עברית', rtl: true, source: true, target: true),
    Language(name: 'Czech', code: 'cs', nativeLabel: 'Čeština', source: true, target: true),
    Language(name: 'Croatian', code: 'hr', nativeLabel: 'Hrvatski', source: true, target: true),
    Language(name: 'Persian', code: 'fa', nativeLabel: 'فارسی', rtl: true, source: true, target: true),
    Language(name: 'Romanian', code: 'ro', nativeLabel: 'Română', source: true, target: true),
    Language(name: 'Mongolian', code: 'mn', nativeLabel: 'Монгол', source: true, target: true),
    // New in this project.
    Language(name: 'Ukrainian', code: 'uk', nativeLabel: 'Українська', source: true, target: true),
    Language(name: 'Hindi', code: 'hi', nativeLabel: 'हिन्दी', source: true, target: true),
    Language(name: 'Greek', code: 'el', nativeLabel: 'Ελληνικά', source: true, target: true),
    Language(name: 'Swedish', code: 'sv', nativeLabel: 'Svenska', source: true, target: true),
    Language(name: 'Danish', code: 'da', nativeLabel: 'Dansk', source: true, target: true),
    Language(name: 'Norwegian', code: 'no', nativeLabel: 'Norsk', source: true, target: true),
    Language(name: 'Bulgarian', code: 'bg', nativeLabel: 'Български', source: true, target: true),
    Language(name: 'Serbian', code: 'sr', nativeLabel: 'Српски', source: true, target: true),
    Language(name: 'Kazakh', code: 'kk', nativeLabel: 'Қазақ тілі', source: true, target: true),
    Language(name: 'Uzbek', code: 'uz', nativeLabel: 'Oʻzbek', source: true, target: true),
    Language(name: 'Malay', code: 'ms', nativeLabel: 'Bahasa Melayu', source: true, target: true),
    Language(name: 'Filipino', code: 'fil', nativeLabel: 'Filipino', source: true, target: true),
  ];

  /// Shown at the top of a menu (the rest under "All languages"): the
  /// languages of most comics, games and readers. Source: what is read most.
  static const popularSources = [
    'English',
    'Japanese',
    'Korean',
    'Chinese',
    'Spanish',
    'French',
    'German',
    'Portuguese',
    'Russian',
    'Ukrainian',
    'Italian',
    'Polish',
    'Turkish',
    'Arabic',
    'Hindi',
    'Vietnamese',
    'Thai',
    'Indonesian',
  ];

  /// Target: what is read into most.
  static const popularTargets = [
    'English',
    'Russian',
    'Ukrainian',
    'Spanish',
    'Portuguese',
    'Brazilian Portuguese',
    'French',
    'German',
    'Italian',
    'Polish',
    'Turkish',
    'Japanese',
    'Korean',
    'Simplified Chinese',
    'Traditional Chinese',
    'Arabic',
    'Hindi',
    'Vietnamese',
    'Indonesian',
    'Thai',
  ];

  static Iterable<Language> get sources => all.where((l) => l.source);
  static Iterable<Language> get targets => all.where((l) => l.target);

  static Language? byName(String name) {
    for (final l in all) {
      if (l.name == name) return l;
    }
    return null;
  }

  static Language? byCode(String code) {
    final c = code.toLowerCase();
    for (final l in all) {
      if (l.code.toLowerCase() == c) return l;
    }
    return null;
  }

  /// Code for a canonical name (`get_language_code`), null if unknown.
  static String? codeOf(String name) => byName(name)?.code;

  /// `is_no_space_lang`: true for codes containing zh, ja or th.
  static bool isNoSpaceCode(String? code) {
    if (code == null || code.isEmpty) return false;
    final c = code.toLowerCase();
    if (c.contains('zh') || c.contains('ja') || c.contains('th')) return true;
    return byCode(c)?.noSpace ?? false;
  }

  /// `is_vertical_language_code`.
  static bool isVerticalCode(String? code) {
    if (code == null || code.isEmpty) return false;
    final c = code.toLowerCase();
    if (const {'zh-cn', 'zh-tw', 'ja'}.contains(c)) return true;
    return byCode(c)?.vertical ?? false;
  }

  static bool isRtlName(String name) => byName(name)?.rtl ?? false;
}

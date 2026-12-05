// Translation profiles: a translator and a reader saved under a name and
// put back in one go, in the editor's settings or the screen's own; the
// keys never in them; kept through the settings file.

import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

void main() {
  AppSettings ownServer() => AppSettings(
    translator: 'openai_compatible',
    ownServerNames: {'work': 'Work server'},
    ownServerProfile: 'work',
    ocr: ScreenOcrSettings.ownServerOcrId,
    ownServerOcrProfile: 'work',
    plugins: {
      ScreenOcrSettings.ownServerOcrId: {'model': 'vision-1', 'together': true, 'only_translation': false},
    },
  );

  test('taken from the editor and put back: the translator, the connection, the reader and its way', () {
    final mine = TranslationProfile.of(ownServer(), name: 'Мой ключ');
    expect(mine.translator, 'openai_compatible');
    expect(mine.ownServer, 'work');
    expect(mine.translatorValues, isEmpty, reason: "the connection keeps its own settings");
    expect(mine.ocrOwnServer, 'work');
    expect(mine.ocrValues, {'model': 'vision-1'}, reason: 'the way is apart');
    expect((mine.fromImage, mine.onlyTranslation), (true, false));

    // Another translator chosen meanwhile; the profile puts it all back.
    final s = ownServer()
      ..translator = 'web_chat'
      ..plugins['web_chat'] = {'library_recipe': 'my_deepseek'}
      ..ocr = 'default';
    final deepseek = TranslationProfile.of(s, name: 'DeepSeek');
    expect(deepseek.translatorValues, {'library_recipe': 'my_deepseek'});
    mine.applyTo(s);
    expect(s.translator, 'openai_compatible');
    expect(s.ownServerProfile, 'work');
    expect(s.ocr, ScreenOcrSettings.ownServerOcrId);
    expect(s.plugins[ScreenOcrSettings.ownServerOcrId], {
      'model': 'vision-1',
      'together': true,
      'only_translation': false,
    });
    expect(TranslationProfile.of(s).sameAs(mine), isTrue);
    expect(TranslationProfile.of(s).sameAs(deepseek), isFalse);
    deepseek.applyTo(s);
    expect(s.translator, 'web_chat');
    expect(s.plugins['web_chat'], {'library_recipe': 'my_deepseek'});
  });

  test('a connection gone is not chosen; no key is ever in a profile', () {
    final p = TranslationProfile.of(ownServer());
    final s = AppSettings(ownServerNames: {'home': 'Home'}, ownServerProfile: 'home', ownServerOcrProfile: 'home');
    p.applyTo(s);
    expect(s.ownServerProfile, 'home', reason: '"work" is not on this device');
    expect(s.ownServerOcrProfile, '', reason: 'the reader: the first connection');
    expect(p.applyToScreen(const ScreenToolSettings(), s).ocr!.profile, '');
    // A reader with an address of its own (no connection): put back as such.
    final own = TranslationProfile.of(AppSettings(ocr: ScreenOcrSettings.ownServerOcrId));
    expect(own.ocrOwnServer, isNull);
    own.applyTo(s);
    expect(s.ownServerOcrProfile, isNull);
    expect(p.toJson().toString(), isNot(contains('key')));
  });

  test('put in place for the screen\'s own settings: its translator choice and its reader', () {
    final p = TranslationProfile.of(ownServer());
    final t = p.applyToScreen(const ScreenToolSettings(profile: ScreenProfile.own), ownServer());
    expect(t.translator, '${ScreenToolSettings.ownServerPrefix}work');
    expect(t.ownServerProfile, 'work');
    expect(t.ocr!.engine, ScreenOcrSettings.ownServerOcrId);
    expect(t.ocr!.profile, 'work');
    expect(t.ocr!.fromImage, isTrue);
    expect(t.ocr!.onlyTranslation, isFalse);
    expect(t.ocr!.valuesOf(ScreenOcrSettings.ownServerOcrId), {'model': 'vision-1'});
    final offline = TranslationProfile(
      name: 'Офлайн',
      translator: 'opus_mt',
      translatorValues: const {'level': 'low'},
      ocr: 'default',
    );
    final o = offline.applyToScreen(t, ownServer());
    expect(o.translator, 'opus_mt');
    expect(o.translatorValuesOf('opus_mt'), {'level': 'low'});
    expect(o.ocr!.fromImage, isFalse, reason: 'a local reader cannot translate as it reads');
  });

  test('kept through the settings file, in order', () {
    final s = ownServer()
      ..translationProfiles = [
        TranslationProfile.of(ownServer(), name: 'Мой ключ'),
        const TranslationProfile(name: 'DeepSeek', translator: 'web_chat', ocr: 'web_chat_ocr', fromImage: true),
      ];
    final back = AppSettings.fromJson(s.toJson());
    expect(back.translationProfiles.map((p) => p.name), ['Мой ключ', 'DeepSeek']);
    expect(back.translationProfiles.first.sameAs(s.translationProfiles.first), isTrue);
    expect(back.extra, isNot(contains('translation_profiles')), reason: 'a known key, not an unknown one kept aside');
    expect(TranslationProfile.fromJson({'name': 'x'}), isNull);
  });
}

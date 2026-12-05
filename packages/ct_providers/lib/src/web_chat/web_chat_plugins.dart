/// "Through a chat site": the chat AI of a site (Google AI Mode and others,
/// see `web_recipe.dart` in ct_core) reads and translates in a browser,
/// without an API key, the way the user would by hand. The plugins build the
/// same prompts as the exchange with a chat; the program's window sends them
/// through the browser (`PluginContext.webChat`) and the answer is read the
/// same way. New in this project.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';

import '../ocr/reading_parts.dart';
import '../translation/openai_compatible.dart' show llmPromptSetting;

const webChatOcrId = 'web_chat_ocr';
const webChatTranslatorId = 'web_chat';

/// The recipes that come with the program: id → name, site and the exact
/// addresses it sends on (as `WebRecipe.recipientLabel` gives them).
const builtInWebRecipes = <String, ({String name, String host, String recipients, bool images})>{
  'google_ai_mode': (
    name: 'Google: AI Mode',
    host: 'www.google.com',
    recipients: 'https://www.google.com',
    images: true,
  ),
  'deepseek': (name: 'DeepSeek', host: 'chat.deepseek.com', recipients: 'https://chat.deepseek.com', images: false),
};

const webRecipeSetting = ChoiceSetting(
  key: 'recipe',
  label: 'Site',
  help: 'The chat site that answers. No key: the site is used as in a browser.',
  options: {'google_ai_mode': 'Google: AI Mode', 'deepseek': 'DeepSeek (sign in in its window)'},
  defaultValue: 'google_ai_mode',
);

const webRecipeFileSetting = TextSetting(
  key: 'recipe_file',
  label: 'Own recipe file',
  help: 'A recipe file (.ctsrecipe.json) used instead of the site above.',
  placeholder: r'C:\Users\me\recipes\my_chat.ctsrecipe.json',
  advanced: true,
);

const webBrowserSetting = ChoiceSetting(
  key: 'browser',
  label: 'Browser',
  help: 'Where the site opens.',
  options: {'window': "The program's browser window", 'own': 'My Chrome or Edge (the extension)'},
  defaultValue: 'window',
);

const webProfileSetting = ChoiceSetting(
  key: 'profile',
  label: 'Profile',
  help: "The program's window: sign-ins and cookies of one profile do not reach the other.",
  options: {'main': 'Mine (sign-ins are kept)', 'clean': 'Clean (wiped with one button)'},
  defaultValue: 'main',
);

const webHideSetting = BoolSetting(
  key: 'hide_window',
  label: 'Hide the window while it works',
  help: 'It shows itself when the site asks for something (a check, a sign-in).',
  // On by default (2026-12-05): a window that shows itself over the game or
  // the pages each time a new one is made (the user closed the last one)
  // only gets in the way; it is drawn all the same (see win32_window.dart).
  defaultValue: true,
);

const webTimeoutSetting = IntSetting(
  key: 'timeout',
  label: 'Timeout (s)',
  help: 'How long to wait for one answer (checks you pass do not count).',
  defaultValue: 180,
  min: 30,
  max: 900,
  advanced: true,
);

const _webTogether = BoolSetting(
  key: 'together',
  label: 'Read and translate in one request',
  help: 'The chat that reads translates too: one message instead of two, and it sees the pictures while it translates.',
  defaultValue: true,
);

const _webOnlyTranslation = BoolSetting(
  key: 'only_translation',
  label: 'Translation only',
  help: 'With "one request": the chat writes only the translation, not the text it read (a shorter answer).',
  defaultValue: false,
);

const _webPagePictures = BoolSetting(
  key: 'page_pictures',
  label: 'Send the whole page too',
  help: 'With "one request": a picture of each whole page shows what happens and who speaks.',
  defaultValue: false,
);

const webKeepPageSetting = BoolSetting(
  key: 'keep_page',
  label: 'Continue in the open chat',
  help:
      'The questions go into the chat open in the browser window, as next messages: open the chat, set it '
      'up, hide the window. The start page opens only when the window shows another site.',
  defaultValue: false,
);

const _webResend = BoolSetting(
  key: 'resend_missing',
  label: 'Ask again for the missing ones',
  help: 'When the answer has nothing for some bubbles, ask once more for them alone.',
  defaultValue: true,
);

const _webMaxBlocks = IntSetting(
  key: 'max_blocks',
  label: 'Bubbles in one message',
  help: 'Pages go together until there are this many bubbles; a page with more goes in parts.',
  defaultValue: 30,
  min: 1,
  max: 120,
  advanced: true,
);

/// Pages in one message of the translator (the owner's wish of 2026-12-05:
/// pages with their context linked); read by the app ("Translate all", the
/// steps on several picked pages), as `llmPagesSetting`.
const _webPages = IntSetting(
  key: 'pages_per_request',
  label: 'Pages in one message',
  help: 'More than 1: neighbouring pages go in one message, so the chat keeps names and the story; fewer messages.',
  info:
      'Each line carries a label like 02-005 (page 2, bubble 5), so the chat sees where a page ends. Only pages '
      'with text count, and pages of different chapters never go together. With "Send the page image" the '
      'pictures of all the pages go along: the site must take several pictures in one message.',
  defaultValue: 1,
  min: 1,
  max: 4,
);

const _webMaxPictures = IntSetting(
  key: 'max_pictures',
  label: 'Pictures in one message',
  help: 'Many chat sites take one picture in a message; more go in other messages.',
  defaultValue: 1,
  min: 1,
  max: 10,
  advanced: true,
);

const _webCommon = [
  webRecipeSetting,
  webBrowserSetting,
  webProfileSetting,
  webHideSetting,
  webKeepPageSetting,
  webRecipeFileSetting,
  webTimeoutSetting,
];

const _webDescription =
    'No key: the chat of a site answers in a browser, as if you asked it yourself. Sites do not like '
    'automation: a site may ask you to pass a check, and its rules may forbid it.';

const webChatOcrInfo = PluginInfo(
  id: webChatOcrId,
  displayName: 'Chat site in a browser',
  description: 'The chat AI of a site reads (and translates) the pictures of the bubbles. $_webDescription',
  kind: PluginKind.ocr,
  privacy: Privacy.cloud,
  platforms: {PlatformId.windows, PlatformId.android},
  settings: [
    ..._webCommon,
    _webTogether,
    _webOnlyTranslation,
    _webPagePictures,
    _webResend,
    _webMaxBlocks,
    _webMaxPictures,
    llmPromptSetting,
  ],
  endpoint: webChatEndpoint,
  readsWholePage: true,
);

const webChatTranslatorInfo = PluginInfo(
  id: webChatTranslatorId,
  displayName: 'Chat site in a browser',
  description: 'The chat AI of a site translates the text read on this computer. $_webDescription',
  kind: PluginKind.translator,
  privacy: Privacy.cloud,
  platforms: {PlatformId.windows, PlatformId.android},
  settings: [..._webCommon, _webPages, _webResend, llmPromptSetting],
  endpoint: webChatEndpoint,
);

final webChatOcrFactory = PluginFactory<OcrEngine>(webChatOcrInfo, (config, env) async => WebChatOcr(config));

final webChatTranslatorFactory = PluginFactory<Translator>(
  webChatTranslatorInfo,
  (config, env) async => WebChatTranslator(config),
);

/// The exact addresses of [config]'s recipe (`WebRecipe.recipientLabel`):
/// what the permission to send is asked for and the dialog shows.
PluginEndpoint webChatEndpoint(PluginConfig config) {
  final file = (config.values[webRecipeFileSetting.key] as String? ?? '').trim();
  if (file.isNotEmpty) {
    try {
      return PluginEndpoint(Privacy.cloud, WebRecipe.parse(File(file).readAsStringSync()).recipientLabel);
    } on Object {
      return const PluginEndpoint(Privacy.cloud, '');
    }
  }
  final id = config.values[webRecipeSetting.key] as String? ?? webRecipeSetting.defaultValue;
  return PluginEndpoint(Privacy.cloud, builtInWebRecipes[id]?.recipients ?? '');
}

/// What a plugin's settings tell about the asking.
class WebChatSettings {
  WebChatSettings(PluginConfig config, {this.pluginId = ''})
    : recipeId = config.value<String>(webRecipeSetting.key),
      recipeFile = (config.values[webRecipeFileSetting.key] as String? ?? '').trim(),
      browser = webBrowserHere(WebBrowser.values.byName(config.value<String>(webBrowserSetting.key))),
      profile = WebProfile.values.byName(config.value<String>(webProfileSetting.key)),
      // On Android the window would cover what is translated: hidden while
      // it works, shown when the site asks for something.
      hideWindow = Platform.isAndroid || config.value<bool>(webHideSetting.key),
      keepPage = config.value<bool>(webKeepPageSetting.key),
      timeout = Duration(seconds: config.value<int>(webTimeoutSetting.key)),
      host = webChatEndpoint(config).host,
      instructions = config.values[llmPromptSetting.key] as String? ?? '';

  final String recipeId;
  final String recipeFile;
  final WebBrowser browser;
  final WebProfile profile;
  final bool hideWindow;
  final bool keepPage;
  final Duration timeout;
  final String host;
  final String instructions;

  /// The plugin these are the settings of: the permission to send is its.
  final String pluginId;

  /// The recipe's name for the history ("model").
  String get name => recipeFile.isNotEmpty ? recipeFile.split(RegExp(r'[\\/]')).last : recipeId;

  WebChatAsk ask(String prompt, List<RgbImage> images, PluginContext context) => WebChatAsk(
    recipeId: recipeId,
    recipeFile: recipeFile,
    prompt: prompt,
    images: [for (final i in images) ImageCodec.encodePng(i)],
    browser: browser,
    profile: profile,
    timeout: timeout,
    hideWindow: hideWindow,
    keepPage: keepPage,
    page: context.page ?? '',
    // What the user allowed sending to; the program checks the recipe that
    // runs against it.
    host: host,
    pluginId: pluginId,
  );

  /// The browser of the program's window, or an error the user can act on.
  WebChatPort port(PluginContext context) =>
      context.webChat ??
      (throw TranslationException(
        'a chat site works only in the program window (not in the command line)',
        kind: TranslationErrorKind.config,
      ));
}

/// Asks [settings]' site with [prompt] and [images], keeping the request in
/// the history whatever comes of it.
Future<String> _askSite(
  WebChatSettings settings,
  PluginInfo info,
  PluginContext context, {
  required String stage,
  required String prompt,
  required List<RgbImage> images,
  required int blocks,
  required bool again,
}) async {
  final log = context.log.child(stage: stage);
  log.info('web_chat_request', {
    'host': settings.host,
    'recipe': settings.name,
    'blocks': blocks,
    'pictures': images.length,
    'browser': settings.browser.name,
    if (again) 'again': true,
  });
  final sw = Stopwatch()..start();
  var reply = '';
  Future<void> keep([String error = '']) => context.reportHistory(
    HistoryEntry(
      time: DateTime.now(),
      plugin: info.id,
      host: settings.host,
      model: settings.name,
      page: context.page ?? '',
      again: again,
      ms: sw.elapsedMilliseconds,
      sent: prompt,
      image: images.isNotEmpty,
      reply: reply,
      blocks: blocks,
      error: error,
    ),
  );
  try {
    reply = await settings.port(context)(settings.ask(prompt, images, context), context.cancel);
    log.info('web_chat_response', {'ms': sw.elapsedMilliseconds, 'chars': reply.length});
    await keep();
    return reply;
  } on TranslationException catch (e) {
    await keep(e.message);
    rethrow;
  }
}

/// The chat of a site reads the bubbles (and translates them in the same
/// message): the sheets of labelled cut-outs of the exchange with a chat go
/// to the site as pictures.
class WebChatOcr with ReadingInParts implements PageOcr {
  WebChatOcr(PluginConfig config)
    : settings = WebChatSettings(config, pluginId: webChatOcrId),
      resendMissing = config.value<bool>(_webResend.key),
      maxBlocks = config.value<int>(_webMaxBlocks.key),
      maxPictures = config.value<int>(_webMaxPictures.key),
      pagePictures = config.value<bool>(_webPagePictures.key),
      onlyTranslation = config.value<bool>(_webOnlyTranslation.key);

  final WebChatSettings settings;

  @override
  PluginInfo get info => webChatOcrInfo;

  @override
  final bool resendMissing;
  @override
  final int maxBlocks;
  @override
  final int maxPictures;
  @override
  final bool pagePictures;
  @override
  final bool onlyTranslation;

  @override
  String get readingInstructions => settings.instructions;

  @override
  String get readingLogName => 'web_ocr';

  @override
  String get cutOffMessage => 'the answer of the chat stopped before its end';

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) => recognizePages([OcrPage(image, blocks)], sourceLanguage: sourceLanguage, context: context);

  @override
  Future<void> recognizePages(
    List<OcrPage> pages, {
    required String sourceLanguage,
    ReadingTranslation? translation,
    required PluginContext context,
  }) => readInParts(pages, sourceLanguage: sourceLanguage, translation: translation, context: context);

  @override
  Future<(ReadingMissing, bool)> askReading(
    List<OcrPage> pages,
    ReadingRequest request,
    PluginContext context, {
    required bool again,
  }) async {
    final reply = await _askSite(
      settings,
      info,
      context,
      stage: 'ocr',
      prompt: request.prompt,
      images: request.sheets,
      blocks: request.items.length,
      again: again,
    );
    return (applyReadingAnswer(pages, request, reply), false);
  }

  @override
  Future<void> dispose() async {}
}

/// Pictures sent along with a translation are made this small at most
/// (longer side, pixels).
const webPagePicturePx = 1600;

/// The chat of a site translates text read on this computer: labelled
/// lines, as in the exchange with a chat, and the page picture when "send
/// the page image" is on.
class WebChatTranslator implements Translator {
  WebChatTranslator(PluginConfig config)
    : settings = WebChatSettings(config, pluginId: webChatTranslatorId),
      resendMissing = config.value<bool>(_webResend.key);

  final WebChatSettings settings;
  final bool resendMissing;

  /// "Continue in the open chat": the instruction the chat was given last
  /// (the whole message but its lines). The next questions with the same
  /// instruction send only the lines ([exchangeFollowUp]); another one
  /// (languages, own instructions, context changed) goes whole again.
  String? _told;

  @override
  PluginInfo get info => webChatTranslatorInfo;

  @override
  Future<void> translate(TranslationRequest request, PluginContext context) async {
    final items = webChatItems(request);
    if (items.isEmpty) return;
    final reply = await _ask(request, items, context, again: false);
    final missing = [
      for (final it in items)
        if (request.blocks[it.blockIndex].untranslated) it,
    ];
    if (resendMissing && missing.isNotEmpty && missing.length < items.length) {
      context.log.child(stage: 'translate').info('web_chat_resend', {'blocks': missing.length, 'of': items.length});
      try {
        await _ask(request, missing, context, again: true);
      } on TranslationException catch (e) {
        context.log.child(stage: 'translate').warn('web_chat_resend_failed', {'error': e.message});
      }
    }
    if (items.every((it) => request.blocks[it.blockIndex].untranslated)) {
      throw NoTranslationsException('the chat answered with no translations: ${_clip(reply)}');
    }
  }

  Future<String> _ask(
    TranslationRequest request,
    List<ExchangeItem> items,
    PluginContext context, {
    required bool again,
  }) async {
    final pictures = [
      for (final image in request.pageImages.isNotEmpty ? request.pageImages : [?request.pageImage])
        _fit(image, webPagePicturePx),
    ];
    String whole(List<ExchangeItem> items) {
      final base = exchangePrompt(
        ExchangePrompt.translate,
        items,
        sourceLanguage: request.sourceLanguage,
        targetLanguage: request.targetLanguage,
        extraContext: request.extraContext,
        contextPictures: pictures.isNotEmpty,
      );
      final own = settings.instructions.trim();
      return own.isEmpty ? base : '$base\n$own\n';
    }

    final instruction = settings.keepPage ? whole(const []) : null;
    final short = instruction != null && instruction == _told;
    final reply = await _askSite(
      settings,
      info,
      context,
      stage: 'translate',
      prompt: short
          ? exchangeFollowUp(
              items,
              sourceLanguage: request.sourceLanguage,
              targetLanguage: request.targetLanguage,
              contextPictures: pictures.isNotEmpty,
            )
          : whole(items),
      images: pictures,
      blocks: items.length,
      again: again,
    );
    final replies = parseExchangeAnswer(reply, ExchangeMode.translate).replies;
    final answered = items.any((it) => replies[it.label]?.translation != null);
    if (short && !answered) {
      // The lines alone got nothing (a new chat, the instruction forgotten):
      // once more with the whole instruction.
      context.log.child(stage: 'translate').info('web_chat_instruction_again', {'blocks': items.length});
      _told = null;
      return _ask(request, items, context, again: again);
    }
    if (instruction != null) _told = answered ? instruction : null;
    final left = untranslatedReplies(items, replies, targetLanguage: request.targetLanguage).toSet();
    for (final it in items) {
      final block = request.blocks[it.blockIndex];
      final answer = replies[it.label];
      if (answer?.translation == null || left.contains(it.label)) {
        block.untranslated = true;
        continue;
      }
      applyExchangeReply(block, answer, ExchangeMode.translate);
      block.untranslated = false;
    }
    return reply;
  }

  @override
  Future<void> dispose() async {}
}

RgbImage _fit(RgbImage image, int maxPx) {
  final longer = image.width > image.height ? image.width : image.height;
  if (longer <= maxPx) return image;
  final scale = maxPx / longer;
  return resizeRgb(
    image,
    (image.width * scale).round().clamp(1, maxPx),
    (image.height * scale).round().clamp(1, maxPx),
  );
}

/// The blocks of [request] with text, labelled as the exchange with a chat
/// does: the request's keys (`01-003`, several pages in one request), else
/// page 1 and the block's place.
List<ExchangeItem> webChatItems(TranslationRequest request) => [
  for (final (i, b) in request.blocks.indexed)
    if (b.text.trim().isNotEmpty)
      ExchangeItem(
        label: ExchangeLabel.tryParse(request.keys?[i] ?? '') ?? ExchangeLabel(1, i + 1),
        pageId: '0',
        blockIndex: i,
        box: b.xyxy,
        text: b.text,
        speaker: b.speaker,
      ),
];

String _clip(String s) => s.length > 300 ? '${s.substring(0, 300)}…' : s;

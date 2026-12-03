/// Reading pages by a model in parts of a few dozen bubbles, each with one
/// request and one more for what its answer left out: shared by the model
/// over HTTP (`model_ocr.dart`) and the chat of a site in a browser
/// (`web_chat_plugins.dart`). New in this project.
library;

import 'package:ct_core/ct_core.dart';

mixin ReadingInParts {
  /// Ask once more for the bubbles an answer had nothing for.
  bool get resendMissing;

  /// Bubbles and pictures in one request at most.
  int get maxBlocks;
  int get maxPictures;

  /// Whole pages go along when translating.
  bool get pagePictures;

  /// Translating, the model writes the translation alone.
  bool get onlyTranslation;

  /// The user's own instructions, added to the prompt.
  String get readingInstructions;

  /// The first word of the log events (`model_ocr_split`, ...).
  String get readingLogName;

  /// The error when every bubble of an answer cut at the length limit is
  /// missing.
  String get cutOffMessage;

  /// Throws what keeps the requests from going (a setting left empty);
  /// called once there is something to read.
  void checkReady() {}

  /// One [request]; returns what the answer had nothing for, and whether it
  /// stopped at the length limit.
  Future<(ReadingMissing, bool)> askReading(
    List<OcrPage> pages,
    ReadingRequest request,
    PluginContext context, {
    required bool again,
  });

  /// Reads (and with [translation] translates) the blocks of [pages].
  Future<void> readInParts(
    List<OcrPage> pages, {
    required String sourceLanguage,
    ReadingTranslation? translation,
    required PluginContext context,
  }) async {
    final parts = readingParts([for (final p in pages) p.blocks.length], maxBlocks);
    if (parts.isEmpty) return;
    checkReady();
    final asked = translation != null && onlyTranslation && !translation.onlyTranslation
        ? ReadingTranslation(
            targetLanguage: translation.targetLanguage,
            extraContext: translation.extraContext,
            onlyTranslation: true,
            allowEmpty: translation.allowEmpty,
          )
        : translation;
    for (final part in parts) {
      await _readPart(pages, part, sourceLanguage, asked, context);
    }
  }

  /// [part] of [pages] in one request, or in halves when its pictures are
  /// more than [maxPictures].
  Future<void> _readPart(
    List<OcrPage> pages,
    ReadingPart part,
    String sourceLanguage,
    ReadingTranslation? translation,
    PluginContext context,
  ) async {
    final log = context.log.child(stage: 'ocr');
    final count = part.fold(0, (n, p) => n + p.blocks.length);
    // The pages of the part; the labels number them from 1.
    final own = [for (final p in part) pages[p.page]];
    ReadingRequest request(ReadingMissing? again) => readingRequest(
      own,
      sourceLanguage: sourceLanguage == Languages.auto ? 'original' : sourceLanguage,
      only: [
        for (final (k, p) in part.indexed)
          again == null
              ? p.blocks
              : [
                  for (final m in again)
                    if (m.page == k) m.block,
                ],
      ],
      translation: translation,
      pagePictures: pagePictures && translation != null,
      instructions: readingInstructions,
    );
    final first = request(null);
    if (first.sheets.length > maxPictures && count > 1) {
      final (a, b) = halveReadingPart(part);
      log.info('${readingLogName}_split', {'blocks': count, 'pictures': first.sheets.length});
      await _readPart(pages, a, sourceLanguage, translation, context);
      await _readPart(pages, b, sourceLanguage, translation, context);
      return;
    }
    var (missing, cut) = await askReading(own, first, context, again: false);
    if (missing.length == count && (cut || translation?.allowEmpty != true)) {
      throw cut
          ? TranslationException(cutOffMessage, kind: TranslationErrorKind.cutOff)
          : TranslationException(
              'the model answered with no text for the bubbles',
              kind: TranslationErrorKind.badReply,
            );
    }
    if (resendMissing && missing.isNotEmpty && missing.length < count) {
      log.info('${readingLogName}_resend', {'blocks': missing.length, 'of': count});
      try {
        (missing, _) = await askReading(own, request(missing), context, again: true);
      } on TranslationException catch (e) {
        log.warn('${readingLogName}_resend_failed', {'error': e.message});
      }
    }
    if (missing.isEmpty) return;
    log.warn(translation == null ? '${readingLogName}_unread' : '${readingLogName}_left', {
      'blocks': missing.length,
      'of': count,
    });
    for (final m in missing) {
      final block = own[m.page].blocks[m.block];
      if (translation == null || block.text.trim().isEmpty) {
        // Not read: no text rather than the text of an earlier reading, which
        // would look read anew ("Frames without text" offers to read them).
        block.text = '';
        if (translation != null) block.translation = '';
      } else {
        // Read but not translated: as a translator's bubble left out (its
        // lettering stays, "not translated" tells).
        block.untranslated = true;
      }
    }
  }
}

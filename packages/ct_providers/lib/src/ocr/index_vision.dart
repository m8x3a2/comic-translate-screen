import 'package:ct_core/ct_core.dart';

import 'paddleocr_vl.dart';

/// Keep the same GGUF files the offline translator already downloads.
void registerIndexVisionReaders(PluginRegistry registry) {
  final ramMb = SystemMemory.read()?.totalMb;
  void register(String id, ModelSpec weights, ModelSpec projector) {
    final needMb = weights.memoryMb! + projector.memoryMb!;
    if (ramMb != null && ramMb < needMb + 1024) return;
    final info = PluginInfo(
      id: id,
      displayName: projector.displayName,
      description: projector.purpose,
      kind: PluginKind.reader,
      privacy: Privacy.local,
      platforms: const {PlatformId.windows, PlatformId.android},
      models: [weights.id, projector.id],
    );
    registry.register(
      PluginFactory<OcrEngine>(info, (config, env) async {
        final model = await openOcrVisionModel(env, weights, projector, contextSize: 4096);
        return VlmOcrReader(
          model,
          info,
          projector.id,
          indexVisionOcrPrompt,
          clean: indexVisionTranscript,
          keepPartial: false,
        );
      }),
    );
  }

  register(indexVisionHighId, ModelCatalog.indexTranslate9b, ModelCatalog.indexVision9b);
  register(indexVisionUltraId, ModelCatalog.indexTranslate35b, ModelCatalog.indexVision35b);
}

/// Both official GGUFs use Qwen's image chat template. mtmd expands the
/// marker into the model's image tokens. The empty reasoning block disables
/// thinking, as in the official template with enable_thinking set to false.
String indexVisionOcrPrompt(String marker) =>
    '<|im_start|>user\n$marker\n'
    'Transcribe the text visible in this image exactly, in its original language and reading order. '
    'Keep punctuation and line breaks. Do not translate, correct, or explain. '
    'Return only the transcription. If there is no readable text, return [NO_TEXT].'
    '<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n';

String indexVisionTranscript(String answer) {
  final text = answer
      .replaceFirst(RegExp(r'^\s*<think>.*?</think>', dotAll: true), '')
      .replaceFirstMapped(RegExp(r'^\s*```[^\n]*\n(.*)\n```\s*$', dotAll: true), (match) => match[1]!)
      .trim();
  if (text.isEmpty || text == '[NO_TEXT]' || text.contains('<think>') || text.contains('\uFFFD')) return '';
  return text.replaceAll(RegExp(r'\s*\r?\n\s*'), ' ');
}

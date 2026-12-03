import 'package:ct_core/ct_core.dart';

import 'src/detection/ppocr_lines.dart';
import 'src/detection/rtdetr_v2.dart';
import 'src/exchange/chat_exchange.dart';
import 'src/inpainting/aot.dart';
import 'src/inpainting/comic_text_detector.dart';
import 'src/inpainting/lama.dart';
import 'src/ocr/default_ocr.dart';
import 'src/ocr/manga_ocr.dart';
import 'src/ocr/model_ocr.dart';
import 'src/ocr/paddleocr_vl.dart';
import 'src/ocr/ppocr.dart';
import 'src/ocr/windows_ocr.dart';
import 'src/text_prep/neural_upscalers.dart';
import 'src/translation/mock.dart';
import 'src/translation/openai_compatible.dart';
import 'src/translation/openrouter.dart';
import 'src/translation/opus_mt.dart';
import 'src/web_chat/web_chat_plugins.dart';

/// Registers every built-in plugin. Adding a provider = one line here.
void registerBuiltInPlugins(PluginRegistry registry) {
  registry.register(rtdetrV2Factory);
  registry.register(ppocrLinesFactory);
  registry.register(defaultOcrFactory);
  registry.register(ppocrFactory);
  registry.register(ppocrV6SmallFactory);
  registry.register(paddleOcrVlFactory);
  registry.register(mangaOcrFactory);
  registry.register(windowsOcrFactory);
  registry.register(chatOcrFactory);
  registry.register(openRouterOcrFactory);
  registry.register(openAiCompatibleOcrFactory);
  registry.register(openRouterFactory);
  registry.register(openAiCompatibleFactory);
  registry.register(mockTranslatorFactory);
  registry.register(opusMtFactory);
  registry.register(chatTranslatorFactory);
  registry.register(webChatOcrFactory);
  registry.register(webChatTranslatorFactory);
  registry.register(aotFactory);
  registry.register(lamaFactory);
  registry.register(comicTextDetectorFactory);
  registry.register(textPrepOffFactory);
  registry.register(plainX15Factory);
  registry.register(plainX2Factory);
  registry.register(waifu2xCunetFactory);
  registry.register(waifu2xSwinFactory);
  registry.register(fatalityComixFactory);
}

/// A registry with all built-in plugins.
PluginRegistry builtInRegistry() {
  final registry = PluginRegistry();
  registerBuiltInPlugins(registry);
  return registry;
}

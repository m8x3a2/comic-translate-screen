/// One downloadable file of a model.
class ModelFile {
  const ModelFile({
    required this.name,
    required this.url,
    required this.sha256,
    required this.size,
    this.mirrors = const [],
  });

  final String name;
  final String url;

  /// Other addresses of the same file, tried in order when [url] fails
  /// (the owner, 2026-12-07: "several links, just in case"). The checksum
  /// is checked whichever address gave the file.
  final List<String> mirrors;

  /// Every address to try: [url], [mirrors], then the community mirror of
  /// Hugging Face for its files (the same path on hf-mirror.com).
  List<String> get urls => [
    url,
    ...mirrors,
    if (Uri.parse(url).host == 'huggingface.co') url.replaceFirst('://huggingface.co/', '://hf-mirror.com/'),
  ];

  /// Lower-case hex SHA-256 of the file.
  final String sha256;

  /// Size in bytes (shown to the user before downloading).
  final int size;

  String get host => Uri.parse(url).host;
}

/// A model the app can download. URLs and checksums come from the original
/// `modules/utils/download.py`.
class ModelSpec {
  const ModelSpec({
    required this.id,
    required this.displayName,
    required this.purpose,
    required this.files,
    required this.license,
    required this.homepage,
    this.memoryMb,
  });

  final String id;
  final String displayName;
  final String purpose;
  final List<ModelFile> files;
  final String license;
  final String homepage;

  /// Memory (RAM, MB) the model takes while it works on the processor:
  /// measured on a big comic page (self/ram-measure); null when not
  /// measured.
  final int? memoryMb;

  int get totalSize => files.fold(0, (sum, f) => sum + f.size);

  /// Hosts data will be requested from (shown in the download prompt).
  Set<String> get hosts => {for (final f in files) f.host};

  ModelFile file(String name) =>
      files.firstWhere((f) => f.name == name, orElse: () => throw ArgumentError('$id has no file $name'));
}

abstract final class ModelCatalog {
  static const rtdetrV2 = ModelSpec(
    id: 'rtdetr-v2-int8',
    displayName: 'RT-DETR-v2 comic text & bubble detector (int8)',
    purpose: 'Text and speech bubble detection',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/ogkalu/comic-text-and-bubble-detector',
    memoryMb: 180,
    files: [
      ModelFile(
        name: 'detector-v4-s_int8.onnx',
        url: 'https://huggingface.co/ogkalu/comic-text-and-bubble-detector/resolve/main/detector-v4-s_int8.onnx',
        sha256: '5fe9e4f576e49d4e7e8b0e029d6d3cdc252abd4694113e1cae120e62c931ea79',
        size: 11120765,
      ),
    ],
  );

  static const ppocrRecEn = ModelSpec(
    id: 'ppocr-v5-rec-en',
    displayName: 'PP-OCRv5 recognizer, English',
    purpose: 'OCR for English',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/ogkalu/ppocr-v5-onnx',
    memoryMb: 900,
    files: [
      ModelFile(
        name: 'en_PP-OCRv5_rec_mobile_infer.onnx',
        url: 'https://huggingface.co/ogkalu/ppocr-v5-onnx/resolve/main/en_PP-OCRv5_rec_mobile_infer.onnx',
        sha256: 'c3461add59bb4323ecba96a492ab75e06dda42467c9e3d0c18db5d1d21924be8',
        size: 7872351,
      ),
      ModelFile(
        name: 'ppocrv5_en_dict.txt',
        url: 'https://huggingface.co/ogkalu/ppocr-v5-onnx/resolve/main/ppocrv5_en_dict.txt',
        sha256: 'e025a66d31f327ba0c232e03f407ae8d105e1e709e7ccb3f408aa778c24e70d6',
        size: 1416,
      ),
    ],
  );

  static const ppocrRecLatin = ModelSpec(
    id: 'ppocr-v5-rec-latin',
    displayName: 'PP-OCRv5 recognizer, Latin script',
    purpose: 'OCR for French, German, Spanish, Italian, Dutch',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/ogkalu/ppocr-v5-onnx',
    memoryMb: 900,
    files: [
      ModelFile(
        name: 'latin_PP-OCRv5_rec_mobile_infer.onnx',
        url: 'https://huggingface.co/ogkalu/ppocr-v5-onnx/resolve/main/latin_PP-OCRv5_rec_mobile_infer.onnx',
        sha256: 'b20bd37c168a570f583afbc8cd7925603890efbcdc000a59e22c269d160b5f5a',
        size: 7904513,
      ),
      ModelFile(
        name: 'ppocrv5_latin_dict.txt',
        url: 'https://huggingface.co/ogkalu/ppocr-v5-onnx/resolve/main/ppocrv5_latin_dict.txt',
        sha256: '3c0a8a79b612653c25f765271714f71281e4e955962c153e272b7b8c1d2b13ff',
        size: 1634,
      ),
    ],
  );

  static const ppocrRecEslav = ModelSpec(
    id: 'ppocr-v5-rec-eslav',
    displayName: 'PP-OCRv5 recognizer, East Slavic',
    purpose: 'OCR for Russian',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/ogkalu/ppocr-v5-onnx',
    memoryMb: 900,
    files: [
      ModelFile(
        name: 'eslav_PP-OCRv5_rec_mobile_infer.onnx',
        url: 'https://huggingface.co/ogkalu/ppocr-v5-onnx/resolve/main/eslav_PP-OCRv5_rec_mobile_infer.onnx',
        sha256: '08705d6721849b1347d26187f15a5e362c431963a2a62bfff4feac578c489aab',
        size: 7911802,
      ),
      ModelFile(
        name: 'ppocrv5_eslav_dict.txt',
        url: 'https://huggingface.co/ogkalu/ppocr-v5-onnx/resolve/main/ppocrv5_eslav_dict.txt',
        sha256: '3e95f1581557162870cacdba5af91a4c6be2890710d395b0c3c7578e7ee5e6eb',
        size: 1663,
      ),
    ],
  );

  /// PaddleOCR's Cyrillic model (Bulgarian, Serbian, Kazakh, Mongolian and
  /// other Cyrillic alphabets), in ONNX as PaddlePaddle published it. Its
  /// letters are the `character_dict` of the `.yml` beside it.
  static const ppocrRecCyrillic = ModelSpec(
    id: 'ppocr-v5-rec-cyrillic',
    displayName: 'PP-OCRv5 recognizer, Cyrillic',
    purpose: 'OCR for Bulgarian, Serbian, Kazakh, Mongolian',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/PaddlePaddle/cyrillic_PP-OCRv5_mobile_rec_onnx',
    memoryMb: 900,
    files: [
      ModelFile(
        name: 'cyrillic_PP-OCRv5_mobile_rec.onnx',
        url:
            'https://huggingface.co/PaddlePaddle/cyrillic_PP-OCRv5_mobile_rec_onnx/resolve/'
            '2cef88145434beb8afa9dd82d77d799eb1ad7b29/inference.onnx',
        sha256: '5371ee1ddaa7983cc62d0818d99e982b6804638c85e4f960d59a574094e172e5',
        size: 8048799,
      ),
      ModelFile(
        name: 'cyrillic_PP-OCRv5_mobile_rec.yml',
        url:
            'https://huggingface.co/PaddlePaddle/cyrillic_PP-OCRv5_mobile_rec_onnx/resolve/'
            '2cef88145434beb8afa9dd82d77d799eb1ad7b29/inference.yml',
        sha256: '5c76cc91fa98410178a09f498db10050d0ec1634a660053d3005ab7be581f501',
        size: 6991,
      ),
    ],
  );

  static const ppocrRecKorean = ModelSpec(
    id: 'ppocr-v5-rec-korean',
    displayName: 'PP-OCRv5 recognizer, Korean',
    purpose: 'OCR for Korean',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/ogkalu/ppocr-v5-onnx',
    memoryMb: 900,
    files: [
      ModelFile(
        name: 'korean_PP-OCRv5_rec_mobile_infer.onnx',
        url: 'https://huggingface.co/ogkalu/ppocr-v5-onnx/resolve/main/korean_PP-OCRv5_rec_mobile_infer.onnx',
        sha256: 'cd6e2ea50f6943ca7271eb8c56a877a5a90720b7047fe9c41a2e541a25773c9b',
        size: 13488748,
      ),
      ModelFile(
        name: 'ppocrv5_korean_dict.txt',
        url: 'https://huggingface.co/ogkalu/ppocr-v5-onnx/resolve/main/ppocrv5_korean_dict.txt',
        sha256: 'a88071c68c01707489baa79ebe0405b7beb5cca229f4fc94cc3ef992328802d7',
        size: 47451,
      ),
    ],
  );

  static const ppocrRecChinese = ModelSpec(
    id: 'ppocr-v6-rec-small',
    displayName: 'PP-OCRv6 recognizer (small), Chinese and Japanese',
    purpose: 'OCR for Chinese',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/ogkalu/ppocr-v6-onnx',
    memoryMb: 900,
    files: [
      ModelFile(
        name: 'PP-OCRv6_small_rec.onnx',
        url: 'https://huggingface.co/ogkalu/ppocr-v6-onnx/resolve/main/PP-OCRv6_small_rec.onnx',
        sha256: '5435fd747c9e0efe15a96d0b378d5bd157e9492ed8fd80edf08f30d02fa24634',
        size: 21159378,
      ),
      ModelFile(
        name: 'PP-OCRv6_small_rec.txt',
        url: 'https://huggingface.co/ogkalu/ppocr-v6-onnx/resolve/main/PP-OCRv6_small_rec.txt',
        sha256: 'b5f2bfe2bdd9448429e3e82b51c789775d9b42f2403d082b00662eb77e401c5d',
        size: 74947,
      ),
    ],
  );

  static const mangaOcr = ModelSpec(
    id: 'manga-ocr-mobile',
    displayName: 'manga-ocr (mobile ONNX)',
    purpose: 'OCR for Japanese',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/ogkalu/manga-ocr-mobile',
    memoryMb: 150,
    files: [
      ModelFile(
        name: 'encoder.onnx',
        url: 'https://huggingface.co/ogkalu/manga-ocr-mobile/resolve/main/encoder.onnx',
        sha256: 'd1fb455a07c1508cc56a4f4e15e2ed74aca9a4d78fd220ecc0ff39625d67e1b3',
        size: 17070003,
      ),
      ModelFile(
        name: 'decoder_init.onnx',
        url: 'https://huggingface.co/ogkalu/manga-ocr-mobile/resolve/main/decoder_init.onnx',
        sha256: '612f97e22848620fb36fcac611467689cb4213d91f2d84f6a19042ad57d475f1',
        size: 24875052,
      ),
      ModelFile(
        name: 'decoder_step.onnx',
        url: 'https://huggingface.co/ogkalu/manga-ocr-mobile/resolve/main/decoder_step.onnx',
        sha256: 'a244b814a3a669190f9eae737960997633597cfa055fa186347e872bee834bc9',
        size: 22776797,
      ),
      ModelFile(
        name: 'vocab.txt',
        url: 'https://huggingface.co/ogkalu/manga-ocr-mobile/resolve/main/vocab.txt',
        sha256: '879d9a69df070dbdf143f64bb3daf73d367741980f18a2f6d08a12e68a598a11',
        size: 37193,
      ),
    ],
  );

  static const aot = ModelSpec(
    id: 'aot-inpainting',
    displayName: 'AOT-GAN inpainting',
    purpose: 'Text removal (default inpainter)',
    license: 'MIT',
    homepage: 'https://huggingface.co/ogkalu/aot-inpainting',
    memoryMb: 130,
    files: [
      ModelFile(
        name: 'aot.onnx',
        url: 'https://huggingface.co/ogkalu/aot-inpainting/resolve/main/aot.onnx',
        sha256: 'ffd39ed8e2a275869d3b49180d030f0d8b8b9c2c20ed0e099ecd207201f0eada',
        size: 23068213,
      ),
    ],
  );

  static const lamaManga = ModelSpec(
    id: 'lama-manga',
    displayName: 'LaMa (manga/anime fine-tune)',
    purpose: 'Text removal (higher quality, slower, larger)',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/ogkalu/lama-manga-onnx-dynamic',
    memoryMb: 300,
    files: [
      ModelFile(
        name: 'lama-manga-dynamic.onnx',
        url: 'https://huggingface.co/ogkalu/lama-manga-onnx-dynamic/resolve/main/lama-manga-dynamic.onnx',
        sha256: 'de31ffa5ba26916b8ea35319f6c12151ff9654d4261bccf0583a69bb095315f9',
        size: 206291843,
      ),
    ],
  );

  static const comicTextDetector = ModelSpec(
    id: 'comic-text-detector',
    displayName: 'comic-text-detector (text mask)',
    purpose: 'Text removal: finds the letters themselves, so less of the drawing is repainted',
    license: 'GPL-3.0',
    homepage: 'https://github.com/dmMaze/comic-text-detector',
    memoryMb: 780,
    files: [
      ModelFile(
        name: 'comic-text-detector.onnx',
        url: 'https://huggingface.co/EarthWL/hiyori-onnx/resolve/0aec190c115609c48e6a49536626dd86b68dbe9e/comic-text-detector.onnx',
        sha256: 'd42652e2ef88c660e28ea818c2a007614a94821a464110a8c356f78b574ce791',
        size: 82215153,
      ),
    ],
  );

  static const osdScript = ModelSpec(
    id: 'osd-script-id',
    displayName: 'Script identification (OSD LSTM)',
    purpose: 'Automatic source-language (script) detection',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/ogkalu/image-script-identification',
    memoryMb: 50,
    files: [
      ModelFile(
        name: 'osd_lstm.onnx',
        url: 'https://huggingface.co/ogkalu/image-script-identification/resolve/main/osd_lstm.onnx',
        sha256: 'b18e0c1479d9eb67394993098f7e1079c9a93ef6f7b0416ee333fccb865c6e72',
        size: 3722314,
      ),
      ModelFile(
        name: 'osd_labels.json',
        url: 'https://huggingface.co/ogkalu/image-script-identification/resolve/main/osd_labels.json',
        sha256: 'a1888156b005065039c356e13a7bbef1ec454b45bf6aaf18c11f4a59b1ee35c5',
        size: 1163,
      ),
    ],
  );

  static const ppocrDet = ModelSpec(
    id: 'ppocr-v5-det-mobile',
    displayName: 'PP-OCRv5 text line detector (mobile)',
    purpose: 'Text line detection for screenshots, sites and games',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/ogkalu/ppocr-v5-onnx',
    memoryMb: 400,
    files: [
      ModelFile(
        name: 'ch_PP-OCRv5_mobile_det.onnx',
        url: 'https://huggingface.co/ogkalu/ppocr-v5-onnx/resolve/main/ch_PP-OCRv5_mobile_det.onnx',
        sha256: '4d97c44a20d30a81aad087d6a396b08f786c4635742afc391f6621f5c6ae78ae',
        size: 4819576,
      ),
    ],
  );

  /// The small OPUS-MT (the former "Fast" and "Better" levels, dropped on
  /// 2026-11-19 as worse): not in [all], kept for the parity test only.
  static const opusMtEnRu = ModelSpec(
    id: 'opus-mt-en-ru',
    displayName: 'OPUS-MT translator, English to Russian',
    purpose: 'Offline translation from English to Russian',
    license: 'CC-BY-4.0',
    homepage: 'https://huggingface.co/Helsinki-NLP/opus-mt-en-ru',
    files: [
      ModelFile(
        name: 'source.spm',
        url: 'https://huggingface.co/Xenova/opus-mt-en-ru/resolve/main/source.spm',
        sha256: '16bebef1389a0b8ab452772c4e35b9e605e5713f8ac7baa71ca701394eaa086d',
        size: 802781,
      ),
      ModelFile(
        name: 'vocab.json',
        url: 'https://huggingface.co/Xenova/opus-mt-en-ru/resolve/main/vocab.json',
        sha256: '5cf0d95d930d8d3e783c9e2f46a72f08b43a18060dab4ddefbcb66a733efedcb',
        size: 2726796,
      ),
      ModelFile(
        name: 'encoder_model_quantized.onnx',
        url: 'https://huggingface.co/Xenova/opus-mt-en-ru/resolve/main/onnx/encoder_model_quantized.onnx',
        sha256: '97f28d8295d231b7da721ded06fa8c034787df2122cd8f85b904abdc4d15bd53',
        size: 51628446,
      ),
      ModelFile(
        name: 'decoder_model_merged_quantized.onnx',
        url: 'https://huggingface.co/Xenova/opus-mt-en-ru/resolve/main/onnx/decoder_model_merged_quantized.onnx',
        sha256: '7efefcd793a5663bc204224a92a123524f3dfe2ffad59e5f73d6734d1b11ad04',
        size: 58931576,
      ),
    ],
  );

  static const opusMtRuEn = ModelSpec(
    id: 'opus-mt-ru-en',
    displayName: 'OPUS-MT translator, Russian to English',
    purpose: 'Offline translation from Russian to English',
    license: 'CC-BY-4.0',
    homepage: 'https://huggingface.co/Helsinki-NLP/opus-mt-ru-en',
    files: [
      ModelFile(
        name: 'source.spm',
        url: 'https://huggingface.co/Xenova/opus-mt-ru-en/resolve/main/source.spm',
        sha256: '745998e51ba5b058e38b7ac7765c25c43ed5c1c39cc92b27163b9b2e323c9d7c',
        size: 1080169,
      ),
      ModelFile(
        name: 'vocab.json',
        url: 'https://huggingface.co/Xenova/opus-mt-ru-en/resolve/main/vocab.json',
        sha256: '5cf0d95d930d8d3e783c9e2f46a72f08b43a18060dab4ddefbcb66a733efedcb',
        size: 2726796,
      ),
      ModelFile(
        name: 'encoder_model_quantized.onnx',
        url: 'https://huggingface.co/Xenova/opus-mt-ru-en/resolve/main/onnx/encoder_model_quantized.onnx',
        sha256: 'c10df0466540534bb70c4402d539c349b8bfa9968184cad89f51408cf13e7eb7',
        size: 51628446,
      ),
      ModelFile(
        name: 'decoder_model_merged_quantized.onnx',
        url: 'https://huggingface.co/Xenova/opus-mt-ru-en/resolve/main/onnx/decoder_model_merged_quantized.onnx',
        sha256: '25e7ff97b201bce64ab9c39749761d657b70b8602bcbc1ce01c67f713e90ffdf',
        size: 58931576,
      ),
    ],
  );

  /// The big OPUS-MT ("transformer-big", Tatoeba Challenge) for the "High"
  /// offline translation: converted to int8 ONNX by this project (the
  /// authors publish PyTorch weights only; files in this project's GitHub
  /// releases under the model's own licence). English to East Slavic: the
  /// target token `>>rus<<` asks for Russian.
  static const opusMtBigEnRu = ModelSpec(
    id: 'opus-mt-tc-big-en-ru',
    displayName: 'OPUS-MT big translator, English to Russian',
    purpose: 'Offline translation from English to Russian (high quality)',
    license: 'CC-BY-4.0',
    homepage: 'https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-en-zle',
    memoryMb: 600,
    files: [
      ModelFile(
        name: 'source.spm',
        url: 'https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-en-zle/resolve/main/source.spm',
        sha256: '3612abfe04bf08344ba91115f0e15e228a7a15a621ea856bfd548097dbaeb43c',
        size: 802747,
      ),
      ModelFile(
        name: 'vocab.json',
        url: 'https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-en-zle/resolve/main/vocab.json',
        sha256: '41dbdff4a0b5a6ab125715c3342c5ce6516e93ffd49608813240403f036c5efb',
        size: 2510527,
      ),
      ModelFile(
        name: 'encoder_model_quantized.onnx',
        url:
            'https://github.com/m8x3a2/comic-translate-screen/releases/download/models-v1/'
            'opus-mt-tc-big-en-zle_encoder_int8.onnx',
        sha256: '2263f458c4fef3e155c04d24baee362c26b227987734f7f92226c532c9216c31',
        size: 140340374,
      ),
      ModelFile(
        name: 'decoder_model_merged_quantized.onnx',
        url:
            'https://github.com/m8x3a2/comic-translate-screen/releases/download/models-v1/'
            'opus-mt-tc-big-en-zle_decoder_merged_int8.onnx',
        sha256: '8a4d06007b18d10b3138e7b75dd9f45b107c1d37cab05907917748f5d8b15ab0',
        size: 229684649,
      ),
    ],
  );

  /// The big OPUS-MT from East Slavic (Russian here) to English; see
  /// [opusMtBigEnRu].
  static const opusMtBigRuEn = ModelSpec(
    id: 'opus-mt-tc-big-ru-en',
    displayName: 'OPUS-MT big translator, Russian to English',
    purpose: 'Offline translation from Russian to English (high quality)',
    license: 'CC-BY-4.0',
    homepage: 'https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-zle-en',
    memoryMb: 600,
    files: [
      ModelFile(
        name: 'source.spm',
        url: 'https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-zle-en/resolve/main/source.spm',
        sha256: 'a982dbb9362861151e36b0db1595b324cd1ce09acf46ce1f4d6d624e11c5807f',
        size: 1016851,
      ),
      ModelFile(
        name: 'vocab.json',
        url: 'https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-zle-en/resolve/main/vocab.json',
        sha256: '92148daf001ba378588442dfcdc7c4529210f2f28635ebc092faecf508190680',
        size: 2492486,
      ),
      ModelFile(
        name: 'encoder_model_quantized.onnx',
        url:
            'https://github.com/m8x3a2/comic-translate-screen/releases/download/models-v1/'
            'opus-mt-tc-big-zle-en_encoder_int8.onnx',
        sha256: 'b0f3cdc989b604e97cfd275b3effb3bca82aac871ae65b5726657c84b350edd8',
        size: 139766933,
      ),
      ModelFile(
        name: 'decoder_model_merged_quantized.onnx',
        url:
            'https://github.com/m8x3a2/comic-translate-screen/releases/download/models-v1/'
            'opus-mt-tc-big-zle-en_decoder_merged_int8.onnx',
        sha256: '2ca160883ae5c5b854c4b2c16f624f92cf77cd71d7eb082f86472c51fcc69d02',
        size: 228532727,
      ),
    ],
  );

  static const waifu2xCunet = ModelSpec(
    id: 'waifu2x-cunet-art-2x',
    displayName: 'waifu2x CUNet art ×2',
    purpose: 'Preparing small text for reading (fast)',
    license: 'MIT',
    homepage: 'https://github.com/nagadomi/nunif',
    memoryMb: 120,
    files: [
      ModelFile(
        name: 'waifu2x_cunet_art_scale2x.onnx',
        url: 'https://huggingface.co/deepghs/waifu2x_onnx/resolve/main/20230131/onnx_models/cunet/art/scale2x.onnx',
        sha256: '7a46ddc1e69aae260d73e8261493350d7a9c8f403666eb671dc929341df50830',
        size: 5178789,
      ),
    ],
  );

  static const waifu2xSwin = ModelSpec(
    id: 'waifu2x-swin-art-2x',
    displayName: 'waifu2x Swin-UNet art ×2',
    purpose: 'Preparing small text for reading (balanced)',
    license: 'MIT',
    homepage: 'https://github.com/nagadomi/nunif',
    memoryMb: 200,
    files: [
      ModelFile(
        name: 'waifu2x_swin_unet_art_scale2x.onnx',
        url: 'https://huggingface.co/deepghs/waifu2x_onnx/resolve/main/20230131/onnx_models/swin_unet/art/scale2x.onnx',
        sha256: 'dd38a3363a3d241a1e5d5fae9dcdb78de45f06c63508e26d460f9e4b66800ec7',
        size: 16827545,
      ),
    ],
  );

  /// Converted to ONNX by this project from the author's `.pth` (published
  /// only as PyTorch weights); the file is in this project's GitHub
  /// releases under the model's own licence.
  static const fatalityComix = ModelSpec(
    id: 'fatality-comix-4x',
    displayName: 'Fatality Comix ×4 (by Twittman)',
    purpose: 'Preparing small text for reading (best, slow)',
    license: 'CC-BY-NC-SA-4.0',
    homepage: 'https://openmodeldb.info/models/4x-Fatality-Comix',
    memoryMb: 380,
    files: [
      ModelFile(
        name: 'fatality_comix_4x.onnx',
        url: 'https://github.com/m8x3a2/comic-translate-screen/releases/download/models-v1/fatality_comix_4x.onnx',
        sha256: '5d35447a04a6d1694a75c3951afa050c754ea3d721b298d0be32937187c9799f',
        size: 67132606,
      ),
    ],
  );

  static const paddleOcrVl = ModelSpec(
    id: 'paddleocr-vl-1.8',
    displayName: 'PaddleOCR-VL 1.8 (vision-language reader)',
    purpose: 'Recognition levels High and Ultra: rereads English, Japanese, Korean and Chinese text blocks',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/PaddlePaddle/PaddleOCR-VL-1.8-GGUF',
    // Estimated from 1.6, whose BF16 files have almost the same size.
    memoryMb: 1700,
    files: [
      ModelFile(
        name: 'PaddleOCR-VL-1.8-GGUF.gguf',
        url:
            'https://huggingface.co/PaddlePaddle/PaddleOCR-VL-1.8-GGUF/resolve/160d75aebaf1c56c6bd3b8b195e14d2a2b9b52a2/'
            'PaddleOCR-VL-1.8-GGUF.gguf',
        sha256: '01583c92c074f87c87b6b79f40097848fdc79c752eb312dd77dfed4af61414ac',
        size: 935768736,
      ),
      ModelFile(
        name: 'PaddleOCR-VL-1.8-GGUF-mmproj.gguf',
        url:
            'https://huggingface.co/PaddlePaddle/PaddleOCR-VL-1.8-GGUF/resolve/160d75aebaf1c56c6bd3b8b195e14d2a2b9b52a2/'
            'PaddleOCR-VL-1.8-GGUF-mmproj.gguf',
        sha256: '7562bdda11508e21e988791409a01b2e65a7e7dd97d8ecd5baec475ec76ab567',
        size: 881770560,
      ),
    ],
  );

  /// Older files remain in the catalog so they can be managed after upgrading.
  static const paddleOcrVl16 = ModelSpec(
    id: 'paddleocr-vl-1.6',
    displayName: 'PaddleOCR-VL 1.6',
    purpose: 'Previous slow reader, replaced by PaddleOCR-VL 1.8',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/PaddlePaddle/PaddleOCR-VL-1.6-GGUF',
    memoryMb: 1700,
    files: [
      ModelFile(
        name: 'PaddleOCR-VL-1.6-GGUF.gguf',
        url:
            'https://huggingface.co/PaddlePaddle/PaddleOCR-VL-1.6-GGUF/resolve/511b09642bb324401f15f97cc23bc67e8f0a291d/'
            'PaddleOCR-VL-1.6-GGUF.gguf',
        sha256: 'f3ae46ec885050acf4b3d31944431e1fd90d50664fb09126af4a3c050ba14ee8',
        size: 935769056,
      ),
      ModelFile(
        name: 'PaddleOCR-VL-1.6-GGUF-mmproj.gguf',
        url:
            'https://huggingface.co/PaddlePaddle/PaddleOCR-VL-1.6-GGUF/resolve/511b09642bb324401f15f97cc23bc67e8f0a291d/'
            'PaddleOCR-VL-1.6-GGUF-mmproj.gguf',
        sha256: '204d757d7610d9b3faab10d506d69e5b244e32bf765e2bab2d0167e65e0a058a',
        size: 881770560,
      ),
    ],
  );

  /// The offline dictionary, English to Russian: one SQLite file built by
  /// this project from Wiktionary (`tools/dictionary/build_dictionary.py`),
  /// in this project's GitHub releases. Read by `OfflineDictionary`.
  static const dictEnRu = ModelSpec(
    id: 'dict-en-ru',
    displayName: 'Dictionary, English to Russian (Wiktionary)',
    purpose: 'Offline dictionary: Russian words, meanings and examples for English words and phrases',
    license: 'CC-BY-SA-4.0',
    homepage: 'https://kaikki.org/',
    files: [
      ModelFile(
        name: dictionaryFile,
        url: 'https://github.com/m8x3a2/comic-translate-screen/releases/download/models-v1/dict-en-ru-wiktionary-1.sqlite',
        sha256: '882bc4e5108f599f996e80c836080f5ece7eec19bcb848c40c88a685ca2336e5',
        size: 209948672,
      ),
    ],
  );

  /// The offline translator "Medium": Index-Translate-2B (bilibili, on
  /// Qwen3.5), 4-bit GGUF for llama.cpp; 150 languages, follows
  /// instructions (glossary, notes). Memory measured in the app (cts,
  /// 2026-11-20 night: peak 2042 MB translating a page).
  static const indexTranslate2b = ModelSpec(
    id: 'index-translate-2b-q4',
    displayName: 'Index-Translate-2B offline translator (Q4_K_M)',
    purpose: 'Offline translation, level Medium',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/IndexTeam/Index-Translate-2B',
    memoryMb: 2000,
    files: [
      ModelFile(
        name: 'Index-Translate-2B.Q4_K_M.gguf',
        url: 'https://huggingface.co/IndexTeam/Index-Translate-2B-GGUF/resolve/main/Index-Translate-2B.Q4_K_M.gguf',
        sha256: '044b313d29342bd3b2c77cbb64023ca0d209bd9b3247763f9d162767ef2d746a',
        size: 1312164352,
      ),
    ],
  );

  /// The offline translator "High": Index-Translate-9B, 3-bit (Q3_K_M). On
  /// the second computer (2026-11-19) it translated as well as Q4_K_M and
  /// Q6_K, so the smallest of them is taken. Memory: the file + ~0.4 GB (the
  /// app on the 8 GB laptop peaked at 4.2 GB, the file partly paged in).
  static const indexTranslate9b = ModelSpec(
    id: 'index-translate-9b-q3',
    displayName: 'Index-Translate-9B offline translator (Q3_K_M)',
    purpose: 'Offline translation, level High',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/IndexTeam/Index-Translate-9B',
    memoryMb: 4900,
    files: [
      ModelFile(
        name: 'Index-Translate-9B.Q3_K_M.gguf',
        url: 'https://huggingface.co/IndexTeam/Index-Translate-9B-GGUF/resolve/main/Index-Translate-9B.Q3_K_M.gguf',
        sha256: '7144b4aeb76febd2d6295bbade0f8fa5eb047bb20c11f94bc03ad5fa9a5071c0',
        size: 4737609152,
      ),
    ],
  );

  /// "Without softening (18+)" at Medium: Qwen3.5-2B with the refusals
  /// taken out ("abliterated", huihui-ai; GGUF by mradermacher), Q6_K (about
  /// 1.5 GB, the owner's choice of size). Index-Translate and the plain Qwen
  /// soften swearing and rough scenes ("fucked" → "конец"); this one keeps
  /// them (the owner's wish, 2026-12-07). The same family as Index-Translate.
  static const uncensoredMedium = ModelSpec(
    id: 'huihui-qwen3.5-2b-abliterated-q6',
    displayName: 'Huihui-Qwen3.5-2B-abliterated (Q6_K), offline translation without softening',
    purpose: 'Offline translation without softening (18+), level Medium',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/huihui-ai/Huihui-Qwen3.5-2B-abliterated',
    memoryMb: 2200,
    files: [
      ModelFile(
        name: 'Huihui-Qwen3.5-2B-abliterated.Q6_K.gguf',
        url:
            'https://huggingface.co/mradermacher/Huihui-Qwen3.5-2B-abliterated-GGUF/resolve/main/'
            'Huihui-Qwen3.5-2B-abliterated.Q6_K.gguf',
        sha256: '7774b240ec1e14990baa58ca844019778d130953b6db8c905b6b230961e3d96c',
        size: 1556391360,
      ),
    ],
  );

  /// "Without softening (18+)" at High: Qwen3.5-9B abliterated, Q4_K_M
  /// (about 5.5 GB, the owner's choice of size).
  static const uncensoredHigh = ModelSpec(
    id: 'huihui-qwen3.5-9b-abliterated-q4',
    displayName: 'Huihui-Qwen3.5-9B-abliterated (Q4_K_M), offline translation without softening',
    purpose: 'Offline translation without softening (18+), level High',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/huihui-ai/Huihui-Qwen3.5-9B-abliterated',
    memoryMb: 5900,
    files: [
      ModelFile(
        name: 'Huihui-Qwen3.5-9B-abliterated.Q4_K_M.gguf',
        url:
            'https://huggingface.co/mradermacher/Huihui-Qwen3.5-9B-abliterated-GGUF/resolve/main/'
            'Huihui-Qwen3.5-9B-abliterated.Q4_K_M.gguf',
        sha256: 'ea1858ef4dc4b648b8dbb44612962a0333e945060dd0545ac0f28d7c4416e4b3',
        size: 5627045248,
      ),
    ],
  );

  /// The offline translator "Ultra": Index-Translate-35B-A3B (preview), a
  /// mixture of experts: 35 billion parameters, about 3 billion work on each
  /// word, so on a processor alone it is as fast as the 9B (≈3 s a bubble on
  /// 6 cores) and translates best of all. The whole file stays in memory:
  /// for computers with 32 GB and more.
  static const indexTranslate35b = ModelSpec(
    id: 'index-translate-35b-a3b-q4',
    displayName: 'Index-Translate-35B-A3B offline translator (Q4_K_M)',
    purpose: 'Offline translation, level Ultra',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/IndexTeam/Index-Translate-35B-A3B-preview',
    memoryMb: 22500,
    files: [
      ModelFile(
        name: 'Index-Translate-35B-A3B-preview.Q4_K_M.gguf',
        url: 'https://huggingface.co/IndexTeam/Index-Translate-35B-A3B-preview-GGUF/resolve/main/Index-Translate-35B-A3B-preview.Q4_K_M.gguf',
        sha256: '7d803928b68110b64880206f79ccd18e209d11091a21c689ca9e369687cb93f6',
        size: 21713462400,
      ),
    ],
  );

  static const indexVision9b = ModelSpec(
    id: 'index-translate-9b-mmproj',
    displayName: 'Index-Translate-9B (vision)',
    purpose: 'Image encoder for High recognition',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/IndexTeam/Index-Translate-9B-GGUF',
    memoryMb: 1300,
    files: [
      ModelFile(
        name: 'Index-Translate-9B.mmproj-Q8_0.gguf',
        url:
            'https://huggingface.co/IndexTeam/Index-Translate-9B-GGUF/resolve/main/'
            'Index-Translate-9B.mmproj-Q8_0.gguf',
        sha256: '0c654bbb219cea5dbb80656ec506e308c82b06aac7287f7636b9b6d06a44b957',
        size: 620690272,
      ),
    ],
  );

  static const indexVision35b = ModelSpec(
    id: 'index-translate-35b-a3b-mmproj',
    displayName: 'Index-Translate-35B-A3B (vision)',
    purpose: 'Image encoder for Ultra recognition',
    license: 'Apache-2.0',
    homepage: 'https://huggingface.co/IndexTeam/Index-Translate-35B-A3B-preview-GGUF',
    memoryMb: 1300,
    files: [
      ModelFile(
        name: 'Index-Translate-35B-A3B-preview.mmproj-Q8_0.gguf',
        url:
            'https://huggingface.co/IndexTeam/Index-Translate-35B-A3B-preview-GGUF/resolve/main/'
            'Index-Translate-35B-A3B-preview.mmproj-Q8_0.gguf',
        sha256: 'b476ad3bd07dd13a1064de4d0af68fdb7faeec826fc233084b50b207e97c3c0a',
        size: 610655072,
      ),
    ],
  );

  /// The file name of every dictionary model.
  static const dictionaryFile = 'dictionary.sqlite';

  static const all = [
    rtdetrV2,
    ppocrDet,
    waifu2xCunet,
    waifu2xSwin,
    fatalityComix,
    opusMtBigEnRu,
    opusMtBigRuEn,
    indexTranslate2b,
    indexTranslate9b,
    indexTranslate35b,
    indexVision9b,
    indexVision35b,
    uncensoredMedium,
    uncensoredHigh,
    dictEnRu,
    ppocrRecEn,
    ppocrRecLatin,
    ppocrRecEslav,
    ppocrRecCyrillic,
    ppocrRecKorean,
    ppocrRecChinese,
    mangaOcr,
    aot,
    lamaManga,
    comicTextDetector,
    osdScript,
    paddleOcrVl,
    paddleOcrVl16,
  ];

  static ModelSpec? byId(String id) {
    for (final m in all) {
      if (m.id == id) return m;
    }
    return null;
  }
}

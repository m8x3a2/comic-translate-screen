/// Pinned llama.cpp binaries fetched by `hook/build.dart`.
///
/// Windows uses the official CPU build: ggml picks the backend of the
/// processor at run time (`ggml-cpu-<generation>.dll`), so every variant is
/// bundled.
///
/// To upgrade: change the version and SHA-256 here, replace the headers in
/// `third_party/llama.cpp/include` with those of the same release, run
/// `dart run tool/ffigen.dart` and check `lib/src/bindings/mtmd.dart`
/// against `mtmd.h`.
abstract final class LlamaNativeRelease {
  static const version = 'b12527';

  static const windowsZipUrl =
      'https://github.com/ggml-org/llama.cpp/releases/download/$version/llama-$version-bin-win-cpu-x64.zip';

  static const windowsZipSha256 = '815758c855b6f561104a3d9e17ae599ba830065ff7807a0e1ce1f9656c4601b0';

  /// Libraries the vision reader needs (the processor backends are found by
  /// [isCpuBackend]).
  static const windowsLibraries = ['llama.dll', 'mtmd.dll', 'ggml.dll', 'ggml-base.dll', 'libomp.dll'];

  static bool isCpuBackend(String fileName) => fileName.startsWith('ggml-cpu-') && fileName.endsWith('.dll');

  /// The official Android build (arm64): the same libraries as `lib*.so`,
  /// no OpenMP; the processor backends are one library per generation of
  /// the processor (`libggml-cpu-android_armv8.6_1.so`, …), picked at run
  /// time like on Windows.
  static const androidUrl =
      'https://github.com/ggml-org/llama.cpp/releases/download/$version/llama-$version-bin-android-arm64.tar.gz';

  static const androidSha256 = '5d15ea86230731664732fe657de807b987d4423475bf7dc4890ebb5b0e0e3d79';

  /// `libmtmd.so` (21 MB) reads pictures: the vision reader PaddleOCR-VL of
  /// the levels "High" and "Ultra" (on the phone since 2026-12-09, the
  /// owner's wish; it was left out before).
  static const androidLibraries = ['libllama.so', 'libggml.so', 'libggml-base.so', 'libmtmd.so'];

  static bool isAndroidCpuBackend(String fileName) => fileName.startsWith('libggml-cpu-') && fileName.endsWith('.so');
}

// Bubbles filled flat must not lose the letters by their edge (the owner's
// phone, 2026-12-09: bits of "F" and "a" were left in the bubble "Fantastic!
// Incredible!" of Pepper&Carrot E06P05). Those letters fell outside the
// bubble's interior, so they were neither filled nor left to the network.
// Needs the detector and the letters model; skipped otherwise.

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

final repoRoot = p.normalize(p.join(Directory.current.path, '..', '..'));

void main() {
  final models = AppPaths.resolve().models.path;
  final detector = p.join(models, 'rtdetr-v2-int8', 'detector-v4-s_int8.onnx');
  final masker = p.join(models, 'comic-text-detector', 'comic-text-detector.onnx');
  final ready = File(detector).existsSync() && File(masker).existsSync();

  test(
    'no letter of a flat-filled bubble is left uncleaned',
    () async {
      final det = RtDetrV2Detector.open(detector);
      final ctd = ComicTextDetector.open(masker);
      addTearDown(() async {
        await det.dispose();
        await ctd.dispose();
      });
      final image = await ImageCodec.readFile(p.join(repoRoot, 'test_data', 'pages', 'peppercarrot', 'en_E06P05.jpg'));
      final context = PluginContext(log: EventLog.silent());
      final blocks = [for (final b in await det.detect(image, context)) b..text = 'x'];
      final mask = generateMask(image, blocks, letters: await ctd.letters(image, context));
      final (cleaned, residual, filled) = applyFastBubbleCleanup(image, mask, blocks);
      expect(filled, greaterThan(0));
      var lost = 0;
      for (var i = 0; i < mask.data.length; i++) {
        if (!isNetworkMaskValue(mask.data[i]) || residual.data[i] != 0) continue;
        final px = image.data.sublist(i * 3, i * 3 + 3);
        final kept =
            cleaned.data[i * 3] == px[0] && cleaned.data[i * 3 + 1] == px[1] && cleaned.data[i * 3 + 2] == px[2];
        // Ink left as it was: neither filled nor for the network.
        if (kept && px[0] + px[1] + px[2] < 3 * 140) lost++;
      }
      expect(lost, 0, reason: 'was 108 dark pixels before the fix');
    },
    timeout: const Timeout(Duration(minutes: 3)),
    skip: ready ? false : 'models not downloaded',
  );
}

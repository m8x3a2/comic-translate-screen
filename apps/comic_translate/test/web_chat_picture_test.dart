// "Check with a picture": the picture of the code is a PNG the site can read.

import 'package:comic_translate/ui/settings/web_chat_panel.dart' show codePicture;
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the code drawn black on white, as a PNG', (tester) async {
    final png = (await tester.runAsync(() => codePicture('CTS 1234')))!;
    expect(png.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    final image = ImageCodec.decode(png);
    expect(image.width, 520);
    expect(image.height, 180);
    // Some pixels dark (the letters), the corner white.
    var dark = 0;
    for (var i = 0; i < image.data.length; i += 3) {
      if (image.data[i] < 64) dark++;
    }
    expect(dark, greaterThan(500));
    expect(image.data.sublist(0, 3), [255, 255, 255]);
  });
}

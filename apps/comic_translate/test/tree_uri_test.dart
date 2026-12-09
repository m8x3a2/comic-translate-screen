// A folder the Android picker gives, as a path the data can live in.

import 'package:comic_translate/services/models_move.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const shared = '/storage/emulated/0';
  String? path(String uri) => treeUriToPath(uri, shared: shared);

  test('the phone\'s storage, a memory card, a raw path; nothing of a cloud', () {
    expect(
      path('content://com.android.externalstorage.documents/tree/primary%3Acomic_translate_screen'),
      '/storage/emulated/0/comic_translate_screen',
    );
    expect(
      path('content://com.android.externalstorage.documents/tree/primary%3AComics%2FManga'),
      '/storage/emulated/0/Comics/Manga',
    );
    expect(path('content://com.android.externalstorage.documents/tree/primary%3A'), shared);
    expect(
      path('content://com.android.externalstorage.documents/tree/1A2B-3C4D%3AComics'),
      '/storage/1A2B-3C4D/Comics',
    );
    expect(
      path('content://com.android.providers.downloads.documents/tree/raw%3A%2Fstorage%2Femulated%2F0%2FDownload%2Fx'),
      '/storage/emulated/0/Download/x',
    );
    expect(path('content://com.android.providers.downloads.documents/tree/downloads'), isNull);
    expect(path('content://com.google.android.apps.docs.storage/tree/acc%3D1%3Bdoc%3D2'), isNull);
    expect(path('file:///storage/emulated/0/x'), isNull);
  });
}

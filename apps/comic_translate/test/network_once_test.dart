// "Allowed once" lasts for the run that asked; "always" is only the
// settings, so taking it away counts at once.

import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/batch.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySettings extends SettingsNotifier {
  @override
  Future<void> change(void Function(AppSettings s) change) async {
    final next = AppSettings.fromJson(state.toJson());
    change(next);
    state = next;
  }
}

/// [networkApproved] as a translator's host asks it.
final _approved = Provider<bool Function(String)>(
  (ref) =>
      (key) => networkApproved(ref, key),
);

void main() {
  const key = 'openrouter@https://openrouter.ai';

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        initialSettingsProvider.overrideWithValue(AppSettings()),
        settingsProvider.overrideWith(_MemorySettings.new),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('"once" holds for its run, its pages included, and ends with it', () {
    final c = container();
    final approved = c.read(_approved);
    expect(approved(key), isFalse);
    final run = NetworkRun(c.read(onceApprovalsProvider))..hold(key);
    expect(approved(key), isTrue, reason: 'the pages of the run');
    run.close();
    expect(approved(key), isFalse, reason: 'the next run asks again');
    run.close();
    expect(approved(key), isFalse);
  });

  test('two runs at once: the permission ends with the last of them', () {
    final c = container();
    final approved = c.read(_approved);
    final a = NetworkRun(c.read(onceApprovalsProvider))..hold(key);
    final b = NetworkRun(c.read(onceApprovalsProvider))..hold(key);
    a.close();
    expect(approved(key), isTrue);
    b.close();
    expect(approved(key), isFalse);
  });

  test('"always" is only the settings: taken away there, the next sending is refused', () async {
    final c = container();
    final approved = c.read(_approved);
    await c.read(settingsProvider.notifier).change((s) => s.approvedNetworkPlugins.add(key));
    expect(approved(key), isTrue);
    await c.read(settingsProvider.notifier).change((s) => s.approvedNetworkPlugins.remove(key));
    expect(approved(key), isFalse, reason: 'nothing of it was kept in memory');
  });
}

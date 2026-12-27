import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vision_assist/device/store.dart';

void main() {
  test('settings and tablet times are kept, and removing a dose also removes its marks', () async {
    final store = await SqliteStore.open(inMemoryDatabasePath);
    await store.saveSetting('lang', 'ta');
    await store.saveSetting('lang', 'ml');
    expect(await store.settings(), {'lang': 'ml'});

    final night = await store.addDose('Dolo 650', 1200);
    final morning = await store.addDose('Dolo 650', 480);
    expect([for (final d in await store.doses()) d.minutes], [480, 1200]);

    await store.setTaken(night.id, '2026-12-25', taken: true);
    await store.setTaken(night.id, '2026-12-25', taken: true); // twice does no harm
    await store.setTaken(morning.id, '2026-12-25', taken: true);
    await store.setTaken(morning.id, '2026-12-25', taken: false);
    expect(await store.takenOn('2026-12-25'), {night.id});
    expect(await store.takenOn('2026-12-26'), isEmpty);

    await store.removeDose(night.id);
    expect([for (final d in await store.doses()) d.id], [morning.id]);
    expect(await store.takenOn('2026-12-25'), isEmpty);
  });
}

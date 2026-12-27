import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../tablets/dose.dart';

/// Keeps the settings and tablet times on the device. Nothing is sent anywhere.
abstract class Store {
  Future<Map<String, String>> settings();
  Future<void> saveSetting(String name, String value);
  Future<List<Dose>> doses();
  Future<Dose> addDose(String name, int minutes);
  Future<void> removeDose(int id);

  /// The doses marked as taken on [day], written as 2026-12-25.
  Future<Set<int>> takenOn(String day);
  Future<void> setTaken(int doseId, String day, {required bool taken});
}

class SqliteStore implements Store {
  SqliteStore._(this._db);

  final Database _db;

  /// The app brings its own SQLite, so the same code works on Android, iPhone and Windows.
  /// Tests give another [path].
  static Future<SqliteStore> open([String? path]) async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(
      path ?? join((await getApplicationSupportDirectory()).path, 'vision_assist.db'),
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute('CREATE TABLE setting (name TEXT PRIMARY KEY, value TEXT NOT NULL)');
          await db.execute(
              'CREATE TABLE dose (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, minutes INTEGER NOT NULL)');
          await db
              .execute('CREATE TABLE taken (dose_id INTEGER NOT NULL, day TEXT NOT NULL, PRIMARY KEY (dose_id, day))');
        },
      ),
    );
    return SqliteStore._(db);
  }

  @override
  Future<Map<String, String>> settings() async =>
      {for (final row in await _db.query('setting')) row['name']! as String: row['value']! as String};

  @override
  Future<void> saveSetting(String name, String value) =>
      _db.insert('setting', {'name': name, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);

  @override
  Future<List<Dose>> doses() async => [
        for (final row in await _db.query('dose', orderBy: 'minutes, name'))
          Dose(id: row['id']! as int, name: row['name']! as String, minutes: row['minutes']! as int),
      ];

  @override
  Future<Dose> addDose(String name, int minutes) async =>
      Dose(id: await _db.insert('dose', {'name': name, 'minutes': minutes}), name: name, minutes: minutes);

  @override
  Future<void> removeDose(int id) => _db.transaction((t) async {
        await t.delete('taken', where: 'dose_id = ?', whereArgs: [id]);
        await t.delete('dose', where: 'id = ?', whereArgs: [id]);
      });

  @override
  Future<Set<int>> takenOn(String day) async =>
      {for (final row in await _db.query('taken', where: 'day = ?', whereArgs: [day])) row['dose_id']! as int};

  @override
  Future<void> setTaken(int doseId, String day, {required bool taken}) async {
    if (taken) {
      await _db.insert('taken', {'dose_id': doseId, 'day': day}, conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await _db.delete('taken', where: 'dose_id = ? AND day = ?', whereArgs: [doseId, day]);
    }
  }
}

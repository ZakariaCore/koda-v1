import 'package:sqflite/sqflite.dart';
import '../../types/profile.dart';

// Sentinel value to distinguish "not passed" from null for optional parameters
const Object _notPassed = Object();

Future<List<Profile>> getAllProfiles(Database db) async {
  final result = await db.rawQuery('SELECT * FROM profiles ORDER BY name ASC;');
  return result.map((map) => Profile.fromMap(map)).toList();
}

Future<Profile?> getActiveProfile(Database db) async {
  final result = await db.rawQuery('SELECT * FROM profiles WHERE is_active = 1 LIMIT 1;');
  return result.isNotEmpty ? Profile.fromMap(result.first) : null;
}

Future<Profile?> getProfileByPin(Database db, String pin, int id) async {
  final result = await db.rawQuery('SELECT * FROM profiles WHERE pin = ? AND id = ?;', [pin, id]);
  return result.isNotEmpty ? Profile.fromMap(result.first) : null;
}

Future<int> addProfile(
  Database db, {
  required String name,
  required String type, // Should be 'cashier' or 'warehouse'
  required String pin,
  int? isActive,
}) async {
  final result = await db.rawInsert(
    'INSERT INTO profiles (name, type, pin, is_active) VALUES (?, ?, ?, ?);',
    [name, type, pin, isActive ?? 0],
  );
  return result;
}

Future<void> setActiveProfile(Database db, int id) async {
  await db.rawUpdate('UPDATE profiles SET is_active = 0;');
  await db.rawUpdate('UPDATE profiles SET is_active = 1 WHERE id = ?;', [id]);
}

Future<void> updateProfile(
  Database db,
  int id, {
  Object? name = _notPassed,
  Object? type = _notPassed,
  Object? pin = _notPassed,
  Object? isActive = _notPassed,
}) async {
  final List<String> fields = [];
  final List<dynamic> values = [];

  if (name != _notPassed) {
    fields.add('name = ?');
    values.add(name is String ? name : null);
  }
  if (type != _notPassed) {
    fields.add('type = ?');
    values.add(type is String ? type : null);
  }
  if (pin != _notPassed) {
    fields.add('pin = ?');
    values.add(pin is String ? pin : null);
  }
  if (isActive != _notPassed) {
    fields.add('is_active = ?');
    values.add(isActive is int ? isActive : null);
  }

  values.add(id);

  final query = 'UPDATE profiles SET ${fields.join(', ')} WHERE id = ?;';
  await db.rawUpdate(query, values);
}

Future<void> deleteProfile(Database db, int id) async {
  await db.rawDelete('DELETE FROM profiles WHERE id = ?;', [id]);
}

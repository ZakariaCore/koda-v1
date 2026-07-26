import 'package:shared_preferences/shared_preferences.dart';

// Allowed values: 'daily' | 'weekly' | 'biweekly' | 'monthly'
typedef BackupFrequency = String;

const String _backupFrequencyKey = 'backup_frequency';
const String _lastBackupDateKey = 'last_backup_date';

Future<BackupFrequency> getBackupFrequency() async {
  final prefs = await SharedPreferences.getInstance();
  final stored = prefs.getString(_backupFrequencyKey);
  if (stored == null) {
    return 'weekly';
  }
  return stored;
}

Future<void> setBackupFrequency(BackupFrequency freq) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_backupFrequencyKey, freq);
}

Future<String?> getLastBackupDate() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(_lastBackupDateKey);
}

Future<void> setLastBackupDate(String isoDateString) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_lastBackupDateKey, isoDateString);
}

Future<bool> isBackupDue() async {
  final lastBackup = await getLastBackupDate();
  if (lastBackup == null) {
    return true;
  }

  final lastBackupDate = DateTime.parse(lastBackup);
  final now = DateTime.now();
  final frequency = await getBackupFrequency();

  int daysRequired;
  switch (frequency) {
    case 'daily':
      daysRequired = 1;
      break;
    case 'weekly':
      daysRequired = 7;
      break;
    case 'biweekly':
      daysRequired = 14;
      break;
    case 'monthly':
      daysRequired = 30;
      break;
    default:
      daysRequired = 7;
  }

  final daysSinceLastBackup = (now.millisecondsSinceEpoch - lastBackupDate.millisecondsSinceEpoch) / (1000 * 60 * 60 * 24);
  return daysSinceLastBackup >= daysRequired;
}

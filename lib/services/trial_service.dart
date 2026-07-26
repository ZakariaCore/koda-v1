import 'package:shared_preferences/shared_preferences.dart';

class TrialStatus {
  final bool hasStarted;
  final int daysRemaining;
  final bool isExpired;

  TrialStatus({
    required this.hasStarted,
    required this.daysRemaining,
    required this.isExpired,
  });
}

const String _trialStartDateKey = 'trial_start_date';

Future<void> startTrial() async {
  final prefs = await SharedPreferences.getInstance();
  final existingStartDate = prefs.getString(_trialStartDateKey);
  if (existingStartDate == null) {
    await prefs.setString(_trialStartDateKey, DateTime.now().toIso8601String());
  }
}

Future<TrialStatus> getTrialStatus() async {
  final prefs = await SharedPreferences.getInstance();
  final trialStartDate = prefs.getString(_trialStartDateKey);

  if (trialStartDate == null) {
    return TrialStatus(
      hasStarted: false,
      daysRemaining: 7,
      isExpired: false,
    );
  }

  final startDate = DateTime.parse(trialStartDate);
  final now = DateTime.now();

  const millisecondsPerDay = 1000 * 60 * 60 * 24;
  final timeDiff = now.millisecondsSinceEpoch - startDate.millisecondsSinceEpoch;
  final daysPassed = timeDiff ~/ millisecondsPerDay;

  final daysRemaining = (7 - daysPassed).clamp(0, 7);
  final isExpired = daysPassed >= 7;

  return TrialStatus(
    hasStarted: true,
    daysRemaining: daysRemaining,
    isExpired: isExpired,
  );
}

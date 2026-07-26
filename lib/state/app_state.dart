import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../db/database.dart';
import '../db/queries/profiles.dart';
import '../types/profile.dart';
import '../services/supabase_client.dart';
import '../services/google_drive_service.dart';
import '../services/backup_settings_service.dart';

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  Profile? _activeProfile;
  dynamic _supabaseSession;
  bool _isLoggingOut = false;
  bool _isBackingUp = false;
  bool _dbReady = false;
  bool _trialExpired = false;

  Profile? get activeProfile => _activeProfile;
  dynamic get supabaseSession => _supabaseSession;
  bool get isLoggingOut => _isLoggingOut;
  bool get isBackingUp => _isBackingUp;
  bool get dbReady => _dbReady;
  bool get trialExpired => _trialExpired;

  void updateTrialExpired(bool value) {
    _trialExpired = value;
    notifyListeners();
  }

  AppState() {
    loadInitialData();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _dbReady && _supabaseSession != null) {
      runBackgroundBackupIfDue();
    }
  }

  Future<void> refreshProfile() async {
    final db = await initDatabase();
    _activeProfile = await getActiveProfile(db);
    notifyListeners();
  }

  Future<void> loadInitialData() async {
    try {
      final db = await initDatabase();
      _activeProfile = await getActiveProfile(db);

      await initializeSupabase();
      final session = supabase.auth.currentSession;
      _supabaseSession = session;

      if (session?.providerToken != null) {
        await runBackgroundBackupIfDue();
      }
    } catch (e) {
      debugPrint('loadInitialData error: $e');
    } finally {
      _dbReady = true;
      notifyListeners();
    }
  }

  Future<void> runBackgroundBackupIfDue() async {
    if (_supabaseSession?.providerToken == null || _isBackingUp) return;

    final due = await isBackupDue();
    if (due) {
      _isBackingUp = true;
      notifyListeners();

      try {
        final result = await uploadToDrive(_supabaseSession.providerToken);
        if (result['success'] as bool) {
          await setLastBackupDate(DateTime.now().toIso8601String());
        }
      } catch (e) {
        debugPrint('Auto backup error: $e');
      } finally {
        _isBackingUp = false;
        notifyListeners();
      }
    }
  }

  Future<void> handleLogout() async {
    _isLoggingOut = true;
    notifyListeners();

    if (_supabaseSession?.providerToken != null) {
      await uploadToDrive(_supabaseSession.providerToken);
    }

    await supabase.auth.signOut();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('google_session');

    final db = await initDatabase();
    await db.rawUpdate('UPDATE profiles SET is_active = 0;');

    await refreshProfile();

    _supabaseSession = null;
    _isLoggingOut = false;
    notifyListeners();
  }
}

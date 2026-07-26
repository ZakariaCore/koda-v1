import '../db/database.dart';
import '../db/queries/profiles.dart';
import '../state/app_state.dart';
import '../types/profile.dart';

class ProfileHook {
  final AppState appState;

  ProfileHook(this.appState);

  Profile? get activeProfile => appState.activeProfile;

  Future<bool> login(String pin, int profileId) async {
    final db = await initDatabase();
    final profile = await getProfileByPin(db, pin, profileId);
    if (profile != null) {
      await setActiveProfile(db, profile.id);
      await appState.refreshProfile();
      return true;
    }
    return false;
  }

  Future<void> logout() async {
    final db = await initDatabase();
    if (appState.activeProfile?.id != null) {
      await updateProfile(db, appState.activeProfile!.id, isActive: 0);
    }
    await appState.refreshProfile();
  }

  Future<void> refreshProfile() async {
    await appState.refreshProfile();
  }
}

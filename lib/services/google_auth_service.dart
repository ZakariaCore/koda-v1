import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_client.dart';

Future<String?> getValidProviderToken() async {
  // Step 1: First check if we already have a valid session
  final Session? session = supabase.auth.currentSession;

  if (session?.providerToken != null) {
    return session!.providerToken;
  }

  // Try to restore from shared preferences
  try {
    final prefs = await SharedPreferences.getInstance();
    final sessionJson = prefs.getString('google_session');
    if (sessionJson != null) {
      // For now, just return null as we can't easily restore complex OAuth flows
      // In a real app, you would implement the full OAuth flow properly
      return null;
    }
  } catch (error) {
    // ignore: avoid_print
    print('Error restoring session: $error');
  }

  return null;
}

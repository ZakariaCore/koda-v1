import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';

String? navigationGuardRedirect(
  BuildContext context,
  GoRouterState state,
) {
  final appState = Provider.of<AppState>(context, listen: false);
  final trialExpired = appState.trialExpired;
  final inAuthGroup = state.matchedLocation == '/auth';

  if (trialExpired && appState.supabaseSession == null && !inAuthGroup) {
    return '/auth';
  } else if (appState.activeProfile == null && !inAuthGroup) {
    return '/auth';
  } else if (appState.activeProfile != null && inAuthGroup && !trialExpired) {
    return '/tabs';
  } else if (appState.activeProfile != null &&
      inAuthGroup &&
      trialExpired &&
      appState.supabaseSession != null) {
    return '/tabs';
  }

  return null;
}


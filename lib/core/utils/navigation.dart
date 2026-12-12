import 'package:material_ui/material_ui.dart';

import '../../services/auth_service.dart';
import '../../screens/auth/login_screen.dart';
import '../../services/station_settings_service.dart';
import '../../services/user_settings_service.dart';
import '../../services/live_tracking_service.dart';

/// Clears the navigation stack and returns to the login screen.
Future<void> logout(BuildContext context) async {
  Object? signOutError;
  try {
    await AuthService.instance.signOut();
  } catch (error) {
    signOutError = error;
  }
  await UserSettingsService.instance.clear();
  StationSettingsService.instance.stop();
  LiveTrackingService.instance.stop();
  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
    MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    (route) => false,
  );
  if (signOutError != null) {
    showToast(context, AuthException.messageFor(signOutError));
  }
}

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

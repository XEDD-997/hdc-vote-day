import 'package:flutter/foundation.dart' show kIsWeb;

/// Build-time settings, passed in by the GitHub build with --dart-define.
/// When the Firebase values are missing the app runs in test mode with the
/// bundled list kept only on the phone.
class AppConfig {
  static const apiKey = String.fromEnvironment('FB_API_KEY');
  static const androidAppId = String.fromEnvironment('FB_APP_ID');
  static const webAppId = String.fromEnvironment('FB_WEB_APP_ID');
  static const senderId = String.fromEnvironment('FB_SENDER_ID');
  static const projectId = String.fromEnvironment('FB_PROJECT_ID');
  static const dbUrl = String.fromEnvironment('FB_DB_URL');

  static const appName = 'Club HDC Vote';
  static const listTitle = String.fromEnvironment(
    'LIST_TITLE',
    defaultValue: 'Club HDC Election 2026',
  );

  /// Android and the iPhone web app are registered separately in Firebase,
  /// so each has its own app ID.
  static String get appId => kIsWeb ? webAppId : androidAppId;

  static String get authDomain => '$projectId.firebaseapp.com';

  static bool get demoMode =>
      apiKey.isEmpty || appId.isEmpty || projectId.isEmpty || dbUrl.isEmpty;
}

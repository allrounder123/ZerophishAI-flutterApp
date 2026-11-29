// abstract final class AppConstants {
//   static const appName = 'ZeroPhish AI';

//   // Override with --dart-define=ZEROPHISH_API_BASE_URL=https://your-backend-url
//   // The default targets a backend running on the same development machine.
//   static const apiBaseUrl = String.fromEnvironment(
//     'ZEROPHISH_API_BASE_URL',
//     defaultValue: 'http://localhost:8000',
//   );
// }

abstract final class AppConstants {
  static const appName = 'ZeroPhish AI';

  static const apiBaseUrl = String.fromEnvironment(
    'ZEROPHISH_API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );
}

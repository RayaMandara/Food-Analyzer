/// Compile-time configuration, injected via `--dart-define`.
///
/// Example:
/// `flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_ANON_KEY=eyJ...`
class AppConstants {
  const AppConstants._();

  static const supabaseUrl = String.fromEnvironment('https://haczqkuhvmlwcocqfabu.supabase.co');
  static const supabaseAnonKey = String.fromEnvironment('sb_publishable_QuO9fxZRTw5jIFvjlFgNIg_RFv3dINk');

}

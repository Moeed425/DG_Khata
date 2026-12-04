/// Ye values GitHub Secrets se build ke waqt aati hain (--dart-define).
/// Code me khud kuch likhne ki zaroorat nahi.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const redirectUrl = 'com.dgkhata.app://login-callback/';
  static const appName = 'DG Khata';
}

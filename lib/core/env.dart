/// Build-time configuration, supplied via `--dart-define-from-file=env.json`.
/// The anon key is public by design; all secrets (Claude, STT, TTS) live in Edge Function secrets.
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static void assertConfigured() {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw StateError(
        'Missing SUPABASE_URL / SUPABASE_ANON_KEY. '
        'Run with: flutter run --dart-define-from-file=env.json',
      );
    }
  }
}

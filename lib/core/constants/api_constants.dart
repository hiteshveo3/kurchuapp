abstract final class ApiConstants {
  static const _defaultSupabaseUrl = 'https://qbgsrhurzxuzliuskxqk.supabase.co';
  static const _defaultSupabasePublishableKey =
      'sb_publishable_NvfDBeEeyskH8lGDd9c1Lg_wK9iTJcZ';

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: _defaultSupabaseUrl,
  );
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: _defaultSupabasePublishableKey,
  );
  static const authRedirectUrl = String.fromEnvironment(
    'AUTH_REDIRECT_URL',
    defaultValue: 'kurchu://auth/callback',
  );
  static const aiEnabled = bool.fromEnvironment(
    'AI_ENABLED',
    defaultValue: false,
  );

  static bool get hasSupabaseConfig =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}

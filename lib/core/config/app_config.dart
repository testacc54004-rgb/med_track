class AppConfig {
  AppConfig._();

  static const String supabaseUrl =
      'https://ujblkjzswsiwjzhmyiyo.supabase.co';

  static const String supabaseAnonKey =
      'sb_publishable_xEZ270_9nPRztihUhf_65A_gGfW0G65';

  // Super Admin credentials
  static const String adminEmail = 'msah5309@gmail.com';
  static const String adminPassword = 'Ayushmanish#1';

  static bool get hasSupabaseCredentials =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
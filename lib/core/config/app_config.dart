/// Application configuration and environment constants
class AppConfig {
  static const String appName = 'CBC Schemes of Work';
  static const String appVersion = '1.0.0';
  static const String adminEmail = String.fromEnvironment(
    'ADMIN_EMAIL',
    defaultValue: 'ruttohkip4@gmail.com',
  );
  static const List<String> adminEmails = [
    'ruttohkip4@gmail.com',
    'kiprutoinbusiness@gmail.com',
    'admin@cbcschemes.app',
  ];
  static const String supportEmail = String.fromEnvironment(
    'SUPPORT_EMAIL',
    defaultValue: 'kiprutoinbusiness@gmail.com',
  );
  static const String whatsappSupportNumber = '254734232994';
  static const String supportPhone = '0734232994';

  // Supabase Configuration
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://wabefclkopuyrxmawqsy.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6IndhYmVmY2xrb3B1eXJ4bWF3cXN5Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTIzNzEwMjgsImV4cCI6MjEwNzk0NzAyOH0.D8D-sHwuVBOUciAHiuJARhOZ_Dji1qWaEdc-tb6IRA0',
  );

  // Backend API URL (for Daraja M-Pesa STK push & payment query functions)
  static const String backendUrl = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: 'https://cbcschemes.co.ke',
  );

  // Public Privacy Policy URL (required for Google Play Store & in-app link)
  static const String privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
    defaultValue: 'https://cbcschemes.co.ke/privacy',
  );

  // Storage Keys (matches web localStorage key cbc:guest-schemes)
  static const String guestSchemesKey = 'cbc:guest-schemes';
  static const String legacyGuestSchemesKey = 'cbc_guest_schemes';
  static const String userThemeKey = 'cbc_theme_mode';
  static const String teacherProfileKey = 'cbc_teacher_profile';
  static const String userAccountKey = 'cbc_user_account';
  static const String userCloudSchemesKey = 'cbc_user_cloud_schemes';

  // Auth Redirect Scheme
  static const String authRedirectUri = 'app.cbcschemes://login-callback';
}

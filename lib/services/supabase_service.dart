import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/config/app_config.dart';
import 'guest_storage_service.dart';

class SupabaseService {
  static SupabaseService? _instance;
  static SupabaseService get instance => _instance ??= SupabaseService._();

  SupabaseService._();

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  SupabaseClient get client => Supabase.instance.client;
  User? get currentUser => _isInitialized ? client.auth.currentUser : null;
  bool get isAuthenticated => currentUser != null;

  /// Initialize Supabase
  Future<void> initialize() async {
    if (AppConfig.supabaseUrl.isEmpty || AppConfig.supabaseAnonKey.isEmpty) {
      debugPrint('Supabase not configured. Operating in local account & curriculum mode.');
      _isInitialized = false;
      return;
    }
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabaseAnonKey,
      );
      _isInitialized = true;
      debugPrint('Supabase initialized successfully');
    } catch (e) {
      debugPrint('Supabase initialization error (will use offline mode): $e');
      _isInitialized = false;
    }
  }

  /// Sign In with Email and Password (for Admins)
  Future<AuthResponse?> signInWithEmail(String email, String password) async {
    if (!_isInitialized) {
      throw Exception('Supabase is not initialized. Please connect to the internet.');
    }

    try {
      final res = await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      return res;
    } catch (e) {
      debugPrint('Error signing in with email: $e');
      rethrow;
    }
  }

  /// Sign Out
  Future<void> signOut() async {
    await GuestStorageService.instance.clearUserAccount();
    if (!_isInitialized) return;
    try {
      await client.auth.signOut();
    } catch (e) {
      debugPrint('Error signing out: $e');
    }
  }

  /// Reset password for email
  Future<void> resetPasswordForEmail(String email) async {
    if (!_isInitialized) {
      throw Exception('Supabase is not initialized. Please connect online.');
    }
    await client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: kIsWeb ? null : AppConfig.authRedirectUri,
    );
  }

  /// Check if current user is an Admin via user_roles table or admin email
  Future<bool> checkIsAdmin() async {
    final user = currentUser;
    if (user != null && _isInitialized) {
      try {
        final adminRole = await client
            .from('user_roles')
            .select('role')
            .eq('user_id', user.id)
            .eq('role', 'admin')
            .maybeSingle();
        final bool isAdmin = adminRole != null;
        if (isAdmin) return true;
      } catch (e) {
        debugPrint('Error checking admin role in user_roles: $e');
      }

      final email = user.email;
      if (email != null) {
        final lowerEmail = email.toLowerCase().trim();
        if (AppConfig.adminEmails.contains(lowerEmail) ||
            lowerEmail == AppConfig.adminEmail.toLowerCase()) {
          return true;
        }
      }
    }

    return false;
  }
}

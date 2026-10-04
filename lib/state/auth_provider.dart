import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/guest_storage_service.dart';
import '../services/supabase_service.dart';

class AuthProvider extends ChangeNotifier {
  final _supabase = SupabaseService.instance;
  final _storage = GuestStorageService.instance;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  User? get user => _supabase.currentUser;

  bool get isAuthenticated => _isAdmin && _supabase.isAuthenticated;
  bool get isGuest => !isAuthenticated;

  String get userEmail {
    if (_isAdmin && user?.email != null && user!.email!.isNotEmpty) {
      return user!.email!;
    }
    return 'Guest Teacher';
  }

  String get userDisplayName {
    if (_isAdmin) {
      final name = user?.userMetadata?['full_name'] as String?;
      if (name != null && name.isNotEmpty) return name;
      return 'Administrator';
    }
    final profile = _storage.getTeacherProfile();
    if (profile['teacher_name'] != null && profile['teacher_name']!.isNotEmpty) {
      return profile['teacher_name']!;
    }
    return 'Teacher';
  }

  bool _isAdmin = false;
  bool get isAdmin => _isAdmin;

  AuthProvider() {
    _initAuthListener();
  }

  void _initAuthListener() {
    if (_supabase.isInitialized) {
      _supabase.client.auth.onAuthStateChange.listen((data) async {
        final AuthChangeEvent event = data.event;
        if (event == AuthChangeEvent.signedIn ||
            event == AuthChangeEvent.userUpdated ||
            event == AuthChangeEvent.tokenRefreshed ||
            event == AuthChangeEvent.initialSession) {
          final isAdm = await _supabase.checkIsAdmin();
          if (!isAdm && _supabase.currentUser != null) {
            // Strictly reject non-admin sessions
            await _supabase.signOut();
            _isAdmin = false;
          } else {
            _isAdmin = isAdm;
          }
        } else if (event == AuthChangeEvent.signedOut) {
          _isAdmin = false;
        }
        notifyListeners();
      });
    }
    checkAdminStatus();
  }

  Future<void> checkAdminStatus() async {
    final isAdm = await _supabase.checkIsAdmin();
    if (!isAdm && _supabase.currentUser != null) {
      await _supabase.signOut();
      _isAdmin = false;
    } else {
      _isAdmin = isAdm;
    }
    notifyListeners();
  }

  /// Sign In with Email and Password (strictly for Administrators)
  Future<bool> signInWithEmail(String email, String password) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      _errorMessage = 'Please enter both email and password';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _supabase.signInWithEmail(trimmedEmail, password);
      final isAdm = await _supabase.checkIsAdmin();
      if (!isAdm) {
        // Immediately disconnect non-admin user
        await _supabase.signOut();
        _isAdmin = false;
        _errorMessage = 'Access Denied: Only administrators are authorized to sign in. Teachers can use the app without an account.';
        return false;
      }
      _isAdmin = true;
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      debugPrint('AuthException during signInWithEmail: ${e.message}');
      return false;
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('socket') || msg.contains('clientexception') || msg.contains('network')) {
        _errorMessage = 'Network error: Please check your internet connection and try again.';
      } else {
        _errorMessage = e.toString().replaceAll('Exception: ', '').replaceAll('AuthException: ', '');
      }
      debugPrint('Sign in error: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Send password reset email
  Future<bool> resetPassword(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty || !trimmed.contains('@')) {
      _errorMessage = 'Please enter a valid email address';
      notifyListeners();
      return false;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _supabase.resetPasswordForEmail(trimmed);
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('socket') || msg.contains('clientexception') || msg.contains('network')) {
        _errorMessage = 'Network error: Please check your internet connection.';
      } else {
        _errorMessage = e.toString().replaceAll('Exception: ', '').replaceAll('AuthException: ', '');
      }
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _isLoading = true;
    notifyListeners();
    try {
      await _supabase.signOut();
      _isAdmin = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}

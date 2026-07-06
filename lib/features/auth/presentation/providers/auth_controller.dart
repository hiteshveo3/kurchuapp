import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    hide AuthState, AuthUser;

import '../../../../app/router/route_guards.dart';
import '../../../../core/services/supabase_service.dart';
import '../../data/auth_repository.dart';
import '../../domain/auth_state.dart';
import '../../domain/auth_user.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

final authControllerProvider = ChangeNotifierProvider<AuthController>((ref) {
  return AuthController(ref.watch(authRepositoryProvider));
});

class AuthController extends ChangeNotifier {
  AuthController(this._repository) {
    _subscribeToSupabaseAuth();
    restoreSession();
  }

  final AuthRepository _repository;
  StreamSubscription<dynamic>? _authSubscription;

  AuthState _state = const AuthState.checking();
  AuthState get state => _state;

  Future<void> restoreSession() async {
    _state = const AuthState.checking();
    notifyListeners();

    final user = await _repository.restoreSession();
    _state = user == null
        ? const AuthState.unauthenticated()
        : AuthState.authenticated(user);
    notifyListeners();
  }

  Future<bool> signInWithEmail({
    required String email,
    required String password,
    required UserRole fallbackRole,
  }) async {
    _state = _state.copyWith(isBusy: true, message: null);
    notifyListeners();

    try {
      final user = await _repository.signInWithEmail(
        email: email,
        password: password,
        fallbackRole: fallbackRole,
      );
      _state = AuthState.authenticated(user);
      notifyListeners();
      return true;
    } on AuthException catch (error) {
      _state = AuthState.unauthenticated(
        message: error.message.isEmpty
            ? 'Email or password is incorrect'
            : error.message,
      );
      notifyListeners();
      return false;
    } catch (_) {
      _state = const AuthState.unauthenticated(
        message: 'Email or password is incorrect',
      );
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required UserRole role,
    String? city,
    String? companyName,
    String? websiteUrl,
    String? serviceInterest,
    String? budgetRange,
    String? projectBrief,
    String? preferredContact,
    String? audienceDescription,
    String? preferredPayoutMethod,
  }) async {
    _state = _state.copyWith(isBusy: true, message: null);
    notifyListeners();

    try {
      final user = await _repository.register(
        name: name,
        email: email,
        password: password,
        phone: phone,
        role: role,
        city: city,
        companyName: companyName,
        websiteUrl: websiteUrl,
        serviceInterest: serviceInterest,
        budgetRange: budgetRange,
        projectBrief: projectBrief,
        preferredContact: preferredContact,
        audienceDescription: audienceDescription,
        preferredPayoutMethod: preferredPayoutMethod,
      );
      _state = AuthState.authenticated(user);
      notifyListeners();
      return true;
    } on AuthException catch (error) {
      _state = AuthState.unauthenticated(
        message: error.message.isEmpty
            ? 'Account could not be created'
            : error.message,
      );
      notifyListeners();
      return false;
    } catch (_) {
      _state = const AuthState.unauthenticated(
        message: 'Account could not be created',
      );
      notifyListeners();
      return false;
    }
  }

  Future<bool> resetPassword(String email) async {
    _state = _state.copyWith(isBusy: true, message: null);
    notifyListeners();

    try {
      await _repository.resetPassword(email);
      _state = const AuthState.unauthenticated(
        message: 'Password reset link sent',
      );
      notifyListeners();
      return true;
    } catch (_) {
      _state = const AuthState.unauthenticated(
        message: 'Password reset could not be sent',
      );
      notifyListeners();
      return false;
    }
  }

  Future<bool> completePasswordRecovery(String password) async {
    _state = _state.copyWith(isBusy: true, message: null);
    notifyListeners();

    try {
      await _repository.updatePassword(password);
      final user = await _repository.currentSessionUser(
        fallbackRole: _state.user?.role ?? UserRole.client,
      );
      _state = user == null
          ? const AuthState.unauthenticated(
              message: 'Password updated. Please log in again.',
            )
          : AuthState.authenticated(
              user,
              message: 'Password updated',
              isPasswordRecovery: false,
            );
      notifyListeners();
      return true;
    } on AuthException catch (error) {
      _state = AuthState.unauthenticated(
        message: error.message.isEmpty
            ? 'Password could not be updated'
            : error.message,
      );
      notifyListeners();
      return false;
    } catch (_) {
      _state = const AuthState.unauthenticated(
        message: 'Password could not be updated',
      );
      notifyListeners();
      return false;
    }
  }

  Future<String?> signInWithGoogle() async {
    return _signInWithOAuth(OAuthProvider.google);
  }

  Future<String?> signInWithApple() async {
    return _signInWithOAuth(OAuthProvider.apple);
  }

  Future<void> signOut() async {
    _state = const AuthState.unauthenticated(isBusy: true);
    notifyListeners();
    try {
      await _repository.signOut();
    } finally {
      _state = const AuthState.unauthenticated();
      notifyListeners();
    }
  }

  Future<void> updateCurrentUser({
    required String name,
    required String email,
    String? phone,
    String? avatarUrl,
  }) async {
    final current = _state.user;
    if (current == null) return;

    final updated = AuthUser(
      id: current.id,
      name: name.trim().isEmpty ? current.name : name.trim(),
      email: email.trim().isEmpty ? current.email : email.trim().toLowerCase(),
      phone: phone?.trim().isEmpty ?? true ? null : phone?.trim(),
      role: current.role,
      avatarUrl: avatarUrl ?? current.avatarUrl,
    );

    await _repository.updateStoredUser(updated);
    _state = AuthState.authenticated(updated, message: 'Profile saved');
    notifyListeners();
  }

  Future<String?> _signInWithOAuth(OAuthProvider provider) async {
    try {
      await _repository.signInWithOAuth(provider);
      return null;
    } catch (_) {
      return 'OAuth will activate after Supabase setup';
    }
  }

  void _subscribeToSupabaseAuth() {
    final client = SupabaseService.client;
    if (client == null) return;

    _authSubscription = client.auth.onAuthStateChange.listen((data) async {
      if (data.event == AuthChangeEvent.signedOut) {
        _state = const AuthState.unauthenticated();
        notifyListeners();
        return;
      }

      if (data.session?.user == null) return;
      final user = await _repository.currentSessionUser(
        fallbackRole: _state.user?.role ?? UserRole.client,
      );
      if (user == null) return;
      final isRecovery = data.event == AuthChangeEvent.passwordRecovery;
      _state = AuthState.authenticated(
        user,
        message: isRecovery
            ? 'Create a new password to finish recovery'
            : _state.message,
        isPasswordRecovery: isRecovery || _state.isPasswordRecovery,
      );
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}

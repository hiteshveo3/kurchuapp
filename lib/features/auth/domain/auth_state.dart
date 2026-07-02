import 'auth_user.dart';

enum AuthStatus { checking, authenticated, unauthenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.message,
    this.isBusy = false,
    this.isPasswordRecovery = false,
  });

  const AuthState.checking()
    : status = AuthStatus.checking,
      user = null,
      message = null,
      isBusy = false,
      isPasswordRecovery = false;

  const AuthState.unauthenticated({this.message, this.isBusy = false})
    : status = AuthStatus.unauthenticated,
      user = null,
      isPasswordRecovery = false;

  const AuthState.authenticated(
    this.user, {
    this.message,
    this.isBusy = false,
    this.isPasswordRecovery = false,
  }) : status = AuthStatus.authenticated;

  final AuthStatus status;
  final AuthUser? user;
  final String? message;
  final bool isBusy;
  final bool isPasswordRecovery;

  bool get isChecking => status == AuthStatus.checking;
  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;

  static const Object _messageNotChanged = Object();

  AuthState copyWith({
    Object? message = _messageNotChanged,
    bool? isBusy,
    bool? isPasswordRecovery,
  }) {
    return AuthState(
      status: status,
      user: user,
      message: identical(message, _messageNotChanged)
          ? this.message
          : message as String?,
      isBusy: isBusy ?? this.isBusy,
      isPasswordRecovery: isPasswordRecovery ?? this.isPasswordRecovery,
    );
  }
}

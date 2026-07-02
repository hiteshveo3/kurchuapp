class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => message;
}

class NetworkException extends AppException {
  const NetworkException() : super('Check your connection');
}

class PermissionException extends AppException {
  const PermissionException() : super("You don't have access to this");
}

class ServerException extends AppException {
  const ServerException() : super('Something went wrong');
}

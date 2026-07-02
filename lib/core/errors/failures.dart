sealed class Failure {
  const Failure(this.message);

  final String message;
}

class NetworkFailure extends Failure {
  const NetworkFailure() : super('Check your connection');
}

class PermissionFailure extends Failure {
  const PermissionFailure() : super("You don't have access to this");
}

class ServerFailure extends Failure {
  const ServerFailure() : super('Something went wrong');
}

class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

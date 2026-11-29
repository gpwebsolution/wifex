class AppException implements Exception {
  const AppException(this.message, {this.details});

  final String message;
  final String? details;

  @override
  String toString() => details == null ? message : '$message ($details)';
}

class PermissionException extends AppException {
  const PermissionException(super.message, {super.details});
}

class NativeException extends AppException {
  const NativeException(super.message, {super.details});
}

class ValidationException extends AppException {
  const ValidationException(super.message, {super.details});
}

class NetworkException extends AppException {
  const NetworkException(super.message, {super.details});
}

class DatabaseException extends AppException {
  const DatabaseException(super.message, {super.details});
}

String describeError(Object error) {
  if (error is AppException) {
    return error.details == null
        ? error.message
        : '${error.message}\n${error.details}';
  }
  return error.toString().replaceFirst('Exception: ', '');
}

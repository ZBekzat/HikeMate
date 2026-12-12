// Желі мен сервер мәселелерін нақты түрлерге бөліп, репозиторийлерге бірдей error handling береді.
sealed class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

final class NoConnectionException extends ApiException {
  const NoConnectionException([super.message = 'No internet connection.']);
}

final class UnauthorizedException extends ApiException {
  const UnauthorizedException([super.message = 'Please sign in again.']);
}

final class NotFoundException extends ApiException {
  const NotFoundException([
    super.message = 'The requested item was not found.',
  ]);
}

final class RateLimitException extends ApiException {
  const RateLimitException([
    super.message =
        'The map service is busy. Please wait a moment, then retry.',
  ]);
}

final class ValidationException extends ApiException {
  const ValidationException([
    super.message = 'The server rejected the supplied data.',
  ]);
}

final class ServerException extends ApiException {
  const ServerException(
    this.statusCode, [
    super.message = 'The server is temporarily unavailable.',
  ]);
  final int statusCode;
}

final class BadResponseException extends ApiException {
  const BadResponseException([
    super.message = 'The server returned an invalid response.',
  ]);
}

import 'package:http/http.dart' as http;
import 'api_client.dart';

/// Resultado tipado de una llamada HTTP (DEV-09).
///
/// Sustituye el estado compartido `ApiService.lastError`/`lastDataFromCache`
/// en las pantallas de Alumno, Profesor, Tutor y Psicólogo: cada llamada
/// devuelve su propio resultado, de modo que dos peticiones concurrentes no
/// se pisan el mensaje de error.
class ApiResult<T> {
  /// Datos devueltos por el servidor (o por la caché si [fromCache]).
  final T? data;

  /// Código HTTP; `null` cuando no hubo respuesta (sin red / timeout).
  final int? statusCode;

  /// Mensaje del backend o mensaje local cuando falló.
  final String? message;

  /// Los datos provienen de la caché local porque no hubo red / el servidor falló.
  final bool fromCache;

  /// La mutación no llegó al servidor: quedó en la cola offline (Pendiente de envío).
  final bool queuedOffline;

  /// Falla de conectividad (sin respuesta HTTP).
  final bool networkError;

  final bool _success;

  const ApiResult._({
    this.data,
    this.statusCode,
    this.message,
    this.fromCache = false,
    this.queuedOffline = false,
    this.networkError = false,
    required bool success,
  }) : _success = success;

  /// El servidor confirmó la operación (2xx) o se sirvieron datos de caché.
  factory ApiResult.success(
    T? data, {
    int statusCode = 200,
    bool fromCache = false,
    String? message,
  }) =>
      ApiResult._(
        data: data,
        statusCode: statusCode,
        fromCache: fromCache,
        message: message,
        success: true,
      );

  /// Mutación guardada en la cola offline: NO es un éxito del servidor.
  factory ApiResult.queued({String? message}) => ApiResult._(
        queuedOffline: true,
        networkError: true,
        message: message ?? 'Pendiente de envío: se enviará al recuperar conexión.',
        success: false,
      );

  factory ApiResult.failure({
    int? statusCode,
    String? message,
    bool networkError = false,
  }) =>
      ApiResult._(
        statusCode: statusCode,
        message: message,
        networkError: networkError,
        success: false,
      );

  /// Construye el resultado de error a partir de una respuesta HTTP no exitosa.
  factory ApiResult.fromResponse(
    http.Response resp, {
    String fallback = 'Error al procesar la solicitud.',
  }) =>
      ApiResult.failure(
        statusCode: resp.statusCode,
        message: ApiClient.extractErrorMessage(resp, fallback: fallback),
      );

  /// El servidor confirmó la operación (o hay datos utilizables).
  bool get isSuccess => _success && !queuedOffline;

  /// Mutación pendiente de envío (cola offline).
  bool get isPending => queuedOffline;

  bool get isFailure => !_success && !queuedOffline;
  bool get isForbidden => statusCode == 403;
  bool get isUnauthorized => statusCode == 401;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isUnprocessable => statusCode == 422;

  /// Mensaje apto para mostrar al usuario.
  /// - 403: texto fijo de permiso.
  /// - 409/422: mensaje del backend.
  /// - sin red: aviso de conectividad.
  String get userMessage {
    if (queuedOffline) {
      return message ??
          'Pendiente de envío: se enviará al recuperar conexión.';
    }
    if (isForbidden) return 'No tienes permiso para esta acción.';
    if (isConflict || isUnprocessable) {
      return (message != null && message!.trim().isNotEmpty)
          ? message!
          : 'La operación no es válida en el estado actual.';
    }
    if (networkError && statusCode == null) {
      return 'Sin conexión con el servidor. Verifica tu red e inténtalo de nuevo.';
    }
    if (message != null && message!.trim().isNotEmpty) return message!;
    return 'No se pudo completar la operación.';
  }

  /// Datos o [fallback] si no hay.
  T dataOr(T fallback) => data ?? fallback;
}

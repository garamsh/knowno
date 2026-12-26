import 'dart:io';

import 'package:http/http.dart' as http;

/// Sends every request through [_inner] and remembers how long the server's
/// tables or files last asked to be left alone: the `Retry-After` of a 429 or
/// 503 answer, which the exceptions the Supabase client throws do not carry.
///
/// The answers of Auth and of the functions are not read: their limits are
/// their own, and a day's limit of the assistant must not hold sync.
class RetryAfterClient extends http.BaseClient {
  RetryAfterClient(this._inner, {this._clock = DateTime.now});

  final http.Client _inner;
  final DateTime Function() _clock;

  /// The longest wait taken; a longer one is cut to it, so a wrong value
  /// keeps changes on the device for minutes and not for days.
  static const maxWait = Duration(minutes: 15);

  static const _paths = ['/rest/v1/', '/storage/v1/'];

  DateTime? _until;

  /// How much longer the server asked to wait; zero when it did not, or that
  /// time has passed.
  Duration get remaining {
    final left = _until?.difference(_clock()) ?? Duration.zero;
    // More than was ever taken means the device's clock was set back.
    return left.isNegative || left > maxWait ? Duration.zero : left;
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!_paths.any(request.url.path.contains)) return _inner.send(request);
    final until = _until;
    final response = await _inner.send(request);
    switch (response.statusCode) {
      case HttpStatus.tooManyRequests || HttpStatus.serviceUnavailable:
        if (_waitOf(response.headers) case final wait?) {
          _until = _clock().add(wait);
        }
      // An answer to a request sent since the server asked: it serves again.
      case < 400 when identical(until, _until):
        _until = null;
    }
    return response;
  }

  /// The wait `Retry-After` names, in seconds or as a date, at most [maxWait];
  /// null for an absent value, one of neither form, or one already past.
  Duration? _waitOf(Map<String, String> headers) {
    final value = headers['retry-after']?.trim();
    if (value == null) return null;
    final Duration wait;
    if (RegExp(r'^\d+$').hasMatch(value)) {
      // Digits past an int's range are longer than any wait taken.
      final seconds = int.tryParse(value) ?? maxWait.inSeconds;
      wait = seconds < maxWait.inSeconds ? Duration(seconds: seconds) : maxWait;
    } else {
      final date = _dateOf(value);
      if (date == null) return null;
      // Measured on the server's clock where it gives it, not the device's.
      wait = date.difference(_dateOf(headers['date']) ?? _clock());
    }
    if (wait <= Duration.zero) return null;
    return wait < maxWait ? wait : maxWait;
  }

  static DateTime? _dateOf(String? value) {
    if (value == null) return null;
    try {
      return HttpDate.parse(value);
    } on HttpException {
      return null;
    }
  }

  @override
  void close() => _inner.close();
}

/// Details of a SmartCaptcha JavaScript error.
///
/// SmartCaptcha's `javascript-error` event supplies [filename], [message],
/// [column], and [line]. Fields are `null` when unavailable or invalid, such as
/// the source location of an exception caught while invoking a widget method.
final class CaptchaJavaScriptError {
  /// The source file where the error occurred, when available.
  final String? filename;

  /// The error message, when available.
  final String? message;

  /// The column in the source file, when available.
  final int? column;

  /// The line in the source file, when available.
  final int? line;

  /// Creates JavaScript error details.
  const CaptchaJavaScriptError({
    this.filename,
    this.message,
    this.column,
    this.line,
  });

  @override
  String toString() => '''
CaptchaJavaScriptError(
  filename: $filename,
  message: $message,
  column: $column,
  line: $line
)
''';
}

/// Decodes details, treating non-string text and non-integral
/// locations as unavailable.
CaptchaJavaScriptError decodeJavaScriptErrorDetails({
  Object? filename,
  Object? message,
  Object? column,
  Object? line,
}) =>
    CaptchaJavaScriptError(
      filename: filename is String ? filename : null,
      message: message is String ? message : null,
      column: _errorPosition(column),
      line: _errorPosition(line),
    );

int? _errorPosition(Object? value) => switch (value) {
      num value when value.isFinite && value == value.truncateToDouble() =>
        value.toInt(),
      _ => null,
    };

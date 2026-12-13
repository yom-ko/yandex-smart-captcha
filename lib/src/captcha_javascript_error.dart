/// Details of a SmartCaptcha JavaScript error.
///
/// SmartCaptcha's `javascript-error` event supplies [filename], [message],
/// [col], and [line]. Fields are `null` when the error source does not provide
/// them, such as an exception caught while invoking a widget method.
final class CaptchaJavaScriptError {
  /// The source file where the error occurred, when available.
  final String? filename;

  /// The error message, when available.
  final String? message;

  /// The column in the source file, when available.
  final int? col;

  /// The line in the source file, when available.
  final int? line;

  /// Creates JavaScript error details.
  const CaptchaJavaScriptError({
    this.filename,
    this.message,
    this.col,
    this.line,
  });

  @override
  String toString() =>
      'CaptchaJavaScriptError(filename: $filename, message: $message, col: $col, line: $line)';
}

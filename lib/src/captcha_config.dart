import 'captcha_language.dart';
import 'dpn_badge_position.dart';
import 'yandex_smart_captcha.dart' show YandexSmartCaptcha;

/// Configuration for [YandexSmartCaptcha].
///
/// Most options are passed directly to the underlying SmartCaptcha instance.
/// See the [Yandex SmartCaptcha documentation](https://yandex.cloud/en/docs/smartcaptcha/concepts/widget-methods#methods) for details.
final class CaptchaConfig {
  /// The client-side key passed to SmartCaptcha.
  ///
  /// Must not be empty or contain only whitespace;
  /// otherwise, [YandexSmartCaptcha] throws an [ArgumentError].
  ///
  /// Corresponding JavaScript parameter: `sitekey`.
  final String clientKey;

  /// The SmartCaptcha UI language.
  ///
  /// When `null`, the `navigator.language` is used instead.
  ///
  /// For languages other than Russian, this option also affects
  /// the SmartCaptcha challenge language (typically switching it to English).
  ///
  /// Corresponding JavaScript parameter: `hl`.
  final CaptchaLanguage? language;

  /// Whether SmartCaptcha should always display a challenge (normally used for testing).
  ///
  /// Use this option only for debugging or automated testing.
  ///
  /// Corresponding JavaScript parameter: `test`.
  final bool alwaysShowChallenge;

  /// Whether SmartCaptcha should run in invisible mode – without the "I'm not a robot" block.
  ///
  /// When enabled, only users whose requests are flagged as suspicious will be shown a challenge.
  ///
  /// Corresponding JavaScript parameter: `invisible`.
  final bool useInvisibleMode;

  /// The position of the Data Processing Notice (DPN) badge when [useInvisibleMode] is `true`.
  ///
  /// Corresponding JavaScript parameter: `shieldPosition`.
  final DpnBadgePosition badgePosition;

  /// Whether to hide the Data Processing Notice (DPN) badge when [useInvisibleMode] is `true`.
  ///
  /// Note: Hiding the badge requires you to inform users about data processing
  /// through an alternative method in your app.
  ///
  /// Corresponding JavaScript parameter: `hideShield`.
  final bool hideBadge;

  /// Whether to enable a special mobile WebView optimization mode.
  ///
  /// Improves challenge accuracy and rendering on mobile devices.
  /// Ignored on the web, where the widget runs directly in the browser.
  ///
  /// Corresponding JavaScript parameter: `webview`.
  final bool useWebViewMode;

  /// The initial scale factor for the WebView content.
  ///
  /// Sets the `initial-scale` attribute of the viewport meta tag.
  /// Must be between `0.1` and `10.0`.
  /// Ignored on the web, where the browser document controls viewport behavior.
  final double initialScale;

  /// Whether the user can scale the WebView content with gestures.
  ///
  /// Sets the `user-scalable` attribute of the viewport meta tag.
  /// Ignored on the web, where the browser document controls viewport behavior.
  final bool allowUserScaling;

  /// The maximum scale factor when [allowUserScaling] is `true`.
  ///
  /// Sets the `maximum-scale` attribute of the viewport meta tag.
  /// Must be between [initialScale] and `10.0`.
  /// Ignored on the web, where the browser document controls viewport behavior.
  final double maximumScale;

  /// Creates SmartCaptcha configuration.
  const CaptchaConfig({
    required this.clientKey,
    this.language,
    this.alwaysShowChallenge = false,
    this.useInvisibleMode = false,
    this.badgePosition = DpnBadgePosition.bottomRight,
    this.hideBadge = false,
    this.useWebViewMode = true,
    this.initialScale = 1.0,
    this.allowUserScaling = false,
    this.maximumScale = 3.0,
  })  : assert(
          initialScale >= 0.1 && initialScale <= 10.0,
          'initialScale must be between 0.1 and 10.0',
        ),
        assert(
          maximumScale >= 0.1 && maximumScale <= 10.0,
          'maximumScale must be between 0.1 and 10.0',
        ),
        assert(
          maximumScale >= initialScale,
          'maximumScale must be greater than or equal to initialScale',
        );

  /// Creates a copy of this configuration with the provided values replaced.
  ///
  /// Set [clearLanguage] to `true` to clear [language] by setting it to `null`.
  CaptchaConfig copyWith({
    String? clientKey,
    CaptchaLanguage? language,
    bool clearLanguage = false,
    bool? alwaysShowChallenge,
    bool? useInvisibleMode,
    DpnBadgePosition? badgePosition,
    bool? hideBadge,
    bool? useWebViewMode,
    double? initialScale,
    bool? allowUserScaling,
    double? maximumScale,
  }) =>
      CaptchaConfig(
        clientKey: clientKey ?? this.clientKey,
        language: clearLanguage ? null : language ?? this.language,
        alwaysShowChallenge: alwaysShowChallenge ?? this.alwaysShowChallenge,
        useInvisibleMode: useInvisibleMode ?? this.useInvisibleMode,
        badgePosition: badgePosition ?? this.badgePosition,
        hideBadge: hideBadge ?? this.hideBadge,
        useWebViewMode: useWebViewMode ?? this.useWebViewMode,
        initialScale: initialScale ?? this.initialScale,
        allowUserScaling: allowUserScaling ?? this.allowUserScaling,
        maximumScale: maximumScale ?? this.maximumScale,
      );

  @override
  bool operator ==(Object other) =>
      identical(other, this) ||
      other is CaptchaConfig &&
          other.runtimeType == runtimeType &&
          other.clientKey == clientKey &&
          other.language == language &&
          other.alwaysShowChallenge == alwaysShowChallenge &&
          other.useInvisibleMode == useInvisibleMode &&
          other.badgePosition == badgePosition &&
          other.hideBadge == hideBadge &&
          other.useWebViewMode == useWebViewMode &&
          other.initialScale == initialScale &&
          other.allowUserScaling == allowUserScaling &&
          other.maximumScale == maximumScale;

  @override
  int get hashCode => Object.hash(
        clientKey,
        language,
        alwaysShowChallenge,
        useInvisibleMode,
        badgePosition,
        hideBadge,
        useWebViewMode,
        initialScale,
        allowUserScaling,
        maximumScale,
      );

  @override
  String toString() => 'CaptchaConfig('
      'clientKey: $clientKey, '
      'language: $language, '
      'alwaysShowChallenge: $alwaysShowChallenge, '
      'useInvisibleMode: $useInvisibleMode, '
      'badgePosition: $badgePosition, '
      'hideBadge: $hideBadge, '
      'useWebViewMode: $useWebViewMode, '
      'initialScale: $initialScale, '
      'allowUserScaling: $allowUserScaling, '
      'maximumScale: $maximumScale)';
}

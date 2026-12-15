import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_smart_captcha/yandex_smart_captcha.dart';

void main() {
  group('$CaptchaConfig', () {
    test('uses documented defaults', () {
      const config = CaptchaConfig(clientKey: 'client-key');

      expect(config.clientKey, equals('client-key'));
      expect(config.language, isNull);
      expect(config.alwaysShowChallenge, isFalse);
      expect(config.useInvisibleMode, isFalse);
      expect(config.badgePosition, equals(DpnBadgePosition.bottomRight));
      expect(config.hideBadge, isFalse);
      expect(config.initialScale, equals(1.0));
      expect(config.allowUserScaling, isFalse);
      expect(config.maximumScale, equals(3.0));
      expect(config.useWebViewMode, isTrue);
    });

    test('retains explicitly configured values', () {
      const config = CaptchaConfig(
        clientKey: 'another-key',
        language: CaptchaLanguage.tr,
        alwaysShowChallenge: true,
        useInvisibleMode: true,
        badgePosition: DpnBadgePosition.topLeft,
        hideBadge: true,
        initialScale: 1.5,
        allowUserScaling: true,
        maximumScale: 4,
        useWebViewMode: false,
      );

      expect(config.clientKey, equals('another-key'));
      expect(config.language, equals(CaptchaLanguage.tr));
      expect(config.alwaysShowChallenge, isTrue);
      expect(config.useInvisibleMode, isTrue);
      expect(config.badgePosition, equals(DpnBadgePosition.topLeft));
      expect(config.hideBadge, isTrue);
      expect(config.initialScale, equals(1.5));
      expect(config.allowUserScaling, isTrue);
      expect(config.maximumScale, equals(4.0));
      expect(config.useWebViewMode, isFalse);
    });

    test('accepts scale values at the supported bounds', () {
      const config = CaptchaConfig(
        clientKey: 'client-key',
        initialScale: 0.1,
        maximumScale: 10.0,
      );

      expect(config.initialScale, equals(0.1));
      expect(config.maximumScale, equals(10.0));
    });

    test('rejects scale values outside the supported bounds', () {
      for (final scale in [
        -0.1,
        0.0,
        0.099,
        10.001,
        double.negativeInfinity,
        double.infinity,
        double.nan,
      ]) {
        expect(
          () => CaptchaConfig(
            clientKey: 'client-key',
            initialScale: scale,
          ),
          throwsA(isA<AssertionError>()),
          reason: 'Expected initialScale $scale to be rejected',
        );
        expect(
          () => CaptchaConfig(
            clientKey: 'client-key',
            maximumScale: scale,
          ),
          throwsA(isA<AssertionError>()),
          reason: 'Expected maximumScale $scale to be rejected',
        );
      }
    });

    test('rejects a maximum scale below the initial scale', () {
      expect(
        () => CaptchaConfig(
          clientKey: 'client-key',
          initialScale: 2.0,
          maximumScale: 1.5,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('copies configuration while retaining unspecified values', () {
      const config = CaptchaConfig(
        clientKey: 'client-key',
        language: CaptchaLanguage.en,
        alwaysShowChallenge: true,
        useInvisibleMode: true,
        badgePosition: DpnBadgePosition.topLeft,
        hideBadge: true,
        useWebViewMode: false,
        initialScale: 1.5,
        allowUserScaling: true,
        maximumScale: 4.0,
      );

      expect(config.copyWith(), equals(config));
      expect(
        config.copyWith(
          clientKey: 'updated-key',
          language: CaptchaLanguage.ru,
          alwaysShowChallenge: false,
          useInvisibleMode: false,
          badgePosition: DpnBadgePosition.bottomRight,
          hideBadge: false,
          useWebViewMode: true,
          initialScale: 0.5,
          allowUserScaling: false,
          maximumScale: 2.0,
        ),
        equals(
          const CaptchaConfig(
            clientKey: 'updated-key',
            language: CaptchaLanguage.ru,
            initialScale: 0.5,
            maximumScale: 2.0,
          ),
        ),
      );
    });

    test('can clear the nullable language when copying', () {
      const config = CaptchaConfig(
        clientKey: 'client-key',
        language: CaptchaLanguage.en,
      );

      expect(config.copyWith(clearLanguage: true).language, isNull);
    });

    test('describes configuration without exposing the client key', () {
      const config = CaptchaConfig(
        clientKey: 'client-key',
        language: CaptchaLanguage.en,
        alwaysShowChallenge: true,
        useInvisibleMode: true,
        badgePosition: DpnBadgePosition.topLeft,
        hideBadge: true,
        useWebViewMode: false,
        initialScale: 1.5,
        allowUserScaling: true,
        maximumScale: 4.0,
      );

      final description = config.toString();
      expect(description, startsWith('CaptchaConfig('));
      expect(description, contains('clientKey: <redacted>'));
      expect(description, isNot(contains(config.clientKey)));
      expect(description, contains('language: ${config.language}'));
      expect(
        description,
        contains('alwaysShowChallenge: ${config.alwaysShowChallenge}'),
      );
      expect(
        description,
        contains('useInvisibleMode: ${config.useInvisibleMode}'),
      );
      expect(description, contains('badgePosition: ${config.badgePosition}'));
      expect(description, contains('hideBadge: ${config.hideBadge}'));
      expect(description, contains('useWebViewMode: ${config.useWebViewMode}'));
      expect(description, contains('initialScale: ${config.initialScale}'));
      expect(
        description,
        contains('allowUserScaling: ${config.allowUserScaling}'),
      );
      expect(description, contains('maximumScale: ${config.maximumScale}'));
      expect(description, endsWith(')'));
    });

    test('considers configurations equal when all values match', () {
      const first = CaptchaConfig(clientKey: 'client-key');
      const second = CaptchaConfig(clientKey: 'client-key');

      expect(first, equals(second));
      expect(first.hashCode, equals(second.hashCode));
    });

    test('considers configurations different when any value differs', () {
      const config = CaptchaConfig(clientKey: 'client-key');
      const configurationsWithDifferentValues = <CaptchaConfig>[
        CaptchaConfig(clientKey: 'another-key'),
        CaptchaConfig(clientKey: 'client-key', language: CaptchaLanguage.en),
        CaptchaConfig(clientKey: 'client-key', alwaysShowChallenge: true),
        CaptchaConfig(clientKey: 'client-key', useInvisibleMode: true),
        CaptchaConfig(
          clientKey: 'client-key',
          badgePosition: DpnBadgePosition.topLeft,
        ),
        CaptchaConfig(clientKey: 'client-key', hideBadge: true),
        CaptchaConfig(clientKey: 'client-key', initialScale: 1.5),
        CaptchaConfig(clientKey: 'client-key', allowUserScaling: true),
        CaptchaConfig(clientKey: 'client-key', maximumScale: 4),
        CaptchaConfig(clientKey: 'client-key', useWebViewMode: false),
      ];

      for (final differentConfig in configurationsWithDifferentValues) {
        expect(config, isNot(equals(differentConfig)));
      }
    });
  });
}

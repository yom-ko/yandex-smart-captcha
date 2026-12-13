import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_smart_captcha/src/dpn_badge_position.dart';

void main() {
  group('$DpnBadgePosition', () {
    test('contains all supported positions in documented order', () {
      expect(
        DpnBadgePosition.values,
        equals([
          DpnBadgePosition.topLeft,
          DpnBadgePosition.centerLeft,
          DpnBadgePosition.bottomLeft,
          DpnBadgePosition.topRight,
          DpnBadgePosition.centerRight,
          DpnBadgePosition.bottomRight,
        ]),
      );
    });

    test('uses documented position ids', () {
      expect(
        DpnBadgePosition.values.map((position) => position.id),
        equals([
          'top-left',
          'center-left',
          'bottom-left',
          'top-right',
          'center-right',
          'bottom-right',
        ]),
      );
    });
  });
}

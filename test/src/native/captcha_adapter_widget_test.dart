@TestOn('vm')
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_smart_captcha/src/captcha_event.dart';
import 'package:yandex_smart_captcha/src/captcha_platform_controller.dart';
import 'package:yandex_smart_captcha/src/native/captcha_adapter_controller.dart';
import 'package:yandex_smart_captcha/src/native/captcha_adapter_widget.dart';
import 'package:yandex_smart_captcha/yandex_smart_captcha.dart';

import '../../mocks/in_app_webview_platform_fake.dart';

void main() {
  setUpAll(() {
    InAppWebViewPlatform.instance = InAppWebViewPlatformFake();
  });

  CaptchaAdapterController createController({
    VoidCallback? onCaptchaReady,
    VoidCallback? onNetworkError,
    JavaScriptErrorCallback? onJavaScriptError,
  }) {
    final controller = CaptchaAdapterController(
      config: const CaptchaConfig(clientKey: 'client-key'),
      baseUrl: null,
      callbacks: CaptchaAdapterCallbacks(
        onChallengeSolved: (_) {},
        onCaptchaReady: onCaptchaReady,
        onNetworkError: onNetworkError,
        onJavaScriptError: onJavaScriptError,
      ),
    );
    addTearDown(controller.dispose);
    return controller;
  }

  Future<void> pumpAdapter(
    WidgetTester tester,
    CaptchaAdapterController controller, {
    Key? key,
  }) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CaptchaAdapterWidget(
          key: key,
          controller: controller,
          loadingIndicator: const Text('Loading'),
        ),
      ),
    );
    await tester.pump();
  }

  PlatformInAppWebViewWidgetFake currentWebView(WidgetTester tester) =>
      tester.widget<InAppWebView>(find.byType(InAppWebView)).platform
          as PlatformInAppWebViewWidgetFake;

  testWidgets(
    'tracks initialization separately from readiness',
    (tester) async {
      var readyCalls = 0;
      final controller = createController(onCaptchaReady: () => readyCalls++);

      await pumpAdapter(
        tester,
        controller,
        key: const ValueKey('first-web-view'),
      );

      expect(controller.isReady.value, isFalse);
      expect(controller.isLoaded.value, isFalse);
      expect(find.text('Loading'), findsOneWidget);

      currentWebView(tester).controller.emit(CaptchaEvent.captchaReady.name);
      await tester.pump();

      expect(readyCalls, 1);
      expect(controller.isReady.value, isTrue);
      expect(controller.isLoaded.value, isTrue);
      expect(find.text('Loading'), findsNothing);

      await controller.destroy();
      await tester.pump();

      expect(controller.isReady.value, isFalse);
      expect(controller.isLoaded.value, isTrue);
      expect(find.text('Loading'), findsNothing);

      await pumpAdapter(
        tester,
        controller,
        key: const ValueKey('replacement-web-view'),
      );

      expect(controller.isReady.value, isFalse);
      expect(controller.isLoaded.value, isFalse);
      expect(find.text('Loading'), findsOneWidget);
    },
  );

  for (final event in [
    CaptchaEvent.networkError,
    CaptchaEvent.javaScriptError,
  ]) {
    testWidgets(
      'hides the loading indicator when initialization fails with ${event.name}',
      (tester) async {
        final reportedErrors = <CaptchaEvent>[];
        final controller = createController(
          onNetworkError: () => reportedErrors.add(CaptchaEvent.networkError),
          onJavaScriptError: (_) =>
              reportedErrors.add(CaptchaEvent.javaScriptError),
        );

        await pumpAdapter(tester, controller);

        expect(find.text('Loading'), findsOneWidget);

        currentWebView(tester).controller.emit(event.name);
        await tester.pump();

        expect(find.text('Loading'), findsNothing);
        expect(reportedErrors, equals([event]));
      },
    );
  }

  for (final (signal, loseProcess) in [
    (
      'onRenderProcessGone',
      (PlatformInAppWebViewWidgetFake webView) =>
          webView.simulateRenderProcessGone(),
    ),
    (
      'onWebContentProcessDidTerminate',
      (PlatformInAppWebViewWidgetFake webView) =>
          webView.simulateWebContentProcessDidTerminate(),
    ),
  ]) {
    testWidgets(
      'recreates the WebView after $signal',
      (tester) async {
        var readyCalls = 0;
        final controller = createController(onCaptchaReady: () => readyCalls++);

        await pumpAdapter(tester, controller);

        final lostWebView = currentWebView(tester);
        lostWebView.controller.emit(CaptchaEvent.captchaReady.name);
        await tester.pump();
        expect(find.text('Loading'), findsNothing);

        loseProcess(lostWebView);
        await tester.pump();

        final replacementWebView = currentWebView(tester);
        expect(replacementWebView, isNot(same(lostWebView)));
        expect(controller.isReady.value, isFalse);
        expect(find.text('Loading'), findsOneWidget);

        loseProcess(lostWebView);
        lostWebView.controller.emit(CaptchaEvent.captchaReady.name);
        await tester.pump();

        expect(currentWebView(tester), same(replacementWebView));
        expect(readyCalls, 1);
        expect(controller.isReady.value, isFalse);

        replacementWebView.controller.emit(CaptchaEvent.captchaReady.name);
        await tester.pump();

        expect(readyCalls, 2);
        expect(controller.isReady.value, isTrue);
        expect(find.text('Loading'), findsNothing);
      },
    );
  }
}

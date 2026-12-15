@TestOn('vm')
library;

import 'package:example/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:yandex_smart_captcha/yandex_smart_captcha.dart';

import 'in_app_webview_platform_fake.dart';

class _UrlLauncherFake extends UrlLauncherPlatform {
  final requests = <(String, PreferredLaunchMode)>[];
  bool result = true;
  PlatformException? error;

  @override
  Null get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    requests.add((url, options.mode));
    final failure = error;
    if (failure != null) throw failure;
    return result;
  }
}

void main() {
  late _UrlLauncherFake launcher;

  setUpAll(() {
    InAppWebViewPlatform.instance = InAppWebViewPlatformFake();
  });

  setUp(() {
    final original = UrlLauncherPlatform.instance;
    launcher = _UrlLauncherFake();
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = original);
  });

  const privacyNotice = 'https://yandex.com/legal/smartcaptcha_notice/';

  testWidgets('opens SmartCaptcha links without leaving the WebView', (
    tester,
  ) async {
    await tester.pumpWidget(const App());
    final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));
    final platform = webView.platform as PlatformInAppWebViewWidgetFake;
    final controller = platform.controller..emit('captchaReady');
    await tester.pump();

    final policy = await platform.params.shouldOverrideUrlLoading!(
      InAppWebViewController.fromPlatform(platform: controller),
      NavigationAction(
        request: URLRequest(url: WebUri(privacyNotice)),
        isForMainFrame: true,
      ),
    );

    expect(policy, NavigationActionPolicy.CANCEL);
    expect(launcher.requests, [
      (privacyNotice, PreferredLaunchMode.externalApplication),
    ]);

    final captcha = tester.widget<YandexSmartCaptcha>(
      find.byType(YandexSmartCaptcha),
    );
    expect(captcha.controller!.isReady.value, isTrue);
  });

  testWidgets('blocks unsupported links without launching', (tester) async {
    await tester.pumpWidget(const App());
    final navigate = tester
        .widget<YandexSmartCaptcha>(find.byType(YandexSmartCaptcha))
        .onNavigationRequest!;

    for (final url in ['tel:123', '/relative', 'https://']) {
      expect(navigate(Uri.parse(url)), isFalse, reason: url);
    }
    expect(launcher.requests, isEmpty);
  });

  for (final throwsPlatformException in [false, true]) {
    testWidgets(
      'keeps the captcha in place and reports a ${throwsPlatformException ? 'platform error' : 'declined launch'}',
      (tester) async {
        launcher.result = false;
        if (throwsPlatformException) {
          launcher.error = PlatformException(code: 'launch_failed');
        }
        await tester.pumpWidget(const App());
        final captcha = tester.widget<YandexSmartCaptcha>(
          find.byType(YandexSmartCaptcha),
        );

        expect(captcha.onNavigationRequest!(Uri.parse(privacyNotice)), isFalse);
        await tester.pump();

        expect(
          find.text('Could not open the link in a browser.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('offers to reload SmartCaptcha after a network error', (
    tester,
  ) async {
    await tester.pumpWidget(const App());
    PlatformInAppWebViewControllerFake webViewController() =>
        (tester.widget<InAppWebView>(find.byType(InAppWebView)).platform
                as PlatformInAppWebViewWidgetFake)
            .controller;
    final failedController = webViewController()..emit('networkError');
    await tester.pumpAndSettle();

    expect(find.text('Could not load SmartCaptcha.'), findsOneWidget);

    await tester.tap(find.widgetWithText(SnackBarAction, 'Retry'));
    // The restarted loading indicator never settles.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Could not load SmartCaptcha.'), findsNothing);
    final reloadedController = webViewController();
    expect(reloadedController, isNot(same(failedController)));

    reloadedController.emit('captchaReady');
    await tester.pump();

    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Execute'),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets(
    'clears solved state and offers a retry after a JavaScript error',
    (tester) async {
      await tester.pumpWidget(const App());
      final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));
      final controller =
          (webView.platform as PlatformInAppWebViewWidgetFake).controller
            ..emit('captchaReady')
            ..emit('challengeSolved', ['token']);
      await tester.pump();

      final reset = find.widgetWithText(ElevatedButton, 'Reset');
      expect(tester.widget<ElevatedButton>(reset).onPressed, isNotNull);

      controller.emit('javaScriptError', [
        {'message': 'Script failed'},
      ]);
      await tester.pumpAndSettle();

      expect(tester.widget<ElevatedButton>(reset).onPressed, isNull);
      expect(find.text('SmartCaptcha could not continue.'), findsOneWidget);
      expect(find.widgetWithText(SnackBarAction, 'Retry'), findsOneWidget);
    },
  );

  testWidgets('buttons wrap without overflowing on a narrow screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(240, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const App());

    expect(tester.takeException(), isNull);
    final buttons = [
      find.widgetWithText(ElevatedButton, 'Execute'),
      find.widgetWithText(ElevatedButton, 'Reset'),
      find.widgetWithText(FilledButton, 'Destroy'),
    ];
    expect(
      tester.getTopLeft(buttons.last).dy,
      greaterThan(tester.getTopLeft(buttons.first).dy),
    );
    for (final button in buttons) {
      expect(tester.getRect(button).left, greaterThanOrEqualTo(0));
      expect(tester.getRect(button).right, lessThanOrEqualTo(240));
    }
  });

  testWidgets('buttons are evenly spaced across a wide screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const App());

    final buttons = [
      tester.getRect(find.widgetWithText(ElevatedButton, 'Execute')),
      tester.getRect(find.widgetWithText(ElevatedButton, 'Reset')),
      tester.getRect(find.widgetWithText(FilledButton, 'Destroy')),
    ];
    expect(buttons.map((button) => button.top).toSet(), hasLength(1));
    final edgeGap = buttons.first.left - 16;
    expect(buttons[1].left - buttons[0].right, closeTo(edgeGap, 0.01));
    expect(buttons[2].left - buttons[1].right, closeTo(edgeGap, 0.01));
    expect(800 - 16 - buttons.last.right, closeTo(edgeGap, 0.01));
  });

  testWidgets('run app widgets test', (tester) async {
    await tester.pumpWidget(const App());

    expect(find.byType(App), findsOne);
    expect(find.byType(HomePage), findsOne);
    expect(find.byType(YandexSmartCaptcha), findsOne);

    final buttonExecute = find.widgetWithText(ElevatedButton, 'Execute');
    final buttonReset = find.widgetWithText(ElevatedButton, 'Reset');
    final buttonDestroy = find.widgetWithText(FilledButton, 'Destroy');

    final webView = tester.widget<InAppWebView>(find.byType(InAppWebView));
    final webViewController =
        (webView.platform as PlatformInAppWebViewWidgetFake).controller
          ..emit('captchaReady');

    await tester.pump();

    expect(buttonExecute, findsOneWidget);
    expect(buttonReset, findsOneWidget);
    expect(buttonDestroy, findsOneWidget);
    expect(tester.widget<ElevatedButton>(buttonReset).onPressed, isNull);

    await tester.tap(buttonExecute);
    await tester.pump(const Duration(seconds: 2));

    webViewController.emit('challengeSolved', ['token']);
    await tester.pump();

    expect(tester.widget<ElevatedButton>(buttonReset).onPressed, isNotNull);

    await tester.tap(buttonReset);
    await tester.pump();

    expect(
      webViewController.evaluatedJavascriptSources,
      anyElement(contains('window.smartCaptcha.reset(window.yscWidgetId)')),
    );
    expect(tester.widget<ElevatedButton>(buttonReset).onPressed, isNull);

    webViewController.emit('challengeSolved', ['token']);
    await tester.pump();

    await tester.tap(buttonDestroy);
    await tester.pump();

    expect(tester.widget<ElevatedButton>(buttonExecute).onPressed, isNull);
    expect(tester.widget<ElevatedButton>(buttonReset).onPressed, isNull);
    expect(tester.widget<FilledButton>(buttonDestroy).onPressed, isNull);
  });
}

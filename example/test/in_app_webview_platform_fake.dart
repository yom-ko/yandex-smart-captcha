import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// A fake [PlatformInAppWebViewController] that records JavaScript handler
/// registrations and evaluated JavaScript sources, allowing tests to
/// simulate WebView events without a native `flutter_inappwebview`
/// platform implementation.
class PlatformInAppWebViewControllerFake
    extends PlatformInAppWebViewController {
  PlatformInAppWebViewControllerFake()
    : super.implementation(
        const PlatformInAppWebViewControllerCreationParams(id: 'fake'),
      );

  final Map<String, JavaScriptHandlerCallback> _handlers = {};

  /// The JavaScript sources passed to [evaluateJavascript], in call order.
  final List<String> evaluatedJavascriptSources = [];

  /// The nonce that the loaded SmartCaptcha page passes as the first argument
  /// of every bridge call. [PlatformInAppWebViewWidgetFake] sets it from the
  /// WebView's initial HTML.
  String? bridgeNonce;

  /// Simulates the loaded SmartCaptcha page invoking the handler previously
  /// registered for [handlerName] through its bridge helper, which prepends
  /// [bridgeNonce] (if set) to the given [args].
  dynamic emit(String handlerName, [List<dynamic> args = const []]) {
    return _handlers[handlerName]?.call([?bridgeNonce, ...args]);
  }

  @override
  void addJavaScriptHandler({
    required String handlerName,
    required JavaScriptHandlerCallback callback,
  }) {
    _handlers[handlerName] = callback;
  }

  @override
  Future<dynamic> evaluateJavascript({
    required String source,
    ContentWorld? contentWorld,
  }) async {
    evaluatedJavascriptSources.add(source);
    return null;
  }
}

/// A fake [PlatformInAppWebViewWidget] that immediately invokes
/// [PlatformInAppWebViewWidgetCreationParams.onWebViewCreated] with a
/// [PlatformInAppWebViewControllerFake], then renders an empty placeholder
/// in place of the real native WebView.
class PlatformInAppWebViewWidgetFake extends PlatformInAppWebViewWidget {
  /// The fake platform controller created for this widget instance.
  final controller = PlatformInAppWebViewControllerFake();

  PlatformInAppWebViewWidgetFake(super.params) : super.implementation() {
    controller.bridgeNonce = RegExp(
      r'const bridgeNonce = "(\w+)";',
    ).firstMatch(params.initialData?.data ?? '')?.group(1);
    Future.microtask(() {
      params.onWebViewCreated?.call(
        InAppWebViewController.fromPlatform(platform: controller),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) {
    return InAppWebViewController.fromPlatform(platform: controller) as T;
  }

  @override
  void dispose() {}
}

/// A fake [InAppWebViewPlatform] that returns [PlatformInAppWebViewWidgetFake]
/// instances, allowing widgets that embed [InAppWebView] to be exercised in
/// widget tests without registering a native platform implementation.
class InAppWebViewPlatformFake extends InAppWebViewPlatform {
  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    return PlatformInAppWebViewWidgetFake(params);
  }
}

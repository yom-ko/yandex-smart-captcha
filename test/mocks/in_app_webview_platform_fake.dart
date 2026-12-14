import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Extracts the bridge nonce that the generated SmartCaptcha [html] passes as
/// the first argument of every bridge call.
String? bridgeNonceFrom(String? html) =>
    RegExp(r'const bridgeNonce = "(\w+)";').firstMatch(html ?? '')?.group(1);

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

  /// When set, [evaluateJavascript] throws this error after recording the source.
  Object? evaluateJavascriptError;

  /// The nonce that the loaded SmartCaptcha page passes as the first argument
  /// of every bridge call. [PlatformInAppWebViewWidgetFake] sets it from the
  /// WebView's initial HTML.
  String? bridgeNonce;

  /// Simulates the loaded SmartCaptcha page invoking the handler previously
  /// registered for [handlerName] through its bridge helper, which prepends
  /// [bridgeNonce] (if set) to the given [args].
  dynamic emit(String handlerName, [List<dynamic> args = const []]) {
    return emitUntrusted(handlerName, [
      if (bridgeNonce case final nonce?) nonce,
      ...args,
    ]);
  }

  /// Simulates any document or frame invoking the handler previously
  /// registered for [handlerName] by calling
  /// `window.flutter_inappwebview.callHandler` directly with the given [args].
  dynamic emitUntrusted(String handlerName, [List<dynamic> args = const []]) {
    return _handlers[handlerName]?.call(args);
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
    if (evaluateJavascriptError case final error?) throw error;
    return null;
  }
}

/// A fake [PlatformInAppWebViewWidget] that renders an empty placeholder
/// in place of the real native WebView.
///
/// [InAppWebView] creates a new platform widget on every rebuild, but
/// like the real platform views, the fake WebView is created once per mount:
/// [PlatformInAppWebViewWidgetCreationParams.onWebViewCreated] is invoked
/// with a [PlatformInAppWebViewControllerFake] only when the WebView is
/// mounted, and rebuilds keep the mounted WebView and its controller.
class PlatformInAppWebViewWidgetFake extends PlatformInAppWebViewWidget {
  PlatformInAppWebViewWidgetFake(super.params) : super.implementation();

  _FakeWebViewState? _webView;

  /// The fake platform controller of the WebView built by this widget.
  PlatformInAppWebViewControllerFake get controller => _webView!.controller;

  @override
  Widget build(BuildContext context) => _FakeWebView(platform: this);

  /// Simulates Android reporting that the WebView renderer process is gone.
  void simulateRenderProcessGone() {
    params.onRenderProcessGone?.call(
      InAppWebViewController.fromPlatform(platform: controller),
      RenderProcessGoneDetail(didCrash: true),
    );
  }

  /// Simulates iOS reporting that the WebView content process terminated.
  void simulateWebContentProcessDidTerminate() {
    params.onWebContentProcessDidTerminate?.call(
      InAppWebViewController.fromPlatform(platform: controller),
    );
  }

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) {
    return InAppWebViewController.fromPlatform(platform: controller) as T;
  }

  @override
  void dispose() {}
}

class _FakeWebView extends StatefulWidget {
  const _FakeWebView({required this.platform});

  final PlatformInAppWebViewWidgetFake platform;

  @override
  State<_FakeWebView> createState() => _FakeWebViewState();
}

class _FakeWebViewState extends State<_FakeWebView> {
  final controller = PlatformInAppWebViewControllerFake();

  @override
  void initState() {
    super.initState();
    final params = widget.platform.params;
    widget.platform._webView = this;
    controller.bridgeNonce = bridgeNonceFrom(params.initialData?.data);
    Future.microtask(() {
      if (!mounted) return;
      params.onWebViewCreated?.call(
        InAppWebViewController.fromPlatform(platform: controller),
      );
    });
  }

  @override
  void didUpdateWidget(_FakeWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.platform._webView = this;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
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

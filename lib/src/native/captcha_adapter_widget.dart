import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'captcha_adapter_controller.dart';

final class CaptchaAdapterWidget extends StatelessWidget {
  final CaptchaAdapterController controller;
  final Color? backgroundColor;
  final Widget? loadingIndicator;

  const CaptchaAdapterWidget({
    required this.controller,
    this.backgroundColor,
    this.loadingIndicator,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (backgroundColor != null) ColoredBox(color: backgroundColor!),
        ValueListenableBuilder<int>(
          valueListenable: controller.webViewGeneration,
          builder: (_, generation, __) => InAppWebView(
            key: ValueKey(generation),
            initialData: controller.initialData,
            initialSettings: InAppWebViewSettings(
              transparentBackground: true,
              useShouldOverrideUrlLoading: true,
              mediaPlaybackRequiresUserGesture: false,
              allowsInlineMediaPlayback: true,
              allowContentAccess: false,
              allowFileAccess: false,
            ),
            onRenderProcessGone: (_, __) =>
                controller.recoverWebView(generation),
            onWebContentProcessDidTerminate: (_) =>
                controller.recoverWebView(generation),
            onWebViewCreated: controller.attachWebViewController,
            onPermissionRequest: (_, __) async {
              return PermissionResponse(
                resources: const [],
                action: PermissionResponseAction.DENY,
              );
            },
            shouldOverrideUrlLoading: (_, action) async {
              return controller.decideNavigation(action);
            },
            onConsoleMessage: (_, message) {
              if (kDebugMode) debugPrint('YSC console message: $message');
            },
          ),
        ),
        if (loadingIndicator != null)
          ValueListenableBuilder<bool>(
            valueListenable: controller.isLoaded,
            child: loadingIndicator,
            builder: (_, isLoaded, child) =>
                isLoaded ? const SizedBox.shrink() : child!,
          ),
      ],
    );
  }
}

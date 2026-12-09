<!-- markdownlint-disable MD033 MD029 -->

# Yandex SmartCaptcha for Flutter

[![Pub Version](https://img.shields.io/pub/v/yandex_smart_captcha.svg?color=f67029)](https://pub.dev/packages/yandex_smart_captcha) [![Pub Points](https://img.shields.io/pub/points/yandex_smart_captcha.svg?color=44cc11)](https://pub.dev/packages/yandex_smart_captcha/score) [![Codecov](https://img.shields.io/codecov/c/github/yom-ko/yandex-smart-captcha?color=44cc11&logo=codecov)](https://codecov.io/github/yom-ko/yandex-smart-captcha) [![Dart Package Docs](https://img.shields.io/badge/documentation-latest-blue.svg)](https://pub.dev/documentation/yandex_smart_captcha/latest) [![License: MIT](https://img.shields.io/badge/license-MIT-purple.svg)](https://opensource.org/licenses/MIT) ![Static Badge](https://img.shields.io/badge/NO_SLOP-foundation-555?labelColor=935513) ![Static Badge](https://img.shields.io/badge/HUMAN-reviewed-555?labelColor=f9d9b3)

This package makes it easy to integrate Yandex SmartCaptcha into Flutter-based Android, iOS, and web apps. On Android and iOS, it uses a native in-app WebView. On the web, it uses a DOM element and JavaScript interop. To learn more about the Yandex SmartCaptcha service, visit its [official page](https://yandex.cloud/en/services/smartcaptcha).

## Motivation

One day at work, I urgently needed to integrate Yandex SmartCaptcha into a mobile app, and the `flutter_yandex_smartcaptcha` package came to the rescue. However, I discovered a serious bug and reported it to the author. When they didn't respond, I decided to create a similar package myself and learn how to publish packages on pub.dev in the process. End of story.

## Usage

Super simple! Here's the minimal example:

```dart
YandexSmartCaptcha(
  config: CaptchaConfig(
    clientKey: 'your-client-key',
  ),
  onChallengeSolved: (token) {
    // Send the token out for verification.
  },
)
```

In most cases, you only need the `YandexSmartCaptcha` and `CaptchaConfig` classes. `CaptchaController` is optional and useful when you need to trigger validation, reset, or reload the widget programmatically.

* On mobile, the parent widget of `YandexSmartCaptcha` should provide enough vertical space to accommodate both the "I'm not a robot" block and the challenge popup, as they are rendered within a single WebView.
* On the web, the parent widget only needs to provide enough space for the "I'm not a robot" block (around 118px high and at least 300px wide), because Yandex fully controls the challenge popup.

### Web support

> **Note:** The `YandexSmartCaptcha` widget automatically injects the Yandex SmartCaptcha script element when mounted, so you don't need to add it to your app's `index.html`.

On the web, `YandexSmartCaptcha` provides a host element for the Yandex SmartCaptcha HTML widget (aka "I'm not a robot" block). Use standard layout widgets such as `Center`, `Padding`, or `SizedBox` to control its position. Yandex fully controls the challenge popup's UI and behavior – just as it does on a regular website.

> **Note:** The height of `YandexSmartCaptcha` is calculated by the SmartCaptcha script and cannot be set directly. The resulting height is usually appropriate, but you can further adjust the widget's displayed size using `Transform.scale`, if needed.

In invisible mode, `YandexSmartCaptcha` takes no space on the web, and SmartCaptcha loads as soon as the widget is mounted, regardless of where it's placed or whether it's visible on screen. The DPN badge is positioned relative to the browser window.

Certain `CaptchaConfig`/`YandexSmartCaptcha` parameters (marked with `*` in the tables below) are only applicable to native platforms and have no effect on web. All other parameters, callbacks, and `CaptchaController` members remain available.

The web implementation is compatible with [WebAssembly (Wasm)](https://webassembly.org/).

### Android support

`flutter_inappwebview_android` 1.1.3 uses a legacy ProGuard configuration that AGP 9 rejects. If your Android build fails with `getDefaultProguardFile('proguard-android.txt')`, add this temporary workaround to your `android/gradle.properties`:

```properties
android.r8.proguardAndroidTxt.disallowed=false
```

The legacy configuration can reduce release optimization. Remove it once the dependency is [fixed](https://github.com/pichillilorenzo/flutter_inappwebview/issues/2852).

### CaptchaConfig parameters

An immutable configuration for SmartCaptcha JavaScript options and WebView content.

> Ignored on web: `useWebViewMode`, `initialScale`, `allowUserScaling`, `maximumScale`.

| Parameter             | Required | Default       | Description                                                                               |
| :-------------------- | :------: | :------------ | :---------------------------------------------------------------------------------------- |
| `clientKey`           |    ✔     |               | The client-side key passed to SmartCaptcha.                                               |
| `language`            |          | `ru`          | The language used by the SmartCaptcha's UI.                                               |
| `alwaysShowChallenge` |          | `false`       | Whether SmartCaptcha should always display a challenge (normally used for testing).       |
| `useInvisibleMode`    |          | `false`       | Whether SmartCaptcha should run in invisible mode – without the "I'm not a robot" block.  |
| `badgePosition`       |          | `bottomRight` | The position of the Data Processing Notice (DPN) badge when `useInvisibleMode` is `true`. |
| `hideBadge`           |          | `false`       | Whether to hide the DPN badge when `useInvisibleMode` is `true`.                          |
| `useWebViewMode`*     |          | `true`        | Whether to enable a special mobile WebView optimization mode.                             |
| `initialScale`*       |          | `1.0`         | The initial scale factor for the WebView content.                                         |
| `allowUserScaling`*   |          | `false`       | Whether the user can scale the WebView content with gestures.                             |
| `maximumScale`*       |          | `3.0`         | The maximum scale factor when `allowUserScaling` is `true`.                               |

### YandexSmartCaptcha parameters

Flutter-level UI customization, callbacks, and an optional controller.

> Ignored on web: `backgroundColor`, `loadingIndicator`, `onNavigationRequest`, `baseUrl`.

| Parameter              | Required | Default | Description                                                                                             |
| :--------------------- | :------: | :------ | :------------------------------------------------------------------------------------------------------ |
| `config`               |    ✔     |         | The configuration for this SmartCaptcha instance.                                                       |
| `onChallengeSolved`    |    ✔     |         | Called when the user successfully solves a challenge.                                                   |
| `backgroundColor`*     |          | `null`  | The background color of the SmartCaptcha container.                                                     |
| `loadingIndicator`*    |          | `null`  | A custom widget displayed while SmartCaptcha is initializing.                                           |
| `onCaptchaReady`       |          | `null`  | Called when SmartCaptcha is fully loaded and initialized.                                               |
| `onChallengeShown`     |          | `null`  | Called when the challenge popup becomes visible.                                                        |
| `onChallengeHidden`    |          | `null`  | Called when the challenge popup is hidden or dismissed.                                                 |
| `onTokenExpired`       |          | `null`  | Called when the validation token expires after the challenge is successfully solved.                    |
| `onNetworkError`       |          | `null`  | Called when a network error occurs while loading or executing the SmartCaptcha script.                  |
| `onJavaScriptError`    |          | `null`  | Called when a JavaScript error occurs while loading or executing the SmartCaptcha script.               |
| `onNavigationRequest`* |          | `null`  | Intercepts main-frame navigations inside the WebView. Default `null` value blocks all such navigations. |
| `controller`           |          | `null`  | A controller for programmatically interacting with the SmartCaptcha instance.                           |
| `baseUrl`*             |          | `null`  | An absolute HTTP(S) URL used for domain validation and resolving origin policy issues.                  |

To let users open links such as Privacy Notice without replacing the captcha on Android and iOS, launch `onNavigationRequest` URLs externally and return `false` to cancel WebView navigation. See the [example](https://github.com/yom-ko/yandex-smart-captcha/blob/main/example/lib/main.dart).

### CaptchaController properties and methods

Access to SmartCaptcha's readiness state and imperative operations.

| Member      | Description                                                                          |
| :---------- | :----------------------------------------------------------------------------------- |
| `isReady`   | A `ValueListenable<bool>` that is `true` once SmartCaptcha is ready for interaction. |
| `execute()` | Starts user validation in invisible mode.                                            |
| `reset()`   | Resets the SmartCaptcha widget to its initial state.                                 |
| `destroy()` | Removes the SmartCaptcha HTML widget and its associated event listeners.             |
| `reload()`  | Reloads SmartCaptcha from scratch, e.g., to retry after an error.                    |
| `dispose()` | Releases the controller's resources.                                                 |

The same members are available on all supported platforms.

## Screenshots

1. SmartCaptcha on a test screen (Android):

<div>
  <img
    src="https://raw.githubusercontent.com/yom-ko/yandex-smart-captcha/refs/heads/main/assets/images/screen_1.webp"
    alt="The initial state of the Yandex SmartCaptcha container with the 'I'm not a robot' block."
    width="250">
  <img
    src="https://raw.githubusercontent.com/yom-ko/yandex-smart-captcha/refs/heads/main/assets/images/screen_2.webp"
    alt="The initial state of the Yandex SmartCaptcha popup, featuring a challenge for the user to solve."
    width="250">
  <img
    src="https://raw.githubusercontent.com/yom-ko/yandex-smart-captcha/refs/heads/main/assets/images/screen_3.webp"
    alt="The state of the Yandex SmartCaptcha container with the 'I'm not a robot' box checked, after the user successfully solved the challenge."
    width="250">
</div><br/>

2. SmartCaptcha in a real-world application (Android):

<div>
  <img
    src="https://raw.githubusercontent.com/yom-ko/yandex-smart-captcha/refs/heads/main/assets/images/screen_laz_1.webp"
    alt="The initial state of the Yandex SmartCaptcha container with the 'I'm not a robot' block, as seen in a real-world application."
    width="250">
  <img
    src="https://raw.githubusercontent.com/yom-ko/yandex-smart-captcha/refs/heads/main/assets/images/screen_laz_2.webp"
    alt="The initial state of the Yandex SmartCaptcha popup, featuring a challenge for the user to solve in a real-world application."
    width="250">
</div><br/>

3. SmartCaptcha on a test screen (Chrome):

<div>
  <img
    src="https://raw.githubusercontent.com/yom-ko/yandex-smart-captcha/refs/heads/main/assets/images/screen_web.webp"
    alt="The initial state of the Yandex SmartCaptcha popup, featuring a challenge for the user to solve. Chrome browser."
    width="250">
</div>

# WKWebView high-refresh-rate test

Minimal, independently runnable tests for `requestAnimationFrame` pacing in native macOS `WKWebView`, with Electron/Chromium as a control.

The native harness has three modes:

- `default`: untouched public `WKWebView` configuration
- `private-unlocked`: sets private WebKit feature `PreferPageRenderingUpdatesNear60FPSEnabled` to `false`
- `private-locked`: sets the same feature to `true`

The private modes are for diagnostics and direct-distribution experiments. They are **unsupported and not Mac App Store safe**.

## Reproduced result

Tested August 12, 2026:

- macOS 26.6.1 (25G76)
- MacBook Pro Mac17,7, Apple M5 Max
- Built-in 120 Hz ProMotion display
- Low Power Mode off, application focused and unobscured
- Xcode 26.6, macOS 26.5 SDK
- Electron 43.4.0 / Chromium control

| Harness | Mode | Measured rAF rate |
|---|---|---:|
| Native WKWebView | Default | 60 FPS |
| Native WKWebView | Private unlocked | 120 FPS |
| Native WKWebView | Private locked | 60 FPS |
| Electron/Chromium | Default | 120 FPS |

This demonstrates that, on this configuration, macOS 26 does **not** uncap `WKWebView` by default and the private preference is **not** ignored.

## Run the native WKWebView test

No third-party dependencies:

```sh
cd native-wkwebview
swift run -c release WKWebViewFPSTest --mode default
swift run -c release WKWebViewFPSTest --mode private-unlocked
swift run -c release WKWebViewFPSTest --mode private-locked
```

Quit between modes. Keep the window focused for at least 15 seconds and reset statistics after moving it between displays, resizing, or entering fullscreen.

The harness reports current/minimum/average/maximum FPS, focus and visibility, OS/build, WebKit framework version, power state, and public AppKit/CoreGraphics display information.

## Run the Electron control

Requires Node.js 22.12 or newer:

```sh
cd electron
npm ci
npm start
```

Electron establishes whether the display and macOS compositor can deliver the native refresh rate independently of WebKit.

## Interpretation

| Default | Private unlocked | Private locked | Meaning |
|---|---|---|---|
| Native rate | Same | Near 60 | Default uncapped; preference still controls pacing |
| Native rate | Same | Same/native | Default uncapped; preference apparently ignored |
| Near 60 | Native rate | Near 60 | Default capped; private workaround functions |
| Near 60 | Near 60 | Near 60 | Check display mode, power/window throttling, or changed private SPI |

On ProMotion, `CGDisplayMode.refreshRate` may be zero because the cadence is variable or unreported. Use the selected Displays setting and `NSScreen.maximumFramesPerSecond` as supporting evidence.

## Current evidence

- WebKit enabled `PreferPageRenderingUpdatesNear60FPSEnabled` by default in [WebKit bug 224133](https://bugs.webkit.org/show_bug.cgi?id=224133), citing compatibility and power.
- [WebKit bug 294338](https://bugs.webkit.org/show_bug.cgi?id=294338) remains open and requests supported high-refresh WKWebView behavior. A July 21, 2026 physical-device report describes approximately 60 FPS by default and 120 FPS when the private preference is disabled.
- [WebKit bug 272226](https://bugs.webkit.org/show_bug.cgi?id=272226) records related macOS 26 embedded-web-content inconsistencies.
- Apple exposes display capability through [`NSScreen.maximumFramesPerSecond`](https://developer.apple.com/documentation/appkit/nsscreen/maximumframespersecond), but provides no public WKWebView frame-rate control.

See [RESEARCH.md](RESEARCH.md) for the provenance audit behind the conflicting macOS 26 claim.

## Distribution implications

The private workaround does not inherently prevent Developer ID signing. It may be usable in software distributed directly, through Steam, internally, or through another non-App-Store channel. It remains fragile because private selectors can change without notice.

Apple states that notarization is an automated malware and code-signing check, **not App Review**. A successfully notarized build is not thereby App-Store-compliant. See [Apple's notarization documentation](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).

Mac App Store submissions must use only public APIs under [App Review Guideline 2.5.1](https://developer.apple.com/app-store/review/guidelines/). An App Store build should completely exclude the private implementation and selector strings, not merely leave the feature disabled at runtime.

## Reporting another result

Please open a result report with the exact OS build, hardware, display and selected refresh rate, power state, Xcode/SDK, and all three native measurements. Results from future macOS releases are especially useful.

## License

MIT


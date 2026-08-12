# Research notes

## Why this repository exists

The README for [`userFRM/tauri-plugin-macos-fps`](https://github.com/userFRM/tauri-plugin-macos-fps) states that Apple removed the WKWebView 60 FPS cap in macOS 26, that native refresh is the default, and that `PreferPageRenderingUpdatesNear60FPSEnabled` has no observable effect.

Those statements were not reproducible on macOS 26.6.1.

## Provenance of the macOS 26 claim

Repository history shows that the claim was introduced in [commit `9c19297`](https://github.com/userFRM/tauri-plugin-macos-fps/commit/9c19297eafdcabeca685789454239085d58e0252) on March 7, 2026. The commit message reports a local macOS 26.3.1 test on 120 Hz and 165 Hz displays and is co-authored by Claude Opus 4.6.

The commit does not link an Apple release note, WebKit changeset, resolved WebKit bug, raw logs, screenshots, or separately archived default and modified builds. The project's [changelog](https://github.com/userFRM/tauri-plugin-macos-fps/blob/main/CHANGELOG.md) repeats the local-test assertion.

## Test-design caveat

The repository's example application registers the plugin during startup. Its `on_webview_ready` hook immediately sets the private preference to the unlocked state, and the page initializes its UI state as “FPS Unlocked.” Consequently, launching that example does not measure an untouched default WKWebView.

The button can subsequently request locked and unlocked states, but a true default control requires a separate run with the plugin omitted or its automatic behavior disabled. The repository does not include preserved output from such a control.

The implementation also contains no macOS 26 version check: it continues to call the private setter on every supported macOS version. Calling it a macOS 26 “no-op” is therefore a claim about observed WebKit behavior, not what the plugin code does.

## Contradictory evidence

[WebKit bug 294338](https://bugs.webkit.org/show_bug.cgi?id=294338) remains open. On July 21, 2026, a contributor reported that disabling the internal preference allowed physical-device WKWebView to reach 120 FPS while default behavior remained around 60 FPS. That is the same result reproduced by this repository's native harness on August 12, 2026.

No official Apple or WebKit source was found that says WKWebView became uncapped by default in macOS 26.

## What can safely be concluded

The blanket statement “WKWebView is uncapped by default on macOS 26+” is false. It may describe a particular machine, wrapper configuration, linked-SDK compatibility mode, display configuration, or transient OS release, but it is not a reliable platform guarantee.

Possible reasons for different results include:

- the private preference was already modified by wrapper/plugin lifecycle code;
- the supposed default test was not a fresh untouched configuration;
- linked SDK or deployment-target compatibility behavior differed;
- Safari, installed web-app, and embedded WKWebView behavior were conflated;
- display negotiation, ProMotion variability, focus, occlusion, or power state differed;
- behavior changed between macOS 26 point releases.

This repository intentionally records exact environment data and keeps the default and private modes explicit so future point-release behavior can be compared.


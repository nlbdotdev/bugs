# Native WKWebView harness

```sh
swift run -c release WKWebViewFPSTest --mode default
swift run -c release WKWebViewFPSTest --mode private-unlocked
swift run -c release WKWebViewFPSTest --mode private-locked
```

`default` does not call private API. The other modes use unsupported WebKit SPI isolated in `Sources/PrivateFPSOverride/PrivateFPSOverride.m` and are not Mac App Store safe.


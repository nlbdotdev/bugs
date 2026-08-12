import AppKit
import CoreGraphics
import Darwin
import PrivateFPSOverride
import WebKit

func decodeCString(_ bytes: [CChar]) -> String {
    String(decoding: bytes.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
}

enum TestMode: String {
    case `default`
    case privateUnlocked = "private-unlocked"
    case privateLocked = "private-locked"

    static func parse() -> TestMode {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--mode"), arguments.indices.contains(index + 1),
              let mode = TestMode(rawValue: arguments[index + 1]) else {
            return .default
        }
        return mode
    }
}

func sysctlString(_ name: String) -> String {
    var size = 0
    guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return "unavailable" }
    var bytes = [CChar](repeating: 0, count: size)
    guard sysctlbyname(name, &bytes, &size, nil, 0) == 0 else { return "unavailable" }
    return decodeCString(bytes)
}

func webKitVersion() -> String {
    let path = "/System/Library/Frameworks/WebKit.framework"
    guard let info = Bundle(path: path)?.infoDictionary else { return "unavailable" }
    let short = info["CFBundleShortVersionString"] as? String ?? "?"
    let build = info["CFBundleVersion"] as? String ?? "?"
    return "\(short) (\(build))"
}

func displayInfo(for screen: NSScreen?) -> [String: Any] {
    guard let screen else { return ["display": "No NSScreen available"] }
    let numberKey = NSDeviceDescriptionKey("NSScreenNumber")
    let displayID = (screen.deviceDescription[numberKey] as? NSNumber)?.uint32Value
    let mode = displayID.flatMap(CGDisplayCopyDisplayMode)
    let reportedRefresh = mode?.refreshRate ?? 0

    return [
        "display": screen.localizedName,
        "displayID": displayID.map(String.init) ?? "unavailable",
        "maximumFramesPerSecond": screen.maximumFramesPerSecond,
        "modeRefreshHz": reportedRefresh > 0 ? String(format: "%.3f", reportedRefresh) : "0/variable-or-unreported",
        "minimumRefreshIntervalMs": String(format: "%.3f", screen.minimumRefreshInterval * 1_000),
        "maximumRefreshIntervalMs": String(format: "%.3f", screen.maximumRefreshInterval * 1_000),
        "displayUpdateGranularityMs": String(format: "%.3f", screen.displayUpdateGranularity * 1_000),
        "scaleFactor": screen.backingScaleFactor,
        "pixelSize": mode.map { "\($0.pixelWidth)x\($0.pixelHeight)" } ?? "unavailable",
    ]
}

func jsonString(_ object: Any) -> String {
    guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
          let string = String(data: data, encoding: .utf8) else { return "{}" }
    return string
}

final class AppDelegate: NSObject, NSApplicationDelegate, WKNavigationDelegate, NSWindowDelegate {
    private let mode = TestMode.parse()
    private var window: NSWindow!
    private var webView: WKWebView!
    private var stateTimer: Timer?
    private var privateResult = "not requested (public/default path)"

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMenus()

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = self

        if mode != .default {
            var message = [CChar](repeating: 0, count: 256)
            let enabled = mode == .privateLocked
            let success = FPSSetPreferPageRenderingUpdatesNear60(
                Unmanaged.passUnretained(webView).toOpaque(), enabled, &message, message.count
            )
            privateResult = "\(success ? "success" : "FAILED"): \(decodeCString(message))"
        }

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 780),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "WKWebView FPS Test — \(mode.rawValue)"
        window.contentView = webView
        window.delegate = self
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        webView.loadHTMLString(makeHTML(initialInfo: nativeInfo()), baseURL: nil)
        stateTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pushNativeState() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        stateTimer?.invalidate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func windowDidChangeScreen(_ notification: Notification) { pushNativeState() }
    func windowDidEnterFullScreen(_ notification: Notification) { pushNativeState() }
    func windowDidExitFullScreen(_ notification: Notification) { pushNativeState() }

    private func nativeInfo() -> [String: Any] {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let versionString = "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        let compiler: String
#if compiler(>=6.2)
        compiler = "Swift >= 6.2"
#elseif compiler(>=6.0)
        compiler = "Swift 6.0–6.1"
#else
        compiler = "Swift < 6.0"
#endif
        var result: [String: Any] = [
            "testMode": mode.rawValue,
            "privateOverride": privateResult,
            "privateAPINotice": mode == .default ? "none used" : "DEVELOPMENT ONLY — NOT APP-STORE-SAFE",
            "os": "macOS \(versionString) (\(sysctlString("kern.osversion")))",
            "kernel": sysctlString("kern.osrelease"),
            "hardwareModel": sysctlString("hw.model"),
            "architecture": sysctlString("hw.machine"),
            "webKitFramework": webKitVersion(),
            "compiler": compiler,
            "deploymentTarget": "macOS 13 (Swift package manifest)",
            "lowPowerMode": ProcessInfo.processInfo.isLowPowerModeEnabled,
            "nativeAppActive": NSApp.isActive,
            "nativeWindowKey": window?.isKeyWindow ?? false,
            "nativeWindowVisible": window?.isVisible ?? false,
            "nativeWindowOccluded": !(window?.occlusionState.contains(.visible) ?? false),
            "nativeFullscreen": window?.styleMask.contains(.fullScreen) ?? false,
        ]
        result.merge(displayInfo(for: window?.screen ?? NSScreen.main)) { _, new in new }
        return result
    }

    private func pushNativeState() {
        let script = "window.__nativeUpdate && window.__nativeUpdate(\(jsonString(nativeInfo())))"
        webView?.evaluateJavaScript(script, completionHandler: nil)
    }

    private func installMenus() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit WKWebView FPS Test", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let viewItem = NSMenuItem()
        main.addItem(viewItem)
        let viewMenu = NSMenu(title: "View")
        viewMenu.addItem(withTitle: "Toggle Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f").keyEquivalentModifierMask = [.control, .command]
        viewItem.submenu = viewMenu
        NSApp.mainMenu = main
    }

    private func makeHTML(initialInfo: [String: Any]) -> String {
        let template = #"""
<!doctype html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<style>
:root { color-scheme: dark; font: 14px -apple-system, BlinkMacSystemFont, sans-serif; background: #090b10; color: #e8edf5; }
body { margin: 0; padding: 22px; }
.top { display: grid; grid-template-columns: 1.1fr 1fr; gap: 18px; }
.panel { background: #121722; border: 1px solid #273044; border-radius: 12px; padding: 18px; }
.fps { font-size: 96px; line-height: 1; font-variant-numeric: tabular-nums; font-weight: 750; color: #65e6a7; }
.label { color: #94a1b8; text-transform: uppercase; letter-spacing: .08em; }
.stats { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; margin-top: 14px; }
.stat strong { display: block; font-size: 27px; font-variant-numeric: tabular-nums; }
#stage { height: 160px; margin: 18px 0; border-radius: 10px; overflow: hidden; position: relative; background: linear-gradient(110deg,#15243c,#24193b); }
#orb { width: 74px; height: 74px; border-radius: 50%; position: absolute; top: 43px; background: radial-gradient(circle at 35% 30%,white,#4af,#714bd8 72%); box-shadow: 0 0 38px #4af8; will-change: transform; }
table { border-collapse: collapse; width: 100%; font: 12px ui-monospace, SFMono-Regular, Menlo, monospace; }
td { padding: 4px 7px; border-bottom: 1px solid #20283a; vertical-align: top; overflow-wrap: anywhere; }
td:first-child { width: 31%; color: #9cacbe; }
.warning { color: #ffcc66; font-weight: 650; }
button { color: #e8edf5; background: #27334a; border: 0; padding: 9px 13px; border-radius: 7px; margin: 12px 8px 0 0; }
</style></head>
<body>
<div class="top">
  <section class="panel">
    <div class="label">requestAnimationFrame</div><div><span id="fps" class="fps">—</span> FPS</div>
    <div class="stats">
      <div class="stat"><span class="label">Min</span><strong id="min">—</strong></div>
      <div class="stat"><span class="label">Average</span><strong id="avg">—</strong></div>
      <div class="stat"><span class="label">Max</span><strong id="max">—</strong></div>
    </div>
    <div id="stage"><div id="orb"></div></div>
    <div>Sample windows: <span id="samples">0</span> · rAF interval min/max: <span id="intervals">—</span> ms</div>
    <button onclick="resetStats()">Reset statistics</button>
    <button onclick="location.reload()">Reload page</button>
  </section>
  <section class="panel"><div class="label">Runtime state</div><table id="runtime"></table></section>
</div>
<section class="panel" style="margin-top:18px"><div class="label">Native host / display (public APIs)</div><table id="native"></table></section>
<script>
const initialNative = __NATIVE_INFO__;
let samples = [], frameCount = 0, windowStart = performance.now(), lastFrame = 0, intervalMin = Infinity, intervalMax = 0, start = windowStart;
const $ = id => document.getElementById(id);
function rows(object) { return Object.entries(object).map(([k,v]) => `<tr><td>${k}</td><td>${String(v)}</td></tr>`).join(''); }
function runtime() {
  $('runtime').innerHTML = rows({
    visibilityState: document.visibilityState,
    documentHasFocus: document.hasFocus(),
    pageFullscreen: !!document.fullscreenElement,
    userAgent: navigator.userAgent,
    platform: navigator.platform,
    devicePixelRatio: devicePixelRatio,
    viewportCSSPixels: `${innerWidth}x${innerHeight}`,
    elapsedSeconds: ((performance.now()-start)/1000).toFixed(1)
  });
}
window.__nativeUpdate = info => { $('native').innerHTML = rows(info); runtime(); };
window.__nativeUpdate(initialNative);
function resetStats() { samples=[]; frameCount=0; windowStart=performance.now(); intervalMin=Infinity; intervalMax=0; $('min').textContent=$('avg').textContent=$('max').textContent='—'; $('samples').textContent='0'; }
function frame(now) {
  if (lastFrame) { const d=now-lastFrame; intervalMin=Math.min(intervalMin,d); intervalMax=Math.max(intervalMax,d); }
  lastFrame=now; frameCount++;
  const travel = Math.max(1, $('stage').clientWidth - 74);
  const phase = (now % 2400) / 2400;
  $('orb').style.transform = `translateX(${(0.5-0.5*Math.cos(phase*Math.PI*2))*travel}px)`;
  const elapsed=now-windowStart;
  if (elapsed >= 1000) {
    const fps=frameCount*1000/elapsed;
    samples.push(fps);
    if (samples.length > 600) samples.shift();
    $('fps').textContent=fps.toFixed(1);
    $('min').textContent=Math.min(...samples).toFixed(1);
    $('max').textContent=Math.max(...samples).toFixed(1);
    $('avg').textContent=(samples.reduce((a,b)=>a+b,0)/samples.length).toFixed(1);
    $('samples').textContent=samples.length;
    $('intervals').textContent=`${intervalMin.toFixed(2)} / ${intervalMax.toFixed(2)}`;
    frameCount=0; windowStart=now;
  }
  requestAnimationFrame(frame);
}
addEventListener('focus',runtime); addEventListener('blur',runtime); addEventListener('resize',runtime); document.addEventListener('visibilitychange',runtime);
requestAnimationFrame(frame);
</script></body></html>
"""#
        return template.replacingOccurrences(of: "__NATIVE_INFO__", with: jsonString(initialInfo))
    }
}

let application = NSApplication.shared
application.setActivationPolicy(.regular)
let delegate = AppDelegate()
application.delegate = delegate
application.run()

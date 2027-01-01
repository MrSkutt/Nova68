// nova68-webpage: a web page as the Mac's own WebKit lays it out, the page's own scripts not run: its picture, as a
// PNG of one pixel a point, and on the standard output a line of JSON with its address, its title, its size and where
// its links are. For NovaOS's Browser, which shows it as a page (the host starts this and reads what it gives).
//
//      nova68-webpage <address> <pixels across> <rows at most> <the PNG to write>
//
// What goes wrong is a line of JSON too, {"error": "..."}, and the exit code 1.
import AppKit
import WebKit

func told(_ what: [String: Any]) {
    let data = (try? JSONSerialization.data(withJSONObject: what)) ?? Data("{}".utf8)
    print(String(data: data, encoding: .utf8) ?? "{}")
}

func fail(_ why: String) -> Never {
    told(["error": why])
    exit(1)
}

let args = CommandLine.arguments
// (a file of this computer only when it is tried: NOVA68_WEBPAGE_FILES is set)
let files = ProcessInfo.processInfo.environment["NOVA68_WEBPAGE_FILES"] != nil
guard args.count == 5, let url = URL(string: args[1]), url.scheme == "http" || url.scheme == "https" || files && url.isFileURL,
      let across = Int(args[2]), (200...2048).contains(across), let most = Int(args[3]), (100...20000).contains(most)
else { fail("nova68-webpage <address> <pixels across> <rows at most> <the PNG to write>") }
let out = args[4]
let windowRows = 800                    // the window the page is laid out for: what "a screen high" is to it
let sliceRows = 2000                    // the picture is taken so many rows at a time

final class Loading: NSObject, WKNavigationDelegate {
    var begun = false                   // the page itself has begun to come
    var then: (() -> Void)?

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { begun = true }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { then?() }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if begun { then?() } else { fail(error.localizedDescription) }
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { fail(error.localizedDescription) }

    // What is no page (a file to download, a film, a PDF) is not shown as one
    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let kind = (response.response.mimeType ?? "").lowercased()
        if response.isForMainFrame && !(kind == "text/html" || kind == "application/xhtml+xml" || kind == "text/plain" || kind.hasPrefix("image/")) {
            decisionHandler(.cancel)
            fail("not a page: " + kind)
        }
        decisionHandler(.allow)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)                            // (no icon in the Dock; the window is never shown)
let settings = WKWebViewConfiguration()
settings.defaultWebpagePreferences.allowsContentJavaScript = false      // the page's scripts are not run
settings.websiteDataStore = .nonPersistent()                    // nothing is kept of it: no cookies, no cache
settings.mediaTypesRequiringUserActionForPlayback = .all
let web = WKWebView(frame: NSRect(x: 0, y: 0, width: across, height: windowRows), configuration: settings)
let window = NSWindow(contentRect: NSRect(x: -30000, y: -30000, width: across, height: windowRows), styleMask: .borderless, backing: .buffered, defer: false)
window.contentView = web
let loading = Loading()
web.navigationDelegate = loading

// What is asked of the page by this program (its own scripts stay off). Before it is measured: pictures not held
// back until they are scrolled to; what stays put in the window as the page is scrolled (a bar at its top) put in the
// page once, and what stays at the window's bottom or covers it (a bar to agree to, a layer over the page) left out
let prepare = """
(() => { const high = window.innerHeight;
  document.querySelectorAll('img, iframe').forEach(i => { i.loading = 'eager' });
  for (const e of document.querySelectorAll('body *')) {
    const p = getComputedStyle(e).position;
    if (p === 'sticky') { for (const side of ['top', 'left', 'right', 'bottom']) e.style.setProperty(side, 'auto', 'important'); e.style.setProperty('position', 'relative', 'important') }
    else if (p === 'fixed') {
      const r = e.getBoundingClientRect();
      if (r.top > high / 2 || r.height > high * 0.8) e.style.setProperty('display', 'none', 'important');
      else e.style.setProperty('position', 'absolute', 'important');
    }
  }
  return document.documentElement.clientWidth })()
"""
let measure = """
(() => { const e = document.documentElement, b = document.body;
  return JSON.stringify([Math.max(e.scrollHeight, b ? b.scrollHeight : 0), Array.from(document.images).filter(i => !i.complete).length, e.clientHeight]) })()
"""
let links = """
(() => { const found = [];
  for (const a of document.links) {
    if (!/^(https?|file):/.test(a.href)) continue;
    for (const r of a.getClientRects()) {
      if (r.width < 2 || r.height < 2 || found.length >= 4000) continue;
      found.push([Math.round(r.left + scrollX), Math.round(r.top + scrollY), Math.round(r.width), Math.round(r.height), a.href]);
    }
  }
  return JSON.stringify(found) })()
"""

var rows = windowRows
var step = windowRows                                           // what the window shows of the page: less by a scroll bar along its bottom

func numbers(_ result: Any?) -> [Int] {
    guard let text = result as? String, let data = text.data(using: .utf8), let list = try? JSONSerialization.jsonObject(with: data) as? [Any] else { return [] }
    return list.map { ($0 as? NSNumber)?.intValue ?? 0 }
}

// The picture: the page scrolled a window's height at a time (it stays laid out for that window), what the window
// shows of it drawn into one picture of a pixel a point (a scroll bar along the window's bottom, where the page
// is wider than it, is left out: each time the rows above it)
func picture(into drawn: CGContext, at top: Int, then: @escaping () -> Void) {
    web.evaluateJavaScript("window.scrollTo(0, \(top)); Math.round(window.scrollY)") { result, _ in
        let at = (result as? NSNumber)?.intValue ?? top
        let how = WKSnapshotConfiguration()
        how.rect = NSRect(x: 0, y: 0, width: across, height: windowRows)
        how.afterScreenUpdates = true
        web.takeSnapshot(with: how) { image, error in
            guard let slice = image?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { fail("no picture of the page: " + (error?.localizedDescription ?? "")) }
            let part = step < windowRows ? slice.cropping(to: CGRect(x: 0, y: 0, width: slice.width, height: slice.height * step / windowRows)) ?? slice : slice
            drawn.draw(part, in: CGRect(x: 0, y: rows - at - step, width: across, height: part === slice ? windowRows : step))
            if at + step >= rows || at < top { then() } else { picture(into: drawn, at: at + step, then: then) }
        }
    }
}

func finish() {
    web.evaluateJavaScript("window.scrollTo(0, 0); " + links) { found, _ in
        var places: [[Any]] = []
        if let text = found as? String, let data = text.data(using: .utf8), let list = try? JSONSerialization.jsonObject(with: data) as? [[Any]] { places = list }
        guard let drawn = CGContext(data: nil, width: across, height: rows, bitsPerComponent: 8, bytesPerRow: across * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { fail("no room for the picture") }
        drawn.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        drawn.fill(CGRect(x: 0, y: 0, width: across, height: rows))
        drawn.interpolationQuality = .high
        picture(into: drawn, at: 0) {
            guard let whole = drawn.makeImage(), let png = NSBitmapImageRep(cgImage: whole).representation(using: .png, properties: [:]) else { fail("no picture of the page") }
            do { try png.write(to: URL(fileURLWithPath: out)) } catch { fail("the picture could not be written: " + error.localizedDescription) }
            told(["address": web.url?.absoluteString ?? url.absoluteString, "title": web.title ?? "", "width": across, "rows": rows, "links": places])
            exit(0)
        }
    }
}

// Waited for: its pictures (a few seconds at most); then its height is what it is
var waited = 0
func settle() {
    web.evaluateJavaScript(measure) { result, _ in
        let now = numbers(result)
        waited += 1
        if now.count > 1 && now[1] > 0 && waited < 20 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: settle)
        } else {
            rows = max(1, min(most, now.first ?? windowRows))
            if now.count > 2 && now[2] >= windowRows - 40 && now[2] < windowRows { step = now[2] }
            finish()
        }
    }
}

var gone = false
loading.then = {
    if gone { return }
    gone = true
    web.evaluateJavaScript(prepare) { inside, _ in
        // (a scroll bar at the window's side takes of its width: the window that much wider, the picture without it)
        let bar = across - ((inside as? NSNumber)?.intValue ?? across)
        if bar > 0 && bar < 40 {
            window.setContentSize(NSSize(width: across + bar, height: windowRows))
            web.frame = NSRect(x: 0, y: 0, width: across + bar, height: windowRows)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: settle)
    }
}
if url.isFileURL { web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent()) } else { web.load(URLRequest(url: url, timeoutInterval: 20)) }
// A page whose last parts never come is shown as far as it has come; one that never begins is not
DispatchQueue.main.asyncAfter(deadline: .now() + 12) { if loading.begun && !gone { web.stopLoading(); loading.then?() } }
DispatchQueue.main.asyncAfter(deadline: .now() + 20) { if !loading.begun { fail("no answer") } }
DispatchQueue.main.asyncAfter(deadline: .now() + 30) { fail("the page took too long") }
app.run()

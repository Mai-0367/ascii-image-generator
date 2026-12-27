import AppKit
import WebKit
import CoreText
import CoreML
import Vision
import UniformTypeIdentifiers

// 按真实字重挑字体（和浏览器的 300/400/700 对应）
func bundledFont(_ n: String) -> NSFont? { Bundle.main.url(forResource: n, withExtension: "ttf")
  .flatMap { (CTFontManagerCreateFontDescriptorsFromURL($0 as CFURL) as? [CTFontDescriptor])?.first }
  .map { CTFontCreateWithFontDescriptor($0, 1000, nil) as NSFont } }
var bundled = ["Zihui": bundledFont("Zihui"), "ZihuiSym": bundledFont("ZihuiSym")]
var fontCache: [String: NSFont?] = [:]
func pickFont(_ family: String, _ weight: Int) -> NSFont? {
  if let b = bundled[family] { return b }
  let key = "\(family)|\(weight)"; if let c = fontCache[key] { return c }
  let want = weight < 350 ? -0.4 : weight > 600 ? 0.4 : 0.0
  var best: NSFont?, bd = 9.0
  for m in NSFontManager.shared.availableMembers(ofFontFamily: family) ?? [] {
    guard let n = m[0] as? String, let tr = m[3] as? UInt, tr & (NSFontTraitMask.italicFontMask.rawValue | NSFontTraitMask.condensedFontMask.rawValue) == 0, let f = NSFont(name: n, size: 1000) else { continue }
    let w = ((CTFontCopyTraits(f) as NSDictionary)[kCTFontWeightTrait as String] as? NSNumber)?.doubleValue ?? 0
    if abs(w - want) < bd - 0.001 { bd = abs(w - want); best = f }
  }
  fontCache[key] = best; return best
}
// 每个字的真实轮廓：1000 单位/em，y 向下
func outline(_ s: String, families: [String], weight: Int) -> [String: Any] {
  var font = NSFont.systemFont(ofSize: 1000), own = false
  for f in families {
    guard let x = pickFont(f, weight) else { continue }
    font = x
    let u = Array(s.utf16); var g = [CGGlyph](repeating: 0, count: u.count)
    if CTFontGetGlyphsForCharacters(x, u, &g, u.count) || g.first != 0 { own = f.hasPrefix("Zihui"); break }
  }
  let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: font]))
  let path = CGMutablePath()
  for run in CTLineGetGlyphRuns(line) as! [CTRun] {
    let n = CTRunGetGlyphCount(run); var g = [CGGlyph](repeating: 0, count: n), p = [CGPoint](repeating: .zero, count: n)
    CTRunGetGlyphs(run, CFRange(), &g); CTRunGetPositions(run, CFRange(), &p)
    let f = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
    for i in 0..<n { if let q = CTFontCreatePathForGlyph(f, g[i], nil) { path.addPath(q, transform: CGAffineTransform(translationX: p[i].x, y: p[i].y)) } }
  }
  if path.isEmpty { return [:] }
  // 没有粗体的字体：像浏览器一样加粗，保证导出和预览一致
  var shape: CGPath = path
  if weight > 600, !own, let r = (CTLineGetGlyphRuns(line) as! [CTRun]).first {
    let f = (CTRunGetAttributes(r) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
    let tr = CTFontCopyTraits(f) as NSDictionary, w = (tr[kCTFontWeightTrait as String] as? NSNumber)?.doubleValue ?? 0
    if w < 0.2 { shape = path.union(path.copy(strokingWithWidth: 36, lineCap: .round, lineJoin: .round, miterLimit: 2), using: .winding) }
  }
  var d = ""
  func pt(_ p: CGPoint) -> String { "\(Int(p.x.rounded())) \(Int((-p.y).rounded()))" }
  shape.applyWithBlock { e in let q = e.pointee.points
    switch e.pointee.type {
    case .moveToPoint: d += "M" + pt(q[0])
    case .addLineToPoint: d += "L" + pt(q[0])
    case .addQuadCurveToPoint: d += "Q" + pt(q[0]) + " " + pt(q[1])
    case .addCurveToPoint: d += "C" + pt(q[0]) + " " + pt(q[1]) + " " + pt(q[2])
    case .closeSubpath: d += "Z"
    @unknown default: break } }
  let b = shape.boundingBoxOfPath
  return ["d": d, "cx": b.midX, "cy": -b.midY, "w": b.width, "h": b.height]
}

func cgImage(_ b64: String) -> CGImage? {
  guard let d = Data(base64Encoded: b64), let s = CGImageSourceCreateWithData(d as CFData, nil) else { return nil }
  return CGImageSourceCreateImageAtIndex(s, 0, nil)
}
struct Fail: LocalizedError { let errorDescription: String?; init(_ s: String) { errorDescription = s } }

// SAM 2.1（Meta 开源，Apple 转成 Core ML）：看一次图，之后每点一下只要几十毫秒，全部在本机算
actor Sam {
  var enc: MLModel?, pro: MLModel?, dec: MLModel?, feat: MLFeatureProvider?
  func model(_ n: String, _ cu: MLComputeUnits = .cpuAndGPU) throws -> MLModel {
    guard let u = Bundle.main.url(forResource: n, withExtension: "mlmodelc") else { throw Fail("缺少模型 \(n)") }
    let c = MLModelConfiguration(); c.computeUnits = cu; return try MLModel(contentsOf: u, configuration: c)
  }
  func warm() throws {   // 开 App 后先在后台加载，免得第一次点要等
    if dec == nil { enc = try model("SAMEncoder", .cpuAndNeuralEngine)   // 神经网络芯片 0.14 秒，显卡要 2.9 秒
     ; pro = try model("SAMPrompt"); dec = try model("SAMDecoder")
      let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
      try look(c.makeImage()!); _ = try ask([[0.5, 0.5, 1]]); feat = nil }
  }
  func set(_ b64: String) throws {
    try warm()
    guard let im = cgImage(b64) else { throw Fail("图片读不了") }
    try look(im)
  }
  func look(_ im: CGImage) throws {
    let k = enc!.modelDescription.inputDescriptionsByName["image"]!.imageConstraint!
    feat = nil
    feat = try enc!.prediction(from: MLDictionaryFeatureProvider(dictionary: ["image": MLFeatureValue(cgImage: im, constraint: k)]))
  }
  func ask(_ pts: [[Double]]) throws -> [String: Any] {
    guard let f = feat, let pro, let dec else { throw Fail("还没看图") }
    let n = NSNumber(value: pts.count), P = try MLMultiArray(shape: [1, n, 2], dataType: .float32), L = try MLMultiArray(shape: [1, n], dataType: .int32)
    for (i, p) in pts.enumerated() { P[i * 2] = NSNumber(value: p[0] * 1024); P[i * 2 + 1] = NSNumber(value: p[1] * 1024); L[i] = NSNumber(value: Int32(p[2])) }
    let e = try pro.prediction(from: MLDictionaryFeatureProvider(dictionary: ["points": P, "labels": L]))
    let o = try dec.prediction(from: MLDictionaryFeatureProvider(dictionary: [
      "image_embedding": f.featureValue(for: "image_embedding")!, "feats_s0": f.featureValue(for: "feats_s0")!, "feats_s1": f.featureValue(for: "feats_s1")!,
      "sparse_embedding": e.featureValue(for: "sparse_embeddings")!, "dense_embedding": e.featureValue(for: "dense_embeddings")!]))
    let s = MLShapedArray<Float>(converting: o.featureValue(for: "scores")!.multiArrayValue!).scalars
    let m = MLShapedArray<Float16>(converting: o.featureValue(for: "low_res_masks")!.multiArrayValue!)
    let q = m.withUnsafeShapedBufferPointer { p, _, _ in p.map { v -> Int8 in let x = max(-127, min(127, v * 8)); return x > 0 && x < 1 ? 1 : Int8(x) } }
    return ["s": s.map(Double.init), "m": q.withUnsafeBytes { Data($0) }.base64EncodedString()]
  }
}
let sam = Sam()
// 复杂背景：系统自带的主体识别，返回黑白蒙版 PNG；没认出主体返回 nil
func subject(_ b64: String) throws -> String? {
  guard let im = cgImage(b64) else { return nil }
  let r = VNGenerateForegroundInstanceMaskRequest(), h = VNImageRequestHandler(cgImage: im); try h.perform([r])
  guard let o = r.results?.first, !o.allInstances.isEmpty else { return nil }
  let c = CIImage(cvPixelBuffer: try o.generateScaledMaskForImage(forInstances: o.allInstances, from: h))
  guard let g = CIContext().createCGImage(c, from: c.extent, format: .L8, colorSpace: CGColorSpaceCreateDeviceGray()) else { return nil }
  return NSBitmapImageRep(cgImage: g).representation(using: .png, properties: [:])?.base64EncodedString()
}

final class App: NSObject, NSApplicationDelegate, WKScriptMessageHandlerWithReply, WKUIDelegate, WKNavigationDelegate {
  var win: NSWindow!, web: WKWebView!, ready = false, pending: URL?
  let args = CommandLine.arguments
  var test: Bool { args.count >= 4 && args[1] == "--selftest" }   // --selftest 图片 输出目录 [JS]

  func applicationDidFinishLaunching(_ n: Notification) {
    menu()
    let c = WKWebViewConfiguration(); c.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "zihui")
    if test { c.websiteDataStore = .nonPersistent() }
    web = WKWebView(frame: .init(x: 0, y: 0, width: 1320, height: 860), configuration: c)
    web.uiDelegate = self; web.navigationDelegate = self
    win = NSWindow(contentRect: web.frame, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
    win.title = "ASCII图片生成"; win.minSize = .init(width: 820, height: 560); win.contentView = web
    win.center(); if !test { win.setFrameAutosaveName("main"); win.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true) }
    let u = Bundle.main.url(forResource: "ASCII图片生成", withExtension: "html")!
    web.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent())
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
  func application(_ a: NSApplication, open urls: [URL]) { if let u = urls.first { ready ? load(u) : (pending = u) } }
  func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
    ready = true
    if let u = pending { pending = nil; load(u) }
    if test { Task { await selftest() } }
  }
  func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy { a.request.url?.isFileURL == true ? .allow : .cancel }
  func load(_ u: URL) { Task { await loadAsync(u) } }
  func loadAsync(_ u: URL) async {
    guard let d = try? Data(contentsOf: u) else { return }
    _ = try? await web.callAsyncJavaScript("await zihui.load(d,n)", arguments: ["d": d.base64EncodedString(), "n": u.lastPathComponent], in: nil, contentWorld: .page)
  }
  func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame f: WKFrameInfo) async -> [URL]? {
    let o = NSOpenPanel(); o.allowedContentTypes = [.svg, .image, .font, .text]
    return await o.beginSheetModal(for: win) == .OK ? o.urls : nil
  }
  func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) async -> (Any?, String?) {
    guard let b = m.body as? [String: Any], let op = b["op"] as? String else { return (nil, "bad message") }
    if op == "glyphs", let ch = b["chars"] as? [String], let fa = b["families"] as? [String] {
      let w = b["weight"] as? Int ?? 400
      return (ch.map { outline($0, families: fa, weight: w) }, nil)
    }
    if op == "font", let id = b["id"] as? String, id.hasPrefix("ZihuiF"), let s = b["data"] as? String, let d = Data(base64Encoded: s) {   // 用户自己下载的字体
      guard let x = CTFontManagerCreateFontDescriptorFromData(d as CFData) else { return (nil, "字体打不开") }
      bundled[id] = CTFontCreateWithFontDescriptor(x, 1000, nil) as NSFont; return ("ok", nil)
    }
    do {
      if op == "sam_warm" { try await sam.warm(); return ("ok", nil) }
      if op == "sam_set", let d = b["data"] as? String { try await sam.set(d); return ("ok", nil) }
      if op == "sam_ask", let p = b["pts"] as? [[Double]] { return (try await sam.ask(p), nil) }
      if op == "subject", let d = b["data"] as? String { return (try await Task.detached { try subject(d) }.value ?? "", nil) }
    } catch { return (nil, error.localizedDescription) }
    if op == "save", let s = b["data"] as? String, let d = Data(base64Encoded: s) {
      let p = NSSavePanel(); p.nameFieldStringValue = b["name"] as? String ?? "ASCII"
      if test {   // 自测：指定目录并自动点「保存」
        p.directoryURL = URL(fileURLWithPath: args[3]); win.orderFront(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.win.endSheet(p, returnCode: .OK) }
      }
      guard await p.beginSheetModal(for: win) == .OK, let u = p.url else { return ("cancel", nil) }
      do { try d.write(to: u); if !test { NSWorkspace.shared.activateFileViewerSelecting([u]) }; return ("ok", nil) } catch { return (nil, error.localizedDescription) }
    }
    return (nil, "unknown op")
  }
  func js(_ s: String) { web.evaluateJavaScript(s) }
  @objc func openDoc() { let o = NSOpenPanel(); o.allowedContentTypes = [.svg, .image]; o.beginSheetModal(for: win) { if $0 == .OK, let u = o.url { self.load(u) } } }
  @objc func svg() { js("zihui.out('svg');0") }
  @objc func png() { js("zihui.out('png');0") }
  func menu() {
    let bar = NSMenu()
    func sub(_ t: String, _ items: [(String, Selector?, String)]) { let i = NSMenuItem(), m = NSMenu(title: t)
      for x in items { m.addItem(x.0 == "-" ? .separator() : NSMenuItem(title: x.0, action: x.1, keyEquivalent: x.2)) }; i.submenu = m; bar.addItem(i) }
    sub("ASCII图片生成", [("关于ASCII图片生成", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""), ("-", nil, ""), ("隐藏ASCII图片生成", #selector(NSApplication.hide(_:)), "h"), ("退出ASCII图片生成", #selector(NSApplication.terminate(_:)), "q")])
    sub("文件", [("打开…", #selector(openDoc), "o"), ("-", nil, ""), ("导出 SVG…", #selector(svg), "s"), ("导出 PNG…", #selector(png), "e"), ("-", nil, ""), ("关闭", #selector(NSWindow.performClose(_:)), "w")])
    sub("编辑", [("剪切", #selector(NSText.cut(_:)), "x"), ("拷贝", #selector(NSText.copy(_:)), "c"), ("粘贴", #selector(NSText.paste(_:)), "v"), ("全选", #selector(NSText.selectAll(_:)), "a")])
    sub("窗口", [("最小化", #selector(NSWindow.performMiniaturize(_:)), "m"), ("全屏", #selector(NSWindow.toggleFullScreen(_:)), "f")])
    NSApp.mainMenu = bar
  }
  // --selftest 批量目录/ 输出目录 [第几份/共几份]：逐张走完整流程，写 log.txt 和对照图
  func batch(_ dir: URL) async {
    let all = (try? FileManager.default.contentsOfDirectory(atPath: args[2]))?.filter { !$0.hasPrefix(".") }.sorted() ?? []
    let part = args.count > 4 ? args[4].split(separator: "/").compactMap { Int($0) } : [0, 1]
    for (i, f) in all.enumerated() where i % part[1] == part[0] {
      guard let d = try? Data(contentsOf: URL(fileURLWithPath: args[2]).appendingPathComponent(f)) else { continue }
      do {
        let r = try await web.callAsyncJavaScript("return await zihui.\(args.count > 5 ? args[5] : "check")(d,n)", arguments: ["d": d.base64EncodedString(), "n": f], in: nil, contentWorld: .page) as! [String: Any]
        try Data(base64Encoded: r["png"] as! String)!.write(to: dir.appendingPathComponent(f + ".png")); print(r["log"] as! String)
      } catch { print("{\"f\":\"\(f)\",\"err\":\"\(((error as NSError).userInfo["WKJavaScriptExceptionMessage"] as? String ?? error.localizedDescription).replacingOccurrences(of: "\"", with: "'"))\"}") }
      fflush(stdout)
    }
    exit(0)
  }
  func selftest() async {
    let dir = URL(fileURLWithPath: args[3])
    _ = try? await web.callAsyncJavaScript("zihui.O.auto=false", arguments: [:], in: nil, contentWorld: .page)
    var isDir: ObjCBool = false
    if FileManager.default.fileExists(atPath: args[2], isDirectory: &isDir), isDir.boolValue { await batch(dir) }
    do {
      if args[2] != "-" { await loadAsync(URL(fileURLWithPath: args[2])) }
      if args.count > 4 { _ = try await web.callAsyncJavaScript(args[4], arguments: [:], in: nil, contentWorld: .page) }
      let r = try await web.callAsyncJavaScript("const t=performance.now(),s=await zihui.makeSVG(),t2=performance.now(),p=await zihui.png64(2048);const i=zihui.info();return JSON.stringify({s,p,i:{n:i.n,real:i.real,log:window.LOG,nr:i.nr,svgMs:t2-t,pngMs:performance.now()-t2}})", arguments: [:], in: nil, contentWorld: .page) as! String
      let o = try JSONSerialization.jsonObject(with: Data(r.utf8)) as! [String: Any]
      try (o["s"] as! String).write(to: dir.appendingPathComponent("t.svg"), atomically: true, encoding: .utf8)
      try Data(base64Encoded: o["p"] as! String)!.write(to: dir.appendingPathComponent("t.png"))
      print(String(data: try JSONSerialization.data(withJSONObject: o["i"]!), encoding: .utf8)!); exit(0)
    } catch { print("FAIL", error); exit(1) }
  }
}
let app = NSApplication.shared, del = App(); app.delegate = del
app.setActivationPolicy(CommandLine.arguments.contains("--selftest") ? .accessory : .regular); app.run()

import AppKit
// 生成图标：四个字母表的字拼成一块
let S = 1024.0, r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
NSBezierPath(roundedRect: .init(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185).addClip()
for (s, x, y, c, f) in [("字",0,1,0xd8340c,"PingFang SC"),("A",1,1,0x1558d6,"Helvetica Neue"),("Ж",0,0,0x0b7d62,"Helvetica Neue"),("ع",1,0,0x8a2bb8,"Geeza Pro")] {
  NSColor(red: Double(c>>16)/255, green: Double(c>>8&255)/255, blue: Double(c&255)/255, alpha: 1).setFill()
  let q = NSRect(x: 100+Double(x)*412, y: 100+Double(y)*412, width: 412, height: 412); q.fill()
  let ft = NSFontManager.shared.font(withFamily: f, traits: .boldFontMask, weight: 9, size: 300)!
  let l = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: ft, .foregroundColor: NSColor.white]))
  let g = NSGraphicsContext.current!.cgContext; let b = CTLineGetBoundsWithOptions(l, .useGlyphPathBounds)
  let k = 262/max(b.width, b.height); g.saveGState(); g.translateBy(x: q.midX, y: q.midY); g.scaleBy(x: k, y: k); g.textPosition = .init(x: -b.midX, y: -b.midY); CTLineDraw(l, g); g.restoreGState() }
try! r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

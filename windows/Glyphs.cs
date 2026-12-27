// 每个字的真实轮廓：1000 单位/em，y 向下，和 main.swift 的 outline() 一致
using System.IO;
using System.Globalization;
using System.Text;
using System.Windows;
using System.Windows.Media;

using Brushes = System.Windows.Media.Brushes;
using FlowDirection = System.Windows.FlowDirection;
using FontFamily = System.Windows.Media.FontFamily;
using Point = System.Windows.Point;

namespace Zihui;

static class Glyphs {
  static readonly Dictionary<string, Typeface?> cache = [];
  static readonly HashSet<string> installed = Fonts.SystemFontFamilies.SelectMany(f => f.FamilyNames.Values.Append(f.Source)).ToHashSet(StringComparer.OrdinalIgnoreCase);

  // 用户自己下载的字体：每个放一个单独的临时文件夹，避免互相认错
  static readonly string own = Path.Combine(Path.GetTempPath(), "zihui-fonts-" + Environment.ProcessId);
  // 清掉以前没关干净时留下的临时字体
  static Glyphs() {
    foreach (var d in Directory.GetDirectories(Path.GetTempPath(), "zihui-fonts-*")) try {
      if (int.TryParse(d[(d.LastIndexOf('-') + 1)..], out var n) && n != Environment.ProcessId) { try { using var x = System.Diagnostics.Process.GetProcessById(n); if (x.ProcessName.Contains("ASCII")) continue; } catch (ArgumentException) { } Directory.Delete(d, true); }
    } catch { }
  }
  public static void Add(string id, byte[] data) {
    if (!System.Text.RegularExpressions.Regex.IsMatch(id, "^ZihuiF[0-9a-f]+$")) throw new ArgumentException("字体编号不对");
    var d = Path.Combine(own, id); Directory.CreateDirectory(d); var f = Path.Combine(d, data[0] == 'O' ? "font.otf" : "font.ttf"); if (!File.Exists(f)) File.WriteAllBytes(f, data);
    cache[id] = Fonts.GetTypefaces(new Uri(d + Path.DirectorySeparatorChar)).FirstOrDefault(t => t.TryGetGlyphTypeface(out var g) && g.StyleSimulations == StyleSimulations.None) ?? throw new Exception("字体打不开");
  }

  static Typeface? Pick(string family, int weight, string dir) {
    if (family.StartsWith("ZihuiF")) return cache.GetValueOrDefault(family);
    var key = family + "|" + weight; if (cache.TryGetValue(key, out var t)) return t;
    if (family is "Zihui" or "ZihuiSym") { var g = new GlyphTypeface(new Uri(Path.Combine(dir, family + ".ttf"))); t = new Typeface(new FontFamily(new Uri(dir + Path.DirectorySeparatorChar), "./" + family + ".ttf#" + g.FamilyNames.Values.First()), FontStyles.Normal, FontWeights.Normal, FontStretches.Normal); }
    else {
      var name = family switch { "sans-serif" => "Segoe UI", "serif" => "Times New Roman", "monospace" => "Consolas", "system-ui" => "Segoe UI", _ => family };
      if (installed.Contains(name)) t = new Typeface(new FontFamily(name), FontStyles.Normal, FontWeight.FromOpenTypeWeight(weight), FontStretches.Normal);
    }
    return cache[key] = t;
  }

  static bool Has(Typeface t, string s) => t.TryGetGlyphTypeface(out var g) && g.CharacterToGlyphMap.ContainsKey(char.ConvertToUtf32(s, 0));

  public static Dictionary<string, object> Outline(string s, string[] families, int weight, string dir) {
    Typeface? use = null; foreach (var f in families) { var t = Pick(f, weight, dir); if (t == null) continue; use ??= t; if (Has(t, s)) { use = t; break; } }
    use ??= new Typeface("Segoe UI");
    // FormattedText 会处理阿拉伯文等的字形变化；字体里没有的字，系统会自动找替补字体
    var ft = new FormattedText(s, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, use, 1000, Brushes.Black, 1);
    var p = ft.BuildGeometry(new Point(0, -ft.Baseline)).GetFlattenedOrCurves(); if (p.Figures.Count == 0) return [];
    var b = p.Bounds; if (b.IsEmpty) return []; var d = new StringBuilder(); void Pt(Point q) => d.Append((int)Math.Round(q.X)).Append(' ').Append((int)Math.Round(q.Y));
    foreach (var f in p.Figures) {
      d.Append('M'); Pt(f.StartPoint);
      foreach (var g in f.Segments) switch (g) {
        case LineSegment l: d.Append('L'); Pt(l.Point); break;
        case PolyLineSegment l: foreach (var q in l.Points) { d.Append('L'); Pt(q); } break;
        case QuadraticBezierSegment q: d.Append('Q'); Pt(q.Point1); d.Append(' '); Pt(q.Point2); break;
        case PolyQuadraticBezierSegment q: for (int i = 0; i + 1 < q.Points.Count; i += 2) { d.Append('Q'); Pt(q.Points[i]); d.Append(' '); Pt(q.Points[i + 1]); } break;
        case BezierSegment c: d.Append('C'); Pt(c.Point1); d.Append(' '); Pt(c.Point2); d.Append(' '); Pt(c.Point3); break;
        case PolyBezierSegment c: for (int i = 0; i + 2 < c.Points.Count; i += 3) { d.Append('C'); Pt(c.Points[i]); d.Append(' '); Pt(c.Points[i + 1]); d.Append(' '); Pt(c.Points[i + 2]); } break;
      }
      d.Append('Z');
    }
    return new() { ["d"] = d.ToString(), ["cx"] = b.X + b.Width / 2, ["cy"] = b.Y + b.Height / 2, ["w"] = b.Width, ["h"] = b.Height };
  }

  // 合并成一条路径，保留曲线
  static PathGeometry GetFlattenedOrCurves(this Geometry g) => PathGeometry.CreateFromGeometry(g);
}

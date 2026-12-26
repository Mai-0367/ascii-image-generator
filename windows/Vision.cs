// 本机识别：SAM 2.1（Meta，Apache-2.0）认物体；IS-Net（rembg 提供的 isnet-general-use，Apache-2.0）去背景
using System.IO;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.ML.OnnxRuntime;
using Microsoft.ML.OnnxRuntime.Tensors;

namespace Zihui;

static class Img {
  // 解码并缩放成 n×n 的 BGRA
  public static (byte[] px, int w, int h) Square(byte[] data, int n) {
    using var ms = new MemoryStream(data);
    BitmapSource b = BitmapFrame.Create(ms, BitmapCreateOptions.PreservePixelFormat, BitmapCacheOption.OnLoad); int w = b.PixelWidth, h = b.PixelHeight;
    if (w != n || h != n) { var v = new DrawingVisual(); RenderOptions.SetBitmapScalingMode(v, BitmapScalingMode.HighQuality); using (var c = v.RenderOpen()) c.DrawImage(b, new Rect(0, 0, n, n)); var t = new RenderTargetBitmap(n, n, 96, 96, PixelFormats.Pbgra32); t.Render(v); b = t; }
    b = new FormatConvertedBitmap(b, PixelFormats.Bgra32, null, 0); var p = new byte[n * n * 4]; b.CopyPixels(p, n * 4, 0); return (p, w, h);
  }
  public static DenseTensor<float> Tensor(byte[] p, int n, float scale, float[] mean, float[] std) {
    var a = new float[3 * n * n];
    for (int c = 0; c < 3; c++) for (int i = 0; i < n * n; i++) a[c * n * n + i] = (p[i * 4 + 2 - c] / scale - mean[c]) / std[c];
    return new(a, [1, 3, n, n]);
  }
}

sealed class Sam(string dir) {
  InferenceSession? enc, dec; readonly Dictionary<string, DenseTensor<float>> feat = []; readonly object gate = new();
  public void Warm() { lock (gate) { enc ??= new(Path.Combine(dir, "vision_encoder.onnx")); dec ??= new(Path.Combine(dir, "prompt_encoder_mask_decoder.onnx")); } }
  public void Look(byte[] img) {
    lock (gate) {
      Warm(); feat.Clear(); var (p, _, _) = Img.Square(img, 1024);
      using var r = enc!.Run([NamedOnnxValue.CreateFromTensor("pixel_values", Img.Tensor(p, 1024, 255, [.485f, .456f, .406f], [.229f, .224f, .225f]))]);
      foreach (var o in r) feat[o.Name] = o.AsTensor<float>().ToDenseTensor();
    }
  }
  public object Ask(double[][] pts) {
    lock (gate) {
      if (feat.Count == 0) throw new Exception("还没看图");
      var n = pts.Length; var P = new DenseTensor<float>([1, 1, n, 2]); var L = new DenseTensor<long>([1, 1, n]);
      for (int i = 0; i < n; i++) { P[0, 0, i, 0] = (float)pts[i][0] * 1024; P[0, 0, i, 1] = (float)pts[i][1] * 1024; L[0, 0, i] = (long)pts[i][2]; }
      var inp = feat.Select(k => NamedOnnxValue.CreateFromTensor(k.Key, k.Value)).ToList();
      inp.Add(NamedOnnxValue.CreateFromTensor("input_points", P)); inp.Add(NamedOnnxValue.CreateFromTensor("input_labels", L));
      inp.Add(NamedOnnxValue.CreateFromTensor("input_boxes", new DenseTensor<float>([1, 0, 4])));
      using var r = dec!.Run(inp);
      var s = r.First(o => o.Name == "iou_scores").AsEnumerable<float>().Select(v => (double)v).ToArray();
      var m = r.First(o => o.Name == "pred_masks").AsEnumerable<float>().Select(v => { var x = Math.Clamp(v * 8, -127, 127); return (byte)(x > 0 && x < 1 ? (sbyte)1 : (sbyte)x); }).ToArray();
      return new { s, m = Convert.ToBase64String(m) };
    }
  }
}

sealed class Cutout(string dir) {
  InferenceSession? net; const int N = 1024;
  public string Run(byte[] img) {
    net ??= new(Path.Combine(dir, "isnet-general-use.onnx")); var (p, w, h) = Img.Square(img, N); float top = 1; for (int i = 0; i < p.Length; i++) if (i % 4 < 3 && p[i] > top) top = p[i];
    using var r = net.Run([NamedOnnxValue.CreateFromTensor(net.InputMetadata.Keys.First(), Img.Tensor(p, N, top, [.5f, .5f, .5f], [1, 1, 1]))]);
    var a = r.First().AsEnumerable<float>().Take(N * N).ToArray(); float lo = a.Min(), hi = a.Max(); if (hi < .5) return "";   // 没把握就当没有主体
    var g = a.Select(v => (byte)(Math.Clamp(((v - lo) / (hi - lo) - .5f) * 2.5f + .5f, 0, 1) * 255)).ToArray(); if (g.Count(v => v > 127) < N * N * .01) return "";
    BitmapSource b = BitmapSource.Create(N, N, 96, 96, PixelFormats.Gray8, null, g, N); b = new FormatConvertedBitmap(new TransformedBitmap(b, new ScaleTransform((double)w / N, (double)h / N)), PixelFormats.Gray8, null, 0);
    var e = new PngBitmapEncoder(); e.Frames.Add(BitmapFrame.Create(b)); using var ms = new MemoryStream(); e.Save(ms); return Convert.ToBase64String(ms.ToArray());
  }
}

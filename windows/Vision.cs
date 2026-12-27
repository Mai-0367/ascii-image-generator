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
  InferenceSession? enc, dec; string[] inputs = []; IDisposableReadOnlyCollection<OrtValue>? feat; readonly object gate = new(); static readonly RunOptions go = new();
  public double LookMs, AskMs; public int Asks;
  public void Warm() { lock (gate) {
    if (dec != null) return;
    enc = new(Path.Combine(dir, "vision_encoder.onnx")); dec = new(Path.Combine(dir, "prompt_encoder_mask_decoder.onnx"));
    inputs = [.. enc.OutputNames, "input_points", "input_labels", "input_boxes"];
  } }
  public void Look(byte[] img) {
    lock (gate) {
      Warm(); var t = System.Diagnostics.Stopwatch.StartNew(); feat?.Dispose(); feat = null; var (p, _, _) = Img.Square(img, 1024);
      using var x = OrtValue.CreateTensorValueFromMemory(Img.Tensor(p, 1024, 255, [.485f, .456f, .406f], [.229f, .224f, .225f]).Buffer.ToArray(), [1, 3, 1024, 1024]);
      feat = enc!.Run(go, ["pixel_values"], [x], enc.OutputNames); LookMs = t.ElapsedMilliseconds; AskMs = Asks = 0;
    }
  }
  public object Ask(double[][] pts) {
    lock (gate) {
      if (feat == null) throw new Exception("还没看图");
      var t = System.Diagnostics.Stopwatch.StartNew(); var n = pts.Length;
      using var P = OrtValue.CreateTensorValueFromMemory(pts.SelectMany(q => new[] { (float)q[0] * 1024, (float)q[1] * 1024 }).ToArray(), [1, 1, n, 2]);
      using var L = OrtValue.CreateTensorValueFromMemory(pts.Select(q => (long)q[2]).ToArray(), [1, 1, n]);
      using var B = OrtValue.CreateTensorValueFromMemory(Array.Empty<float>(), [1, 0, 4]);
      using var r = dec!.Run(go, inputs, [.. feat, P, L, B], ["iou_scores", "pred_masks"]);
      var s = r[0].GetTensorDataAsSpan<float>().ToArray().Select(v => (double)v).ToArray(); var a = r[1].GetTensorDataAsSpan<float>(); var m = new byte[a.Length];
      for (int i = 0; i < m.Length; i++) { var x = Math.Clamp(a[i] * 8, -127, 127); m[i] = (byte)(x > 0 && x < 1 ? (sbyte)1 : (sbyte)x); }
      AskMs += t.Elapsed.TotalMilliseconds; Asks++; return new { s, m = Convert.ToBase64String(m) };
    }
  }
}

sealed class Cutout(string dir) {
  InferenceSession? net; const int N = 1024;
  readonly object gate = new();
  public void Warm() { lock (gate) net ??= new(Path.Combine(dir, "isnet-general-use.onnx")); }
  public string Run(byte[] img) {
    Warm(); var (p, w, h) = Img.Square(img, N); float top = 1; for (int i = 0; i < p.Length; i++) if (i % 4 < 3 && p[i] > top) top = p[i];
    using var r = net!.Run([NamedOnnxValue.CreateFromTensor(net!.InputMetadata.Keys.First(), Img.Tensor(p, N, top, [.5f, .5f, .5f], [1, 1, 1]))]);
    var a = r.First().AsEnumerable<float>().Take(N * N).ToArray(); float lo = a.Min(), hi = a.Max(); if (hi < .5) return "";   // 没把握就当没有主体
    var g = a.Select(v => (byte)(Math.Clamp(((v - lo) / (hi - lo) - .5f) * 2.5f + .5f, 0, 1) * 255)).ToArray(); if (g.Count(v => v > 127) < N * N * .01) return "";
    BitmapSource b = BitmapSource.Create(N, N, 96, 96, PixelFormats.Gray8, null, g, N); b = new FormatConvertedBitmap(new TransformedBitmap(b, new ScaleTransform((double)w / N, (double)h / N)), PixelFormats.Gray8, null, 0);
    var e = new PngBitmapEncoder(); e.Frames.Add(BitmapFrame.Create(b)); using var ms = new MemoryStream(); e.Save(ms); return Convert.ToBase64String(ms.ToArray());
  }
}

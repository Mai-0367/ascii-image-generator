// Windows 外壳：界面用同一个网页，系统能力（认物体、去背景、字转轮廓、存文件）在这里实现，接口和 main.swift 一致
using System.IO;
using System.Text;
using System.Text.Json;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace Zihui;

static class Program {
  [STAThread] static void Main(string[] args) {
    ApplicationConfiguration.Initialize();
    Application.ThreadException += (_, e) => MessageBox.Show("出了点问题，可以继续用；如果反复出现，把这段截图发给开发者：\n\n" + e.Exception, "ASCII图片生成");
    Application.Run(new Shell(args));
  }
}

sealed class Shell : Form {
  readonly WebView2 web = new() { Dock = DockStyle.Fill };
  readonly Label hello = new() { Dock = DockStyle.Fill, Text = "正在打开…", TextAlign = ContentAlignment.MiddleCenter, Font = new("Microsoft YaHei UI", 14) };
  static readonly string home = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ASCII图片生成"), spot = Path.Combine(home, "window.json");
  readonly string[] args; readonly string dir = AppContext.BaseDirectory;
  readonly Sam sam; readonly Cutout cut;
  bool Test => args.Length >= 3 && args[0] == "--selftest";   // --selftest 图片或- 输出目录 [JS 文件]

  // 让网页以为自己在 Mac App 里：同一个 postMessage 接口，返回 Promise
  const string Bridge = """
    (()=>{const wait=new Map();let n=0;
    chrome.webview.addEventListener('message',e=>{const{id,ok,r}=e.data,p=wait.get(id);if(!p)return;wait.delete(id);ok?p[0](r):p[1](new Error(r))});
    window.webkit={messageHandlers:{zihui:{postMessage:m=>new Promise((y,x)=>{wait.set(++n,[y,x]);chrome.webview.postMessage({id:n,m})})}}}})()
    """;

  public Shell(string[] a) {
    args = a; Text = "ASCII图片生成"; ClientSize = new(1320, 860); MinimumSize = new(840, 600); StartPosition = FormStartPosition.CenterScreen;
    var s = Screen.FromPoint(Cursor.Position).WorkingArea; Size = new(Math.Min(Width, s.Width), Math.Min(Height, s.Height));   // 小屏幕上别伸到任务栏底下
    try { Icon = Icon.ExtractAssociatedIcon(Environment.ProcessPath!); } catch { }
    sam = new(Path.Combine(dir, "models")); cut = new(Path.Combine(dir, "models")); 
    var dark = Application.SystemColorMode == SystemColorMode.Dark || Microsoft.Win32.Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 1) is 0;
    BackColor = web.DefaultBackgroundColor = dark ? Color.FromArgb(17, 18, 20) : Color.FromArgb(221, 222, 224); hello.ForeColor = dark ? Color.Gainsboro : Color.DimGray;
    Controls.Add(web); Controls.Add(hello); hello.BringToFront(); if (!Test) Restore(); FormClosing += (_, _) => Remember();
    Load += async (_, _) => await Start();
  }

  async Task Start() {
    try {
      var data = Test ? Path.Combine(Path.GetTempPath(), "zihui-test-" + Guid.NewGuid()) : home;
      await web.EnsureCoreWebView2Async(await CoreWebView2Environment.CreateAsync(null, data));
    } catch (WebView2RuntimeNotFoundException) {
      MessageBox.Show("这台电脑缺少微软的 WebView2 组件（Windows 11 自带）。\n请到 developer.microsoft.com/microsoft-edge/webview2 下载「常青版引导程序」，装好后再打开。", Text); Close(); return;
    }
    var w = web.CoreWebView2;
    w.Settings.IsStatusBarEnabled = false; w.Settings.AreDefaultContextMenusEnabled = false; w.Settings.IsZoomControlEnabled = false; w.Settings.AreBrowserAcceleratorKeysEnabled = false;
    w.SetVirtualHostNameToFolderMapping("app.zihui.example", Path.Combine(dir, "page"), CoreWebView2HostResourceAccessKind.Deny);
    w.NavigationStarting += (_, e) => { if (!e.Uri.StartsWith("https://app.zihui.example/")) e.Cancel = true; };
    w.NewWindowRequested += (_, e) => e.Handled = true;
    w.WebMessageReceived += OnMessage;
    await w.AddScriptToExecuteOnDocumentCreatedAsync(Bridge);
    var done = new TaskCompletionSource(); w.NavigationCompleted += (_, _) => done.TrySetResult();
    w.Navigate("https://app.zihui.example/index.html"); await done.Task; hello.Hide(); web.Focus();
    if (Test) { await SelfTest(); return; }
    if (args.Length > 0 && File.Exists(args[0])) await OpenImage(args[0]);   // 把图片拖到图标上，或用「打开方式」
  }

  static string Q(string s) => JsonSerializer.Serialize(s);
  async Task OpenImage(string f) => await Js($"await zihui.load({Q(Convert.ToBase64String(await File.ReadAllBytesAsync(f)))},{Q(Path.GetFileName(f))})");

  // 运行一段可以 await 的脚本并取回结果
  async Task<JsonElement> Js(string code) {
    var p = JsonSerializer.Serialize(new { expression = "(async()=>{" + code + "\n})()", awaitPromise = true, returnByValue = true });
    var r = JsonDocument.Parse(await web.CoreWebView2.CallDevToolsProtocolMethodAsync("Runtime.evaluate", p)).RootElement;
    if (r.TryGetProperty("exceptionDetails", out var e)) throw new Exception(e.GetRawText());
    return r.GetProperty("result").TryGetProperty("value", out var v) ? v : default;
  }

  async void OnMessage(object? s, CoreWebView2WebMessageReceivedEventArgs e) {
    var q = JsonDocument.Parse(e.WebMessageAsJson).RootElement; var id = q.GetProperty("id").GetInt32(); object? r; var ok = true;
    try { r = await Do(q.GetProperty("m")); } catch (Exception x) { ok = false; r = x.Message; Log(x.ToString()); }
    if (!IsDisposed) web.CoreWebView2.PostWebMessageAsJson(JsonSerializer.Serialize(new { id, ok, r }));
  }

  async Task<object?> Do(JsonElement m) {
    string Str(string k) => m.GetProperty(k).GetString() ?? "";
    switch (m.GetProperty("op").GetString()) {
      case "glyphs": {
        var ch = m.GetProperty("chars").EnumerateArray().Select(x => x.GetString()!).ToArray(); var fa = m.GetProperty("families").EnumerateArray().Select(x => x.GetString()!).ToArray(); var w = m.GetProperty("weight").GetInt32();
        return ch.Select(c => Glyphs.Outline(c, fa, w, Path.Combine(dir, "page"))).ToArray(); }
      case "font": { var d = Convert.FromBase64String(Str("data")); Glyphs.Add(Str("id"), d); return "ok"; }
      case "sam_warm": await Task.Run(sam.Warm); _ = Task.Run(cut.Warm); return "ok";
      case "sam_set": { var d = Convert.FromBase64String(Str("data")); await Task.Run(() => sam.Look(d)); return "ok"; }
      case "sam_ask": { var p = m.GetProperty("pts").EnumerateArray().Select(a => a.EnumerateArray().Select(v => v.GetDouble()).ToArray()).ToArray(); return await Task.Run(() => sam.Ask(p)); }
      case "subject": { var d = Convert.FromBase64String(Str("data")); return await Task.Run(() => cut.Run(d)); }
      case "save": return Save(Str("name"), Convert.FromBase64String(Str("data")));
    }
    throw new Exception("unknown op");
  }

  string Save(string name, byte[] data) {
    if (Test) { File.WriteAllBytes(Path.Combine(args[2], name), data); return "ok"; }
    var x = Path.GetExtension(name);
    using var d = new SaveFileDialog { FileName = name, Filter = $"{x.TrimStart('.').ToUpper()} 文件|*{x}", OverwritePrompt = true, RestoreDirectory = true, InitialDirectory = Environment.GetFolderPath(Environment.SpecialFolder.MyPictures) };
    if (d.ShowDialog(this) != DialogResult.OK) return "cancel";
    File.WriteAllBytes(d.FileName, data);
    System.Diagnostics.Process.Start("explorer.exe", $"/select,\"{d.FileName}\""); return "ok";
  }

  // 记住上次的窗口位置和大小；屏幕变了就回到默认
  void Restore() {
    try {
      if (!File.Exists(spot)) return; var v = JsonSerializer.Deserialize<int[]>(File.ReadAllText(spot))!; var r = new Rectangle(v[0], v[1], v[2], v[3]);
      if (Screen.AllScreens.Any(s => s.WorkingArea.Contains(r))) { StartPosition = FormStartPosition.Manual; Bounds = r; }
      if (v[4] == 1) WindowState = FormWindowState.Maximized;
    } catch { }
  }
  void Remember() {
    if (Test) return; var r = WindowState == FormWindowState.Normal ? Bounds : RestoreBounds;
    try { Directory.CreateDirectory(home); File.WriteAllText(spot, JsonSerializer.Serialize(new[] { r.X, r.Y, r.Width, r.Height, WindowState == FormWindowState.Maximized ? 1 : 0 })); } catch { }
  }

  void Log(string s) { if (Test) File.AppendAllText(Path.Combine(args[2], "log.txt"), s + "\n"); }

  async Task SelfTest() {
    try {
      await Js("zihui.O.auto=false");
      if (args[1] != "-") await OpenImage(args[1]);
      if (args.Length > 3) await Js(await File.ReadAllTextAsync(args[3]));
      File.WriteAllBytes(Path.Combine(args[2], "ui.png"), Convert.FromBase64String(JsonDocument.Parse(await web.CoreWebView2.CallDevToolsProtocolMethodAsync("Page.captureScreenshot", "{}")).RootElement.GetProperty("data").GetString()!));
      var o = JsonDocument.Parse((await Js("const s=await zihui.makeSVG(),p=await zihui.png64(2048),i=zihui.info();return JSON.stringify({s,p,i:{n:i.n,nr:i.nr,log:window.LOG}})")).GetString()!).RootElement;
      File.WriteAllText(Path.Combine(args[2], "t.svg"), o.GetProperty("s").GetString()); File.WriteAllBytes(Path.Combine(args[2], "t.png"), Convert.FromBase64String(o.GetProperty("p").GetString()!));
      File.WriteAllText(Path.Combine(args[2], "result.json"), o.GetProperty("i").GetRawText()); Log($"看图 {sam.LookMs:0}ms，提问 {sam.Asks} 次共 {sam.AskMs:0}ms"); Environment.Exit(0);
    } catch (Exception e) { Log("FAIL " + e); Environment.Exit(1); }
  }
}

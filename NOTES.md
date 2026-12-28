# 开发笔记
把 SVG / 图片变成由各种文字组成的图。
- `ASCII图片生成.html`：全部功能，浏览器双击就能用（可发给 Windows 用户；SVG 以文字保存）
- `main.swift`：Mac 外壳，导出 SVG 时用 CoreText 把字转成轮廓
- `./build.sh`：改完重新打包到 ~/Applications/ASCII图片生成.app
- `.test/bin/python test_ui.py 截图目录 a|b|c|d`：界面回归测试，四份并行约 25 秒
- `ASCII图片生成.app/Contents/MacOS/zihui --selftest 图片或- 输出目录 "JS"`：无界面导出测试

六种画法：点阵 / 点线 / 字符 / 数字（数码管剪影）/ 字母（d b Y 修边、8 填充、藏词）/ 拼字（大小混排填满）。前五种走 buildAscii()，是等宽网格；新用户默认点阵。
`font.py` 生成 Zihui.ttf（盲文点+数码管数字）和 ZihuiSym.ttf（花纹符号），并自动写回 ASCII图片生成.html。

分区：D=整份文档，S=当前区域的视图（Proxy），within(i,fn) 临时切换。每个区域有自己的 cfg 和选区 parts（wand/pts），build() 逐层排字并缓存。「花纹」画法走 buildTile()。

## 选区（2026-12-26 重做）
- `edges` 边缘强度 → `shed` 分水岭：边界落在颜色变化最快的那条线上，图糊也不会散。`snap(mask)` 把任何粗略轮廓吸到附近的边。
- 魔棒 `flood`：先堵缺口再填（同 GIMP 线稿填色的思路），gap=-1 时逐档加大，面积突降处就是漏口。
- `blocks` 切小块并合并成树：网页版智能点选/自动分区、涂选都靠它。
- App 里智能点选/自动分区用 SAM 2.1 small（sam/，来自 huggingface.co/apple/coreml-sam2.1-small，Apache-2.0；`sam.swift` 编译成 mlmodelc），复杂背景用系统 Vision 去除。
- 区域 = 一串加/减的 parts，掩码存在 `store`（行程编码），撤销只记 id。选区工具开着时不重排，退出才排（dirty）。
- 色卡 `makePal`：载入时把颜色归成几种（Lab，亮度降权；先定平稳处，过渡带用分水岭归给两侧），`srcD`=归色后（选区用），`srcO`=原图（明暗用）。D.pn：-1 不用 / 0 自动 / 2–16。

## 12-27 更新
- **流线**画法：每行（或每列）单独做一维误差扩散，亮处点密、暗处点疏，上下对齐就连成线。参数：顺滑、走向、留白、清晰度。
- SAM 编码器改用神经网络芯片（`.cpuAndNeuralEngine`）：2.9 秒 → 0.14 秒；解码器留在显卡（更快）。
- 去背景：深色底抠完剩不到 35% 就不抠；主体太小且被画面边切掉就不算主体（`mainOnly`）。
- 自动分区：AI 没认出来的地方按颜色补；照片用 `PHO` 一套画法，小区域自动加密网格。
- 批量自检：`zihui --selftest 图片目录/ 输出目录 [第几份/共几份]`，每张输出耗时和对照图。
- **自动分区只切块，不配样式**（用户要求创作由人决定）：新区域沿用现在的样子。点画面选中、Shift 多选、底部编辑条换画法/颜色、合并/拆开/加减/删除；「我的样式」存在 localStorage.zihuiMine；「切多细」粗/中/细。
- SAM 看图时多带 20% 周围环境（`sam.f` 换算坐标），漏掉的空白处再补问一轮。

- **默认流程（12/27 重做）**：打开图片就在后台分块（`quietAuto`→`autoSeg(true)`，测试时用 `zihui.O.auto=false` 关掉）。没选中时改的是整张图；点一块/划过几块就只改那几块。
- 区域有 `own`：没改过的块 `own=false`，跟着整张图走、和底图画在同一层，所以分块本身不改变画面；一改（`fan()`）就 `own=true`；「还原」清掉它。
- 画法按钮上的小图是 `thumbs()/thumb()` 用当前图或选中的块真画的。
- 双指滑动平移，捏合或 ⌘+滚轮放大。

## Windows 版（windows/）
- C# + WebView2，和 Mac 版用同一个网页；`Bridge` 脚本模拟 `webkit.messageHandlers.zihui`，接口与 main.swift 相同。
- `Vision.cs`：SAM 2.1 small（ONNX）+ IS-Net 去背景；`Glyphs.cs`：WPF 字体引擎取字的轮廓。模型不进仓库，`models.ps1` 下载并核对指纹。
- 编译和测试在 GitHub Actions 的 Windows 机器上跑（.github/workflows/windows.yml）；推 `v*` 标签会自动发布安装包和免安装版（先改 zihui.csproj 里的 Version）。`realtest.ps1` 用真鼠标从安装走到卸载，截图在 windows-test 分支。`half.py` 把模型权重存成半精度，体积减半。
- Mac 上做编译检查：`dotnet build windows/zihui.csproj`（需要 .NET 10）。

## 字和字体
字由人来放：`S.zt` 是放进去的文字，`S.od` 是否按原文顺序，字体是 `S.font`（`song`、`hei` 或自己加的 `ZihuiF…`）。自己加的字体存在 IndexedDB，启动时注册给网页和外壳（`op:'font'`）。软件里不内置语言字库和词库，这是用户定的，不要加回来。
字号大过 100% 时用 `ecols()` 放大格子；有单独改过的块时，拼字在交界处拆成小字贴边。存字体到 IndexedDB 只存 id/name/data（带函数会存不进去）。
模型压缩：Windows 用 `half.py` 按通道存 6 位（圈选 8 位），Mac 用 `sam_small.py` 6 位调色板。和原模型比过：6 位中位吻合约 98.7%，5 位明显变差。用不到的运行库在 `zihui.csproj` 的 Slim 里剔除。

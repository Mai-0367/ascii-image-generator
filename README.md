# ASCII图片生成

把照片、插画、矢量图变成由点、线、字符、文字组成的图。打开图片会自动分块，点哪块改哪块。

- 11 种画法：点阵、点线、字符、数字、字母、拼字、花纹、像素网点、流线、实心、留空
- 放什么字自己定：打字，或上传文字文件；字体也用自己下载的（ttf / otf），拖进来就行
- 每一块单独换画法、颜色、精细度；可合并、拆开、加减
- 导出 SVG（文字转成轮廓）和最大 8192 像素的 PNG
- 图片全部在本机处理，不上传

## 怎么用

| 系统 | 方法 |
|---|---|
| Windows 10/11（64 位） | 在 [Releases](https://github.com/Mai-0367/ascii-image-generator/releases) 下载 `ASCII-Image-Generator-Setup.exe`，双击安装 |
| Mac（Apple 芯片，macOS 14 以上） | 见下面「自己编译」 |
| 任何电脑 | 下载 `ASCII图片生成.html`，用浏览器打开。功能基本一样，自动分块没有 App 版准 |

Windows 第一次打开可能提示「Windows 已保护你的电脑」，因为程序没有买签名证书。点「更多信息」→「仍要运行」。

## 自己编译

- Windows：装 .NET 10 SDK，装 Python，运行 `windows/models.ps1` 准备模型，再运行 `dotnet publish windows/zihui.csproj -c Release -o out`
- Mac：从 [apple/coreml-sam2.1-small](https://huggingface.co/apple/coreml-sam2.1-small) 下载三个 mlpackage 放进 `sam/`，运行 `./build.sh`

代码结构见 [NOTES.md](NOTES.md)。

## 用到的开源模型

- [SAM 2.1](https://github.com/facebookresearch/sam2)（Meta，Apache-2.0）
- [IS-Net](https://github.com/xuebinqin/DIS)（Apache-2.0），由 [rembg](https://github.com/danielgatis/rembg) 提供

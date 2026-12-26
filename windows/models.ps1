# 下载识别模型到 windows/models（约 360MB），并核对指纹
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
$d = Join-Path $PSScriptRoot 'models'; New-Item -ItemType Directory -Force $d | Out-Null
$h = 'https://huggingface.co/onnx-community/sam2.1-hiera-small-ONNX/resolve/e0218acf80c8609ba2c7e53ef9666927653193fa/onnx'
$files = [ordered]@{
  'vision_encoder.onnx' = @("$h/vision_encoder.onnx", 'aacf1f7137bb6fffcf6bf166abcfabe28f57a76059254f3fb611c4a64a208119')
  'vision_encoder.onnx_data' = @("$h/vision_encoder.onnx_data", '260fd1f0a34e72a3dc79a739e563b4facc0ba75504818b433a1f808e66637456')
  'prompt_encoder_mask_decoder.onnx' = @("$h/prompt_encoder_mask_decoder.onnx", '079c59b261f723ff5c6a125e69b0170a957b21c58738c28d2b0394ecd0587d7f')
  'prompt_encoder_mask_decoder.onnx_data' = @("$h/prompt_encoder_mask_decoder.onnx_data", 'f9e59a584ab8ced21fa812c211bc01084204db1c9e92a5ef4fb3a49972b4e864')
  'isnet-general-use.onnx' = @('https://github.com/danielgatis/rembg/releases/download/v0.0.0/isnet-general-use.onnx', '60920e99c45464f2ba57bee2ad08c919a52bbf852739e96947fbb4358c0d964a')
}
foreach ($f in $files.Keys) {
  $p = Join-Path $d $f; $url, $sum = $files[$f]
  if (-not (Test-Path $p) -or (Get-FileHash $p).Hash -ne $sum) { Invoke-WebRequest $url -OutFile $p }
  if ((Get-FileHash $p).Hash -ne $sum) { throw "$f 指纹不对" }
  "$f ok"
}

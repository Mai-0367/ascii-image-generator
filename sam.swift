// 把 huggingface.co/apple/coreml-sam2.1-small 的三个 .mlpackage 编译成 App 能直接用的 .mlmodelc
import CoreML
for (a, k) in [("Encoder", "ImageEncoder"), ("Prompt", "PromptEncoder"), ("Decoder", "MaskDecoder")] {
  let c = try await MLModel.compileModel(at: URL(fileURLWithPath: "sam/SAM2_1Small\(k)FLOAT16.mlpackage")), t = URL(fileURLWithPath: "sam/SAM\(a).mlmodelc")
  try? FileManager.default.removeItem(at: t); try FileManager.default.moveItem(at: c, to: t)
}

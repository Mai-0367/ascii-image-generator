# 压小 Mac 用的识别模型（78MB → 30MB，圈选结果几乎不变）。需要 coremltools、scikit-learn；跑完再执行 swift sam.swift
import coremltools as ct,coremltools.optimize.coreml as o
for k in ("ImageEncoder","MaskDecoder"):
    m=ct.models.MLModel(f"sam/SAM2_1Small{k}FLOAT16.mlpackage",skip_model_load=True)
    o.palettize_weights(m,o.OptimizationConfig(global_config=o.OpPalettizerConfig(mode="kmeans",nbits=6,weight_threshold=2048))).save(f"sam/{k}6.mlpackage")

# 压小模型：权重按通道存成 N 位整数，打开时自动还原。用法：half.py 输入 输出 位数
import onnx,numpy as np,sys
from onnx import numpy_helper as h,TensorProto as T,helper as H
src,dst,bits=sys.argv[1],sys.argv[2],int(sys.argv[3]);m=onnx.load(src);g=m.graph;new=[];pre=[];top=2**(bits-1)-1
def quant(a,ax):                                                    # 每个通道挑误差最小的缩放
    r=tuple(i for i in range(a.ndim) if i!=ax);mx=np.maximum(np.abs(a).max(axis=r,keepdims=True),1e-12);best=None
    for k in (1,.9,.8,.7,.6,.5):
        s=mx*k/top;q=np.clip(np.round(a/s),-top,top);e=((q*s-a)**2).sum(axis=r,keepdims=True)
        if best is None:best=[q,s,e]
        else:
            b=e<best[2];best=[np.where(b,q,best[0]),np.where(b,s,best[1]),np.minimum(e,best[2])]
    return best[0].astype(np.int8),best[1].astype(np.float32),float(best[2].sum())
for i,t in enumerate(g.initializer):
    if t.data_type==T.FLOAT and np.prod(t.dims)>1024:
        a=h.to_array(t).astype(np.float32);n=t.name;ax=[k for k in range(a.ndim) if 1<a.shape[k]<=a.size/16]
        if a.ndim>1 and ax and np.isfinite(a).all():
            q,s,_=min((quant(a,k) for k in ax[:2]),key=lambda v:v[2])
            new+=[h.from_array(q,n+"__q"),h.from_array(s,n+"__s")]
            pre+=[H.make_node("Cast",[n+"__q"],[n+"__f"],to=T.FLOAT,name=f"qc{i}"),H.make_node("Mul",[n+"__f",n+"__s"],[n],name=f"qm{i}")];continue
        b=a.astype(np.float16)
        if np.isfinite(b).all():new.append(h.from_array(b,n+"__h"));pre.append(H.make_node("Cast",[n+"__h"],[n],to=T.FLOAT,name=f"hc{i}"));continue
    new.append(t)
del g.initializer[:];g.initializer.extend(new);nodes=list(g.node);del g.node[:];g.node.extend(pre+nodes);onnx.save(m,dst)

# 把模型的权重存成半精度，打开时自动还原：体积减半，结果几乎不变
import onnx,numpy as np,sys
from onnx import numpy_helper as h,TensorProto as T,helper as H
src,dst=sys.argv[1:];m=onnx.load(src);g=m.graph;new=[];cast=[]
for t in g.initializer:
    if t.data_type==T.FLOAT and np.prod(t.dims)>1024:
        a=h.to_array(t);b=a.astype(np.float16)
        if np.isfinite(b).all():
            n=t.name;new.append(h.from_array(b,n+"__h"));cast.append(H.make_node("Cast",[n+"__h"],[n],to=T.FLOAT,name="half_"+str(len(cast))));continue
    new.append(t)
del g.initializer[:];g.initializer.extend(new);nodes=list(g.node);del g.node[:];g.node.extend(cast+nodes)
onnx.save(m,dst)

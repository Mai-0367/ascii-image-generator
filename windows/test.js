// 在 Windows 版里真跑一遍：认物体、自动分块、点选换画法、去背景、导出
const w=ms=>new Promise(r=>setTimeout(r,ms)),q=s=>document.querySelector(s),T={},must=(n,c,x)=>{T[n]=x??!!c;if(!c)throw new Error('没通过：'+n+' '+JSON.stringify(T))};
await w(300);let t=performance.now();
await zihui.auto();T.ms=Math.round(performance.now()-t);must('分块',zihui.info().nr>=3,zihui.info().nr);must('用的是识别模型',!/没启动/.test(q('#toast').textContent),q('#toast').textContent);
const cv=q('#cv'),[x,y]=zihui.center(1);for(const k of['pointerdown','pointerup'])cv.dispatchEvent(new PointerEvent(k,{pointerId:1,clientX:x,clientY:y,bubbles:true,button:0,buttons:k=='pointerdown'?1:0}));
await w(300);must('点选',q('#who').textContent=='第 2 块',q('#who').textContent);q('canvas[data-th=fill]').click();await w(600);must('只改一块',zihui.own().filter(Boolean).length==1);
const N=m=>window.webkit.messageHandlers.zihui.postMessage(m);
const g=await N({op:'glyphs',chars:['字','A','ع','Ж','あ','한','⣿'],weight:700,families:['Microsoft YaHei','Segoe UI']});must('字转轮廓',g.every(e=>e.d&&e.w>50),g.map(e=>Math.round(e.w||0)));
const z=await N({op:'glyphs',chars:['8','⣿'],weight:400,families:['Zihui']});must('自带字体',z.every(e=>e.d),z.map(e=>[Math.round(e.w||0),Math.round(e.h||0)]));
{const id=await zihui.addFont(zihui.zf(),'自己的字体.ttf'),a=await N({op:'glyphs',chars:['8'],weight:700,families:[id,'SimSun']});must('自己加的字体',a[0].d==z[0].d&&zihui.fonts()[0]=='自己的字体',a[0].d?.length);zihui.say('月亮晚安8')}
t=performance.now();const c=document.createElement('canvas');c.width=c.height=512;const im=new Image;im.src='data:image/png;base64,'+await zihui.png64(512);await im.decode();c.getContext('2d').drawImage(im,0,0,512,512);
const s=await N({op:'subject',data:c.toDataURL('image/jpeg').split(',')[1]});T.subject=[s.length,Math.round(performance.now()-t)];
await zihui.out('svg');await w(500);window.LOG=T;

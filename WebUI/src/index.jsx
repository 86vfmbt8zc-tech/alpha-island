import React, { useEffect, useLayoutEffect, useRef, useState } from 'react';
import { createRoot } from 'react-dom/client';
import { Download04Icon, Rocket01Icon, Settings02Icon, Layers01Icon, CursorPointer01Icon, Notification03Icon, PaintBoardIcon, TextFontIcon } from '@hugeicons/core-free-icons';
import lottie from 'lottie-web';
import KeyReveal from './KeyReveal';
import BranchedMenu from './BranchedMenu';
import LatticeLoader from './LatticeLoader';
import GridScan from './GridScan';
import alien from './Alien Button.json';
import './host.css';

// Adapter only: the four registry components and their CSS are unmodified.
const post = (type, value = '', id = 0) => {
  window.webkit?.messageHandlers?.alpha?.postMessage({ type, value, id });
};
let copySerial = 0;
const pending = new Map();
window.alphaCopyResult = (id, ok) => {
  const request = pending.get(id);
  if (!request) return;
  pending.delete(id);
  clearTimeout(request.timer);
  ok ? request.resolve() : request.reject(new Error('Copy unavailable'));
};
const localClipboard = {
  writeText: value => new Promise((resolve, reject) => {
    const id = ++copySerial;
    const timer = setTimeout(() => {
      pending.delete(id);
      reject(new Error('Copy unavailable'));
    }, 2500);
    pending.set(id, { resolve, reject, timer });
    post('copy', String(value), id);
  })
};
// Preserve KeyReveal's clipboard API and feedback; WKWebView handles copying locally.
try { Object.defineProperty(navigator, 'clipboard', { configurable: true, value: localClipboard }); } catch {}

const icons = [Rocket01Icon, Layers01Icon, Settings02Icon, CursorPointer01Icon, Notification03Icon, Download04Icon, PaintBoardIcon, TextFontIcon];
function Menu({ data }) {
  const host=useRef(null);
  const [width,setWidth]=useState(320);
  const items = React.useMemo(() => {
    try { return JSON.parse(data.items).map((group,i)=>({...group,children:group.children.map((kid,j)=>({
      ...kid,icon:kid.image ? <img className="menu-system-icon" src={kid.image} alt="" draggable={false}/> : icons[(i+j)%icons.length]
    }))})); } catch { return []; }
  }, [data.items]);
  const activeSection=items.findIndex(group=>group.children.some(kid=>kid.value===data.active));
  const defaultOpen=data.expandAll==='1' ? items.map((_,i)=>i) : [Math.max(0,activeSection)];
  const filterKey=items.map(group=>group.children.map(kid=>kid.value).join(',')).join('|')+';'+data.expandAll+';'+(data.active||'');
  useLayoutEffect(()=>{
    const el=host.current;if(!el)return;
    let frame=0,lastHeight=0,lastWidth=0;
    const measure=()=>{
      frame=0;
      const w=Math.max(180,Math.floor(el.clientWidth));
      const h=Math.ceil(el.getBoundingClientRect().height)+2;
      if(w!==lastWidth){lastWidth=w;setWidth(w);}
      if(h!==lastHeight&&h>=32){lastHeight=h;post('height',String(h));}
    };
    const observer=new ResizeObserver(()=>{if(!frame)frame=requestAnimationFrame(measure)});
    observer.observe(el);measure();
    return()=>{observer.disconnect();cancelAnimationFrame(frame)};
  },[]);
  return <main className="menu-host" ref={host}><BranchedMenu key={filterKey} items={items} defaultOpen={defaultOpen}
    defaultActive={data.active || ''} onSelect={value => post('select',value)}
    color="#f5f5f5" accentColor="#f5f5f5" lineColor="#3f3f46" width={width}
    rowHeight={44} indent={40} trunk={14} radius={10} lineWidth={1.5} fontSize={15}
    drawDuration={400} foldDuration={300}/></main>;
}
function AlienButton() {
  const ref = useRef(null);
  useEffect(() => {
    if (!ref.current) return;
    let animation;
    let timer;
    try {
      const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
      animation = lottie.loadAnimation({container:ref.current,renderer:'svg',loop:false,autoplay:!reduce,
        animationData:JSON.parse(JSON.stringify(alien)),rendererSettings:{preserveAspectRatio:'xMidYMid meet'}});
      animation.addEventListener('DOMLoaded', () => {
        if (reduce) animation.goToAndStop(0,true);
        clearTimeout(timer);
        post('ready');
      });
      animation.addEventListener('data_failed', () => post('failure'));
      timer = setTimeout(() => post('failure'), 3500);
    } catch { post('failure'); }
    return () => { clearTimeout(timer); animation?.destroy(); };
  }, []);
  return <main className="alien-host"><div className="alien-art" ref={ref} aria-hidden="true"/>
    <button className="alien-hit" type="button" aria-label="متابعة" onClick={()=>post('continue')}/></main>;
}
function Background() {
  return <main className="background-host"><GridScan
      linesColor="#303a42" scanColor="#0d9488" cells={6} depth={3}
      scanDuration={3.2} scanDelay={0.8} clickEffect="none" trail={0.9}
      lightMode={false} enableWebcam={false} showPreview={false} enableGyro={false}
      interactive={false} autoScan={true} dpr={1} reflection={0.18} shading={0.55}
      glow={0.65} parallax={0.25}/></main>;
}
function Scanner({ data }) {
  const status = ['working','done','error'].includes(data.status) ? data.status : 'working';
  const [clock,setClock]=useState(()=>Date.now()/1000);
  useEffect(()=>{
    if(status!=='working')return;
    setClock(Date.now()/1000);
    const id=setInterval(()=>setClock(Date.now()/1000),100);
    return()=>clearInterval(id);
  },[status,data.since]);
  const start=Number(data.since);
  const elapsed = status==='working' && Number.isFinite(start) ? Math.max(0,clock-start) :
    data.elapsed!=='' && data.elapsed!=null && Number.isFinite(Number(data.elapsed)) ? Math.max(0,Number(data.elapsed)) : undefined;
  return <main className="scan-host">
    <div className="loader-host"><LatticeLoader status={status} label={data.valid==='1' ? "القياس مباشر" : "جارٍ الفحص"} doneLabel="اكتمل القياس" errorLabel="تعذّر القياس"
      pattern="orbit" grid={3} shape="round" doneColor="#22c55e" errorColor="#ef4444" cellSize={6} gap={2}
      fontSize={14} step={90} idleOpacity={0.15} glow={false} glowColor="" color="#f5f5f5"
      elapsed={elapsed} showTimer={status==='working'||elapsed!=null}/></div>
  </main>;
}
function Root({ kind, data }) {
  useEffect(() => { if (kind!=='alien') post('ready'); }, [kind]);
  switch(kind) {
    case 'alien': return <AlienButton/>;
    case 'menu': return <Menu data={data}/>;
    case 'key': return <main className="key-host"><KeyReveal key={data.value} value={data.value || ''} label={data.label || 'رابط الأتمتة'}
      mode="hold" hideAfter={5000} prefix={3} suffix={4} background="#19191b" color="#fafafa"
      accent="#91dfbf" width={352} radius={18} stagger={16} showIcon={true} copyable={true} disabled={!data.value}/></main>;
    case 'scan': return <Scanner data={data}/>;
    case 'background': return <Background/>;
    default: return null;
  }
}
const root=createRoot(document.getElementById('root'));
window.alphaSet=({kind,data})=>root.render(<Root key={kind} kind={kind} data={data||{}}/>);
window.alphaClear=()=>root.render(null);
window.addEventListener('error',()=>post('failure'));

// Derives a minimal mobile legibility floor: greedy set cover over candidate
// selectors that provably never match text at or above the floor in any scanned state.
// 2026-09-22 修复：本文件扩展名是 .mjs（ES module），原来用 require 会直接
// "ReferenceError: require is not defined in ES module scope"，工具整体不可用。改为 ESM 导入。
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {spawn} from 'node:child_process';
import {pathToFileURL,fileURLToPath} from 'node:url';
import chromePath from '../remake/chrome-path.cjs';
// 2026-09-29：原来写死 /Users/nightcat/Downloads/zgc-2.0/remake/index.html，
// 项目目录一改名（zgc-2.0 → zgcv2）工具就打不开页面。改为按本文件位置推导仓库根。
const ROOT=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const INDEX_HTML=path.join(ROOT,'remake','index.html');
const wait=ms=>new Promise(r=>setTimeout(r,ms));
class CDP{constructor(url){this.id=0;this.pending=new Map();this.ws=new WebSocket(url);this.ws.onmessage=e=>{const m=JSON.parse(e.data);if(m.id){const p=this.pending.get(m.id);if(p){this.pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}}}}
open(){return new Promise((r,j)=>{this.ws.onopen=r;this.ws.onerror=j})}
send(method,params={}){return new Promise((r,j)=>{const id=++this.id;this.pending.set(id,{resolve:r,reject:j});this.ws.send(JSON.stringify({id,method,params}))})}
async eval(e){const r=await this.send('Runtime.evaluate',{expression:'('+e+')',returnByValue:true,awaitPromise:true,userGesture:true});if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||r.exceptionDetails.text);return r.result.value}}
const PAGES=['home','operations','market','company','talent','report'];
const MIN=11;
const COLLECT=`(()=>{
  const MIN=${MIN},out=[];
  document.querySelectorAll('[data-legib]').forEach(e=>e.removeAttribute('data-legib'));
  let id=0;
  const walk=document.createTreeWalker(document.getElementById('workspace'),NodeFilter.SHOW_ELEMENT);
  let n;
  while((n=walk.nextNode())){
    const txt=[...n.childNodes].filter(x=>x.nodeType===3).map(x=>x.nodeValue.trim()).join('');
    if(!txt)continue;
    const s=getComputedStyle(n);
    if(s.display==='none'||s.visibility==='hidden')continue;
    const r=n.getBoundingClientRect();
    if(!r.width||!r.height)continue;
    const size=parseFloat(s.fontSize);
    if(size>=MIN)continue;
    n.setAttribute('data-legib',String(id++));
    const tag=n.tagName.toLowerCase();
    const cls=typeof n.className==='string'?n.className.trim().split(/\\s+/).filter(Boolean):[];
    const cand=[];
    if(cls.length)cand.push(tag+'.'+cls.join('.'));
    let p=n.parentElement,depth=0;
    while(p&&depth<3){
      const pc=typeof p.className==='string'?p.className.trim().split(/\\s+/).filter(Boolean):[];
      if(pc.length&&p.id!=='workspace')cand.push(p.tagName.toLowerCase()+'.'+pc.join('.')+' '+tag+(cls.length?'.'+cls.join('.'):''));
      p=p.parentElement;depth++;
    }
    out.push({size,tag,cls,cand});
  }
  return out;
})()`;
(async()=>{
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-derive3-'));
  const browser=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
  let c;
  try{
    let port;for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];if(port)break}catch{}await wait(80)}
    const t=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
    c=new CDP(t.webSocketDebuggerUrl);await c.open();await c.send('Runtime.enable');await c.send('Page.enable');
    await c.send('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:1,mobile:true});
    await c.send('Page.navigate',{url:pathToFileURL(INDEX_HTML).href});
    await wait(700);
    await c.eval(`(()=>{document.getElementById('company-input').value='字号审查';document.getElementById('ceo-input').value='林远';document.getElementById('new-game').click()})()`);
    await wait(300);

    const offenders=[],candidates=new Set();
    const take=async label=>{
      const rows=await c.eval(COLLECT);
      for(const r of rows){offenders.push({label,...r});r.cand.forEach(x=>candidates.add(x))}
      return rows.length;
    };
    // Pass 1: enumerate states and record candidate selectors with per-state coverage.
    const states=[];
    for(const page of PAGES){
      await c.eval(`document.querySelector('#primary-nav button[data-page="${page}"]').click()`);
      await wait(180);
      const counts=await c.eval(`[...document.querySelectorAll('#workspace nav')].map(n=>n.querySelectorAll('button').length)`);
      if(!counts.length){states.push(`document.querySelector('#primary-nav button[data-page="${page}"]').click()`);await take(page+'/默认');continue}
      for(let g=0;g<Math.min(counts.length,2);g++){
        const cc=await c.eval(`[...document.querySelectorAll('#workspace nav')].map(n=>n.querySelectorAll('button').length)`);
        for(let i=0;i<cc[g];i++){
          const label=await c.eval(`(()=>{const n=[...document.querySelectorAll('#workspace nav')][${g}];const b=[...n.querySelectorAll('button')][${i}];if(!b)return null;b.click();return b.textContent.trim()})()`);
          await wait(110);
          states.push(`(()=>{document.querySelector('#primary-nav button[data-page="${page}"]').click();const n=[...document.querySelectorAll('#workspace nav')][${g}];if(!n)return;const b=[...n.querySelectorAll('button')][${i}];if(b)b.click()})()`);
          await take(page+'/'+(label||'标签'));
          await c.eval(`document.querySelector('#primary-nav button[data-page="${page}"]').click()`);await wait(50);
        }
      }
    }
    const candList=[...candidates];
    console.log('违规元素 '+offenders.length+' · 候选 '+candList.length+' · 状态 '+states.length);

    // Pass 2: for every state, probe each candidate for max matched size and offender coverage.
    const coverage=new Map(),worst=new Map();
    let stateIdx=0;
    for(const script of states){
      const sid=String(stateIdx++);
      await c.eval(script);
      await wait(110);
      const rows=await c.eval(COLLECT); // remark offenders in this state
      if(!rows.length)continue;
      const probe=await c.eval(`(()=>{const out={};const SID=${JSON.stringify(sid)};const sels=${JSON.stringify(candList)};
        for(const sel of sels){let els=[];try{els=[...document.querySelectorAll(sel)]}catch(e){continue}
          if(!els.length)continue;
          let max=0;const hits=[];
          for(const e of els){const st=getComputedStyle(e);const r=e.getBoundingClientRect();
            const has=e.hasAttribute('data-legib')?e.getAttribute('data-legib'):null;
            let marked=e;while(marked&&!marked.hasAttribute('data-legib'))marked=marked.parentElement;
            if(marked&&marked.hasAttribute('data-legib'))hits.push(SID+':'+marked.getAttribute('data-legib'));
            if(st.display==='none'||st.visibility==='hidden')continue;
            if(!r.width||!r.height)continue;
            const sz=parseFloat(st.fontSize);if(sz>max)max=sz}
          if(max)out[sel]={max,hits}}
        return out})()`);
      for(const [sel,v] of Object.entries(probe)){
        if(!worst.has(sel)||v.max>worst.get(sel))worst.set(sel,v.max);
        if(v.max<MIN){
          const set=coverage.get(sel)||new Set();
          v.hits.forEach(h=>set.add(sel+'#'+h));
          coverage.set(sel,set);
        }
      }
      await wait(20);
    }
    // Greedy set cover, preferring selectors that also cover more elements overall.
    const covered=new Set(),chosen=[];
    const pool=[...coverage.keys()].filter(s=>worst.get(s)<MIN);
    pool.sort((a,b)=>coverage.get(b).size-coverage.get(a).size||a.length-b.length);
    for(const sel of pool){
      const set=coverage.get(sel);
      let add=0;
      for(const k of set)if(!covered.has(k))add++;
      if(!add)continue;
      set.forEach(k=>covered.add(k));
      chosen.push(sel);
    }
    console.log('精简后规则数: '+chosen.length+' （覆盖 '+covered.size+' 处违规文本）');
    const legibilityOut=path.join(os.tmpdir(),'legibility.json');
    fs.writeFileSync(legibilityOut,JSON.stringify(chosen,null,1));
    console.log(chosen.slice(0,60).join('\n'));
  }catch(e){console.error('ERR '+e.stack)}finally{if(c)c.ws.close();browser.kill('SIGTERM')}
})();

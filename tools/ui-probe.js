// UI 复杂度探针：统计各一级页面/子视图的控件数与文本密度
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const wait=ms=>new Promise(r=>setTimeout(r,ms));
class CDP{constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);this.ws.onmessage=e=>{const m=JSON.parse(e.data);
if(m.id){const p=this.pending.get(m.id);if(p){this.pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}}else if(m.method==='Runtime.exceptionThrown')this.errors.push(m.params.exceptionDetails.exception?.description||m.params.exceptionDetails.text)}}
open(){return new Promise((r,j)=>{this.ws.onopen=r;this.ws.onerror=j})}
send(method,params={}){return new Promise((r,j)=>{const id=++this.id;this.pending.set(id,{resolve:r,reject:j});this.ws.send(JSON.stringify({id,method,params}))})}
async eval(e){const r=await this.send('Runtime.evaluate',{expression:e,returnByValue:true,awaitPromise:true,userGesture:true});
if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||r.exceptionDetails.text);return r.result.value}}
(async()=>{
const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-ui-')),browser=spawn(process.env.CHROME_BIN||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
let c;try{
let port;for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];break}catch{}await wait(80)}
const t=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
c=new CDP(t.webSocketDebuggerUrl);await c.open();await c.send('Runtime.enable');await c.send('Page.enable');
await c.send('Emulation.setDeviceMetricsOverride',{width:1440,height:960,deviceScaleFactor:1,mobile:false});
await c.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'..','remake','index.html')).href});await wait(650);
await c.eval(`document.getElementById('company-input').value='复杂度探针';document.getElementById('ceo-input').value='测试';document.getElementById('new-game').click()`);await wait(250);
const probe=`(()=>{const ws=document.querySelector('#workspace');if(!ws)return null;
const ctl=[...ws.querySelectorAll('button,select,input,a[href],summary')].filter(x=>x.offsetParent!==null);
const tabs=[...document.querySelectorAll('.market-tabs button,.operations-tabs button,.company-tabs button,.talent-tabs button,.report-tabs button,.report-detail-toolbar nav button,#primary-nav button')].filter(x=>x.offsetParent!==null);
const text=(ws.innerText||'').replace(/\\s+/g,'');
return{controls:ctl.length,tabButtons:tabs.length,chars:text.length,sections:ws.querySelectorAll('section,.panel,.card').length,scrollH:ws.scrollHeight}})()`;
const report={};
for(const [page,label] of [['home','园区'],['operations','经营室'],['market','市场'],['company','公司'],['talent','人才'],['report','报表']]){
  await c.eval(`GameRemake.navigate('${page}')`);await wait(400);
  const tabs=await c.eval(`(()=>{const nav=document.querySelector('#workspace nav.tabs, #workspace .market-tabs, #workspace .operations-tabs, #workspace .company-tabs, #workspace .talent-tabs, #workspace .report-detail-toolbar nav');
  return [...document.querySelectorAll('#primary-nav button')].length})()`);
  await c.eval(`GameRemake.navigate('${page}')`);await wait(350);
  const viewKeys=await c.eval(`(()=>{const n=document.querySelector('#workspace nav.tabs button .tabs button, #workspace .market-tabs button, #workspace .operations-tabs button, #workspace .company-tabs button, #workspace .talent-tabs button, #workspace .report-detail-toolbar nav button');
  return [...document.querySelectorAll('#workspace nav button, #workspace .market-tabs button, #workspace .operations-tabs button, #workspace .company-tabs button, #workspace .talent-tabs button, #workspace .report-detail-toolbar nav button')].filter(b=>b.offsetParent!==null).map(b=>({t:b.textContent.trim(),attr:b.getAttribute('data-view')||b.getAttribute('data-tab')||b.getAttribute('data-target')||''}))})()`);
  report[label]={子视图:viewKeys.map(x=>x.t+'('+(x.attr||'-')+')'),初始页:await c.eval(probe)};
  // 逐个子视图采样
  const subs=[];
  for(const v of viewKeys){
    const ok=await c.eval(`(()=>{const b=[...document.querySelectorAll('#workspace nav button, #workspace .market-tabs button, #workspace .operations-tabs button, #workspace .company-tabs button, #workspace .talent-tabs button, #workspace .report-detail-toolbar nav button')].find(x=>x.offsetParent!==null&&x.textContent.trim()===${JSON.stringify(v.t)});if(!b)return false;b.click();return true})()`);
    if(!ok)continue;await wait(180);subs.push({view:v.t,...(await c.eval(probe))||{}});
  }
  report[label].子视图明细=subs;
  await c.eval(`GameRemake.navigate('${page}')`);await wait(150);
}
fs.writeFileSync(path.join(__dirname,'..','qa-review-2026-09-22','ui-complexity.json'),JSON.stringify(report,null,1));
for(const [k,v] of Object.entries(report)){
  console.log('##',k,'子视图',v.子视图.length,JSON.stringify(v.子视图));
  for(const s of v.子视图明细)console.log('   -',String(s.view).padEnd(10),'控件',String(s.controls).padStart(4),'文本',String(s.chars).padStart(5),'字符 区',String(s.sections).padStart(3),' 页高',s.scrollH);
}
console.log('ERRORS',c.errors.length);
}catch(e){console.error('FAIL',e);process.exitCode=1}finally{try{browser.kill()}catch{}process.exit(process.exitCode||0)}
})();

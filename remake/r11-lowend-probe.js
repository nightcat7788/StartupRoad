// R11 预检：低端设备模拟基准（真机验收前的可复现基线）。
// 模拟：CPU 4 倍节流 + 390×844 移动视口。测量：首启、建司、月结 x12、内存峰值、脚本异常数。
// 用法：node r11-lowend-probe.js [--json]
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const chromePath=require('./chrome-path.cjs');
const {cleanupProfile}=require('./cdp-client.cjs');
const wait=ms=>new Promise(r=>setTimeout(r,ms));
const J=process.argv.includes('--json');
const out={};
const log=(k,v)=>{out[k]=v;if(!J)console.log(k+': '+v)};
class CDP{constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);this.ws.onmessage=e=>{const m=JSON.parse(e.data);if(m.id){const p=this.pending.get(m.id);if(p){this.pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}}else if(m.method==='Runtime.exceptionThrown')this.errors.push(m.params.exceptionDetails.exception?.description||m.params.exceptionDetails.text)}}
  open(){return new Promise((r,j)=>{this.ws.onopen=r;this.ws.onerror=j})}
  send(method,params={}){return new Promise((r,j)=>{const id=++this.id;this.pending.set(id,{resolve:r,reject:j});this.ws.send(JSON.stringify({id,method,params}))})}
  async eval(expression){const r=await this.send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true,userGesture:true});if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||r.exceptionDetails.text);return r.result.value}}
(async()=>{
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-r11-'));
  const browser=spawn(chromePath(),
    ['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run',
     '--remote-debugging-port=0','--user-data-dir='+profile,'--js-flags=--max-old-space-size=256','about:blank'],{stdio:'ignore'});
  let c;
  try{
    let port;
    for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];break}catch{}await wait(80)}
    if(!port)throw Error('no debug port');
    const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
    c=new CDP(target.webSocketDebuggerUrl);await c.open();
    await c.send('Runtime.enable');await c.send('Page.enable');
    // 低端设备模拟：4× CPU 节流 + 移动视口
    await c.send('Emulation.setCPUThrottlingRate',{rate:4});
    await c.send('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:2,mobile:true});
    // 首启
    let t0=Date.now();
    await c.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'index.html')).href});
    for(let i=0;i<200;i++){try{if(await c.eval(`!!document.getElementById('start')&&!document.getElementById('start').hidden`))break}catch{}await wait(100)}
    log('firstPaintMs',Date.now()-t0);
    // 建司
    t0=Date.now();
    await c.eval(`document.getElementById('company-input').value='基准测试科技';document.getElementById('ceo-input').value='林远';document.getElementById('new-game').click()`);
    for(let i=0;i<200;i++){try{if(await c.eval(`!!GameRemake.state()`))break}catch{}await wait(100)}
    log('companyCreateMs',Date.now()-t0);
    // 连续 12 月（用 runMonths，撞停机为正常，统计真实推进数）
    t0=Date.now();
    const monthsBefore=await c.eval(`GameRemake.state().months`);
    let advanced=0;
    for(let i=0;i<4&&advanced<12;i++){
      await c.eval(`GameRemake.closeDialog();GameRemake.runMonths(3)`);
      const m=await c.eval(`GameRemake.state().months`);
      advanced=m-monthsBefore;
      await wait(300);
    }
    log('twelveMonthsMs',Date.now()-t0);
    log('monthsAdvanced',advanced);
    // 内存（headless Chrome heap 估值）
    const mem=await c.eval(`JSON.stringify(performance.memory?{used:Math.round(performance.memory.usedJSHeapSize/1048576),total:Math.round(performance.memory.totalJSHeapSize/1048576)}:{})`);
    log('heapMB',mem);
    // 存档尺寸与异常
    const saveSize=await c.eval(`(()=>{const v=localStorage.getItem('zgc_remake_slot_1')||'';return Math.round(v.length/1024)})()`);
    log('saveKB',saveSize);
    log('runtimeErrors',c.errors.length);
    if(c.errors.length&&!J)console.log('首个异常:',c.errors[0].slice(0,120));
    // 视口健康
    const overflow=await c.eval(`document.documentElement.scrollWidth<=innerWidth+1`);
    log('noHorizontalOverflow',overflow);
    if(J)console.log(JSON.stringify(out,null,2));
    else console.log('\nR11 预检结论: '+(c.errors.length===0&&overflow&&advanced>=10?'PASS（低端模拟下可用，真机验收仍需实物）':'需复查'));
  }finally{
    try{c&&c.ws.close()}catch{}
    browser.kill();
    await cleanupProfile(profile);
  }
})().catch(e=>{if(J){out.fatal=String(e);console.log(JSON.stringify(out))}else{console.error('FATAL',e);process.exit(1)}});

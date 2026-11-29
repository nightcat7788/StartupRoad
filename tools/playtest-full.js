// 全面试玩：站在用户角度建公司 → 真实经营各模块 → 逐模块截图 → 连跑月结 → 体验报告。
// 用法：node tools/playtest-full.js
// 输出：qa-play-20261119/*.png + playtest-report.json + 控制台摘要
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const chromePath=require('../remake/chrome-path.cjs');
const wait=ms=>new Promise(r=>setTimeout(r,ms));
const OUT=path.join(__dirname,'..','qa-play-20261119');
fs.mkdirSync(OUT,{recursive:true});
class CDP{
  constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);
    this.ws.onmessage=e=>{const m=JSON.parse(e.data);
      if(m.id){const p=this.pending.get(m.id);if(p){this.pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}}
      else if(m.method==='Runtime.exceptionThrown')this.errors.push(m.params.exceptionDetails.exception?.description||m.params.exceptionDetails.text)}}
  open(){return new Promise((r,j)=>{this.ws.onopen=r;this.ws.onerror=j})}
  send(method,params={}){return new Promise((r,j)=>{const id=++this.id;this.pending.set(id,{resolve:r,reject:j});this.ws.send(JSON.stringify({id,method,params}))})}
  async eval(expression){const r=await this.send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true,userGesture:true});
    if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||r.exceptionDetails.text);return r.result.value}
  async shot(name){const s=await this.send('Page.captureScreenshot',{format:'png'});fs.writeFileSync(path.join(OUT,name),Buffer.from(s.data,'base64'));return name}
}
const report={steps:[],views:[],trajectory:[],errors:[],notes:[]};
(async()=>{
const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-full-')),browser=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
let c;try{
let port;for(let i=0;i<150;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];break}catch{}await wait(80)}
const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
c=new CDP(target.webSocketDebuggerUrl);await c.open();await c.send('Runtime.enable');await c.send('Page.enable');
await c.send('Emulation.setDeviceMetricsOverride',{width:1440,height:960,deviceScaleFactor:1,mobile:false});
await c.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'..','remake','index.html')).href});await wait(900);
await c.shot('01-title.png');

// ── 开局：填公司/CEO，选出身与办公室，开始新游戏 ──
await c.eval(`(()=>{document.getElementById('company-input').value='玩家视角科技';document.getElementById('ceo-input').value='林玩家';return 1})()`);
await c.eval(`document.getElementById('new-game').click()`);await wait(500);
// 关引导弹窗（记忆：new-game 后引导弹窗开着，先关再截）
await c.eval(`(()=>{const m=document.getElementById('dialog-mask');if(m&&!m.hidden)document.getElementById('dialog-close').click();return 1})()`);await wait(300);
await c.shot('02-home-fresh.png');

// ── 真实经营造数：模拟玩家在各模块的真实操作（业务 API，与 gameplay-loop-audit 口径一致）──
const setup=await c.eval(`(()=>{
  const s=GameRemake.state();const log=[];
  const T=(l,f)=>{try{const r=f();log.push(l+':'+(r&&r.ok===false?('FAIL('+(r.message||'')+')'):'ok'))}catch(e){log.push(l+':ERR('+e.message+')')}};
  // 人才：招聘研发/销售/生产
  for(const d of ['研发部','销售部','生产部'])T('招聘'+d,()=>TalentGame.hireOrdinary(s,d));
  // 市场：签代理 + 备货
  T('签代理',()=>{const o=MarketGame.availableOffers(s)[0];return o?MarketGame.signAgency(s,o.id):{ok:false,message:'无报价'}});
  T('代理备货',()=>{const a=(s.market.agencies||[])[0];return a?MarketGame.restock(s,a.id,60):{ok:false,message:'无代理'}});
  // 自研：立项软件并推进到发布
  T('自研立项',()=>OperationsGame.startProduct(s,'玩家办公软件','software',{route:'balanced',audience:'business',platform:'desktop',theme:s.year<1996?'documents':'industry'}));
  // 广告：公司形象投放
  T('投广告',()=>{const ch=Object.keys(MarketGame.campaignChannels)[0];return MarketGame.startCampaign(s,'company','',ch,30000)});
  // 地产：买地
  T('买地',()=>{const lot=s.estate.lots.find(l=>l.owner==='none');return lot?EstateGame.buy(s,lot.id):{ok:false,message:'无空地'}});
  // 公司：银行贷款
  T('贷款',()=>CompanyGame.borrow(s,100000,12));
  return JSON.stringify({log:log,cash:Math.round(s.cash),staff:s.staff,products:(s.operations.products||[]).length,agencies:(s.market.agencies||[]).length,months:s.months});
})()`);
report.notes.push('经营造数: '+setup);
console.log('经营造数: '+setup);
await wait(300);

// ── 逐模块遍历 + 截图 + 体验指标（操作项/表单/数字/空态/异常）──
const MODULES=[['home','园区'],['operations','业务'],['market','市场'],['company','公司'],['talent','人才'],['report','报表']];
const PROBE=`(()=>{
  const ws=document.getElementById('workspace');
  const seen=new Set();const actions=[];
  for(const el of ws.querySelectorAll('[onclick]')){
    const call=(el.getAttribute('onclick')||'').trim();
    const fn=(call.match(/GameRemake\\.([A-Za-z_$][\\w$]*)/)||[])[1];if(!fn)continue;
    const label=(el.textContent||'').trim().replace(/\\s+/g,' ').slice(0,16)||el.tagName;
    const key=fn+'|'+label;if(seen.has(key))continue;seen.add(key);
    actions.push(fn);
  }
  const inputs=ws.querySelectorAll('input,select,textarea').length;
  const text=(ws.innerText||'').trim();
  return JSON.stringify({actions:actions.length,inputs:inputs,chars:text.length,
    emptyMarks:(text.match(/暂无|尚未|还没有|无可用|当前没有/g)||[]).length,
    numbers:(text.match(/[\\d,]+(\\.\\d+)?\\s*(万|%|元|件|人|月|年)?/g)||[]).length,
    overflow:ws.scrollWidth>ws.clientWidth+4});
})()`;
let viewIdx=0;
for(const [page,label] of MODULES){
  await c.eval(`(()=>{const b=document.querySelector('#primary-nav button[data-page="${page}"]');if(b)b.click();return 1})()`);await wait(200);
  const subs=JSON.parse(await c.eval(`JSON.stringify([...document.querySelectorAll('.module-tabs button')].map(b=>b.textContent.trim()))`));
  const views=subs.length?subs:['(单页)'];
  for(let vi=0;vi<views.length;vi++){
    if(subs.length){await c.eval(`(()=>{const b=[...document.querySelectorAll('.module-tabs button')][${vi}];if(b)b.click();return 1})()`);await wait(160);}
    const raw=JSON.parse(await c.eval(PROBE));
    viewIdx++;
    const shotName='v'+String(viewIdx).padStart(2,'0')+'-'+page+'-'+(subs.length?vi:0)+'.png';
    await c.shot(shotName);
    report.views.push({module:label,view:views[vi],shot:shotName,...raw});
    console.log(`  ${label}/${views[vi]}  操作${raw.actions} 表单${raw.inputs} 数字${raw.numbers} 空态${raw.emptyMarks}${raw.overflow?' ⚠️溢出':''}`);
  }
}

// ── 连跑 12 个月，记录轨迹 + 月结体验 ──
await c.eval(`(()=>{const b=document.querySelector('#primary-nav button[data-page="operations"]');if(b)b.click();return 1})()`);await wait(200);
const snap=`(()=>{const s=GameRemake.state();return {y:s.year,m:s.month,cash:Math.round(s.cash),staff:s.staff,aw:Math.round(s.market.awareness),share:+(s.market.share||0).toFixed(1),products:(s.operations.products||[]).length,orders:(s.market.orders||[]).length}})()`;
report.trajectory.push(await c.eval(snap));
for(let i=0;i<12;i++){
  // 玩家每月主动经营：交付可交付订单 + 推进研发里程碑 + 发布就绪产品 + 软性产品补库存
  await c.eval(`(()=>{const s=GameRemake.state();
    for(const o of (s.market.orders||[]).filter(o=>o.status==='open'||o.status==='overdue')){
      const p=MarketGame.item(s,o.productKey);
      if(p&&p.record.inventory>=o.qty)try{MarketGame.deliver(s,o.id)}catch(e){}
    }
    const pr=s.operations.project;
    if(pr&&pr.status==='review'){
      try{if(pr.milestone==='prototype'&&!pr.prototypeReview)OperationsGame.resolvePrototypeGate(s,'continue')}catch(e){}
      try{const d=OperationsGame.decisionFor(pr);const ch=d&&Object.keys(d.options)[0];if(ch)OperationsGame.resolveMilestone(s,ch)}catch(e){}
    }
    if(pr&&pr.status==='ready'){try{OperationsGame.release(s,'quiet')}catch(e){}}
    const prod=(s.operations.products||[]).find(x=>x.status==='active');
    if(prod&&prod.inventory<35&&OperationsGame.isSoftProduct(prod.type)){try{const q=OperationsGame.replicateQuote(s,prod.id,200);if(q.ok&&s.cash>q.total+s.companyFinance.safetyCash)OperationsGame.replicateProduct(s,prod.id,200)}catch(e){}}
    return 1})()`);
  await c.eval(`GameRemake.nextMonth()`);await wait(120);
  await c.eval(`(()=>{try{GameRemake.closeDialog()}catch(e){}})()`);await wait(40);
  report.trajectory.push(await c.eval(snap));
}
await c.shot('90-after-12-months.png');

report.errors=c.errors;
fs.writeFileSync(path.join(OUT,'playtest-report.json'),JSON.stringify(report,null,1));
console.log('\n=== 轨迹 ===');
for(const r of report.trajectory)console.log(`${r.y}-${String(r.m).padStart(2,'0')} cash=${r.cash} staff=${r.staff} aw=${r.aw} share=${r.share} products=${r.products} orders=${r.orders}`);
console.log('\n运行时异常: '+c.errors.length);
console.log('截图目录: '+OUT);
}catch(e){console.error('FAIL',e);process.exitCode=1}finally{try{browser.kill()}catch{}process.exit(process.exitCode||0)}
})();

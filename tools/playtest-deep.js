// 深度试玩：边缘系统 + NPC 竞争体验 + 长经营轨迹。用完保留（可复用）。
// 用法：node tools/playtest-deep.js → qa-play-20261119/deep-*.png + deep-report.json
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const chromePath=require('../remake/chrome-path.cjs');
const wait=ms=>new Promise(r=>setTimeout(r,ms));
const OUT=path.join(__dirname,'..','qa-play-20261119');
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
const report={systems:[],errors:[],trajectory:[]};
(async()=>{
const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-deep-')),browser=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
let c;try{
let port;for(let i=0;i<150;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];break}catch{}await wait(80)}
const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
c=new CDP(target.webSocketDebuggerUrl);await c.open();await c.send('Runtime.enable');await c.send('Page.enable');
await c.send('Emulation.setDeviceMetricsOverride',{width:1440,height:960,deviceScaleFactor:1,mobile:false});
await c.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'..','remake','index.html')).href});await wait(900);
await c.eval(`(()=>{document.getElementById('company-input').value='深度试玩';document.getElementById('ceo-input').value='深玩';return 1})()`);
await c.eval(`document.getElementById('new-game').click()`);await wait(400);
await c.eval(`(()=>{const m=document.getElementById('dialog-mask');if(m&&!m.hidden)document.getElementById('dialog-close').click();return 1})()`);await wait(200);

// 造到中期（有产品/员工/现金/声望），供边缘系统验收
await c.eval(`(()=>{
  const s=GameRemake.state();const T=f=>{try{f()}catch(e){}};
  for(const d of ['研发部','研发部','销售部'])T(()=>TalentGame.hireOrdinary(s,d));
  const o=MarketGame.availableOffers(s)[0];if(o)T(()=>MarketGame.signAgency(s,o.id));
  const a=s.market.agencies[0];if(a)T(()=>MarketGame.restock(s,a.id,60));
  T(()=>OperationsGame.startProduct(s,'深度软件','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents'}));
  return 1})()`);
// 推进产品发布 + 中期
for(let i=0;i<12;i++){await c.eval(`(()=>{const s=GameRemake.state();const pr=s.operations.project;if(pr&&pr.status==='review'){try{if(pr.milestone==='prototype'&&!pr.prototypeReview)OperationsGame.resolvePrototypeGate(s,'continue')}catch(e){}try{const d=OperationsGame.decisionFor(pr);const ch=d&&Object.keys(d.options)[0];if(ch)OperationsGame.resolveMilestone(s,ch)}catch(e){}}if(pr&&pr.status==='ready')try{OperationsGame.release(s,'quiet')}catch(e){}return 1})()`);await c.eval(`GameRemake.nextMonth()`);await c.eval(`(()=>{try{GameRemake.closeDialog()}catch(e){}})()`);await wait(60)}

const rec=async(name,jsExpr,shotName)=>{
  let r;try{r=await c.eval(jsExpr)}catch(e){r='EVAL-ERR:'+e.message.slice(0,40)}
  report.systems.push({system:name,result:r});
  if(shotName)await c.shot(shotName);
  console.log('\n【'+name+'】\n'+r);
};

// 边缘系统1：NPC 竞争联络与反制
await rec('NPC竞争',`(()=>{
  const s=GameRemake.state();const log=[];
  const comp=(s.market.competitors||[])[0];
  if(comp){log.push('对手='+comp.name+' 关系='+comp.relation);
    const ct=MarketGame.contactPreview?MarketGame.contactPreview(s,comp.id):null;log.push('联络预览='+!!ct);
    const act=MarketGame.contestChance?MarketGame.contestChance(s,comp.id):null;log.push('争夺概率='+(act?JSON.stringify(act):'no'));
  }
  return JSON.stringify({log:log,npcCount:(s.market.competitors||[]).length});
})()`,'deep-01-npc.png');

// 边缘系统2：大客户竞标
await rec('大客户竞标',`(()=>{
  const s=GameRemake.state();const log=[];
  const pv=MarketGame.keyAccountPreview(s,'balanced');
  log.push('竞标预览='+(pv?('margin='+pv.margin+' 商机='+(pv.opportunities?pv.opportunities.length:0)):'no'));
  if(pv&&pv.margin>=10){const r=MarketGame.bidKeyAccount(s,'balanced');log.push('投标='+r.ok)}
  return JSON.stringify({log:log});
})()`,'deep-02-keyaccount.png');

// 边缘系统3：专利
await rec('专利',`(()=>{
  const s=GameRemake.state();const log=[];
  const r=MarketGame.applyPatent(s);log.push('申请专利='+r.ok+(r.ok?'':'('+r.message+')'));
  if(r.ok)log.push('专利数='+((s.market.patents||[]).length));
  return JSON.stringify({log:log});
})()`,'deep-03-patent.png');

// 边缘系统4：门店策略
await rec('门店策略',`(()=>{
  const s=GameRemake.state();const log=[];
  const r=MarketGame.setStoreStrategy(s,'optimize');log.push('优化商品='+r.ok+(r.ok?'':'('+r.message+')'));
  const d=MarketGame.storeDiagnosis(s);log.push('诊断='+(d?JSON.stringify({level:d.level,rent:d.rent}):'no'));
  return JSON.stringify({log:log});
})()`,'deep-04-store.png');

// 边缘系统5：人才深度（晋升/调岗/辞退/股权）
await rec('人才深度',`(()=>{
  const s=GameRemake.state();const log=[];
  const e=s.talent.employees[0];
  if(e){
    const pr=TalentGame.promotionPreview(s,e.id);log.push('晋升预览='+(pr?('need='+pr.need+' ok='+pr.ok):'no'));
    const tr=TalentGame.transferPreview(s,e.id,'销售部');log.push('调岗预览='+(tr?tr.ok:'no'));
    const eq=TalentGame.grantEquity(s,e.id);log.push('股权激励='+eq.ok+(eq.ok?'':'('+eq.message+')'));
  }
  return JSON.stringify({log:log});
})()`,'deep-05-talent.png');

// 边缘系统6：资本（贷款/还款/股票）
await rec('资本操作',`(()=>{
  const s=GameRemake.state();const log=[];
  const b=CompanyGame.borrow(s,100000,12);log.push('贷款='+b.ok);
  const rp=CompanyGame.repaymentPreview(s);log.push('还款预览='+!!rp);
  const stocks=s.companyFinance.stocks||[];log.push('可买股票数='+stocks.length);
  return JSON.stringify({log:log,cash:Math.round(s.cash)});
})()`,'deep-06-capital.png');

// 边缘系统7：海外渠道（中后期才开放，看门槛）
await rec('海外渠道',`(()=>{
  const s=GameRemake.state();const log=[];
  const v=CompanyGame.visitOverseas?CompanyGame.visitOverseas(s):null;log.push('海外考察='+(v?JSON.stringify(v).slice(0,60):'no'));
  return JSON.stringify({log:log,year:s.year});
})()`,'deep-07-overseas.png');

// 长经营轨迹（再推进 24 月，看 NPC 竞争压力下的表现）
const snap=`(function(){
  var s=GameRemake.state();
  var top=Math.max.apply(null,s.market.competitors.map(function(c){return c.asset}));
  return {y:s.year,m:s.month,cash:Math.round(s.cash),share:+(s.market.share||0).toFixed(1),topNpc:Math.round(top/10000),aw:Math.round(s.market.awareness)};
})()`;
for(let i=0;i<24;i++){
  await c.eval(`(()=>{const s=GameRemake.state();
    for(const o of s.market.orders.filter(o=>o.status==='open'||o.status==='overdue')){const p=MarketGame.item(s,o.productKey);if(p&&p.record.inventory>=o.qty)try{MarketGame.deliver(s,o.id)}catch(e){}}
    const a=s.market.agencies[0];if(a&&a.inventory<35)try{const q=MarketGame.restockPreview(s,a.id,60);if(q.ok)MarketGame.restock(s,a.id,60)}catch(e){}
    const off=s.companyFinance.office;if(off&&off.monthsLeft<=1&&!off.pending)try{CompanyGame.renewOffice(s)}catch(e){}
    return 1})()`);
  await c.eval(`GameRemake.nextMonth()`);await c.eval(`(()=>{try{GameRemake.closeDialog()}catch(e){}})()`);await wait(50);
  report.trajectory.push(await c.eval(snap));
}
console.log('\n=== 24月轨迹（NPC 竞争压力下）===');
report.trajectory.forEach(r=>console.log(r.y+'-'+String(r.m).padStart(2,'0')+' cash='+r.cash+' share='+r.share+'% 最强NPC='+r.topNpc+'万 aw='+r.aw));
await c.shot('deep-90-late.png');

report.errors=c.errors;
fs.writeFileSync(path.join(OUT,'deep-report.json'),JSON.stringify(report,null,1));
console.log('\n运行时异常: '+c.errors.length);
}catch(e){console.error('FAIL',e);process.exitCode=1}finally{try{browser.kill()}catch{}process.exit(process.exitCode||0)}
})();

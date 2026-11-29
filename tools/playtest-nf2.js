// 新玩法补充验收：上市资本（推进到 1996+）+ 代理库存清理（推进到产品退市年代）。
// 真实经营循环维持存活，推进到目标年代后验收。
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
const report={};
(async()=>{
const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-nf2-')),browser=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
let c;try{
let port;for(let i=0;i<150;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];break}catch{}await wait(80)}
const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
c=new CDP(target.webSocketDebuggerUrl);await c.open();await c.send('Runtime.enable');await c.send('Page.enable');
await c.send('Emulation.setDeviceMetricsOverride',{width:1440,height:960,deviceScaleFactor:1,mobile:false});
await c.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'..','remake','index.html')).href});await wait(900);
await c.eval(`(()=>{document.getElementById('company-input').value='中后期验收';document.getElementById('ceo-input').value='验收员';return 1})()`);
await c.eval(`document.getElementById('new-game').click()`);await wait(400);
await c.eval(`(()=>{const m=document.getElementById('dialog-mask');if(m&&!m.hidden)document.getElementById('dialog-close').click();return 1})()`);await wait(200);

// 真实经营循环（代理+商业项目+自研+领声望），维持存活并积累上市条件
await c.eval(`window.__operate=function(){
  const s=GameRemake.state();
  const T=f=>{try{f()}catch(e){}};
  for(const o of s.market.orders.filter(o=>o.status==='open'||o.status==='overdue')){
    const p=MarketGame.item(s,o.productKey);if(p&&p.record.inventory>=o.qty)T(()=>MarketGame.deliver(s,o.id));
  }
  if(!s.market.agencies.some(a=>a.status==='active')){const o=MarketGame.availableOffers(s)[0];if(o)T(()=>MarketGame.signAgency(s,o.id))}
  for(const a of s.market.agencies.filter(a=>a.status==='active'&&a.inventory<35))T(()=>{const q=MarketGame.restockPreview(s,a.id,60);if(q.ok&&q.cashAfter>=s.companyFinance.safetyCash)MarketGame.restock(s,a.id,60)});
  for(const a of s.market.agencies.filter(a=>a.status==='renewal_due'))T(()=>MarketGame.resolveAgencyRenewal(s,a.id,'renew'));
  const off=s.companyFinance.office;if(off&&off.monthsLeft<=1&&!off.pending)T(()=>CompanyGame.renewOffice(s));
  if(s.staff<3)T(()=>TalentGame.hireOrdinary(s,'研发部'));
  if(!s.current){const best=OperationsGame.commercialProjectOffers(s).filter(p=>OperationsGame.commercialProjectPreview(s,p.id).ok).sort((a,b)=>(b.reward-b.cost)/b.months-(a.reward-a.cost)/a.months)[0];
    if(best)T(()=>{GameCash.change(s,-best.cost,'商业项目启动');s.current={...best,progress:0,monthsLeft:best.months}})}
  const pr=s.operations.project;
  if(pr&&pr.status==='review'){T(()=>{if(pr.milestone==='prototype'&&!pr.prototypeReview)OperationsGame.resolvePrototypeGate(s,'continue')});
    T(()=>{const d=OperationsGame.decisionFor(pr);const ch=d&&Object.keys(d.options)[0];if(ch)OperationsGame.resolveMilestone(s,ch)})}
  if(pr&&pr.status==='ready')T(()=>OperationsGame.release(s,'quiet'));
  if(!s.operations.project&&(s.operations.products||[]).length<3&&s.talent.employees.length){
    T(()=>OperationsGame.startProduct(s,'中长期软件'+s.months,'software',{route:'balanced',audience:'business',platform:'desktop',theme:s.year<1996?'documents':s.year<2010?'industry':'mobile'}))}
  const prod=(s.operations.products||[]).find(x=>x.status==='active');
  if(prod&&prod.inventory<35&&OperationsGame.isSoftProduct(prod.type))T(()=>{const q=OperationsGame.replicateQuote(s,prod.id,200);if(q.ok&&s.cash>q.total+s.companyFinance.safetyCash)OperationsGame.replicateProduct(s,prod.id,200)});
  for(const a of SystemGame.achievements(s))if(a.complete&&!a.claimed)T(()=>SystemGame.claim(s,a.id));
  for(const r of SystemGame.goals(s).stages)for(const it of r.items)if(it.claimable)T(()=>SystemGame.claimGoal(s,it.id));
  return 1;
}`);
// 推进函数：每月经营 + 月结 + 关弹窗
await c.eval(`window.__adv=function(){
  window.__operate();GameRemake.nextMonth();
  const m=document.getElementById('dialog-mask');if(m&&!m.hidden)document.getElementById('dialog-close').click();
  const s=GameRemake.state();return s.year+'-'+s.month+' cash='+Math.round(s.cash)+' ended='+!!s.progression.ended;
}`);

// 推进到 1996 年（上市门槛年代），每月真实经营
let guard=0,lastState='';
while(guard++<200){
  lastState=await c.eval(`window.__adv()`);
  const yr=await c.eval(`GameRemake.state().year`);
  const ended=await c.eval(`!!GameRemake.state().progression.ended`);
  if(ended){console.log('提前终局于 '+lastState);break}
  if(yr>=1996)break;
}
const midState=await c.eval(`(()=>{const s=GameRemake.state();return JSON.stringify({year:s.year,cash:Math.round(s.cash),rep:s.rep,products:(s.operations.products||[]).length,staff:s.staff,ended:!!s.progression.ended})})()`);
console.log('推进到 1996 状态: '+midState);
report.midState=JSON.parse(midState);

// 验收上市资本
const ipo=await c.eval(`(()=>{
  const s=GameRemake.state();const log=[];
  const st=CompanyGame.ipoStatus(s);
  log.push('IPO可用='+st.ok+(st.ok?'':'('+(st.message||st.reason||JSON.stringify(st))+')'));
  if(st.ok){
    const r=CompanyGame.listCompany(s,25);log.push('上市='+r.ok+(r.ok?'':'('+r.message+')'));
    if(r.ok){
      log.push('已上市='+!!s.companyFinance.publicCompany);
      const pc=s.companyFinance.publicCompany;
      if(pc)log.push('公众持股='+pc.publicPercent+'%');
      const ir=CompanyGame.publicActionPreview(s,'ir');if(ir&&ir.ok)log.push('路演='+CompanyGame.publicCompanyAction(s,'ir').ok);
      const bb=CompanyGame.publicActionPreview(s,'buyback');log.push('回购预览='+bb.ok+(bb.ok?'':'('+(bb.message||'')+')'));
      if(bb.ok)log.push('回购执行='+CompanyGame.publicCompanyAction(s,'buyback').ok);
      const is=CompanyGame.publicActionPreview(s,'issue');log.push('增发预览='+is.ok+(is.ok?'':'('+(is.message||'')+')'));
      log.push('分红政策='+CompanyGame.setDividendPolicy(s,20).ok);
    }
  }
  return JSON.stringify({log:log,year:s.year,rep:s.rep});
})()`);
console.log('\n【上市资本】\n'+ipo);
report.ipo=JSON.parse(ipo);
await c.shot('nf2-01-ipo.png');

// 继续推进到 2004+，验代理库存清理（早期代理产品到退市年代）
let g2=0;
while(g2++<150){
  await c.eval(`window.__adv()`);
  const yr=await c.eval(`GameRemake.state().year`);
  const ended=await c.eval(`!!GameRemake.state().progression.ended`);
  if(ended)break;
  if(yr>=2004)break;
}
const cleanup=await c.eval(`(()=>{
  const s=GameRemake.state();const log=[];
  log.push('当前年='+s.year);
  const ags=s.market.agencies||[];
  log.push('代理数='+ags.length);
  ags.forEach(a=>log.push('  代理 '+a.id+' 状态='+MarketGame.agencyStatus(s,a)+' 库存='+a.inventory));
  // 找退市/过时的代理做清理
  const old=ags.find(a=>MarketGame.agencyStatus(s,a)!=='active'&&a.inventory>0);
  if(old){
    const q=MarketGame.agencyInventoryCleanupPreview(s,old.id);
    log.push('清理预览='+JSON.stringify(q&&Object.keys(q)));
    if(q){const r=MarketGame.liquidateAgencyInventory(s,old.id);log.push('折价清仓='+r.ok+(r.ok?'':'('+r.message+')'))}
  }else log.push('无退市代理（或库存为0）');
  return JSON.stringify({log:log,year:s.year});
})()`);
console.log('\n【代理库存清理】\n'+cleanup);
report.cleanup=JSON.parse(cleanup);
await c.shot('nf2-02-cleanup.png');

report.errors=c.errors;
fs.writeFileSync(path.join(OUT,'nf2-report.json'),JSON.stringify(report,null,1));
console.log('\n运行时异常: '+c.errors.length);
}catch(e){console.error('FAIL',e);process.exitCode=1}finally{try{browser.kill()}catch{}process.exit(process.exitCode||0)}
})();

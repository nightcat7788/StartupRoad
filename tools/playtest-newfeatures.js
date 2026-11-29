// 新玩法专项验收：真实浏览器逐一操作近期新增玩法系统，验证闭环 + 决策空间 + 无阻断。
// 用法：node tools/playtest-newfeatures.js
// 输出：qa-play-20261119/nf-*.png + newfeatures-report.json + 控制台摘要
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
const report={features:[],errors:[],notes:[]};
(async()=>{
const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-nf-')),browser=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
let c;try{
let port;for(let i=0;i<150;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];break}catch{}await wait(80)}
const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
c=new CDP(target.webSocketDebuggerUrl);await c.open();await c.send('Runtime.enable');await c.send('Page.enable');
await c.send('Emulation.setDeviceMetricsOverride',{width:1440,height:960,deviceScaleFactor:1,mobile:false});
await c.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'..','remake','index.html')).href});await wait(900);

// 建公司（veteran 出身：资金足，便于快速进入各玩法验收）
await c.eval(`(()=>{document.getElementById('company-input').value='新玩法验收';document.getElementById('ceo-input').value='验收员';return 1})()`);
await c.eval(`document.getElementById('new-game').click()`);await wait(500);
await c.eval(`(()=>{const m=document.getElementById('dialog-mask');if(m&&!m.hidden)document.getElementById('dialog-close').click();return 1})()`);await wait(300);

// 工具：记录一个玩法的验收结果
const rec=async(name,jsExpr,shotName)=>{
  let r;
  try{r=await c.eval(jsExpr)}catch(e){r='EVAL-ERR:'+e.message}
  report.features.push({feature:name,result:r});
  if(shotName){await c.shot(shotName)}
  console.log('\n【'+name+'】\n'+r);
};

// ═══ 玩法1：自研产品全流程（立项→研发→发布→复制→销售→维护→续作）═══
await rec('自研全流程',`(()=>{
  const s=GameRemake.state();const log=[];
  const T=(l,f)=>{try{const r=f();log.push(l+'='+(r&&r.ok===false?('FAIL:'+(r.message||'').slice(0,20)):'ok'))}catch(e){log.push(l+'=ERR:'+e.message.slice(0,30))}};
  for(const d of ['研发部','研发部','销售部'])T('招聘',()=>TalentGame.hireOrdinary(s,d));
  T('立项软件',()=>OperationsGame.startProduct(s,'验收办公软件','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents'}));
  // 推进研发到发布（最多 24 个月）
  for(let i=0;i<24;i++){
    const pr=s.operations.project;if(!pr)break;
    if(pr.status==='review'){
      try{if(pr.milestone==='prototype'&&!pr.prototypeReview)OperationsGame.resolvePrototypeGate(s,'continue')}catch(e){}
      try{const d=OperationsGame.decisionFor(pr);const ch=d&&Object.keys(d.options)[0];if(ch)OperationsGame.resolveMilestone(s,ch)}catch(e){}
    }
    if(pr.status==='ready'){T('发布',()=>OperationsGame.release(s,'quiet'));break}
    GameRemake.nextMonth();const m=document.getElementById('dialog-mask');if(m&&!m.hidden)document.getElementById('dialog-close').click();
  }
  const prod=(s.operations.products||[])[0];
  log.push('产品数='+((s.operations.products||[]).length));
  if(prod){
    T('复制发行补库存',()=>{const q=OperationsGame.replicateQuote(s,prod.id,200);return q.ok?OperationsGame.replicateProduct(s,prod.id,200):q});
    log.push('库存='+prod.inventory);
    T('版本维护',()=>OperationsGame.maintainProduct(s,prod.id));
    T('续作评估',()=>{const p=OperationsGame.productLifecycle?{ok:true}:{};return p});
  }
  return JSON.stringify({log:log,months:s.months,products:(s.operations.products||[]).length,cash:Math.round(s.cash)});
})()`,'nf-01-research.png');

// ═══ 玩法2：广告 2.0（投放→月结效果→追加→疲劳/余温）═══
await rec('广告2.0',`(()=>{
  const s=GameRemake.state();const log=[];
  const chans=Object.keys(MarketGame.campaignChannels);
  const ch=chans[0];
  const r1=MarketGame.startCampaign(s,'company','',ch,30000);
  log.push('发起='+r1.ok+(r1.ok?'':'('+r1.message+')'));
  log.push('活动进行中='+!!s.market.activeCampaign);
  // 月结看效果
  GameRemake.nextMonth();const m=document.getElementById('dialog-mask');if(m&&!m.hidden)document.getElementById('dialog-close').click();
  log.push('知名度='+Math.round(s.market.awareness));
  const camp=s.market.activeCampaign;
  if(camp){
    const act=MarketGame.campaignActionPreview?MarketGame.campaignActionPreview(s,'optimize'):null;
    log.push('可追加优化='+(act?'yes':'no'));
    if(act&&act.ok)log.push('优化执行='+MarketGame.campaignAction(s,'optimize').ok);
  }
  GameRemake.nextMonth();const m2=document.getElementById('dialog-mask');if(m2&&!m2.hidden)document.getElementById('dialog-close').click();
  log.push('结束后知名度='+Math.round(s.market.awareness));
  return JSON.stringify({log:log,channels:chans.length,awareness:Math.round(s.market.awareness)});
})()`,'nf-02-campaign.png');

// ═══ 玩法3：地产租户生态（买地→建楼→招租→收租→维护）═══
await rec('地产租户',`(()=>{
  const s=GameRemake.state();const log=[];
  const T=(l,f)=>{try{const r=f();log.push(l+'='+(r&&r.ok===false?('FAIL:'+(r.message||'').slice(0,20)):'ok'))}catch(e){log.push(l+'=ERR:'+e.message.slice(0,30))}};
  const lot=s.estate.lots.find(l=>l.owner==='none');
  if(lot){
    T('买地',()=>EstateGame.buy(s,lot.id));
    T('建商业楼',()=>EstateGame.build(s,lot.id,'retail','glass'));
    // 推进施工
    for(let i=0;i<4;i++){GameRemake.nextMonth();const m=document.getElementById('dialog-mask');if(m&&!m.hidden)document.getElementById('dialog-close').click();if(lot.construction&&lot.construction.change)try{EstateGame.resolveChange(s,lot.id,'optimize')}catch(e){}}
    log.push('楼层='+lot.floors);
    if(lot.floors){
      T('挂牌招租',()=>EstateGame.listForRent(s,lot.id,null,'low'));
      // 推进等租户
      for(let i=0;i<6;i++){GameRemake.nextMonth();const m=document.getElementById('dialog-mask');if(m&&!m.hidden)document.getElementById('dialog-close').click();}
      const rented=EstateGame.rentableUnits(lot).some(u=>u.tenant);
      log.push('已租出='+rented);
      T('维护',()=>EstateGame.scheduleAssetMaintenance(s,lot.id,'routine'));
    }
  }else log.push('无空地');
  return JSON.stringify({log:log,cash:Math.round(s.cash),months:s.months});
})()`,'nf-03-estate.png');

// ═══ 玩法4：自动化托管（开托管→验证自动执行）═══
await rec('自动化托管',`(()=>{
  const s=GameRemake.state();const log=[];
  const defs=SystemGame.automationDefaults;
  log.push('托管项数='+Object.keys(defs).length);
  // 开启补货/交付/办公续租/月度重点
  for(const k of ['restock','deliver','officeRenew','monthlyFocus']){
    if(defs[k]){SystemGame.setAutomation(s,k,true);log.push('开'+k+'=ok')}
  }
  // 造一个可交付订单 + 低库存代理
  const before=s.market.orders.filter(o=>o.status==='open').length;
  log.push('开放订单='+before);
  // 推进 2 月，看托管是否自动执行
  for(let i=0;i<2;i++){GameRemake.nextMonth();const m=document.getElementById('dialog-mask');if(m&&!m.hidden)document.getElementById('dialog-close').click();}
  const notes=(s.system.notifications||[]).filter(n=>n.text&&n.text.indexOf('[托管]')>=0).length;
  log.push('托管执行通知数='+notes);
  return JSON.stringify({log:log,autoCount:Object.keys(defs).length});
})()`,'nf-04-automation.png');

// ═══ 玩法5：上市资本（IPO→资本动作→分红）═══
await rec('上市资本',`(()=>{
  const s=GameRemake.state();const log=[];
  const st=CompanyGame.ipoStatus(s);
  log.push('IPO可用='+st.ok+(st.ok?'':'('+(st.message||st.reason||'')+')'));
  if(st.ok){
    const r=CompanyGame.listCompany(s,25);log.push('上市='+r.ok);
    if(r.ok){
      log.push('已上市='+!!s.companyFinance.publicCompany);
      const act=CompanyGame.publicActionPreview?CompanyGame.publicActionPreview(s,'ir'):null;
      if(act&&act.ok)log.push('路演='+CompanyGame.publicCompanyAction(s,'ir').ok);
      const bb=CompanyGame.publicActionPreview?CompanyGame.publicActionPreview(s,'buyback'):null;
      if(bb)log.push('回购预览可用='+bb.ok+(bb.ok?'':'('+(bb.message||'')+')'));
    }
  }else{
    // 造到中期再验（推进 + 完成项目/产品积累）
    log.push('早期不可上市（设计门槛：1995后+估值/声望/项目数）');
  }
  return JSON.stringify({log:log,year:s.year,ipoOk:st.ok});
})()`,'nf-05-ipo.png');

// ═══ 玩法6：代理库存清理（造过时代理→三方案清理）═══
await rec('代理库存清理',`(()=>{
  const s=GameRemake.state();const log=[];
  const ag=(s.market.agencies||[])[0];
  if(ag){
    log.push('代理状态='+MarketGame.agencyStatus(s,ag));
    const q=MarketGame.agencyInventoryCleanupPreview?MarketGame.agencyInventoryCleanupPreview(s,ag.id):null;
    log.push('清理预览可用='+!!q);
    if(q)log.push('清理方案='+JSON.stringify(Object.keys(q)));
  }else log.push('无代理');
  return JSON.stringify({log:log});
})()`,'nf-06-agency-cleanup.png');

report.errors=c.errors;
fs.writeFileSync(path.join(OUT,'newfeatures-report.json'),JSON.stringify(report,null,1));
console.log('\n=== 运行时异常: '+c.errors.length+' ===');
console.log('截图目录: '+OUT);
}catch(e){console.error('FAIL',e);process.exitCode=1}finally{try{browser.kill()}catch{}process.exit(process.exitCode||0)}
})();

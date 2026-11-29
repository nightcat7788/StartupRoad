// 真实浏览器长局试玩：从标题页新建公司，按公开经营规则玩到 2030。
// 诊断探针，不加入快速发布门槛；不写现金、不直接推进年份。
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const chromePath=require('./chrome-path.cjs'),wait=ms=>new Promise(r=>setTimeout(r,ms));
class CDP{constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);this.ws.onmessage=e=>{const m=JSON.parse(e.data);if(m.id){const p=this.pending.get(m.id);if(p){this.pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}}else if(m.method==='Runtime.exceptionThrown')this.errors.push(m.params.exceptionDetails.exception?.description||m.params.exceptionDetails.text)}}open(){return new Promise((r,j)=>{this.ws.onopen=r;this.ws.onerror=j})}send(method,params={}){return new Promise((resolve,reject)=>{const id=++this.id;this.pending.set(id,{resolve,reject});this.ws.send(JSON.stringify({id,method,params}))})}async eval(expression){const r=await this.send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true,userGesture:true});if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||r.exceptionDetails.text);return r.result.value}}
function policy(){
  const s=GameRemake.state();GameRemake.closeDialog();
  const office=s.companyFinance&&s.companyFinance.office;if(office&&office.monthsLeft<=1&&!office.pending)CompanyGame.renewOffice(s);
  const reserve=Math.max(s.companyFinance.safetyCash||0,Math.round(60000*ProgressionGame.priceIndex(s.year)));
  const loan=s.companyFinance.loan;if(s.cash<reserve&&!loan){const amount=Math.min(CompanyGame.creditLimit(s),Math.max(50000,Math.round(100000*ProgressionGame.priceIndex(s.year)/10000)*10000));if(amount>=50000)CompanyGame.borrow(s,amount,24)}
  if(loan&&s.cash>reserve*3){const q=CompanyGame.repaymentPreview(s,loan.remaining);if(q.ok)CompanyGame.repay(s,loan.remaining)}
  if(!s.staff)TalentGame.hireOrdinary(s,'研发部');
  if(s.talent.employees.length<2&&s.cash>500000)TalentGame.hireOrdinary(s,'研发部');
  if(!s.talent.employees.some(e=>e.dept==='销售部')&&s.cash>600000)TalentGame.hireOrdinary(s,'销售部');
  for(const a of SystemGame.achievements(s))if(a.complete&&!a.claimed)SystemGame.claim(s,a.id);
  for(const stage of SystemGame.goals(s).stages)for(const item of stage.items)if(item.claimable)SystemGame.claimGoal(s,item.id);
  if(!s.operations.monthlyFocus)for(const id of ['sales','research','outreach','morale']){const q=OperationsGame.monthlyFocusPreview(s,id);if(q&&!q.blocked){OperationsGame.chooseMonthlyFocus(s,id);break}}
  if(s.progression.economy.pending)ProgressionGame.resolveEvent(s,'steady');
  const p=s.operations.project;
  if(p&&p.status==='review'){
    if(p.milestone==='prototype'&&!p.prototypeReview)OperationsGame.resolvePrototypeGate(s,'continue');
    const d=OperationsGame.decisionFor(p),preferred={prototype:'light',marketShift:'hold',technicalIncident:'repair',testing:'fix'}[p.milestone],choice=d&&(Object.hasOwn(d.options,preferred)?preferred:Object.keys(d.options)[0]);if(choice)OperationsGame.resolveMilestone(s,choice);
  }
  if(s.operations.project&&s.operations.project.status==='ready'){
    const p=s.operations.project,q=OperationsGame.releasePreview(s,'expo'),timing=q.ok&&q.score>=75?'headon':'offpeak',transition=OperationsGame.productTransitionPreview(s,p).applicable?'parallel':'none';if(q.ok)OperationsGame.release(s,'expo',timing,transition);
  }
  for(const p of s.operations.products)if(p.type==='hardware-game'&&p.status==='active'&&!(p.ownConsole&&p.ownConsole.registered))OperationsGame.registerOwnConsole(s,p.id);
  const products=s.operations.products.filter(p=>p.status==='active'),last=s.operations.products[0];
  if(!s.operations.project&&s.talent.employees.length){
    const lastYear=last&&(Number(last.releasedYear)||1984),lastMonth=last&&String(last.released||'').match(/年(\d+)月/),age=last?Math.max(0,(s.year-lastYear)*12+(s.month-(lastMonth?Number(lastMonth[1]):1))):99;
    if((!last||age>=36)&&s.operations.products.length<6){
      const sequel=!!(last&&s.operations.products.length%2===0&&last.status==='active'&&((last.score||0)>=60||(last.sold||0)>=500)),types=['software','hardware-pc','game-pc','game-gameconsole','hardware-game'],type=sequel?last.type:types[s.operations.products.length%types.length],themes=OperationsGame.availableThemes(s,type).filter(x=>x.unlocked),theme=sequel?last.theme:(themes.length?themes[themes.length-1].id:''),contents=OperationsGame.availableGameContents(s,type).filter(x=>x.unlocked),platform=sequel?last.platform:(type==='game-gameconsole'||type==='hardware-game'?'terminal':'desktop'),consoles=OperationsGame.ownConsoles(s),options={theme:theme,route:'balanced',audience:type.indexOf('game')===0?'consumer':'business',platform:platform};
      if(type.indexOf('game')===0&&contents.length)options.content=sequel?last.content:contents[contents.length-1].id;
      if(sequel){options.parentId=last.id;options.kind='sequel'}else if(type==='game-gameconsole'&&consoles.length)options.ecosystem={kind:'own_console',id:consoles[0].id};
      const name='长期产品 '+(s.operations.products.length+1),q=OperationsGame.productStartPreview(s,name,type,options);if(q.ok&&q.afterCash>=reserve)OperationsGame.startProduct(s,name,type,options);
    }
  }
  for(const p of s.operations.products.slice()){
    const recent=(p.salesHistory||[]).slice(0,3).reduce((n,x)=>n+(Number(x.qty)||0),0),recentRevenue=(p.salesHistory||[]).slice(0,3).reduce((n,x)=>n+(Number(x.revenue)||0),0),parts=String(p.released||'').match(/(\d+)年(\d+)月/),age=parts?(s.year-Number(parts[1]))*12+s.month-Number(parts[2]):0,service=OperationsGame.afterSalesQuote(s,p),monthlyCost=(service?service.cost:0)+p.inventory*OperationsGame.baseUnitCost(s,p)*.008,weak=age>=60&&recent===0||products.length>5&&age>=24&&recentRevenue<monthlyCost*2+5000*ProgressionGame.priceIndex(s.year);
    if(p.status==='active'&&weak){const retired=MarketGame.retire(s,p.id);if(retired&&retired.ok){const q=MarketGame.retiredStockQuote(s,p.id);if(q.ok&&q.quantity>0)MarketGame.liquidateRetiredStock(s,p.id)}}
  }
  for(const p of s.operations.products.filter(x=>x.status==='active')){
    if(p.inventory>=50)continue;
    if(OperationsGame.isSoftProduct(p.type)){const q=OperationsGame.replicateQuote(s,p.id,200);if(q.ok&&q.afterCash>=reserve)OperationsGame.replicateProduct(s,p.id,200)}
    else if(!(s.operations.odmOrders||[]).some(o=>o.productId===p.id)){const q=OperationsGame.odmQuote(s,p.id,200);if(q.ok&&q.afterCash>=reserve)OperationsGame.orderOdm(s,p.id,200)}
  }
  for(const o of s.market.orders.filter(o=>o.status==='open'||o.status==='overdue')){const p=MarketGame.item(s,o.productKey);if(p&&p.record.inventory>=o.qty)MarketGame.deliver(s,o.id)}
  for(const t of s.market.tickets.filter(t=>t.status==='open'||t.status==='overdue'))MarketGame.resolveTicket(s,t.id,'repair');
  if(s.operations.qualityIncident)OperationsGame.resolveQualityIncident(s,'rework');
  if(!s.current){const latestReport=s.report.months&&s.report.months[0],rescue=!!(latestReport&&latestReport.net<0),best=OperationsGame.commercialProjectOffers(s).filter(p=>{const q=OperationsGame.commercialProjectPreview(s,p.id);return q.ok&&(q.cashAfter>=reserve||rescue&&q.cashAfter>=0&&q.forecast&&q.forecast.onTime)}).sort((a,b)=>(b.reward-b.cost)/b.months-(a.reward-a.cost)/a.months)[0];if(best){GameCash.change(s,-best.cost,'商业项目启动');s.current=Object.assign({},best,{progress:0,monthsLeft:best.months})}}
  if(s.market.store.level<2&&!s.market.store.pendingLevel&&s.cash>800000)MarketGame.upgradeStore(s);
  // 园区是既有业务线：现金充裕时购置一处物业并出租，避免所有压力都押在单一产品上。
  const lot=EstateGame.find(s,'D-03');if(lot.owner==='none'&&s.cash>Math.max(1200000,reserve*4))EstateGame.buy(s,lot.id);
  if(lot.owner==='player'){
    if(lot.construction&&lot.construction.change)EstateGame.resolveChange(s,lot.id,'optimize');
    if(!lot.floors&&!lot.construction)EstateGame.build(s,lot.id,'retail','glass');
    if(lot.floors){for(const unit of EstateGame.rentableUnits(lot)){if(unit.tenant&&unit.tenant.expansion)EstateGame.resolveTenantExpansion(s,lot.id,unit.floor,'decline');if(!unit.tenant&&!unit.listing)EstateGame.listForRent(s,lot.id,unit.floor,'low')}
      if(lot.floors<3&&!lot.floorConstruction&&s.cash>Math.max(1500000,reserve*4))EstateGame.buildFloor(s,lot.id,'retail');
      if(lot.condition<55&&!lot.maintenance&&!lot.floorConstruction)EstateGame.scheduleAssetMaintenance(s,lot.id,'routine');
      for(const id of Object.keys(EstateGame.adOffers)){if(lot.ads.some(a=>a.id===id))continue;if(EstateGame.leaseAd(s,lot.id,id).ok)break}
    }
  }
  GameRemake.nextMonth();GameRemake.closeDialog();
  return {year:s.year,month:s.month,months:s.months,cash:Math.round(s.cash),rep:s.rep,staff:s.staff,products:s.operations.products.length,active:s.operations.products.filter(p=>p.status==='active').length,project:s.operations.project?{name:s.operations.project.name,status:s.operations.project.status,progress:s.operations.project.progress,ageMonths:s.operations.project.ageMonths||0}:null,share:s.market.share,ended:s.progression.ended,result:s.progression.result&&s.progression.result.outcome,reactions:s.market.npcReleases.filter(x=>x.reaction).length,consoles:OperationsGame.ownConsoles(s).length,saveChars:JSON.stringify(s).length,storedChars:(localStorage.getItem('zgc_remake_slot_1')||'').length,distress:s.progression.distressMonths,endReason:s.progression.result&&s.progression.result.reason,lastMonth:s.report.months&&s.report.months[0]?{inflow:s.report.months[0].inflow,outflow:s.report.months[0].outflow,net:s.report.months[0].net}:null,productHealth:s.operations.products.map(p=>({name:p.name,type:p.type,status:p.status,sold:p.sold,revenue:p.revenue,inventory:p.inventory,score:p.score,marketFit:p.marketFit}))};
}
(async()=>{
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-2030-')),browser=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});let client;
  try{
    let port;for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];if(port)break}catch{}await wait(80)}assert(port);
    const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();client=new CDP(target.webSocketDebuggerUrl);await client.open();await client.send('Runtime.enable');await client.send('Page.enable');await client.send('Emulation.setDeviceMetricsOverride',{width:1280,height:900,deviceScaleFactor:1,mobile:false});
    await client.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'index.html')).href});await wait(600);await client.eval(`document.getElementById('company-input').value='长局试玩 2030';document.getElementById('ceo-input').value='YQ';document.getElementById('new-game').click()`);await wait(150);
    const points=[],issues=[],seenProjects=new Map(),t0=Date.now();let final;
    for(let i=0;i<600;i++){
      final=await client.eval(`(${policy.toString()})()`);if(!final||!Number.isFinite(final.cash))throw Error('经营状态损坏');
      if(final.month===1||final.year>2030||final.ended){points.push(final);console.log(`${final.year}-${String(final.month).padStart(2,'0')} · 现金 ${final.cash.toLocaleString()} · 产品 ${final.products} · 员工 ${final.staff} · 份额 ${Math.round(final.share*10)/10}%`)}
      if(final.project){const prev=seenProjects.get(final.project.name)||0;seenProjects.set(final.project.name,Math.max(prev,final.project.progress));if(final.months>24&&final.project.progress<100&&i>24&&final.project.progress===prev&&final.project.status==='developing'){} }
      if(final.cash<0)issues.push({year:final.year,kind:'negative-cash'});if(final.products>30)issues.push({year:final.year,kind:'product-overflow'});
      if(final.year>2030||final.ended)break;
    }
    const packedSlots=await client.eval(`(()=>{GameRemake.saveSlot(2);GameRemake.saveSlot(3);return [1,2,3].map(id=>(localStorage.getItem('zgc_remake_slot_'+id)||'').length)})()`);
    const storageProfile=await client.eval(`(()=>{const s=GameRemake.state(),p=GameRemake.decodeSlot(3)||{};return Object.keys(s).map(key=>({key:key,raw:JSON.stringify(s[key]).length,stored:JSON.stringify(p[key]===undefined?null:p[key]).length})).sort((a,b)=>b.raw-a.raw)})()`);
    const marketProfile=await client.eval(`(()=>{const s=GameRemake.state(),p=GameRemake.decodeSlot(3)||{};return Object.keys(s.market).map(key=>({key:key,raw:JSON.stringify(s.market[key]).length,stored:JSON.stringify(p.market[key]===undefined?null:p.market[key]).length})).sort((a,b)=>b.raw-a.raw).slice(0,20)})()`);
    const result={final,packedSlots,storageProfile,marketProfile,issues,errors:client.errors,elapsedMs:Date.now()-t0};fs.writeFileSync(path.join(__dirname,'..','.tmp-playtest-2030.json'),JSON.stringify(result,null,2));
    if(!final||final.year<2030)throw Error('未能到达 2030：'+JSON.stringify(final));
    if(packedSlots.some(n=>!n)||packedSlots.reduce((a,b)=>a+b,0)>=2400000)throw Error('真实长局三槽容量超标：'+JSON.stringify(packedSlots));
    console.log('PLAYTEST 2030 COMPLETE · '+JSON.stringify(final));console.log('BROWSER ERRORS',client.errors.length,'· 耗时',Math.round(result.elapsedMs/1000)+'s');
  }finally{try{if(client)await client.send('Browser.close')}catch{}browser.kill()}
})().catch(e=>{console.error(e.stack);process.exitCode=1});

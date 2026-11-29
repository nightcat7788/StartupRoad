// 核心经营减法回归（2026-11-17）：常规导航、目标链与旧档绩效清理。
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const chromePath=require('./chrome-path.cjs');
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
class CDP{
  constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);this.ws.onmessage=event=>{const message=JSON.parse(event.data);if(message.id){const pending=this.pending.get(message.id);if(pending){this.pending.delete(message.id);message.error?pending.reject(Error(message.error.message)):pending.resolve(message.result)}}else if(message.method==='Runtime.exceptionThrown')this.errors.push(message.params.exceptionDetails.exception?.description||message.params.exceptionDetails.text)}}
  open(){return new Promise((resolve,reject)=>{this.ws.onopen=resolve;this.ws.onerror=reject})}
  send(method,params={}){return new Promise((resolve,reject)=>{const id=++this.id;this.pending.set(id,{resolve,reject});this.ws.send(JSON.stringify({id,method,params}))})}
  async eval(expression){const result=await this.send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true,userGesture:true});if(result.exceptionDetails)throw Error(result.exceptionDetails.exception?.description||result.exceptionDetails.text);return result.result.value}
}
(async()=>{
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-simplified-'));
  const browser=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
  let client;
  try{
    let port;
    for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];if(port)break}catch{}await wait(80)}
    assert(port);
    const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
    client=new CDP(target.webSocketDebuggerUrl);await client.open();await client.send('Runtime.enable');await client.send('Page.enable');
    await client.send('Emulation.setDeviceMetricsOverride',{width:1280,height:900,deviceScaleFactor:1,mobile:false});
    await client.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'index.html')).href});await wait(500);
    await client.eval(`document.getElementById('company-input').value='精简经营测试';document.getElementById('new-game').click();GameRemake.closeDialog()`);

    // 2026-11-29 修复评审 C-2：恢复完整页集（12 个被裁页面重新进入 tab 栏）——
    // 本清单从"精简经营 4/5/7/4/5"回到全页集 5/9/9/7/7；导航减负意图日后用折叠/渐进披露重做。
    const expected={
      '.operations-tabs':['经营台','商业项目','自研产品','历史周期','决策日志'],
      '.market-tabs':['市场总览','产品代理','海外市场','订单交付','大客户','渠道门店','广告投放','竞争态势','产品线'],
      '.company-tabs':['公司总览','公司档案','权限审批','资产管理','库存明细','资金管理','办公空间','银行融资','资本中心'],
      '.talent-tabs':['人才总览','候选招聘','员工档案','部门与工位','薪资预览','培训计划','绩效评估'],
      '.report-tabs':['经营复盘','月结账目','经营牌照','年度荣誉','年度总结','企业排行榜','公司编年史']
    };
    for(const [selector,labels] of Object.entries(expected)){
      const route={'.operations-tabs':"GameRemake.setOperationsView('console')",'.market-tabs':"GameRemake.setMarketView('overview')",'.company-tabs':"GameRemake.setCompanyView('overview')",'.talent-tabs':"GameRemake.setTalentView('overview')",'.report-tabs':"GameRemake.setReportView('overview')"}[selector];
      const actual=await client.eval(`(()=>{${route};return [...document.querySelectorAll('${selector} button')].map(x=>x.textContent.trim())})()`);
      assert.deepEqual(actual,labels,selector+' 全页集入口（2026-11-29 恢复 12 页）');
    }

    assert(await client.eval(`(()=>{GameRemake.setMarketView('overview');return !document.querySelector('.market-overview, .market-dashboard')?.textContent.includes('制定广告方案')&&!document.querySelector('.market-product-actions')?.textContent.includes('广告')})()`),'市场总览不再引导广告');
    assert(await client.eval(`(()=>{GameRemake.setTalentView('overview');return !document.querySelector('.talent-actions').textContent.includes('绩效')})()`),'人才总览不再引导手工绩效');

    const goalIds=await client.eval(`SystemGame.goals(GameRemake.state()).stages.flatMap(x=>x.items.map(y=>y.id))`);
    assert(goalIds.includes('orders-3')&&goalIds.includes('own-sales-1000'),'新目标必须进入主链');
    assert(!goalIds.includes('campaign-1')&&!goalIds.includes('ipo'),'主链不得再要求广告或上市');
    assert(await client.eval(`(()=>{GameRemake.goToGoal('orders-3');return document.querySelector('.market-tabs .active').textContent==='订单交付'&&!!document.querySelector('.delivery-page')})()`),'订单目标直达核心交付页');
    assert(await client.eval(`(()=>{GameRemake.goToGoal('own-sales-1000');return document.querySelector('.operations-tabs .active').textContent==='自研产品'&&document.querySelector('#workspace h1').textContent==='自研产品'})()`),'自研目标直达核心研发页');

    const legacy=await client.eval(`(()=>{const s=GameRemake.state();TalentGame.hireOrdinary(s,'研发部');const e=s.talent.employees[0],cash=s.cash;e.ability=40;e.morale=40;e.lowPerfMonths=2;e.lowPerfWarned=true;e.lowPerfBlocked=1;const notices=TalentGame.settlePerformanceTrack(s);return {count:s.talent.employees.length,cashSame:s.cash===cash,months:e.lowPerfMonths,warned:e.lowPerfWarned,blocked:e.lowPerfBlocked,notices}})()`);
    assert.deepEqual(legacy,{count:1,cashSame:true,months:0,warned:false,blocked:0,notices:[]},'旧档绩效倒计时只清理，不开人不扣款');

    for(const width of [1280,390]){
      await client.send('Emulation.setDeviceMetricsOverride',{width,height:900,deviceScaleFactor:1,mobile:width===390});await wait(150);
      const layout=await client.eval(`(()=>{GameRemake.setTalentView('overview');const buttons=[...document.querySelectorAll('.talent-tabs button')];return {overflow:document.documentElement.scrollWidth>innerWidth+1,minTarget:Math.min(...buttons.map(x=>x.getBoundingClientRect().height)),count:buttons.length}})()`);
      assert(!layout.overflow&&layout.minTarget>=44&&layout.count===7,'人才全页集导航在 '+width+'px 保持可用（2026-11-29 恢复 7 tab）：'+JSON.stringify(layout));
    }
    if(process.env.REMAKE_SIMPLIFY_SCREENSHOT){await client.eval(`GameRemake.setOperationsView('console');scrollTo(0,0)`);const shot=await client.send('Page.captureScreenshot',{format:'png'});fs.writeFileSync(process.env.REMAKE_SIMPLIFY_SCREENSHOT,Buffer.from(shot.data,'base64'))}
    assert.equal(client.errors.length,0,'无未捕获异常：'+client.errors[0]);
    console.log('SIMPLIFIED GAMEPLAY PASS · 全页集入口恢复（2026-11-29 C-2）/ 核心目标链 / 双宽度导航 / 旧档绩效安全清理');
  }finally{
    try{await client.send('Browser.close')}catch{}
    browser.kill();
  }
})().catch(error=>{console.error(error.stack);process.exitCode=1});

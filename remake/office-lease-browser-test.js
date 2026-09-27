// 办公租约到期 UI 验收（2026-09-27）：玩家真实能看到的"提示 + 代价 + 解法"。
// 旧状态（实测）：剩 3/2/1 个月零提示，到期后只有效率 0.82，招聘/接项目/立项照常——
// 等于"拖着不续租没有代价"。这里逐级断言：
//   剩 3 个月 → 月结提醒；到期仍付租 → 琥珀横幅 + 声望 -1；到期欠租 → 红色横幅 + 冻结招聘；
//   续租 → 横幅消失。并校验窄屏触控高度与无横向溢出。
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
class CDP{
  constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);this.ws.onmessage=event=>{const message=JSON.parse(event.data);if(message.id){const pending=this.pending.get(message.id);if(pending){this.pending.delete(message.id);message.error?pending.reject(Error(message.error.message)):pending.resolve(message.result)}}else if(message.method==='Runtime.exceptionThrown')this.errors.push(message.params.exceptionDetails.exception?.description||message.params.exceptionDetails.text)}}
  open(){return new Promise((resolve,reject)=>{this.ws.onopen=resolve;this.ws.onerror=reject})}
  send(method,params={}){return new Promise((resolve,reject)=>{const id=++this.id;this.pending.set(id,{resolve,reject});this.ws.send(JSON.stringify({id,method:method,params:params}))})}
  async eval(expression){const result=await this.send('Runtime.evaluate',{expression:expression,returnByValue:true,awaitPromise:true,userGesture:true});if(result.exceptionDetails)throw Error(result.exceptionDetails.exception?.description||result.exceptionDetails.text);return result.result.value}
}
// 所有 Runtime.evaluate 都用 IIFE 包一层（裸表达式会静默不执行，2026-09-26 踩过）
(async()=>{
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-office-lease-'));
  const browser=spawn(process.env.CHROME_BIN||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
  let client;
  try{
    let port;
    for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];if(port)break}catch{}await wait(80)}
    assert(port);
    const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
    client=new CDP(target.webSocketDebuggerUrl);await client.open();await client.send('Runtime.enable');await client.send('Page.enable');
    await client.send('Emulation.setDeviceMetricsOverride',{width:1280,height:900,deviceScaleFactor:1,mobile:false});
    await client.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'index.html')).href});await wait(600);
    // 公司名与 CEO 名都必须填——只填公司名 start() 会静默拒绝，state 保持 null。
    await client.eval(`(()=>{document.getElementById('company-input').value='租约验收';document.getElementById('ceo-input').value='林远';document.getElementById('new-game').click();return true})()`);
    assert(await client.eval(`!!GameRemake.state()`),'新游戏必须启动成功');
    await client.eval(`(()=>{const m=document.getElementById('dialog-mask');if(m&&!m.hidden){const p=m.querySelector('.dialog-actions .primary')||[...m.querySelectorAll('button')].find(b=>/进入|开始|跳过|继续/.test(b.textContent));if(p)p.click()}return true})()`);
    await wait(200);

    // ① 剩 3 个月：月结预览必须给出续租窗口提醒（旧逻辑零提示）
    const warn=await client.eval(`(()=>{
      const s=GameRemake.state();
      s.companyFinance.office.monthsLeft=3;s.cash=500000;
      const p=GameRemake.monthEndPreview();
      const hit=(p.checks||[]).filter(c=>/租约/.test(c.text||''));
      return {monthsLeft:3,checks:hit.map(c=>c.severity+':'+(c.text||'').slice(0,60)),
        hasAction:hit.some(c=>!!c.action)};
    })()`);
    assert.equal(warn.checks.length,1,'剩 3 个月时月结提醒里应有 1 条租约提醒，实际 '+JSON.stringify(warn.checks));
    assert.match(warn.checks[0],/^warn:/,'租约窗口提醒应为 warn 级，实际 '+warn.checks[0]);
    assert.equal(warn.hasAction,true,'租约提醒必须带快捷处理入口');
    const noWarn=await client.eval(`(()=>{const s=GameRemake.state();s.companyFinance.office.monthsLeft=6;const p=GameRemake.monthEndPreview();return (p.checks||[]).filter(c=>/租约/.test(c.text||'')).length})()`);
    assert.equal(noWarn,0,'剩 6 个月不该打扰玩家');

    // ② 到期但仍付得起租 = 按月续住：琥珀横幅、效率下滑、声望 -1/月，招聘不冻结
    const monthToMonth=await client.eval(`(()=>{
      const s=GameRemake.state();
      s.companyFinance.office.monthsLeft=1;s.cash=500000;
      const repBefore=s.rep;
      GameRemake.runMonths(1);
      if(s.progression.economy.pending)window.ProgressionGame.resolveEvent(s,'steady');
      GameRemake.setCompanyView('office');
      const alert=document.querySelector('.office-lease-alert');
      return {monthsLeft:s.companyFinance.office.monthsLeft,arrears:s.companyFinance.office.arrears,
        repDrop:repBefore-s.rep,eff:CompanyGame.officeEfficiency(s),
        blocked:CompanyGame.officeLeaseBlocked(s),hireMode:TalentGame.recruitmentStatus(s).mode,
        alert:!!alert,warn:alert?alert.classList.contains('warn'):null,
        title:alert?(alert.querySelector('b')||{}).textContent||'':'',
        btn:alert?(alert.querySelector('button')||{}).textContent||'':'',
        kpi:document.querySelector('.office-kpis').textContent};
    })()`);
    await wait(250);
    assert.equal(monthToMonth.monthsLeft,0,'应已到期');
    assert.equal(monthToMonth.arrears,0,'付得起租则无欠租');
    assert.equal(monthToMonth.alert,true,'到期必须出现横幅（旧逻辑完全没有）');
    assert.equal(monthToMonth.warn,true,'仍按月付租应为琥珀色提示，不是红色冻结');
    assert.match(monthToMonth.title,/按月续住/,'标题应说明按月续住，实际：'+monthToMonth.title);
    assert.equal(monthToMonth.repDrop,1,'到期首月声望应 -1，实际 '+monthToMonth.repDrop);
    assert.ok(monthToMonth.eff<1,'到期效率应低于 1，实际 '+monthToMonth.eff);
    assert.equal(monthToMonth.blocked,'','仍付租不应冻结扩张');
    assert.notEqual(monthToMonth.hireMode,'lease','仍付租时招聘不应冻结');
    assert.match(monthToMonth.btn,/立即续租/,'横幅按钮应为立即续租，实际：'+monthToMonth.btn);
    const warnCheck=await client.eval(`(()=>{const p=GameRemake.monthEndPreview();const c=(p.checks||[]).filter(x=>/租约/.test(x.text||''));return c.map(x=>x.severity)})()`);
    assert.ok(warnCheck.length&&warnCheck.every(s=>s==='warn'),'按月续住时月结提醒应为 warn 级，实际 '+JSON.stringify(warnCheck));

    // ③ 到期 + 欠租 = 无址经营：红色横幅、冻结招聘、月结升级为 risk
    const blocked=await client.eval(`(()=>{
      const s=GameRemake.state();
      s.cash=0;
      GameRemake.runMonths(1);
      if(s.progression.economy.pending)window.ProgressionGame.resolveEvent(s,'steady');
      GameRemake.setCompanyView('office');
      const alert=document.querySelector('.office-lease-alert');
      return {arrears:s.companyFinance.office.arrears,blocked:!!CompanyGame.officeLeaseBlocked(s),
        hireMode:TalentGame.recruitmentStatus(s).mode,
        alert:!!alert,warn:alert?alert.classList.contains('warn'):null,
        title:alert?(alert.querySelector('b')||{}).textContent||'':'',
        body:alert?(alert.querySelector('small')||{}).textContent||'':'',
        btn:alert?(alert.querySelector('button')||{}).textContent||'':''};
    })()`);
    await wait(250);
    assert.ok(blocked.arrears>0,'现金不足应记欠租，实际 '+blocked.arrears);
    assert.equal(blocked.blocked,true,'到期且欠租应判定无址经营');
    assert.equal(blocked.warn,false,'无址经营横幅应为红色（不带 warn）');
    assert.match(blocked.title,/扩张已冻结/,'红色横幅标题应写明冻结，实际：'+blocked.title);
    assert.match(blocked.body,/结清欠租|续租|自有总部/,'横幅必须给出解法，实际：'+blocked.body);
    assert.match(blocked.btn,/银行融资/,'欠租且现金不足时按钮应导向融资，实际：'+blocked.btn);
    const alt=await client.eval(`(()=>{const a=document.querySelector('.office-lease-alert .office-lease-alt');if(!a)return {has:false,links:[]};return {has:true,links:[...a.querySelectorAll('a')].map(x=>x.textContent.trim()),renew:!![...a.querySelectorAll('a')].find(x=>/续租/.test(x.textContent))}})()`);
    assert.equal(alt.has,true,'红横幅必须给出银行融资之外的替代解法入口（P4，2026-09-27）');
    assert.equal(alt.renew,true,'替代入口应含续租/结清欠租，实际：'+alt.links.join('/'));
    assert.equal(blocked.hireMode,'lease','招聘状态应为 lease');
    const riskCheck=await client.eval(`(()=>{const p=GameRemake.monthEndPreview();const c=(p.checks||[]).filter(x=>/租约|无址/.test(x.text||''));return c.map(x=>x.severity)})()`);
    assert.ok(riskCheck.indexOf('risk')>=0,'无址经营时月结提醒应升级为 risk，实际 '+JSON.stringify(riskCheck));

    // ④ 招聘工作台要真的显示暂停原因，并且按钮能跳到办公页处理
    const recruit=await client.eval(`(()=>{
      GameRemake.setTalentView('recruit');
      const txt=document.querySelector('.talent-page')?document.querySelector('.talent-page').textContent:document.body.textContent;
      const btn=[...document.querySelectorAll('button')].find(b=>/处理办公租约/.test(b.textContent||''));
      return {hasPause:/无址经营/.test(txt)&&/暂停招聘/.test(txt),btn:!!btn,
        onclick:btn?btn.getAttribute('onclick'):''};
    })()`);
    await wait(200);
    assert.equal(recruit.hasPause,true,'招聘工作台必须显示"无址经营 · 暂停招聘"');
    assert.equal(recruit.btn,true,'应提供跳去处理租约的按钮');
    assert.match(recruit.onclick,/setCompanyView\('office'\)/,'按钮应跳到办公空间页，实际：'+recruit.onclick);

    // ⑤ 补钱后续租：横幅消失、租期恢复 12 个月（机制可逆，解法明确）
    const recovered=await client.eval(`(()=>{
      const s=GameRemake.state();
      s.cash=800000;GameRemake.setCompanyView('office');
      const alert=document.querySelector('.office-lease-alert');
      const btn=alert&&alert.querySelector('button');
      if(!btn)return {clicked:false};
      btn.click();
      const ok=GameRemake.confirmOfficeRenew();
      GameRemake.setCompanyView('office');
      return {clicked:true,ok:ok,monthsLeft:s.companyFinance.office.monthsLeft,
        arrears:s.companyFinance.office.arrears,eff:CompanyGame.officeEfficiency(s),
        blocked:CompanyGame.officeLeaseBlocked(s),hireMode:TalentGame.recruitmentStatus(s).mode,
        alert:!!document.querySelector('.office-lease-alert')};
    })()`);
    await wait(250);
    assert.equal(recovered.clicked,true,'横幅上的续租按钮必须可点');
    assert.equal(recovered.ok,true,'续租确认应执行成功');
    assert.equal(recovered.monthsLeft,12,'续租后租期应恢复 12 个月，实际 '+recovered.monthsLeft);
    assert.equal(recovered.arrears,0,'续租应结清欠租');
    assert.equal(recovered.eff,1,'续租后效率应恢复 1.0，实际 '+recovered.eff);
    assert.equal(recovered.blocked,'','续租后解除无址经营');
    assert.notEqual(recovered.hireMode,'lease','续租后招聘恢复');
    assert.equal(recovered.alert,false,'续租后横幅必须消失');

    // ⑥ 窄屏：横幅按钮 ≥44px、无横向溢出
    await client.send('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:1,mobile:true});
    await client.eval(`(()=>{const s=GameRemake.state();s.companyFinance.office.monthsLeft=0;s.companyFinance.office.expiryNotified=false;s.cash=0;GameRemake.runMonths(1);if(s.progression.economy.pending)window.ProgressionGame.resolveEvent(s,'steady');GameRemake.setCompanyView('office');return true})()`);
    await wait(300);
    const mobile=await client.eval(`(()=>{
      const a=document.querySelector('.office-lease-alert');
      const b=a&&a.querySelector('button');
      return {alert:!!a,h:b?b.getBoundingClientRect().height:0,
        minFont:Math.min(...[...a.querySelectorAll('b,small')].map(x=>parseFloat(getComputedStyle(x).fontSize))),
        overflow:document.documentElement.scrollWidth<=innerWidth+1};
    })()`);
    assert.equal(mobile.alert,true,'窄屏也要能看到横幅');
    assert.ok(mobile.h>=44,'窄屏横幅按钮触控高度需 ≥44px，实际 '+mobile.h);
    assert.ok(mobile.minFont>=12,'横幅字号需 ≥12px，实际 '+mobile.minFont);
    assert.equal(mobile.overflow,true,'窄屏不应出现横向溢出');

    assert.equal(client.errors.length,0,'无未捕获异常：'+client.errors[0]);
    console.log('OFFICE-LEASE BROWSER PASS · 剩3月提醒 / 按月续住琥珀横幅 / 欠租红色冻结 / 招聘暂停可跳转 / 续租恢复 / 窄屏 44px');
  } finally {
    try{await client.send('Browser.close')}catch{}
    browser.kill();
  }
})();

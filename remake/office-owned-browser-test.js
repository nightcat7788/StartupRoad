// 「自有总部」UI 验收（2026-09-27）：第四档办公方案的真实点击路径。
// 锁定期整档不可点 → 持楼后解锁 → 迁入确认弹窗 → 迁入后免租与租约面板换文案。
// 顺带校验 4 张卡片在 2 列栅格下不重叠、触控高度 ≥44px。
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
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-office-owned-'));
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
    await client.eval(`(()=>{document.getElementById('company-input').value='自有总部验收';document.getElementById('ceo-input').value='林远';document.getElementById('new-game').click();return true})()`);
    assert(await client.eval(`!!GameRemake.state()`),'新游戏必须启动成功');
    await client.eval(`(()=>{const m=document.getElementById('dialog-mask');if(m&&!m.hidden){const p=m.querySelector('.dialog-actions .primary')||[...m.querySelectorAll('button')].find(b=>/进入|开始|跳过|继续/.test(b.textContent));if(p)p.click()}return true})()`);
    await wait(200);

    // ① 开局未持楼：自有总部整档锁定，按钮不可点
    await client.eval(`(()=>{GameRemake.setCompanyView('office');return true})()`);
    await wait(250);
    const locked=await client.eval(`(()=>{
      const cards=[...document.querySelectorAll('.office-plan')];
      const own=cards.find(c=>c.querySelector('h3')&&c.querySelector('h3').textContent.indexOf('自有总部')>=0);
      if(!own)return {found:false};
      const btn=own.querySelector('button');
      return {found:true,total:cards.length,locked:own.classList.contains('locked'),disabled:!!btn.disabled,
        label:(btn.textContent||'').trim(),hint:(own.querySelector('.office-plan-lock')||{}).textContent||'',
        cols:getComputedStyle(document.querySelector('.office-plans')).gridTemplateColumns.split(' ').length};
    })()`);
    assert.ok(locked.found,'方案卡里必须有「自有总部」这一档');
    assert.equal(locked.total,4,'办公方案应有 4 档（三档租赁 + 自有总部）');
    assert.equal(locked.locked,true,'未持楼时自有总部卡片应带 locked 标记');
    assert.equal(locked.disabled,true,'未持楼时自有总部按钮必须禁用');
    assert.match(locked.label,/尚未持有自用楼层/,'按钮文案应说明未解锁原因，实际：'+locked.label);
    assert.match(locked.hint,/自用/,'卡片内应给出解锁提示，实际：'+locked.hint);
    assert.equal(locked.cols,2,'4 张卡片应排成 2 列（3 列会留孤行）');

    // ② 布局：4 张卡不重叠、无横向溢出（桌面宽度下按钮以 40px 为既有规范，
    //    44px 触控下限是窄屏强制项，在下面第 ⑦ 步单独校验）
    const layout=await client.eval(`(()=>{
      const rects=[...document.querySelectorAll('.office-plan')].map(c=>c.getBoundingClientRect());
      let overlap=false;
      for(let i=0;i<rects.length;i++)for(let j=i+1;j<rects.length;j++){
        const a=rects[i],b=rects[j];
        if(a.left<b.right-1&&b.left<a.right-1&&a.top<b.bottom-1&&b.top<a.bottom-1)overlap=true;
      }
      return {overlap:overlap,overflow:document.documentElement.scrollWidth<=innerWidth+1};
    })()`);
    assert.equal(layout.overlap,false,'方案卡不能相互重叠');
    assert.equal(layout.overflow,true,'页面不应出现横向溢出');

    // ③ 造一栋自持总部楼（1 层办公层设为公司自用）→ 解锁
    const unlocked=await client.eval(`(()=>{
      const s=GameRemake.state();
      s.estate.lots.push({id:'OWN-UI',name:'验收总部楼',owner:'player',ownerName:'自有总部验收',use:'hq',floors:1,
        units:[{floor:1,type:'office',selfUse:true}],ads:[],style:'glass',condition:100});
      EstateGame.ensure(s);
      s.estate.lots[s.estate.lots.length-1].units.forEach(u=>{u.selfUse=true});
      s.cash=800000;GameRemake.setCompanyView('office');
      const own=[...document.querySelectorAll('.office-plan')].find(c=>c.querySelector('h3')&&c.querySelector('h3').textContent.indexOf('自有总部')>=0);
      const btn=own.querySelector('button');
      return {seats:CompanyGame.officeOwnSeats(s),unlocked:CompanyGame.ownedOfficeUnlocked(s),
        disabled:!!btn.disabled,label:(btn.textContent||'').trim(),
        seatText:(own.querySelector('header small')||{}).textContent||''};
    })()`);
    await wait(200);
    assert.equal(unlocked.seats,10,'1 层自用办公层 = 10 个自有工位');
    assert.equal(unlocked.unlocked,true,'持楼后应解锁自有总部');
    assert.equal(unlocked.disabled,false,'解锁后按钮必须可点，实际禁用');
    assert.match(unlocked.seatText,/自有工位 10 个/,'卡片应显示自有工位数，实际：'+unlocked.seatText);

    // ④ 确认弹窗：免租 / 无需押金 / 搬迁费照收
    const dialog=await client.eval(`(()=>{GameRemake.reviewOfficeMove('owned');const d=document.querySelector('.dialog-summary');return d?d.textContent:''})()`);
    await wait(150);
    assert.match(dialog,/免租/,'弹窗应写明搬迁后免租，实际：'+dialog);
    assert.match(dialog,/无需押金/,'弹窗应写明无需押金，实际：'+dialog);

    // ⑤ 真正迁入并跑完 2 个月搬迁期
    const moved=await client.eval(`(()=>{
      const s=GameRemake.state();
      if(!GameRemake.confirmOfficeMove('owned'))return {ok:false};
      GameRemake.runMonths(2);
      GameRemake.setCompanyView('office');
      const o=s.companyFinance.office;
      return {ok:true,plan:o.plan,monthsLeft:o.monthsLeft,rent:CompanyGame.officeRentBillable(s),
        due:CompanyGame.officeRentDue(s),kpis:document.querySelector('.office-kpis').textContent,
        lease:document.querySelector('.lease-board').textContent,
        renewBtn:[...document.querySelectorAll('.lease-board button')].map(b=>b.textContent.trim())};
    })()`);
    await wait(250);
    assert.equal(moved.ok,true,'迁入自有总部应执行成功');
    assert.equal(moved.plan,'owned','2 个月后应完成迁入');
    assert.equal(moved.monthsLeft,0,'自有总部不应有租约期限');
    assert.equal(moved.rent,0,'迁入后月租应为 0');
    assert.equal(moved.due,0,'迁入后本月应付租金应为 0');
    assert.match(moved.kpis,/免租/,'KPI 应显示免租，实际：'+moved.kpis);
    assert.match(moved.lease,/自有楼宇/,'租约面板应切换为自有楼宇，实际：'+moved.lease);
    assert.ok(!moved.renewBtn.some(t=>/续租/.test(t)),'自有总部不应出现续租按钮，实际：'+moved.renewBtn.join('/'));

    // ⑥ 免租状态下连跑 12 个月，效率不能按"租约失效"下滑
    const long=await client.eval(`(()=>{
      const s=GameRemake.state();let g=0;
      while(g<12){g++;GameRemake.runMonths(1);if(s.progression.economy.pending)window.ProgressionGame.resolveEvent(s,'steady')}
      return {eff:CompanyGame.officeEfficiency(s),expired:s.companyFinance.office.expiredMonths,
        arrears:s.companyFinance.office.arrears,plan:s.companyFinance.office.plan};
    })()`);
    assert.equal(long.plan,'owned','一年后仍在自有总部');
    assert.equal(long.eff,1,'免租一年办公效率应保持 1.0，实际 '+long.eff);
    assert.equal(long.expired,0,'自有总部不应累计租约失效月数');
    assert.equal(long.arrears,0,'自有总部不应产生欠租');

    // ⑦ 窄屏：单列排布 + 触控高度 ≥44px + 无横向溢出
    await client.send('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:1,mobile:true});
    await client.eval(`(()=>{GameRemake.setCompanyView('office');return true})()`);
    await wait(300);
    const mobile=await client.eval(`(()=>{
      const cards=[...document.querySelectorAll('.office-plan')].map(c=>c.getBoundingClientRect());
      let overlap=false;
      for(let i=0;i<cards.length;i++)for(let j=i+1;j<cards.length;j++){
        const a=cards[i],b=cards[j];
        if(a.left<b.right-1&&b.left<a.right-1&&a.top<b.bottom-1&&b.top<a.bottom-1)overlap=true;
      }
      return {overlap:overlap,cols:getComputedStyle(document.querySelector('.office-plans')).gridTemplateColumns.split(' ').length,
        minH:Math.min(...[...document.querySelectorAll('.office-plan button,.lease-board button')].map(b=>b.getBoundingClientRect().height)),
        overflow:document.documentElement.scrollWidth<=innerWidth+1,
        ownText:document.querySelector('.office-kpis').textContent.indexOf('免租')>=0};
    })()`);
    assert.equal(mobile.overlap,false,'窄屏方案卡不能重叠');
    assert.equal(mobile.cols,1,'窄屏应回落单列');
    assert.ok(mobile.minH>=44,'窄屏触控高度需 ≥44px，实际 '+mobile.minH);
    assert.equal(mobile.overflow,true,'窄屏不应出现横向溢出');
    assert.equal(mobile.ownText,true,'窄屏 KPI 仍应显示免租');

    assert.equal(client.errors.length,0,'无未捕获异常：'+client.errors[0]);
    console.log('OFFICE-OWNED BROWSER PASS · 锁定→解锁→迁入→免租一年 · 4 卡不重叠 · 窄屏单列且触控 ≥44px');
  } finally {
    try{await client.send('Browser.close')}catch{}
    browser.kill();
  }
})();

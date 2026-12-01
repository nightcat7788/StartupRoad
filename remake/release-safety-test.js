const assert = require('node:assert/strict');
const path = require('node:path');
const {pathToFileURL} = require('node:url');
const fs=require('node:fs'),os=require('node:os'),{spawn}=require('node:child_process');
const chromePath=require('./chrome-path.cjs');
const {connect:__connect,done:__done}=require('./cdp-client.cjs');
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
// Use the same native Chrome DevTools transport as the existing browser tests.
async function launch(){
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-release-safety-')),pages=[];
  const process=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
  const close=async()=>{pages.forEach(p=>p.ws.close());if(process.exitCode===null){await new Promise(resolve=>{process.once('exit',resolve);process.kill()})}fs.rmSync(profile,{recursive:true,force:true})};
  try{let port;for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];if(port)break}catch{}await wait(80)}assert(port);return {close,async newPage(){const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json(),page=await __connect(target.webSocketDebuggerUrl);pages.push(page);await page.send('Page.enable');return page}}}catch(error){await close();throw error}
}

(async () => {
  const browser = await launch();
  try {
    const page = await browser.newPage();
    await page.goto(pathToFileURL(process.env.REMAKE_TEST_ENTRY||path.join(__dirname,'index.html')).href);
    await page.evaluate(() => {document.getElementById('company-input').value='发布安全测试';document.getElementById('new-game').click();GameRemake.closeDialog();});
    const failure = await page.evaluate(() => {
      const before=JSON.stringify(GameRemake.state()),saved=localStorage.getItem('zgc_remake_slot_1'),set=Storage.prototype.setItem;
      Storage.prototype.setItem=function(k,v){if(k==='zgc_remake_slot_1')throw new DOMException('test quota','QuotaExceededError');return set.call(this,k,v)};
      try {try{GameRemake.nextMonth()}catch(_){}return {rolledBack:JSON.stringify(GameRemake.state())===before,savedUnchanged:localStorage.getItem('zgc_remake_slot_1')===saved,message:document.body.innerText};}
      finally {Storage.prototype.setItem=set;}
    });
    assert(failure.rolledBack,'failed save must roll back the whole month');
    assert(failure.savedUnchanged);
    assert.match(failure.message,/存档空间已满/,'2026-11-29 P2-13：配额错误应有专项标题「浏览器存档空间已满，本次进度未保存」');
    await page.evaluate(() => {GameRemake.closeDialog();GameRemake.nextMonth();GameRemake.closeDialog();});
    assert.equal(await page.evaluate(() => GameRemake.state().month),2,'retry must settle exactly once');
    const second=await browser.newPage();
    await second.goto(page.url());
    await second.evaluate(() => {GameRemake.loadStartSlot(1);GameRemake.closeDialog();});
    await page.evaluate(() => {GameRemake.nextMonth();GameRemake.closeDialog();});
    const conflict=await second.evaluate(() => {const ok=GameRemake.saveNow();return {ok,saved:GameRemake.decodeSlot(1).month,message:document.body.innerText}});
    assert.equal(conflict.ok,false,'stale window must not overwrite a newer save');
    assert.equal(conflict.saved,3);
    assert.match(conflict.message,/另一窗口|其他窗口/);
    await second.evaluate(() => GameRemake.reloadActiveSave());
    assert.equal(await second.evaluate(() => GameRemake.state().month),3);
    const actionFailure=await second.evaluate(() => {
      const before=JSON.stringify(GameRemake.state()),set=Storage.prototype.setItem;
      Storage.prototype.setItem=function(k,v){if(k==='zgc_remake_slot_1')throw new DOMException('test quota','QuotaExceededError');return set.call(this,k,v)};
      try{GameRemake.buyLot('D-03');return JSON.stringify(GameRemake.state())===before}finally{Storage.prototype.setItem=set}
    });
    assert(actionFailure,'purchase cash and ownership must both roll back');
    await second.evaluate(() => GameRemake.closeDialog());
    const settlementFailure=await second.evaluate(() => {
      const before=JSON.stringify(GameRemake.state()),settle=MarketGame.settleMonth;
      MarketGame.settleMonth=function(){throw Error('test settlement fault')};
      try{GameRemake.nextMonth();return JSON.stringify(GameRemake.state())===before}finally{MarketGame.settleMonth=settle}
    });
    assert(settlementFailure,'partial subsystem settlement must roll back');
    await second.evaluate(() => {GameRemake.closeDialog();GameRemake.nextMonth();GameRemake.closeDialog();});
    assert.equal(await second.evaluate(() => GameRemake.state().month),4);
    const slotRollback=await second.evaluate(() => {
      const current=GameRemake.state().company;
      GameRemake.state().company='目标公司';GameRemake.saveSlot(2);
      GameRemake.state().company=current;GameRemake.saveSlot(1);
      const unread=SystemGame.unread;
      SystemGame.unread=function(){throw Error('test post-save render fault')};
      try{GameRemake.loadSaveSlot(2)}finally{SystemGame.unread=unread}
      GameRemake.closeDialog();
      const memoryCompany=GameRemake.state().company,activeKey=localStorage.getItem('zgc_remake_active_slot_v1');
      GameRemake.saveNow();
      return {memoryCompany,activeKey,slot1:GameRemake.decodeSlot(1).company,slot2:GameRemake.decodeSlot(2).company};
    });
    assert.deepEqual(slotRollback,{memoryCompany:'发布安全测试',activeKey:'1',slot1:'发布安全测试',slot2:'目标公司'},'post-save render failure must restore the active slot before the next save');
    await second.evaluate(() => GameRemake.closeDialog());
    const failedImport=await second.evaluate(async () => {
      const before=JSON.stringify(GameRemake.state()),set=Storage.prototype.setItem;
      const incoming=GameRemake.decodeSlot(1);incoming.company='不应覆盖';
      Storage.prototype.setItem=function(k,v){if(k==='zgc_remake_slot_1')throw new DOMException('test quota','QuotaExceededError');return set.call(this,k,v)};
      try{GameRemake.importSave(new File([GameRemake.encodeSlot(incoming)],'backup.json',{type:'application/json'}),1);await new Promise(resolve=>setTimeout(resolve,120));return JSON.stringify(GameRemake.state())===before&&document.body.innerText.includes('存档空间已满')}
      finally{Storage.prototype.setItem=set}
    });
    assert(failedImport,'failed asynchronous import must preserve current state and explain storage failure');
    await second.evaluate(() => GameRemake.closeDialog());
    for(const width of [1440,390]){
      await second.setViewport({width,height:900});
      await second.evaluate(() => GameRemake.setOperationsView('research'));
      assert(await second.evaluate(() => document.documentElement.scrollWidth<=innerWidth+1));
      await second.evaluate(() => GameRemake.openSupplierPerformance('chuangke'));
      assert(await second.evaluate(() => document.documentElement.scrollWidth<=innerWidth+1&&[...document.querySelectorAll('.supplier-performance-dialog small,.supplier-performance-dialog em')].every(e=>parseFloat(getComputedStyle(e).fontSize)>=12)),'supplier details must be readable');
      await second.evaluate(() => GameRemake.closeDialog());
      await second.evaluate(() => GameRemake.openSystem('settings'));
      assert(await second.evaluate(() => document.documentElement.scrollWidth<=innerWidth+1));
      await second.evaluate(() => GameRemake.closeDialog());
    }
    const legacy=await browser.newPage();await legacy.goto(page.url());
    assert(await legacy.evaluate(() => {const old=localStorage.getItem('zgc_remake_slot_1');localStorage.setItem('zgc_remake_v1',old);localStorage.removeItem('zgc_remake_slot_1');return GameRemake.loadStartSlot(1)&&GameRemake.saveNow()&&GameRemake.decodeSlot(1).company==='发布安全测试'}),'legacy single-slot saves still migrate to canonical storage');
    await second.evaluate(() => localStorage.clear());
    const capacityPage=await browser.newPage();await capacityPage.goto(page.url());
    const capacity=await capacityPage.evaluate(async () => {
      document.getElementById('company-input').value='容量测试';document.getElementById('new-game').click();GameRemake.closeDialog();
      const s=GameRemake.state();
      s.market.npcReleases=Array.from({length:639},(_,i)=>({
        id:'NR-CAP-'+i,npcId:'rival-'+(i%8),npc:'星河电子',productName:'星河兼容个人电脑第'+i+'代',category:'个人电脑',archetypeId:'pc',productType:'hardware-pc',availableFrom:1984,
        status:i<610?'released':i<634?'retired':'announced',releaseMonth:i,releasedYear:1984+Math.floor(i/24),quality:60+i%40,productStrategy:'technology',baseline:i%9===0,entryRelease:i%11===0,
        inventory:100+i,inventoryCost:80000+i*10,lastPrice:1200+i,awardDemandMonths:i%7,lifecycleBonusYears:i%3===0?1:0,
        reaction:i<394?{playerProductId:'P-'+i,playerProductName:'深度软件第'+i+'代',kind:'quality_response',npcId:'rival-'+(i%8)}:null,
        salesHistory:Array.from({length:12},(_,j)=>({date:(2025+(j>8?1:0))+'年'+(j%12+1)+'月',qty:100+i+j,revenue:120000+i*100+j*90}))
      }));
      const npcBefore=JSON.stringify(s.market.npcReleases),rawChars=JSON.stringify(s).length;
      GameRemake.saveSlot(1);const packedUnchanged=JSON.stringify(s.market.npcReleases)===npcBefore;
      GameRemake.saveSlot(2);GameRemake.saveSlot(3);
      const packedChars=[1,2,3].map(id=>localStorage.getItem('zgc_remake_slot_'+id).length);
      GameRemake.loadSaveSlot(1);GameRemake.closeDialog();
      const restored=GameRemake.state().market.npcReleases,roundTrip=restored.length===639&&restored[0].salesHistory.length===12&&restored[0].salesHistory[11].date==='2026年12月'&&restored[638].status==='announced';
      let blob,create=URL.createObjectURL,revoke=URL.revokeObjectURL;
      URL.createObjectURL=function(value){blob=value;return 'blob:capacity-test'};URL.revokeObjectURL=function(){};
      try{GameRemake.exportSave(1)}finally{URL.createObjectURL=create;URL.revokeObjectURL=revoke}
      const exported=await blob.text(),exportBytes=new Blob([exported]).size;
      GameRemake.importSave(new File([exported],'capacity.json',{type:'application/json'}),2);await new Promise(resolve=>setTimeout(resolve,150));
      GameRemake.loadSaveSlot(2);GameRemake.closeDialog();
      const importRoundTrip=GameRemake.state().market.npcReleases.length===639&&GameRemake.state().market.npcReleases[0].salesHistory[11].date==='2026年12月';
      return {rawChars,packedChars,packedTotal:packedChars.reduce((a,b)=>a+b,0),packedUnchanged,roundTrip,exportBytes,importRoundTrip};
    });
    assert(capacity.rawChars>=650000,'capacity fixture must include a realistic oversized NPC dataset: '+JSON.stringify(capacity));
    assert(capacity.packedTotal<2400000,'three packed long-run saves must fit below the common localStorage character budget: '+JSON.stringify(capacity));
    assert(capacity.packedUnchanged,'serializing must not mutate live NPC simulation data');
    assert(capacity.roundTrip,'packed NPC releases and sales dates must round-trip losslessly');
    assert(capacity.exportBytes<2097152,'the game must be able to re-import its own long-run export');
    assert(capacity.importRoundTrip,'exported packed saves must import and restore all NPC records');

    // ── C-1 回归（2026-11-30；审查变异 M11：把这个修复改回去，整条链 59 步不变红）──
    // 导入 version:1 的原始 JSON 存档，现金不得凭空 +80 万。走真实 importSave 入口。
    const v1Page=await browser.newPage();await v1Page.goto(page.url());
    const v1=await v1Page.evaluate(async () => {
      const file=new File([JSON.stringify({version:1,company:'导入老档',ceoName:'老创业者',cash:1000,year:1990,month:1})],'v1.json',{type:'application/json'});
      GameRemake.importSave(file,3);await new Promise(resolve=>setTimeout(resolve,120));
      const saved=GameRemake.decodeSlot(3);
      return {cash:saved&&saved.cash,version:saved&&saved.version,company:saved&&saved.company};
    });
    assert(v1.company==='导入老档','v1 存档应能导入: '+JSON.stringify(v1));
    assert(v1.version===2,'v1 存档导入后应升级为 v2');
    assert(v1.cash===1000,'C-1：导入 version:1 存档不得凭空 +80 万（期望 1000，实际 '+v1.cash+'）');
    await v1Page.evaluate(() => localStorage.removeItem('zgc_remake_slot_3'));

    // ── C-3 回归（2026-11-30；审查变异 M4：去掉 12 月年检预览，整条链 59 步不变红）──
    // 12 月持牌时，月结预览的「预计结算后现金」必须等于真实结算后的现金（含次年 1 月牌照年检费）。
    const decPage=await browser.newPage();await decPage.goto(page.url());
    const dec=await decPage.evaluate(async () => {
      document.getElementById('company-input').value='年检预览';document.getElementById('new-game').click();GameRemake.closeDialog();
      const s=GameRemake.state();
      s.year=1996;s.month=11;                                              // 'import' 牌照 1996 年开放
      GameRemake.reviewLicense('import');GameRemake.confirmLicense('import');
      const fee=ReportGame.licenseDefs.import.annual;
      GameRemake.confirmMonthEnd();                                        // 11 月 → 12 月
      const before=GameRemake.monthEndPreview();
      GameRemake.reviewMonthEnd();
      const dialogHasFee=document.getElementById('dialog-body').textContent.includes('牌照年检');
      GameRemake.confirmMonthEnd();                                        // 12 月 → 次年 1 月（扣年检）
      return {fee,previewAudit:before.licenseAudit,previewCash:before.cashAfter,actualCash:GameRemake.state().cash,nowMonth:GameRemake.state().month,dialogHasFee};
    });
    assert(dec.fee>0,'夹具应持有一张有年检费的牌照');
    assert(dec.previewAudit===dec.fee,'C-3：12 月预览必须包含次年牌照年检 '+dec.fee+'（实际预览 '+dec.previewAudit+'）');
    assert(dec.dialogHasFee,'C-3：月结弹窗应展示「牌照年检」行');
    assert(dec.nowMonth===1,'月结后应进入次年 1 月');
    assert(dec.previewCash===dec.actualCash,'C-3：12 月预览现金应等于实结（预览 '+dec.previewCash+'，实结 '+dec.actualCash+'，差 '+(dec.previewCash-dec.actualCash)+'）');

    // ── A8 回归（2026-11-30 审查 P1-A8）：空转支出必须进月结预览；在手项目/订单不被误判为「无主营业务」──
    // 用全新 profile 的独立浏览器：同一 profile 共享 localStorage，上文测试留下的存档会被自动读档进入游戏界面，开局点击不生效。
    const idleBrowser=await launch();
    let idle;
    try{
      const idlePage=await idleBrowser.newPage();await idlePage.goto(page.url());
      idle=await idlePage.evaluate(async () => {
      document.getElementById('company-input').value='空转预览';document.getElementById('new-game').click();GameRemake.closeDialog();
      if(!GameRemake.state())return {fatal:'new-game did not start (state null)'};
      // 不招人、不接项目：纯挂机 12 个月（宽限期）。中途的结算回顾弹窗不点任何按钮，跑完后统一 closeDialog——
      // 点弹窗按钮（尤其 primary）可能触发「返回标题 / 结束本局」把 state 清空。
      for(let i=0;i<12;i++)GameRemake.confirmMonthEnd();
      for(let k=0;k<6;k++){if(!document.getElementById('dialog-mask').hidden)GameRemake.closeDialog()}
      const s=GameRemake.state();
      if(!s)return {fatal:'state is null after 12 idle months'};
      const p=GameRemake.monthEndPreview();
      GameRemake.reviewMonthEnd();
      const dialogHasIdle=document.getElementById('dialog-body').textContent.includes('空转支出');
      GameRemake.confirmMonthEnd();
      for(let k=0;k<6;k++){if(!document.getElementById('dialog-mask').hidden)GameRemake.closeDialog()}
      const after=GameRemake.state();if(!after)return {fatal:'state is null after settlement'};
      const actual=after.cash;
      // 有在手项目 / 在手订单时不得判空转
      const s2=after;s2.current={id:'ledger',name:'在手项目',cost:30000,reward:90000,months:2,monthsLeft:2,progress:40,need:50};
      const withProject=CompanyGame.idleFeeQuote(s2);
      s2.current=null;s2.market.orders.push({id:'IDLE-O',status:'open',customer:'x',productKey:'',productName:'',qty:1,unitPrice:1,total:1,monthsLeft:1});
      const withOrder=CompanyGame.idleFeeQuote(s2);
      return {months:s.months,idleFee:p.idleFee,previewCash:p.cashAfter,actual,dialogHasIdle,withProject,withOrder};
      });
    } finally {await idleBrowser.close();}
    assert(!idle.fatal,'A8 夹具：'+idle.fatal);
    assert(idle.idleFee>0,'A8：纯挂机第 13 个月预览应含空转支出');
    assert(idle.dialogHasIdle,'A8：月结弹窗应展示「空转支出」行');
    assert(idle.previewCash===idle.actual,'A8：含空转支出的预览现金应等于实结（预览 '+idle.previewCash+'，实结 '+idle.actual+'）');
    assert(idle.withProject===0,'A8：有在手商业项目时不得判为空转');
    assert(idle.withOrder===0,'A8：有在手订单时不得判为空转');
    await __done(page,'RELEASE SAFETY PASS · quota rollback / retry / stale window / purchase rollback / settlement rollback / post-save slot restore / import / legacy migration / three-slot capacity / export round-trip / desktop+mobile / v1-import-no-bonus(C-1) / december-license-audit-preview(C-3) / idle-fee-preview(A8)');
  } finally {await browser.close();}
})().catch(error => {console.error(error);process.exitCode=1;});

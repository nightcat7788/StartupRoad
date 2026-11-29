const assert = require('node:assert/strict');
const path = require('node:path');
const {pathToFileURL} = require('node:url');
const fs=require('node:fs'),os=require('node:os'),{spawn}=require('node:child_process');
const chromePath=require('./chrome-path.cjs');
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
// Use the same native Chrome DevTools transport as the existing browser tests.
class Page {
  constructor(url){this.id=0;this.pending=new Map();this.ws=new WebSocket(url);this.ready=new Promise((r,j)=>{this.ws.onopen=r;this.ws.onerror=j});this.ws.onmessage=e=>{const m=JSON.parse(e.data),p=this.pending.get(m.id);if(p){this.pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}}}
  async send(method,params={}){await this.ready;return new Promise((resolve,reject)=>{const id=++this.id;this.pending.set(id,{resolve,reject});this.ws.send(JSON.stringify({id,method,params}))})}
  async evaluate(fn){const r=await this.send('Runtime.evaluate',{expression:'('+fn.toString()+')()',returnByValue:true,awaitPromise:true,userGesture:true});if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||r.exceptionDetails.text);return r.result.value}
  async goto(url){this.address=url;await this.send('Page.navigate',{url});for(let i=0;i<80;i++){if(await this.evaluate(()=>!!window.GameRemake))return;await wait(50)}throw Error('Game did not load')}
  url(){return this.address}
  setViewport({width,height}){return this.send('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false})}
}
async function launch(){
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-release-safety-')),pages=[];
  const process=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
  const close=async()=>{pages.forEach(p=>p.ws.close());if(process.exitCode===null){await new Promise(resolve=>{process.once('exit',resolve);process.kill()})}fs.rmSync(profile,{recursive:true,force:true})};
  try{let port;for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];if(port)break}catch{}await wait(80)}assert(port);return {close,async newPage(){const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json(),page=new Page(target.webSocketDebuggerUrl);pages.push(page);await page.send('Page.enable');return page}}}catch(error){await close();throw error}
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
    console.log('RELEASE SAFETY PASS · quota rollback / retry / stale window / purchase rollback / settlement rollback / post-save slot restore / import / legacy migration / three-slot capacity / export round-trip / desktop+mobile');
  } finally {await browser.close();}
})().catch(error => {console.error(error);process.exitCode=1;});

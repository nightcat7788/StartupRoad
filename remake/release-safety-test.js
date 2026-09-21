const assert = require('node:assert/strict');
const path = require('node:path');
const {pathToFileURL} = require('node:url');
const fs=require('node:fs'),os=require('node:os'),{spawn}=require('node:child_process');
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
  const process=spawn(global.process.env.CHROME_BIN||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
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
    assert.match(failure.message,/保存失败/);
    await page.evaluate(() => {GameRemake.closeDialog();GameRemake.nextMonth();GameRemake.closeDialog();});
    assert.equal(await page.evaluate(() => GameRemake.state().month),2,'retry must settle exactly once');
    const second=await browser.newPage();
    await second.goto(page.url());
    await second.evaluate(() => {GameRemake.loadStartSlot(1);GameRemake.closeDialog();});
    await page.evaluate(() => {GameRemake.nextMonth();GameRemake.closeDialog();});
    const conflict=await second.evaluate(() => {const ok=GameRemake.saveNow();return {ok,saved:JSON.parse(localStorage.getItem('zgc_remake_slot_1')).month,message:document.body.innerText}});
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
    const failedImport=await second.evaluate(async () => {
      const before=JSON.stringify(GameRemake.state()),set=Storage.prototype.setItem;
      const incoming=JSON.parse(before);incoming.company='不应覆盖';
      Storage.prototype.setItem=function(k,v){if(k==='zgc_remake_slot_1')throw new DOMException('test quota','QuotaExceededError');return set.call(this,k,v)};
      try{GameRemake.importSave(new File([JSON.stringify(incoming)],'backup.json',{type:'application/json'}),1);await new Promise(resolve=>setTimeout(resolve,120));return JSON.stringify(GameRemake.state())===before&&document.body.innerText.includes('保存失败')}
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
    assert(await legacy.evaluate(() => {const old=localStorage.getItem('zgc_remake_slot_1');localStorage.setItem('zgc_remake_v1',old);localStorage.removeItem('zgc_remake_slot_1');return GameRemake.loadStartSlot(1)&&GameRemake.saveNow()&&JSON.parse(localStorage.getItem('zgc_remake_slot_1')).company==='发布安全测试'}),'legacy single-slot saves still migrate to canonical storage');
    console.log('RELEASE SAFETY PASS · quota rollback / retry / stale window / purchase rollback / settlement rollback / import / legacy migration / desktop+mobile');
  } finally {await browser.close();}
})().catch(error => {console.error(error);process.exitCode=1;});

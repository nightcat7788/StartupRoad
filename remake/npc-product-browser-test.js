const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const chromePath=require('./chrome-path.cjs'),wait=ms=>new Promise(r=>setTimeout(r,ms));
class CDP{
  constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);this.ws.onmessage=e=>{const m=JSON.parse(e.data);if(m.id){const p=this.pending.get(m.id);if(p){this.pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}}else if(m.method==='Runtime.exceptionThrown')this.errors.push(m.params.exceptionDetails.exception?.description||m.params.exceptionDetails.text)}}
  open(){return new Promise((r,j)=>{this.ws.onopen=r;this.ws.onerror=j})}
  send(method,params={}){return new Promise((resolve,reject)=>{const id=++this.id;this.pending.set(id,{resolve,reject});this.ws.send(JSON.stringify({id,method,params}))})}
  async eval(expression){const r=await this.send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true,userGesture:true});if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||r.exceptionDetails.text);return r.result.value}
}
(async()=>{
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-npc-product-')),browser=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});let client;
  try{
    let port;for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];if(port)break}catch{}await wait(80)}assert(port);
    const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();client=new CDP(target.webSocketDebuggerUrl);await client.open();await client.send('Runtime.enable');await client.send('Page.enable');
    await client.send('Emulation.setDeviceMetricsOverride',{width:1280,height:900,deviceScaleFactor:1,mobile:false});
    await client.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'index.html')).href});await wait(500);
    await client.eval(`document.getElementById('company-input').value='NPC 产品合作测试';document.getElementById('new-game').click();GameRemake.closeDialog()`);
    const setup=await client.eval(`(()=>{const s=GameRemake.state();s.cash=5000000;s.companyFinance.safetyCash=0;MarketGame.npcState(s);const rows=s.market.npcReleases.filter(x=>x.status==='released'),a=rows[0],b=rows[1];Object.assign(a,{inventory:50,inventoryCost:2500,quality:75,lastPrice:1200,archetypeId:'pc',salesHistory:[{date:'1984年1月',qty:10,revenue:12000}]});Object.assign(b,{inventory:30,inventoryCost:3000,quality:80,lastPrice:1500,archetypeId:'doscn',salesHistory:[{date:'1984年1月',qty:8,revenue:12000}]});GameRemake.setMarketView('agency');return {agencyId:a.id,acquireId:b.id}})()`);
    assert(await client.eval(`!!document.querySelector('.npc-product-market')&&GameRemake.reviewNpcProductAgency('${setup.agencyId}')&&document.querySelector('.npc-product-dialog').textContent.includes('真实库存')`));
    const agency=await client.eval(`(()=>{GameRemake.confirmNpcProductAgency('${setup.agencyId}');const a=GameRemake.state().market.agencies.find(x=>x.npcReleaseId==='${setup.agencyId}');return {id:a.id,inventory:a.inventory}})()`);
    assert.equal(agency.inventory,0,'签约不含库存');
    const stocked=await client.eval(`(()=>{const id='${agency.id}';document.getElementById('restock-'+id).value=5;GameRemake.reviewAgencyRestock(id);GameRemake.confirmAgencyRestock(id,5);const s=GameRemake.state(),a=s.market.agencies.find(x=>x.id===id),p=s.market.npcReleases.find(x=>x.id===a.npcReleaseId);return {player:a.inventory,npc:p.inventory,sales:p.salesHistory[0].qty}})()`);
    assert.deepEqual(stocked,{player:5,npc:45,sales:15},'备货真实转移 NPC 库存并记录销售');
    assert(await client.eval(`GameRemake.reviewNpcProductAcquisition('${setup.acquireId}')&&document.querySelector('.npc-product-dialog').textContent.includes('单产品交易')`));
    const acquired=await client.eval(`(()=>{GameRemake.confirmNpcProductAcquisition('${setup.acquireId}');const s=GameRemake.state(),p=s.market.npcReleases.find(x=>x.id==='${setup.acquireId}'),own=s.operations.products.find(x=>x.id==='ACQ-${setup.acquireId}');return {status:p.status,npcStock:p.inventory,ownStock:own&&own.inventory,ownFrom:own&&own.acquiredFrom}})()`);
    assert.deepEqual(acquired,{status:'acquired',npcStock:0,ownStock:30,ownFrom:'chenxiao'},'收购转移产品与库存');
    const feedback=await client.eval(`(()=>{const id='o:ACQ-${setup.acquireId}',opened=GameRemake.openProductLineDetail(id),box=document.querySelector('.product-feedback-v2'),body=document.querySelector('#dialog-body');return {opened,hasBox:!!box,text:(box||body).textContent.slice(0,1200),ok:!!box&&box.textContent.includes('产品角色')&&box.textContent.includes('产品谱系')&&box.textContent.includes('直接竞争')&&box.textContent.includes('晨光软件')}})()`);
    assert(feedback.ok,'收购产品档案应显示角色、谱系与竞争反馈：'+JSON.stringify({feedback,errors:client.errors}));
    if(process.env.REMAKE_PRODUCT_FEEDBACK_SCREENSHOT){const shot=await client.send('Page.captureScreenshot',{format:'png'});fs.writeFileSync(process.env.REMAKE_PRODUCT_FEEDBACK_SCREENSHOT,Buffer.from(shot.data,'base64'))}
    await client.eval(`GameRemake.closeDialog()`);
    await client.send('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:1,mobile:true});await wait(120);
    const mobile=await client.eval(`(()=>{GameRemake.setMarketView('agency');const panel=document.querySelector('.npc-product-market');return {overflow:document.documentElement.scrollWidth>innerWidth+1,panel:!!panel,minTarget:Math.min(...[...panel.querySelectorAll('button')].map(x=>x.getBoundingClientRect().height))}})()`);
    assert(!mobile.overflow&&mobile.panel&&mobile.minTarget>=44,JSON.stringify(mobile));
    if(process.env.REMAKE_NPC_PRODUCT_SCREENSHOT){const shot=await client.send('Page.captureScreenshot',{format:'png'});fs.writeFileSync(process.env.REMAKE_NPC_PRODUCT_SCREENSHOT,Buffer.from(shot.data,'base64'))}
    assert.deepEqual(client.errors,[],'无浏览器脚本异常');
    console.log('NPC PRODUCT BROWSER PASS · 代理签约 / 真实库存备货 / 单产品收购 / 移动布局');
  }finally{try{if(client)await client.send('Browser.close')}catch{}browser.kill()}
})().catch(e=>{console.error(e.stack);process.exitCode=1});

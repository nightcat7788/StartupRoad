const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const chromePath=require('./chrome-path.cjs'),wait=ms=>new Promise(r=>setTimeout(r,ms));
class CDP{
  constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);this.ws.onmessage=e=>{const m=JSON.parse(e.data);if(m.id){const p=this.pending.get(m.id);if(p){this.pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}}else if(m.method==='Runtime.exceptionThrown')this.errors.push(m.params.exceptionDetails.exception?.description||m.params.exceptionDetails.text)}}
  open(){return new Promise((r,j)=>{this.ws.onopen=r;this.ws.onerror=j})}
  send(method,params={}){return new Promise((resolve,reject)=>{const id=++this.id;this.pending.set(id,{resolve,reject});this.ws.send(JSON.stringify({id,method,params}))})}
  async eval(expression){const r=await this.send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true,userGesture:true});if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||r.exceptionDetails.text);return r.result.value}
}
(async()=>{
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-content-ui-')),browser=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});let client;
  try{
    let port;for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];if(port)break}catch{}await wait(80)}assert(port);
    const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();client=new CDP(target.webSocketDebuggerUrl);await client.open();await client.send('Runtime.enable');await client.send('Page.enable');
    await client.send('Emulation.setDeviceMetricsOverride',{width:1280,height:1000,deviceScaleFactor:1,mobile:false});
    await client.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'index.html')).href});await wait(500);
    await client.eval(`document.getElementById('company-input').value='内容轮界面测试';document.getElementById('new-game').click();GameRemake.closeDialog()`);
    await client.eval(`(()=>{const s=GameRemake.state();s.year=1985;s.month=1;s.months=12;const base={typeName:'测试产品',themeName:'策略',status:'active',generation:1,score:80,review:{total:32},price:1000,inventory:20,revenue:0,invested:100000,defects:0,marketFit:100,salesHistory:[],lifecycleHistory:[],releasedYear:1984,released:'1984年1月',route:'balanced',audience:'consumer',conceptDemand:1,launchDemandMonths:0};s.operations.products=[
      Object.assign({},base,{id:'OLD',name:'旧组合游戏',type:'game-pc',theme:'strategy',content:'fantasy',platform:'desktop',score:50,conceptScore:50,sold:0}),
      Object.assign({},base,{id:'A',name:'稳定软件 A',type:'software',sold:500,releasedYear:1982}),
      Object.assign({},base,{id:'B',name:'稳定软件 B',type:'software',sold:600,releasedYear:1983}),
      Object.assign({},base,{id:'CON',name:'自主主机',type:'hardware-game',platform:'terminal',ownConsole:{registered:true,since:1984},sold:6000}),
      Object.assign({},base,{id:'G1',name:'自主首发游戏',type:'game-gameconsole',theme:'strategy',content:'fantasy',platform:'terminal',ecosystem:{kind:'own_console',id:'CON'},sold:1000,score:86})
    ];GameRemake.setOperationsView('research')})()`);
    const freshness=await client.eval(`(()=>{const set=(id,v)=>{document.getElementById(id).value=v};set('product-name-input','同组合新作');set('product-type-input','game-pc');GameRemake.updateProductConcept();set('product-theme-input','strategy');set('product-content-input','fantasy');set('product-platform-input','desktop');GameRemake.updateProductConcept();const box=document.querySelector('.product-freshness-v2');return {text:box&&box.textContent,ok:!!box&&box.textContent.includes('1 款')&&box.textContent.includes('×0.90')}})()`);
    assert(freshness.ok,'立项预览应显示真实组合新鲜感：'+JSON.stringify(freshness));
    assert(await client.eval(`(()=>{GameRemake.reviewProductStart();const b=document.querySelector('.product-start-dialog .product-freshness-v2');return !!b&&b.textContent.includes('1 款')&&b.textContent.includes('×0.90')})()`),'立项确认应复用新鲜感结果');await client.eval(`GameRemake.closeDialog()`);
    const host=await client.eval(`(()=>{GameRemake.openProductLineDetail('o:CON');const b=document.querySelector('.console-ecosystem-v2');return {text:b&&b.textContent,ok:!!b&&b.textContent.includes('真实装机量')&&b.textContent.includes('7,200')&&b.textContent.includes('自主首发游戏')&&b.textContent.includes('1 款')}})()`);
    assert(host.ok,'主机档案应解释真实装机与兼容阵容：'+JSON.stringify({host,errors:client.errors}));
    if(process.env.REMAKE_CONTENT_UI_SCREENSHOT){const shot=await client.send('Page.captureScreenshot',{format:'png'});fs.writeFileSync(process.env.REMAKE_CONTENT_UI_SCREENSHOT,Buffer.from(shot.data,'base64'))}
    await client.eval(`GameRemake.closeDialog()`);
    assert(await client.eval(`(()=>{GameRemake.openProductLineDetail('o:G1');const b=document.querySelector('.console-ecosystem-v2');return !!b&&b.textContent.includes('游戏需求加成')&&b.textContent.includes('×1.15')})()`),'绑定游戏档案应显示装机需求加成');await client.eval(`GameRemake.closeDialog()`);
    const portfolio=await client.eval(`(()=>{GameRemake.setOperationsView('console');const b=document.querySelector('.portfolio-guidance-v2');return {text:b&&b.textContent,ok:!!b&&b.textContent.includes('非强制')&&b.textContent.includes('成长'),taskLeak:document.querySelector('.flow-task-list').textContent.includes('产品组合观察')}})()`);
    assert(portfolio.ok&&!portfolio.taskLeak,'经营台应提供非强制组合建议：'+JSON.stringify(portfolio));
    await client.send('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:1,mobile:true});await wait(120);
    const mobile=await client.eval(`(()=>{const b=document.querySelector('.portfolio-guidance-v2');return {overflow:document.documentElement.scrollWidth>innerWidth+1,minTarget:Math.min(...[...b.querySelectorAll('button')].map(x=>x.getBoundingClientRect().height))}})()`);
    assert(!mobile.overflow&&mobile.minTarget>=44,JSON.stringify(mobile));
    if(process.env.REMAKE_CONTENT_MOBILE_SCREENSHOT){await client.eval(`document.querySelector('.portfolio-guidance-v2').scrollIntoView({block:'start'});window.scrollBy(0,-130)`);await wait(80);const shot=await client.send('Page.captureScreenshot',{format:'png'});fs.writeFileSync(process.env.REMAKE_CONTENT_MOBILE_SCREENSHOT,Buffer.from(shot.data,'base64'))}
    assert.deepEqual(client.errors,[],'内容轮浏览器不得有脚本异常');
    console.log('CONTENT UI BROWSER PASS · 新鲜感预览与确认 / 主机与游戏生态 / 非强制组合观察 / 移动布局');
  }finally{try{if(client)await client.send('Browser.close')}catch{}browser.kill()}
})().catch(e=>{console.error(e.stack);process.exitCode=1});

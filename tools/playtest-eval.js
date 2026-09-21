// 评测用试玩脚本：真实浏览器里建公司、截图关键界面、连跑 36 个月记录轨迹
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const wait=ms=>new Promise(r=>setTimeout(r,ms));
const OUT=path.join(__dirname,'..','qa-review-2026-09-22');
fs.mkdirSync(OUT,{recursive:true});
class CDP{constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);this.ws.onmessage=e=>{const m=JSON.parse(e.data);
if(m.id){const p=this.pending.get(m.id);if(p){this.pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}}else if(m.method==='Runtime.exceptionThrown')this.errors.push(m.params.exceptionDetails.exception?.description||m.params.exceptionDetails.text)}}
open(){return new Promise((r,j)=>{this.ws.onopen=r;this.ws.onerror=j})}
send(method,params={}){return new Promise((r,j)=>{const id=++this.id;this.pending.set(id,{resolve:r,reject:j});this.ws.send(JSON.stringify({id,method,params}))})}
async eval(expression){const r=await this.send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true,userGesture:true});
if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||r.exceptionDetails.text);return r.result.value}
async shot(name){const s=await this.send('Page.captureScreenshot',{format:'png'});fs.writeFileSync(path.join(OUT,name),Buffer.from(s.data,'base64'));return name}}
(async()=>{
const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-play-')),browser=spawn(process.env.CHROME_BIN||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
let c;try{
let port;for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];break}catch{}await wait(80)}
const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
c=new CDP(target.webSocketDebuggerUrl);await c.open();await c.send('Runtime.enable');await c.send('Page.enable');
await c.send('Emulation.setDeviceMetricsOverride',{width:1440,height:960,deviceScaleFactor:1,mobile:false});
await c.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'..','remake','index.html')).href});await wait(700);
await c.shot('01-title.png');
// 建公司
await c.eval(`document.getElementById('company-input').value='评测科技';document.getElementById('ceo-input').value='林评测';document.getElementById('new-game').click()`);
await wait(300);
const shots=[
 ['home',`GameRemake.navigate('home')`,'02-home-park'],
 ['operations',`GameRemake.navigate('operations');GameRemake.setOperationsView('focus')`,'03-ops-focus'],
 ['operations',`GameRemake.setOperationsView('projects')`,'04-ops-projects'],
 ['market',`GameRemake.navigate('market');GameRemake.setMarketView('overview')`,'05-market-overview'],
 ['company',`GameRemake.navigate('company');GameRemake.setCompanyView('overview')`,'06-company-overview'],
 ['talent',`GameRemake.navigate('talent');GameRemake.setTalentView('overview')`,'07-talent-overview'],
 ['report',`GameRemake.navigate('report');GameRemake.setReportView('overview')`,'08-report-overview'],
];
for(const [,js,name] of shots){await c.eval(js);await wait(350);await c.shot(name+'.png')}
// 回经营台，连跑 36 个月
await c.eval(`GameRemake.navigate('operations');GameRemake.setOperationsView('focus')`);
const log=[];
const snap=()=>`(()=>{const s=GameRemake.state();return {y:s.year,m:s.month,cash:Math.round(s.cash),staff:s.staff,ability:Math.round(s.ability),rep:s.rep,aw:Math.round(s.market.awareness),share:+ (s.market.share||0).toFixed(2),rev:Math.round((s.monthReport&&s.monthReport.revenue)||0)}})()`;
log.push(await c.eval(snap()));
const focuses=['supply','market','quality','talent','cash','supply','market','quality','talent','cash','supply','market'];
for(let i=0;i<36;i++){
  const f=focuses[i%focuses.length];
  let ok=false;
  try{ok=await c.eval(`(()=>{try{return !!GameRemake.reviewMonthlyFocus(${JSON.stringify(f)})}catch(e){return false}})()`)}catch{}
  if(ok){try{await c.eval(`(()=>{try{return !!GameRemake.confirmMonthlyFocus(${JSON.stringify(f)})}catch(e){return false}})()`)}catch{}}
  await c.eval(`GameRemake.nextMonth()`);await wait(90);
  await c.eval(`(()=>{try{GameRemake.closeDialog()}catch(e){}})()`);
  log.push(await c.eval(snap()));
}
await c.eval(`GameRemake.navigate('operations');GameRemake.setOperationsView('focus')`);await wait(300);
await c.shot('09-after-36-months.png');
await c.eval(`GameRemake.navigate('market');GameRemake.setMarketView('overview')`);await wait(300);
await c.shot('10-market-36m.png');
await c.eval(`GameRemake.navigate('report');GameRemake.setReportView('overview')`);await wait(300);
await c.shot('11-report-36m.png');
fs.writeFileSync(path.join(OUT,'trajectory.json'),JSON.stringify(log,null,1));
console.log('TRAJECTORY');
for(const r of log) console.log(`${r.y}-${String(r.m).padStart(2,'0')} cash=${r.cash} staff=${r.staff} ability=${r.ability} rep=${r.rep} aw=${r.aw} share=${r.share}`);
console.log('ERRORS',c.errors.length);
}catch(e){console.error('FAIL',e);process.exitCode=1}finally{try{browser.kill()}catch{}process.exit(process.exitCode||0)}
})();

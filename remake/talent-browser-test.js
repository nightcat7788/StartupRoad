// 人才模块浏览器测试（2026-09-26）
// 覆盖范围：绩效面板的淘汰倒计时渲染态。此前这一状态没有任何测试走到——
// 名单平时是满员 B 档，perf-exit 元素根本不出现，grid 列陷阱也就长期隐身。
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
class CDP{
  constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);this.ws.onmessage=event=>{const message=JSON.parse(event.data);if(message.id){const pending=this.pending.get(message.id);if(pending){this.pending.delete(message.id);message.error?pending.reject(Error(message.error.message)):pending.resolve(message.result)}}else if(message.method==='Runtime.exceptionThrown')this.errors.push(message.params.exceptionDetails.exception?.description||message.params.exceptionDetails.text)}}
  open(){return new Promise((resolve,reject)=>{this.ws.onopen=resolve;this.ws.onerror=reject})}
  send(method,params={}){return new Promise((resolve,reject)=>{const id=++this.id;this.pending.set(id,{resolve,reject});this.ws.send(JSON.stringify({id,method,params}))})}
  async eval(expression){const result=await this.send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true,userGesture:true});if(result.exceptionDetails)throw Error(result.exceptionDetails.exception?.description||result.exceptionDetails.text);return result.result.value}
}
(async()=>{
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-talent-'));
  const browser=spawn(process.env.CHROME_BIN||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
  let client;
  try{
    let port;
    for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];if(port)break}catch{}await wait(80)}
    assert(port);
    const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
    client=new CDP(target.webSocketDebuggerUrl);await client.open();await client.send('Runtime.enable');await client.send('Page.enable');
    await client.send('Emulation.setDeviceMetricsOverride',{width:1280,height:900,deviceScaleFactor:1,mobile:false});
    await client.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'index.html')).href});await wait(500);
    await client.eval(`document.getElementById('company-input').value='绩效浏览器测试';document.getElementById('new-game').click()`);
    await client.eval(`GameRemake.openSystem('guide')`);
    // 招一名员工并进入绩效面板，再压成真正的低绩效（评级 C）。计数只有和
    // 真实评级一致才会被引擎采信——单独伪造 lowPerfMonths 是不生效的。
    await client.eval(`(()=>{const s=GameRemake.state();window.TalentGame.hireOrdinary(s,'研发部');const e=s.talent.employees[0];e.ability=40;e.morale=40;e.level=1;GameRemake.setTalentView('performance');return document.querySelectorAll('.performance-person').length})()`);
    assert.equal(await client.eval(`document.querySelectorAll('.performance-person').length`),1,'名单应渲染出一名员工');
    assert.equal(await client.eval(`window.TalentGame.performanceRating(window.TalentGame.performanceScore(GameRemake.state().talent.employees[0]))`),'C','该员工应为 C 档');

    // ① 平时不该出现淘汰提示
    assert.equal(await client.eval(`document.querySelectorAll('.perf-exit').length`),0,'非 C 档员工不显示倒计时');

    // ② 连续 C 第 1 个月：出现倒计时，且必须横向铺满整行
    const geo1=await client.eval(`(()=>{const e=GameRemake.state().talent.employees[0];e.lowPerfMonths=1;GameRemake.setTalentView('performance');const el=document.querySelector('.perf-exit');if(!el)return null;const r=el.getBoundingClientRect(),p=el.closest('.performance-person').getBoundingClientRect();return {w:r.width,h:r.height,pw:p.width,t:el.textContent,grid:getComputedStyle(el).gridColumnStart+'/'+getComputedStyle(el).gridColumnEnd}})()`);
    assert(geo1,'进入连续 C 后应出现倒计时元素');
    assert(geo1.t.includes('连续 C 第 1 个月'),'倒计时文案应显示已连续月数：'+geo1.t);
    // 关键：网格直接子项陷阱——.performance-person 是 4 列网格，perf-exit 不跨列
    // 就会被塞进 38px 首列变成竖排单字
    assert(geo1.w>geo1.pw*0.6,'倒计时必须跨满整行宽度，实际 '+Math.round(geo1.w)+' / 卡片 '+Math.round(geo1.pw));
    assert(geo1.h<30,'倒计时应是单行，实际高 '+Math.round(geo1.h));
    assert(geo1.grid.startsWith('1'),'显式跨列 grid-column:1/-1，实际 '+geo1.grid);

    // ③ 第 2 个月：转为红色「已达淘汰条件」
    const geo2=await client.eval(`(()=>{const e=GameRemake.state().talent.employees[0];e.lowPerfMonths=2;GameRemake.setTalentView('performance');const el=document.querySelector('.perf-exit-danger');if(!el)return null;const r=el.getBoundingClientRect(),p=el.closest('.performance-person').getBoundingClientRect();return {w:r.width,h:r.height,pw:p.width,t:el.textContent}})()`);
    assert(geo2,'连续 2 个月应出现红色淘汰提示');
    assert(geo2.t.includes('已达淘汰条件')&&geo2.t.includes('解除'),'文案应说明已达条件并下月解除：'+geo2.t);
    assert(geo2.w>geo2.pw*0.6&&geo2.h<30,'红色提示同样不得被压进首列');

    // ④ 风险名单底色
    assert(await client.eval(`!!document.querySelector('.performance-person.perf-at-risk')`),'风险员工名单应有区分底色');

    // ⑤ 手机视口下同样不能竖排
    await client.send('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:1,mobile:true});
    await wait(120);
    const geo3=await client.eval(`(()=>{const el=document.querySelector('.perf-exit');if(!el)return null;const r=el.getBoundingClientRect(),p=el.closest('.performance-person').getBoundingClientRect();return {w:r.width,h:r.height,pw:p.width}})()`);
    assert(geo3,'手机视口下倒计时仍在');
    assert(geo3.w>geo3.pw*0.6&&geo3.h<30,'手机视口倒计时不得竖排：宽 '+Math.round(geo3.w)+' 高 '+Math.round(geo3.h));

    // ⑥ 结算真的会把人开掉（面板显示倒计时 ≠ 引擎真的执行）
    await client.send('Emulation.setDeviceMetricsOverride',{width:1280,height:900,deviceScaleFactor:1,mobile:false});
    const result=await client.eval(`(()=>{const s=GameRemake.state();const before=s.talent.employees.length;window.TalentGame.settlePerformanceTrack(s);return {before:before,after:s.talent.employees.length}})()`);
    assert.equal(result.after,result.before-1,'引擎确实执行了解除劳动合同');

    // ⑦ 全程无脚本异常
    assert.equal(client.errors.length,0,'无未捕获异常：'+client.errors[0]);
    console.log('TALENT BROWSER PASS · 绩效淘汰倒计时渲染 / 网格不竖排 / 双分辨率 / 引擎确实执行解除');
  } finally {
    try{await client.send('Browser.close')}catch{}
    browser.kill();
  }
})();

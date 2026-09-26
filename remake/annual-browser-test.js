// 年度总结页渲染护栏（2026-09-26）：safe() 调用必须真正求值并入字符串拼接，
// 裸写在 HTML 标签体里会把 "safe(annual.industryLine||...)" 当纯文本渲染给玩家。
// 此前线上就是这个症状——年报"这一年"短评整段显示函数源码。本测试跑完整
// 真实路径：新建公司（公司名+CEO 名都必须填）→ 12 月月结生成年报 → 打开年报页。
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
class CDP{
  constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);this.ws.onmessage=event=>{const message=JSON.parse(event.data);if(message.id){const pending=this.pending.get(message.id);if(pending){this.pending.delete(message.id);message.error?pending.reject(Error(message.error.message)):pending.resolve(message.result)}}else if(message.method==='Runtime.exceptionThrown')this.errors.push(message.params.exceptionDetails.exception?.description||message.params.exceptionDetails.text)}}
  open(){return new Promise((resolve,reject)=>{this.ws.onopen=resolve;this.ws.onerror=reject})}
  send(method,params={}){return new Promise((resolve,reject)=>{const id=++this.id;this.pending.set(id,{resolve,reject});this.ws.send(JSON.stringify({id,method,params}))})}
  async eval(expression){const result=await this.send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true,userGesture:true});if(result.exceptionDetails)throw Error(result.exceptionDetails.exception?.description||result.exceptionDetails.text);return result.result.value}
}
(async()=>{
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-annual-guard-'));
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
    // 公司名与 CEO 名都必须填——只填公司名 start() 会静默拒绝，state 保持 null，
    // 后续所有断言会以"无法读 state"的假象失败（2026-09-26 踩过）。
    await client.eval(`document.getElementById('company-input').value='年报护栏';document.getElementById('ceo-input').value='林远';document.getElementById('new-game').click()`);
    assert(await client.eval(`!!GameRemake.state()`),'新游戏必须启动成功');
    // 关闭引导弹窗
    await client.eval(`(()=>{const m=document.getElementById('dialog-mask');if(m&&!m.hidden){const p=m.querySelector('.dialog-actions .primary')||[...m.querySelectorAll('button')].find(b=>/进入|开始|跳过|去招聘|继续/.test(b.textContent));if(p)p.click()}return true})()`);
    await wait(150);
    // 引擎真实月结过完 1984 年（事件一律选稳健观望）
    const adv=await client.eval(`(()=>{const s=GameRemake.state();let g=0;while(s.year<1985&&g<15){g++;GameRemake.runMonths(1);if(s.progression.economy.pending)window.ProgressionGame.resolveEvent(s,'steady')}return {ym:s.year+'-'+s.month,annual:s.report.annual.map(a=>a?a.year:'null')}})()`);
    assert.equal(adv.ym,'1985-1','应推进到 1985 年 1 月');
    assert.equal(adv.annual[0],1984,'1984 年报必须生成且非 null');
    // 打开年报页
    await client.eval(`GameRemake.setReportView('annual')`);
    await wait(300);
    // ① 核心断言：短评必须是真实文案，绝不能是未求值的函数源码
    const line=await client.eval(`document.querySelector('.annual-review-industry p')?.textContent||''`);
    assert.ok(line.length>4,'这一年短评必须渲染出文字：'+line);
    assert.ok(!/safe\(|money\(|\|\|/.test(line),'短评不得泄漏函数源码：'+line);
    // ② 全页扫描：任何视图文本里出现 "safe(" 即为同类 bug
    const leak=await client.eval(`document.getElementById('workspace').textContent.includes('safe(')||document.getElementById('workspace').textContent.includes('money(')`);
    assert.ok(!leak,'页面文本不得出现未求值的 safe(/money( 调用');
    // ③ 年报 KPI 有值
    const kpis=await client.eval(`document.querySelectorAll('.annual-review-kpis span').length`);
    assert.ok(kpis>=4,'年报 KPI 区应渲染');
    assert.equal(client.errors.length,0,'无未捕获异常：'+client.errors[0]);
    console.log('ANNUAL BROWSER PASS · 年报短评真实渲染 / 无函数源码泄漏 / KPI 完整');
  } finally {
    try{await client.send('Browser.close')}catch{}
    browser.kill();
  }
})();

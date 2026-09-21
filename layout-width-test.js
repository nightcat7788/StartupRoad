// Layout width sweep for the standalone remake entry (remake/index.html).
// Complements remake/browser-test.js: instead of asserting one curated path per
// width, it walks every primary page and every in-page tab at every supported
// viewport and refuses any horizontal overflow, clipped heading or undersized hit area.
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const wait=ms=>new Promise(r=>setTimeout(r,ms));
const ENTRY=path.join(__dirname,'remake','index.html');
const WIDTHS=[320,360,390,414,480,600,768,1024,1280,1440,1920];
const PAGES=['home','operations','market','company','talent','report'];
const MIN_TAP=40;
class CDP{
  constructor(url){this.id=0;this.pending=new Map();this.errors=[];this.ws=new WebSocket(url);
    this.ws.onmessage=e=>{const m=JSON.parse(e.data);
      if(m.id){const p=this.pending.get(m.id);if(p){this.pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}}
      else if(m.method==='Runtime.exceptionThrown')this.errors.push(m.params.exceptionDetails.exception?.description||m.params.exceptionDetails.text)}}
  open(){return new Promise((r,j)=>{this.ws.onopen=r;this.ws.onerror=j})}
  send(method,params={}){return new Promise((r,j)=>{const id=++this.id;this.pending.set(id,{resolve:r,reject:j});this.ws.send(JSON.stringify({id,method,params}))})}
  async eval(expression){const r=await this.send('Runtime.evaluate',{expression:'('+expression+')',returnByValue:true,awaitPromise:true,userGesture:true});
    if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||r.exceptionDetails.text);return r.result.value}
}
(async()=>{
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-layout-'));
  const browser=spawn(process.env.CHROME_BIN||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    ['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
  let c,checks=0;
  try{
    let port;
    for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];if(port)break}catch{}await wait(80)}
    assert(port,'Chrome DevTools port unavailable');
    const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
    c=new CDP(target.webSocketDebuggerUrl);
    await c.open();
    await c.send('Runtime.enable');
    await c.send('Page.enable');
    const size=async width=>{await c.send('Emulation.setDeviceMetricsOverride',{width,height:900,deviceScaleFactor:1,mobile:width<=480});await wait(120)};
    await size(1280);
    await c.send('Page.navigate',{url:pathToFileURL(ENTRY).href});
    await wait(600);
    // Start a real company so every page renders business content, not just empty states.
    await c.eval(`(()=>{document.getElementById('company-input').value='布局回归科技';document.getElementById('ceo-input').value='林远';document.getElementById('new-game').click()})()`);
    await wait(200);
    assert(await c.eval(`!!window.GameRemake&&!!GameRemake.state()`),'company must exist before the layout sweep');

    // Home is a single workspace without a tab strip; other pages expose one or two nav strips.
    const navCounts=()=>c.eval(`[...document.querySelectorAll('#workspace nav')].map(n=>n.querySelectorAll('button').length)`);
    const clickTab=(group,index)=>c.eval(`(()=>{const navs=[...document.querySelectorAll('#workspace nav')];const n=navs[${group}];if(!n)return null;const b=[...n.querySelectorAll('button')][${index}];if(!b)return null;b.click();return b.textContent.trim()})()`);

    const failures=[];
    for(const width of WIDTHS){
      await size(width);
      const mobile=width<=480;
      for(const page of PAGES){
        await c.eval(`document.querySelector('#primary-nav button[data-page="${page}"]').click()`);
        await wait(150);
        const groups=await navCounts();
        const inspect=async label=>{
          const result=await c.eval(`(()=>{
            const doc=document.documentElement,body=document.body,vw=window.innerWidth;
            const overflow=Math.max(doc.scrollWidth,body.scrollWidth)-vw;
            const nav=[...document.querySelectorAll('#primary-nav button')].filter(b=>b.classList.contains('active')).length;
            const stray=[...document.querySelectorAll('#workspace > *')].filter(el=>{
              const r=el.getBoundingClientRect();
              return r.width>0&&(r.right>vw+1||r.left<-1);
            }).map(el=>el.className||el.tagName);
            const tap=[...document.querySelectorAll('#primary-nav button,.commandbar button')].filter(b=>{
              const r=b.getBoundingClientRect();
              return r.width>0&&r.height>0&&r.height<${MIN_TAP};
            }).map(b=>b.textContent.trim()||b.getAttribute('aria-label')||b.id);
            const clipped=[...document.querySelectorAll('.page-head h1,.title-card h1,.card h2,.metrics span')].filter(el=>{
              const s=getComputedStyle(el);
              return s.overflow!=='visible'&&s.overflowX!=='visible'&&el.scrollWidth>el.clientWidth+2;
            }).map(el=>el.textContent.trim().slice(0,24));
            return {overflow,nav,stray,tap,clipped};
          })()`);
          checks++;
          const at=page+' / '+label+' @ '+width+'px';
          if(result.overflow>1)failures.push(at+' 横向溢出 '+result.overflow+'px');
          if(result.nav!==1)failures.push(at+' 一级导航选中数量为 '+result.nav);
          if(result.stray.length)failures.push(at+' 内容超出视口: '+result.stray.join(', '));
          if(mobile&&result.tap.length)failures.push(at+' 触控目标高度不足 '+MIN_TAP+'px: '+result.tap.join(', '));
          if(result.clipped.length)failures.push(at+' 标题或指标被裁切: '+result.clipped.join(', '));
        };
        if(!groups.length){await inspect('默认视图');continue}
        for(let g=0;g<Math.min(groups.length,2);g++){
          const counts=await navCounts();
          for(let i=0;i<counts[g];i++){
            const label=await clickTab(g,i);
            await wait(110);
            await inspect(label||('标签'+g+'-'+i));
            await c.eval(`document.querySelector('#primary-nav button[data-page="${page}"]').click()`);
            await wait(60);
          }
        }
      }
    }
    assert.deepEqual(c.errors,[],'page threw runtime exceptions during the sweep');
    if(failures.length){
      console.error('LAYOUT WIDTH FAIL · '+failures.length+' / '+checks+' 检查未通过');
      failures.slice(0,40).forEach(f=>console.error(' · '+f));
      process.exitCode=1;
      return;
    }
    console.log('LAYOUT WIDTH PASS · '+WIDTHS.length+' widths × '+PAGES.length+' pages · '+checks+' 组合无横向溢出、无裁切、无过小触控目标');
  }catch(error){
    console.error(error.stack||error.message);
    process.exitCode=1;
  }finally{
    if(c)c.ws.close();
    browser.kill('SIGTERM');
  }
})();

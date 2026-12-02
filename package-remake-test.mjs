// Guards the remake release pipeline: the packaged build must be the standalone
// remake entry (not the legacy root game), must ship every dependency it declares,
// must not leak development files, and must publish a verifiable hash manifest.
import assert from 'node:assert/strict';
import {mkdtemp, readFile, readdir, rm, stat} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {createHash} from 'node:crypto';
import {dirname, join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {execFileSync, spawn} from 'node:child_process';
import {pathToFileURL} from 'node:url';

import {stageRemake, packageRemake} from './package-remake.mjs';
import chromePath from './remake/chrome-path.cjs';

// Minimal Chrome DevTools driver, kept local so the packaging gate stays self-contained.
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
async function launchBrowser(){
  const profile=await mkdtemp(join(tmpdir(),'zgc-package-browser-'));
  const child=spawn(chromePath(),
    ['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
  const pages=[];
  const close=async()=>{
    pages.forEach(p=>p.ws.close());
    if(child.exitCode===null)await new Promise(resolve=>{child.once('exit',resolve);child.kill('SIGTERM')});
    await rm(profile,{recursive:true,force:true});
  };
  try{
    let port;
    for(let i=0;i<100;i++){try{port=(await readFile(join(profile,'DevToolsActivePort'),'utf8')).split('\n')[0];if(port)break}catch{}await wait(80)}
    assert(port,'Chrome DevTools port unavailable');
    return {close,async newPage(){
      const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
      const page={ws:new WebSocket(target.webSocketDebuggerUrl),id:0,pending:new Map(),errors:[]};
      page.ready=new Promise((r,j)=>{page.ws.onopen=r;page.ws.onerror=j});
      page.ws.onmessage=e=>{
        const m=JSON.parse(e.data);
        if(m.id){const p=page.pending.get(m.id);if(p){page.pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}}
        else if(m.method==='Runtime.exceptionThrown')page.errors.push(m.params.exceptionDetails.exception?.description||m.params.exceptionDetails.text);
      };
      // P0（2026-11-30）：连接关闭时必须拒绝所有挂起请求，否则 Chrome 中途死亡会让进程以退出码 0 静默结束并报 PASS
      page.closed=false;
      page.ws.onclose=()=>{page.closed=true;for(const {reject} of page.pending.values())reject(Error('Chrome 调试连接已关闭'));page.pending.clear()};
      await page.ready;
      pages.push(page);
      page.send=(method,params={})=>new Promise((resolve,reject)=>{if(page.closed||page.ws.readyState!==1)return reject(Error('Chrome 调试连接已关闭'));const id=++page.id;page.pending.set(id,{resolve,reject});page.ws.send(JSON.stringify({id,method,params}))});
      page.evaluate=async fn=>{
        const r=await page.send('Runtime.evaluate',{expression:'('+fn.toString()+')()',returnByValue:true,awaitPromise:true,userGesture:true});
        if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||r.exceptionDetails.text);
        return r.result.value;
      };
      page.goto=async url=>{
        await page.send('Page.navigate',{url});
        for(let i=0;i<80;i++){if(await page.evaluate(()=>!!window.GameRemake))return;await wait(50)}
        throw Error('packaged game did not load: '+url);
      };
      return page;
    }};
  }catch(error){
    await close();
    throw error;
  }
}

const root=dirname(fileURLToPath(import.meta.url));
const remakeDir=join(root,'remake');
const VERSION='9.9.9-remake-test';
let checks=0;
const step=async(label,fn)=>{await fn();checks++;console.log('  ✓ '+label)};

const stage=await mkdtemp(join(tmpdir(),'zgc-package-test-'));
const destination=join(stage,'build');
try{
  await stageRemake(destination,VERSION);

  const html=await readFile(join(remakeDir,'index.html'),'utf8');
  const declared=['index.html',...new Set([...html.matchAll(/(?:src|href)="([^"#]+)"/g)].map(m=>m[1]))];
  const staged=await readdir(destination);

  await step('入口与全部声明依赖均已打包',()=>{
    // data:/http(s): 外链不进包；?v= 缓存参数对比磁盘文件名。
    for(const file of declared){if(/^(data|https?):/i.test(file))continue;assert(staged.includes(file.split('?')[0]),'missing staged dependency: '+file)}
  });

  await step('打包入口与重制版源逐字节一致',async()=>{
    const stagedHtml=await readFile(join(destination,'index.html'),'utf8');
    assert.equal(stagedHtml,html,'staged index.html must equal remake/index.html');
  });

  await step('未夹带开发期脚本、测试与文档',()=>{
    const leaked=staged.filter(f=>/-test\.(js|mjs)$/.test(f)||f==='package-remake.mjs'||(f.endsWith('.md')&&f!=='README.md'));
    assert.deepEqual(leaked,[],'development files leaked into the release: '+leaked.join(', '));
  });

  const info=JSON.parse(await readFile(join(destination,'release-info.json'),'utf8'));
  await step('版本清单记录版本、来源与入口',()=>{
    assert.equal(info.version,VERSION);
    assert.equal(info.source,'remake');
    assert.equal(info.entry,'index.html');
    assert(Object.keys(info.files).length>0,'manifest must list files');
  });

  const manifest=info.files;
  await step('清单 SHA-256 与实际文件一致',async()=>{
    for(const name of Object.keys(manifest)){
      const bytes=await readFile(join(destination,name));
      assert.equal(createHash('sha256').update(bytes).digest('hex'),manifest[name],'hash mismatch: '+name);
    }
  });

  await step('素材目录完整打包并全部入清单',async()=>{
    const assets=await readdir(join(destination,'assets'),{recursive:true});
    assert(assets.length>0,'assets must be packaged');
    for(const relative of assets){
      const entry=await stat(join(destination,'assets',relative));
      if(entry.isFile())assert(manifest['assets/'+relative.replaceAll('\\','/')],'asset missing from manifest: '+relative);
    }
  });

  await step('发布说明随包提供',()=>{
    assert(staged.includes('README.md'),'release must carry a README');
    assert(staged.includes('assets'),'release must carry assets');
  });

  await step('已存在的发布目录不得被静默覆盖',async()=>{
    let refused=false;
    try{await stageRemake(destination,VERSION)}catch(error){refused=error.code==='EEXIST'||/exist/i.test(error.message)}
    assert(refused,'staging over an existing release must fail loudly');
  });

  await step('非法版本号被拒绝',async()=>{
    let rejected=false;
    try{await stageRemake(join(stage,'bad'),'../../etc/passwd')}catch(error){rejected=/Invalid release version/.test(error.message)}
    assert(rejected,'path-like version strings must be rejected');
  });

  const output=join(stage,'out');
  const archive=await packageRemake(VERSION,output);
  const prefix='zhongguancun-remake-v'+VERSION+'/';
  // P2-10（2026-11-29 修复评审）：解包校验改用与打包器一致的系统 bsdtar（Windows 为
  // System32\tar.exe）——旧写法硬依赖外部 unzip（-Z1/-p），干净 Windows / CI 没有 unzip 直接 ENOENT。
  // bsdtar 读 zip：`-tf` 列清单、`-xOf` 把单个成员写到 stdout；非 Windows 回退 Info-ZIP unzip。
  const tarBin=process.platform==='win32'?join(process.env.SystemRoot||'C:\\Windows','System32','tar.exe'):'tar';
  const listArchive=()=>process.platform==='win32'
    // Windows bsdtar 行尾是 CRLF：按 /\r?\n/ 切分，避免每行残留 \r 破坏精确匹配
    ?execFileSync(tarBin,['-tf',archive],{encoding:'utf8'}).trim().split(/\r?\n/).filter(Boolean)
    :execFileSync('unzip',['-Z1',archive],{encoding:'utf8'}).trim().split(/\r?\n/).filter(Boolean);
  const readMember=name=>process.platform==='win32'
    ?execFileSync(tarBin,['-xOf',archive,name],{encoding:'utf8'})
    :execFileSync('unzip',['-p',archive,name],{encoding:'utf8'});
  const listing=listArchive();

  await step('压缩包内容完整且不含测试脚本',()=>{
    assert(listing.includes(prefix+'index.html'),'archive must contain the remake entry');
    assert(listing.includes(prefix+'release-info.json'),'archive must contain the manifest');
    assert(listing.some(f=>f.startsWith(prefix+'assets/')),'archive must contain assets');
    const tests=listing.filter(f=>/-test\.(js|mjs)$/.test(f));
    assert.deepEqual(tests,[],'archive must not contain test scripts: '+tests.join(', '));
  });

  await step('压缩包解出的入口确为游戏页面',()=>{
    const extracted=readMember(prefix+'index.html');
    assert(extracted.includes('中关村启示录'),'extracted entry must be the game page');
    assert(extracted.includes('bundle.js')&&extracted.includes('ui/shell.js'),'extracted entry must load the game bundle');
  });
}finally{
  await rm(stage,{recursive:true,force:true});
}

// The staged build is what players install, so it must actually run: create a
// company, trade, settle a month and reload from the saved slot.
const smoke=await mkdtemp(join(tmpdir(),'zgc-package-smoke-'));
try{
  await stageRemake(join(smoke,'build'),VERSION);
  const {close,newPage}=await launchBrowser();
  try{
    const page=await newPage();
    await page.send('Runtime.enable');
    await page.send('Page.enable');
    await page.send('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:1,mobile:true});
    await page.goto(pathToFileURL(join(smoke,'build','index.html')).href);
    await step('发布包在手机视口可启动到标题页',async()=>{
      assert.equal(await page.evaluate(()=>document.getElementById('start').hidden),false,'packaged build must show the title screen');
      assert.equal(await page.evaluate(()=>typeof window.GameRemake),'object','packaged build must expose the game API');
    });
    await step('发布包内可新建公司并写入存档',async()=>{
      const saved=await page.evaluate(()=>{
        document.getElementById('company-input').value='发布验收科技';
        document.getElementById('ceo-input').value='林远';
        document.getElementById('new-game').click();
        const slot=localStorage.getItem('zgc_remake_slot_1');
        return {name:window.GameRemake.state()?.company,slot:slot?window.GameRemake.decodeSlot(1).company:null};
      });
      assert.equal(saved.name,'发布验收科技','company must be created inside the package');
      assert.equal(saved.slot,'发布验收科技','company must be persisted to the packaged save slot');
    });
    await step('发布包内可推进月结且进度不丢失',async()=>{
      const result=await page.evaluate(()=>{
        const before=window.GameRemake.state().month;
        window.GameRemake.nextMonth();
        window.GameRemake.closeDialog();
        return {before,after:window.GameRemake.state().month,slot:window.GameRemake.decodeSlot(1).month};
      });
      assert.notEqual(result.after,result.before,'month must advance inside the package');
      assert.equal(result.slot,result.after,'advance must reach the packaged save slot');
    });
    await step('发布包重新载入后可继续经营',async()=>{
      await page.goto(pathToFileURL(join(smoke,'build','index.html')).href);
      const restored=await page.evaluate(()=>{
        const slots=[...document.querySelectorAll('.start-slot')].length;
        document.getElementById('continue-game').click();
        return {slots,company:window.GameRemake.state()?.company};
      });
      assert.equal(restored.slots,3,'packaged build must offer the three save slots');
      assert.equal(restored.company,'发布验收科技','saved company must load again in the package');
    });
    await step('发布包运行期间无脚本异常',async()=>{
      assert.deepEqual(page.errors,[],'packaged build must not throw runtime exceptions');
    });
  }finally{
    await close();
  }
}finally{
  await rm(smoke,{recursive:true,force:true});
}

console.log('PACKAGE REMAKE PASS · '+checks+' 项 · 入口一致 / 依赖完整 / 无开发文件 / 哈希清单 / 覆盖与版本防护 / 压缩包内容 / 包内实跑');

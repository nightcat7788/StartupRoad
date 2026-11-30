// 导航可达性回归（2026-11-30 审查 P1-B2）
//
// 守什么：导航减法把 9 个视图内嵌进复合页、3 个视图改为页内按钮入口、3 个视图整体下线。
// 此前没有任何测试验证「玩家能不能点到」——隐藏页被测试直接调 API 进入并断言内容，所以全绿；
// 审查变异「把『查看决策日志』按钮改指错误视图」「删掉内嵌的海外市场模块」跑完整链 + ui-sweep 都存活。
//
// 本测试在真浏览器里遍历全部 tab 页、收集所有页内跳转，并校验：
//   1. tab 栏恰好是声明的 23 个视图（多/少都红）
//   2. 声明「内嵌进复合页」的视图，其内容确实出现在宿主页面上（删掉内嵌即红）
//   3. 声明「经页内按钮可达」的视图，按钮确实存在且点击后到达目标（改指错误视图即红）
//   4. 声明「整体下线」的视图确实没有入口（避免有人悄悄加回入口却没有配套的模型层）
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict'),{spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const chromePath=require('./chrome-path.cjs');
const {connect,done}=require('./cdp-client.cjs');
const wait=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'zgc-nav-')),browser=spawn(chromePath(),['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore'});
  let c;
  try{
    let port;
    for(let i=0;i<100;i++){try{port=fs.readFileSync(path.join(profile,'DevToolsActivePort'),'utf8').split('\n')[0];break}catch{}await wait(80)}assert(port);
    const target=await(await fetch('http://127.0.0.1:'+port+'/json/new?about:blank',{method:'PUT'})).json();
    c=await connect(target.webSocketDebuggerUrl);await c.send('Page.enable');
    await c.send('Emulation.setDeviceMetricsOverride',{width:1280,height:900,deviceScaleFactor:1,mobile:false});
    await c.send('Page.navigate',{url:pathToFileURL(path.join(__dirname,'index.html')).href});await wait(700);
    await c.eval(`document.getElementById('company-input').value='导航回归';document.getElementById('ceo-input').value='林远';document.getElementById('new-game').click()`);await wait(250);
    await c.eval(`GameRemake.closeDialog()`);
    // 中局状态：让各页按钮与内嵌模块都渲染出来
    await c.eval(`(()=>{const s=GameRemake.state();TalentGame.hireOrdinary(s,'研发部');TalentGame.hireOrdinary(s,'销售部');MarketGame.signAgency(s,'calc');s.market.agencies[0].inventory=120;s.market.totalRevenue=60000;s.months=24;s.history=[{date:'1985年1月',name:'历史项目',ok:true,reward:1}];s.report.chronicle.push({date:'1985年1月',type:'公司',text:'编年史条目'});s.report.months.unshift({year:s.year,month:s.month,label:s.year+'年'+s.month+'月',opening:1000000,income:0,expense:0,net:0,closing:s.cash,inflow:{},outflow:{},transactions:[]});
      // 年报：年度荣誉只在有年报时内嵌（awardsReport 自身也是「有年报才渲染」）
      s.report.annual.unshift({year:1985,awards:[{title:'年度最佳产品',winner:{id:null,name:'暂无参评产品',owner:'—',identity:'空缺',source:'',quality:0,sold:0,revenue:0},effect:'声望 +5 · 需求 +20%（6个月）'}],distributors:[{name:'本年度暂无参评经销商',identity:'空缺',sold:0,deliveries:0,coverage:0,stability:0,score:0}],playerAwards:0,revenue:0,net:0,presented:true,industryLine:'电脑走入机关单位与家庭'});
      return 1})()`);

    // ── 1. tab 栏恰好 23 个 ──
    const tabs=await c.eval(`(()=>{const out={};for(const m of ['operations','market','company','talent','report']){GameRemake.navigate(m);out[m]=[...document.querySelectorAll('#workspace .module-tabs button')].map(b=>b.textContent.trim())}return out})()`);
    const total=Object.values(tabs).reduce((n,a)=>n+a.length,0);
    assert.equal(total,23,'tab 栏应为 23 个视图，实际 '+total+'：'+JSON.stringify(tabs));

    // ── 2. 内嵌进复合页的视图：内容确实出现在宿主页面 ──
    // 每项：[宿主 setter 调用, 目标视图里独有的文本片段, 说明]
    const embedded=[
      [`GameRemake.setMarketView('overview')`,/产品线|product-line/,'产品线内嵌于市场总览'],
      [`GameRemake.setMarketView('agency')`,/海外市场|overseas/,'海外市场内嵌于产品代理'],
      [`GameRemake.setMarketView('orders')`,/大客户|key-account/,'大客户内嵌于订单交付'],
      [`GameRemake.setMarketView('channels')`,/广告投放|campaign/,'广告投放内嵌于渠道门店'],
      [`GameRemake.setCompanyView('overview')`,/资金管理|finance-kpis|资金/,'资金管理内嵌于公司与资金'],
      [`GameRemake.setCompanyView('office')`,/资产管理|asset/,'资产管理内嵌于办公与资产'],
      [`GameRemake.setReportView('overview')`,/现金流入明细|月结账目|ledger/,'月结账目内嵌于财务复盘'],
      [`GameRemake.setReportView('annual')`,/年度产品奖项|年度荣誉|award/,'年度荣誉内嵌于年度总结'],
      [`GameRemake.setReportView('ranking')`,/经营事件记录|chronicle/,'编年史内嵌于榜单页'],
    ];
    for(const [go,re,label] of embedded){
      const ok=await c.eval(`(()=>{${go};return ${re.toString()}.test(document.getElementById('workspace').textContent+' '+document.getElementById('workspace').innerHTML)})()`);
      assert(ok,label+'——内嵌内容缺失（宿主 ' + go + '）');
    }

    // ── 3. 经页内按钮可达：按钮存在、点击后到达目标（用 GameRemake.state 之外的可观察事实：标题文本）──
    // 每项：[模块, 按钮文字片段, 点击后页面应出现的标题片段, 说明]。在宿主模块的全部 tab 页里找按钮。
    const viaButton=[
      ['operations','查看决策日志','决策日志','决策日志（经营台「查看决策日志」按钮）'],
      ['company','打开完整档案','公司档案','公司档案（公司模块「打开完整档案」按钮）'],
    ];
    for(const [mod,btnText,mustShow,label] of viaButton){
      const r=await c.eval(`(()=>{
        GameRemake.navigate(${JSON.stringify(mod)});
        let btn=null;
        for(const b of document.querySelectorAll('#workspace .module-tabs button')){b.click();
          btn=[...document.querySelectorAll('#workspace button')].find(b=>b.textContent.includes(${JSON.stringify(btnText)}));
          if(btn)break;
        }
        if(!btn)return {err:'按钮不存在'};
        btn.click();
        return {shown:document.getElementById('workspace').textContent.includes(${JSON.stringify(mustShow)})};
      })()`);
      assert(!r.err,label+'——'+r.err);
      assert.equal(r.shown,true,label+'——点击后页面未出现「'+mustShow+'」');
    }

    // ── 4. 整体下线的视图确实没有入口 ──
    const offline=await c.eval(`(()=>{
      const ids=['governance','payroll','performance'];const found=[];
      for(const m of ['operations','market','company','talent','report']){GameRemake.navigate(m);
        for(const b of document.querySelectorAll('#workspace .module-tabs button')){b.click();
          for(const el of document.querySelectorAll('#workspace [onclick], #workspace button')){const oc=el.getAttribute('onclick')||'';
            for(const id of ids){if(new RegExp("set[A-Za-z]+View\\\\('"+id+"\\\\'").test(oc))found.push(id+'←'+(el.textContent||'').trim().slice(0,16))}
          }
        }
      }
      return found;
    })()`);
    assert.deepEqual(offline,[],'已下线视图不应有任何入口（若有需配套恢复模型层与测试）：'+offline.join('、'));

    assert.deepEqual(c.errors,[],'无运行时异常：'+c.errors.slice(0,2).join(' | '));
    await done(c,'NAVIGATION PASS · 23 tab / 9 内嵌模块内容到位 / 页内按钮可达 / 下线视图无入口');
  }catch(error){console.error(error.stack);process.exitCode=1}
  finally{try{if(c)await c.send('Browser.close')}catch{}browser.kill();try{fs.rmSync(profile,{recursive:true,force:true,maxRetries:3,retryDelay:100})}catch{}}
})();

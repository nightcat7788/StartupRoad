const assert=require('node:assert/strict');
global.window=global;
require('./history.js');
require('./progression.js');
require('./operations.js');
require('./report.js');
require('./market.js');
require('./company.js');
require('./estate.js');

function run(seed,months){
  const state={year:1984,month:1,months:0,cash:100000000,rep:10,operations:{products:[]}};
  MarketGame.ensure(state);
  CompanyGame.ensure(state);
  EstateGame.ensure(state);
  state.market.store.strategy='pause';
  let random=seed>>>0;
  for(let i=1;i<=months;i++){
    random=(random*1664525+1013904223)>>>0;
    state.months=i;
    state.year=1984+Math.floor(i/12);
    state.month=i%12+1;
    state.market.share=4+Math.floor(random/4294967296*47);
    ProgressionGame.ensure(state);
    MarketGame.settleMonth(state);
  }
  return state.market.competitors;
}

const starts={xinghe:800000,chenxiao:600000,yuandong:450000,beichen:380000,huaxin:350000,'hp-china':620000,'ibm-china':680000,newtech:260000,'microsoft-china':560000,'cisco-china':520000,lianchuang:280000,'dell-china':500000,lenovo:750000,yunqi:420000,zhiyuan:400000,
  // 2026-09-28 补入的收官年代对手（羚犀 2019 / 深模 2021 / 矩身 2023）
  lingxi:430000,shenmo:460000,juzhen:410000};
const medium=Array.from({length:12},(_,i)=>run(i+1,120));
medium.flat().forEach(function(npc){
  if(npc.profitHistory.length>=12)assert(npc.asset>starts[npc.id],npc.name+' 十年经营后资产应增长');
  assert(npc.totalSales>0&&npc.totalRevenue>0,npc.name+' 必须形成销售与营收');
  assert(npc.share>=0&&npc.share<=35,npc.name+' 市场份额越界');
  assert(npc.profitHistory.length>0&&npc.profitHistory.length<=24,npc.name+' 经营历史长度越界');
  assert(npc.decisionHistory.length>0&&npc.decisionHistory.length<=12,npc.name+' 必须持续形成 AI 决策');
});
const long=Array.from({length:6},(_,i)=>run(i+101,516)).flat();
// 后期入场者（联想 2004 / 云启 2012 / 智源 2018）在 43 年局里经营年限不足，
// 翻倍门槛按入场时长折算（每满 10 年要求翻一倍，2018+ 入场按 ≥1.4× 宽限）。
const entryYear={lenovo:2004,yunqi:2012,zhiyuan:2018,lingxi:2019,shenmo:2021,juzhen:2023};
long.forEach(function(npc){
  const entered=entryYear[npc.id]||1984,years=2026-entered+1;
  // 门槛按经营年限折算：满 40 年要求翻倍，满 10 年 1.5×；收官年代入场者（2019 起，
  // 最短仅 4 年）不可能要求 40% 增长，否则等于把新内容判死——这里按年限继续往下放。
  const hurdle=years>=40?2:years>=20?1.7:years>=10?1.5:years>=5?1.2:1.05;
  assert(npc.asset>starts[npc.id]*hurdle,npc.name+' 长期竞争力不足（经营 '+years+' 年门槛 '+hurdle+'×）');
  assert(npc.asset<30000000,npc.name+' 资产增长失控');
});
const assets=long.map(function(npc){return npc.asset});
console.log('BALANCE PASS · 12 scenarios × 10 years + 6 scenarios × 43 years · NPC assets '+Math.min.apply(null,assets).toLocaleString()+'—'+Math.max.apply(null,assets).toLocaleString());

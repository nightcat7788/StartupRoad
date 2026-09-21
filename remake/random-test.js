// 随机性地基：玩家不能按月份倒推结果，但同一存档必须完全可复现。
// 原实现为 (月份×常数)%100 之类的哈希公式，给定月份即可查表——本测试防止回退到那种写法。
const assert=require('node:assert/strict');
global.window=global;
require('./rng.js');
const Random=global.GameRandom;
assert(Random,'rng.js 必须导出 GameRandom');
function save(company,months){return {company:company,ceoName:company+'总',year:1984,months:months,cash:100000,rep:20,operations:{products:[]}}}

// 1. 稳定型随机必须幂等：预览看到的就是执行的结果。
const a=save('甲',1);
assert.equal(Random.seeded(a,'lawsuit|xinghe|1'),Random.seeded(a,'lawsuit|xinghe|1'),'同存档同 key 必须稳定');
assert.equal(a.rng.calls,0,'稳定型随机不应推进种子（否则预览与执行会不一致）');

// 2. 推进型随机必须真的推进，且落在 0-99。
const before=a.rng.seed,first=Random.roll(a);
assert(first>=0&&first<100,'roll 必须落在 0-99');
assert.notEqual(a.rng.seed,before,'推进型随机必须改变种子');
const seq=[];for(let i=0;i<5;i++)seq.push(Random.roll(a));
assert(new Set(seq).size>1,'连续取值应当变化');

// 3. 关键回归：取值不能是月份的线性函数（旧公式 (月份×37)%100 的步长恒定）。
const steps=[];
for(let m=1;m<=6;m++){a.months=m;steps.push(Random.seeded(a,'tender|'+m))}
// 旧实现 (月份×37)%100 的步长恒定，等于给玩家一张查表；新实现不得出现全程等差。
const diffs=steps.slice(1).map(function(v,i){return (v-steps[i]+100)%100});
const constantStep=diffs.every(function(d){return d===diffs[0]});
assert(!constantStep,'随机取值不得随月份等差变化（否则可查表推算）');

// 4. 不同存档不同序列（种子来自公司名/CEO 指纹）。
const b=save('乙',1);
assert.notEqual(Random.seeded(a,'tender|1'),Random.seeded(b,'tender|1'),'不同存档应有不同随机序列');

// 5. 全新开局可复现：相同指纹的存档必须得到相同序列，测试与实机一致。
const a2=save('甲',1);
assert.equal(Random.seeded(a2,'tender|1'),Random.seeded(save('甲',1),'tender|1'),'相同指纹的全新存档必须可复现');

// 6. 旧存档补种子后仍可用，且不抛错。
const legacy={year:1995,months:132,cash:1};
assert(Number.isFinite(Random.seeded(legacy,'tender|1')),'旧存档应自动补种子');
assert(Number.isFinite(legacy.rng.seed),'旧存档补种子后应写回 state');

// 7. 理财产品：创投不得回到"按月份循环的固定收益表"，且必须是真有亏损月的风险资产。
require('./estate.js');require('./operations.js');require('./company.js');
function financeState(company){
  const s=save(company,1);
  s.cash=5000000;
  s.estate={lots:[]};s.operations={inventory:{chip:0,display:0,media:0},products:[],orders:[]};s.market={agencies:[]};s.talent={employees:[]};
  CompanyGame.ensure(s);
  return s;
}
const venture=financeState('丙');
assert(CompanyGame.investWealth(venture,'venture',50000).ok,'创投申购失败，测试前置条件不成立');
const holding=venture.companyFinance.wealthHoldings[0];
const gains=[];
for(let m=1;m<=480;m++){
  venture.months=m;
  const before=holding.accrued;
  CompanyGame.settleWealth(venture);
  gains.push((holding.accrued-before)/50000);
}
assert(gains.slice(0,4).join(',')!==gains.slice(4,8).join(','),'创投收益不得回到 4 个月固定循环（旧实现可按月份查表）');
assert(gains.some(function(x){return x<0}),'创投必须存在真实亏损月份，否则"高风险"标签是假的');
assert(Math.min.apply(null,gains)>=-.041&&Math.max.apply(null,gains)<=.051,'创投月收益必须落在承诺的 -4%—5% 区间内，实际 '+Math.min.apply(null,gains).toFixed(4)+'—'+Math.max.apply(null,gains).toFixed(4));
const ventureMean=gains.reduce(function(n,x){return n+x},0)/gains.length;
assert(ventureMean>.003&&ventureMean<.012,'创投月均收益应落在 0.3%—1.2%（旧实现 3.05%/月≈年化 36.6% 是无风险印钞机），实际 '+(ventureMean*100).toFixed(2)+'%/月');

// 8. 股价：不得回到 7 个月固定周期（低买高卖变按日历捡钱）。
const stockState=financeState('丁');
stockState.year=2005;stockState.month=1;
assert(CompanyGame.stockStatus(stockState).available.length>0,'2005 年应有可交易股票，测试前置条件不成立');
const stockRates=[];
for(let m=1;m<=48;m++){
  stockState.months=m;
  const before=CompanyGame.stockStatus(stockState).available.map(function(s){return s.price});
  CompanyGame.settleMonth(stockState);
  const after=CompanyGame.stockStatus(stockState).available.map(function(s){return s.price});
  stockRates.push(before.length?after[0]/before[0]-1:0);
}
const stockCycle=stockRates.slice(0,7).map(function(x){return x.toFixed(4)}).join(',');
assert(stockRates.slice(7,14).map(function(x){return x.toFixed(4)}).join(',')!==stockCycle,'股价涨跌不得回到 7 个月固定周期');
assert(stockRates.some(function(x){return x>0})&&stockRates.some(function(x){return x<0}),'股价应有涨有跌');

console.log('RANDOM PASS · seeded idempotent / roll advances / month-index not derivable / per-save sequence / reproducible fresh start / legacy save seeding / venture risk real / stock not calendar-predictable');

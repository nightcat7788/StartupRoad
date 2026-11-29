const assert=require('node:assert/strict');
global.window=global;
require('./history.js');
require('./operations.js');
require('./market.js');

assert(HistoryGame.products.length>=60);
assert.equal(HistoryGame.currentTechnology(1984).year,1984);
assert.equal(HistoryGame.currentTechnology(1994).title,'中国全功能接入互联网');
assert.equal(HistoryGame.currentTechnology(2009).title,'中国进入 3G 商用期');
assert.equal(HistoryGame.currentTechnology(2013).title,'中国进入 4G 商用期');
assert.equal(HistoryGame.currentTechnology(2019).title,'中国进入 5G 商用期');
assert.equal(HistoryGame.currentTechnology(2026).year,2026);
assert(!HistoryGame.isAvailable(HistoryGame.product('genai'),2021));
assert(HistoryGame.isAvailable(HistoryGame.product('genai'),2022));
assert(!HistoryGame.isAvailable(HistoryGame.product('aipc'),2023));
assert(HistoryGame.isAvailable(HistoryGame.product('aipc'),2024));
assert(!HistoryGame.isAvailable(HistoryGame.product('agentos'),2024));
assert(HistoryGame.isAvailable(HistoryGame.product('agentos'),2025));
assert(!HistoryGame.availableProducts(1984).some(function(x){return /3G|4G|5G|AI|智能手机|互联网/.test(x.name)}));
assert(HistoryGame.researchOptions(2026).every(function(x){return HistoryGame.isAvailable(x,2026)}));
assert.equal(Object.keys(HistoryGame.marketOffers()).length,HistoryGame.products.length+7);
const agencyOffers=HistoryGame.marketOffers();
const catalogAdditions={1990:['dtp','ups'],1997:['dvd','mail'],1999:['usb','pda'],2004:['blog','dcamera'],2006:['gps','videoconf'],2011:['mobiledev'],2012:['tvbox']};
assert.equal(Object.keys(agencyOffers).length,92,'代理库应包含 85 款通用产品和 7 款进口产品');
for(const [year,ids] of Object.entries(catalogAdditions))for(const id of ids){
  assert(agencyOffers[id],id+' 应加入代理目录');
  assert(MarketGame.availableOffers({year:Number(year)}).some(entry=>entry.id===id),id+' 应在 '+year+' 年补入代理目录');
}
for(const [id,offer] of Object.entries(agencyOffers)){
  assert(typeof offer.desc==='string'&&offer.desc.length>=8,id+' 必须有面向玩家的产品简介');
  assert(Number.isInteger(offer.from)&&offer.from>=1984,id+' 必须有有效的代理开放年份');
  assert(offer.to==null||(Number.isInteger(offer.to)&&offer.to>offer.from),id+' 退市年份必须晚于开放年份');
  for(let year=1984;year<=2026;year++){
    const listed=MarketGame.availableOffers({year}).some(entry=>entry.id===id);
    assert.equal(listed,HistoryGame.isAvailable(offer,year),id+' 在 '+year+' 年的代理可用性必须服从历史时间线');
  }
}
assert(MarketGame.availableOffers({year:1984}).some(function(x){return x.id==='importedAudio'}));
assert(MarketGame.availableOffers({year:1984}).some(function(x){return x.id==='sonyWalkman'}));
assert(MarketGame.availableOffers({year:1984}).some(function(x){return x.id==='ibmPcAt'}));
assert(!MarketGame.availableOffers({year:1984}).some(function(x){return x.id==='windows95'}));
assert(MarketGame.availableOffers({year:1992}).some(function(x){return x.id==='ibmThinkPad'}));
assert(MarketGame.availableOffers({year:1994}).some(function(x){return x.id==='sonyPlayStation'}));
assert(MarketGame.availableOffers({year:1995}).some(function(x){return x.id==='windows95'}));
assert(MarketGame.availableOffers({year:1996}).some(function(x){return x.id==='sonyWalkman'}));
assert(!MarketGame.availableOffers({year:2005}).some(function(x){return x.id==='ibmThinkPad'}));
assert(MarketGame.availableOffers({year:2007}).some(function(x){return x.id==='appleIphone'}));
assert(!MarketGame.availableOffers({year:2000}).some(function(x){return x.id==='sonyWalkman'}),'Walkman 应在 2000 年停止新签与供货');
assert(HistoryGame.npcProduct(1984,'beichen',0).name.startsWith('北辰'));
assert(HistoryGame.npcProduct(1984,'huaxin',0).name.startsWith('华新'));

const state={year:2024,month:1,months:480,cash:1000000,ability:70};
OperationsGame.ensure(state);
const preview=OperationsGame.productStartPreview(state,'启示 AI 电脑','hardware',{route:'performance',audience:'professional',platform:'desktop',archetypeId:'aipc'});
assert(preview.ok);
assert.equal(preview.typeName,'AI PC 整机');
assert(OperationsGame.startProduct(state,'启示 AI 电脑','hardware',{route:'performance',audience:'professional',platform:'desktop',archetypeId:'aipc'}).ok);
assert.equal(state.operations.project.archetypeId,'aipc');
assert.equal(state.operations.project.archetypeName,'AI PC 整机');
assert(!OperationsGame.productStartPreview({year:2021,month:1,months:444,cash:1000000,ability:70},'生成式 AI 应用','software',{route:'balanced',audience:'business',platform:'cloud',archetypeId:'genai'}).ok);

console.log('HISTORY PASS · 1984-2026 technology gates / market catalog / player self-research archetypes');

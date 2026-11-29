const assert=require('node:assert/strict');
global.window=global;
for(const name of ['rng','cash','history','progression','report','estate','operations','market','company','talent','system'])require('./'+name+'.js');

function fresh(debt=50,overrides={}){
  const product=Object.assign({id:'S',name:'长期运营软件',type:'software',status:'active',score:70,review:{total:28},
    techDebt:debt,refactorCount:0,debtIncidentSeen:false,defects:8,marketFit:100,price:1100,inventory:1000,
    sold:0,revenue:0,invested:100000,salesHistory:[],lifecycleHistory:[],released:'1999年1月',releasedYear:1999,
    releasedMonth:0,generation:1,conceptDemand:1,launchDemand:100,launchDemandMonths:0},overrides);
  const s={version:2,company:'技术债测试',ceoName:'x',year:2000,month:1,months:198,cash:2000000,rep:50,staff:0,ability:70,
    current:null,history:[],messages:1,operations:{products:[product]},market:{}};
  for(const g of [EstateGame,OperationsGame,MarketGame,CompanyGame,TalentGame,ReportGame,ProgressionGame,SystemGame])g.ensure(s);
  return s;
}

// 旧档只初始化一次，重构后的值不得在读档时重置。
{
  const s=fresh(0);const p=s.operations.products[0];delete p.techDebt;p.defects=6;
  OperationsGame.ensure(s);assert.equal(p.techDebt,30,'旧档按遗留缺陷初始化');
  p.techDebt=12;OperationsGame.ensure(s);assert.equal(p.techDebt,12,'后续读取不得覆盖维护成果');
}

// 阈值与赛道隔离：40 只提示；70/85 才降需求。
{
  const s=fresh(),p=s.operations.products[0];
  for(const [debt,factor] of [[0,1],[39,1],[40,1],[69,1],[70,.95],[84,.95],[85,.85],[100,.85]]){
    p.techDebt=debt;const attribution=MarketGame.demandAttribution(s,p);
    assert.equal(attribution.techDebt,factor,'技术债 '+debt+' 的需求系数');
  }
  p.type='hardware-pc';assert.equal(MarketGame.techDebtDemandFactor(p),1,'硬件不走软件技术债系数');
}

// 月结增长与预警幂等；停产、退市不再增长。
{
  const s=fresh(69),p=s.operations.products[0];
  let notices=OperationsGame.settleMonth(s);assert.equal(p.techDebt,70);assert(notices.some(x=>x.includes('技术债预警')));
  notices=OperationsGame.settleMonth(s);assert.equal(p.techDebt,71);assert.equal(notices.filter(x=>x.includes('技术债预警')).length,0,'同一轮高债务不得重复预警');
  for(const status of ['obsolete','retired']){const other=fresh(90,{status});const value=other.operations.products[0].techDebt;OperationsGame.settleMonth(other);assert.equal(other.operations.products[0].techDebt,value,status+' 不增长');}
}

// 版本维护进入任务队列，完成时才降债并保留原收益。
{
  const s=fresh(40),p=s.operations.products[0],cash=s.cash,q=OperationsGame.maintainProductPreview(s,'S');
  assert(q.ok&&q.techDebtAfter===28);assert(OperationsGame.maintainProduct(s,'S').ok);
  assert.equal(s.cash,cash-q.cost);assert.equal(p.techDebt,40,'排期时不提前降债');
  assert(!OperationsGame.maintainProduct(s,'S').ok,'同一产品已有任务时不得重复扣款');
  MarketGame.settleMonth(s);
  assert.equal(p.techDebt,28);assert.equal(p.maintenanceCount,1);assert.equal(p.maintenanceDemandBoost,.08);assert.equal(p.lifecycleBonusMonths,12);
}

// 重构工期、现金、效果、幂等与后续涨价。
{
  const s=fresh(70),p=s.operations.products[0],snapshot=JSON.stringify(s),q=OperationsGame.refactorProductPreview(s,'S');
  assert(q.ok&&q.months===2&&q.techDebtAfter===25&&q.defectsAfter===5&&q.fitAfter===104);
  assert.equal(JSON.stringify(s),snapshot,'重构预览必须纯读');
  const cash=s.cash;assert(OperationsGame.refactorProduct(s,'S').ok);assert.equal(s.cash,cash-q.cost);
  assert(!OperationsGame.refactorProduct(s,'S').ok,'重复启动不得再次扣款');assert.equal(s.cash,cash-q.cost);
  MarketGame.settleMonth(s);assert.equal(p.techDebt,70,'首月不得提前生效');
  MarketGame.settleMonth(s);assert.equal(p.techDebt,25);assert.equal(p.defects,5);assert.equal(p.marketFit,104);assert.equal(p.refactorCount,1);
  p.techDebt=70;assert(OperationsGame.refactorProductPreview(s,'S').cost>q.cost,'后续重构费用递增');
  assert.equal(s.market.maintenanceJobs.length,0,'已完成任务必须出队');
}

// 禁用边界与实际渠道销量。
{
  assert(!OperationsGame.refactorProductPreview(fresh(39),'S').ok,'低于 40 不需重构');
  assert(!OperationsGame.refactorProductPreview(fresh(70,{type:'hardware-pc'}),'S').ok,'硬件不能使用软件重构');
  assert(!OperationsGame.refactorProductPreview(fresh(70,{status:'retired'}),'S').ok,'退市不能重构');
  const busy=fresh(70);busy.operations.project={id:'RD',status:'developing'};assert(!OperationsGame.refactorProductPreview(busy,'S').ok,'研发忙不能重构');
  const poor=fresh(70);poor.cash=0;assert(!OperationsGame.refactorProductPreview(poor,'S').ok,'现金不足不能重构');
  const low=fresh(0),high=fresh(85),lowQty=MarketGame.channelSaleQuote(low,low.operations.products[0],100,1).qty,highQty=MarketGame.channelSaleQuote(high,high.operations.products[0],100,1).qty;
  assert(lowQty>0&&highQty<lowQty,'严重技术债必须降低实际渠道销量');
}

console.log('TECH DEBT PASS · legacy migration / thresholds / monthly warning / maintenance queue / refactor cost and idempotency / actual sales');

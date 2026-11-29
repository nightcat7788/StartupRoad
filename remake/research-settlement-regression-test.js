const assert=require('node:assert/strict');
global.window=global;
for(const name of ['rng','cash','history','progression','report','estate','operations','market','company','talent','system'])require('./'+name+'.js');

function stateWith(product){
  const s={version:2,company:'研发结算回归',ceoName:'x',year:2005,month:1,months:252,cash:2000000,rep:50,staff:0,ability:70,
    current:null,history:[],messages:1,operations:{products:[product]},market:{}};
  for(const g of [EstateGame,OperationsGame,MarketGame,CompanyGame,TalentGame,ReportGame,ProgressionGame,SystemGame])g.ensure(s);
  return s;
}
function software(overrides={}){
  return Object.assign({id:'S',name:'持续运营软件',type:'software',theme:'documents',themeName:'文档处理',status:'active',score:70,review:{total:28},techDebt:0,
    defects:0,marketFit:100,price:1100,inventory:500,sold:0,revenue:0,invested:100000,salesHistory:[],lifecycleHistory:[],
    released:'2004年1月',releasedYear:2004,generation:1,conceptDemand:1,launchDemand:100,launchDemandMonths:0},overrides);
}

// 授权抽成只认当前月新增收入，不认历史累计收入。
{
  const s=stateWith(software({revenue:100000,salesHistory:[{date:'2005年1月',qty:20,revenue:20000}],
    licenseInbound:{rate:.05,signedMonth:0}}));
  assert.equal(OperationsGame.licenseRoyaltyQuote(s),1000,'当前月 20000 × 5% 应为 1000，不能按累计 100000 收费');
  s.month=2;s.months++;s.operations.products[0].salesHistory=[];
  assert.equal(OperationsGame.licenseRoyaltyQuote(s),0,'无新增收入的月份不得抽成');
}

// 追加测试费用与研发立项使用同一年代指数。
{
  const s=stateWith(software({status:'ready'}));s.operations.project=s.operations.products[0];
  const q=OperationsGame.testPreview(s);
  assert(q.ok&&q.cost===OperationsGame.eraAmount(6000,s.year)&&q.cost>6000,'2005 年测试费用不得停留在 1984 固定价：'+JSON.stringify(q));
}

// 时代退市必须在销售结算之后判断，不能抢在仍有库存与销量的产品前面。
{
  const s=stateWith(software({status:'obsolete',obsoleteSince:240,zeroSalesMonths:5}));
  const p=s.operations.products[0];
  OperationsGame.settleMonth(s);MarketGame.settleMonth(s);
  assert.notEqual(p.status,'retired','尚有库存和实际销售机会的产品不得提前时代退市');
  assert(p.salesHistory.length>0,'持续有需求的产品应完成当月销售记录');
}

// 对照：真正连续六个月零销量且没有库存的产品仍可正常退市。
{
  const s=stateWith(software({status:'obsolete',obsoleteSince:240,zeroSalesMonths:5,inventory:0}));
  const p=s.operations.products[0];
  OperationsGame.settleMonth(s);MarketGame.settleMonth(s);
  assert.equal(p.status,'retired');assert.equal(p.retireReason,'era');
}

console.log('RESEARCH SETTLEMENT REGRESSION PASS · monthly royalty / post-sales era retirement / true zero-sales control');

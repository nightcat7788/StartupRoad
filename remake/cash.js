(function(root){
  'use strict';
  function ensure(state){
    if(!state.cashbook)state.cashbook={opening:state.cash,balance:state.cash,pending:[]};
    var b=state.cashbook;
    if(!Number.isFinite(b.opening)||!Number.isFinite(b.balance)||!Array.isArray(b.pending)||b.pending.some(function(t){return !t||!Number.isFinite(t.amount)||typeof t.category!=='string'||typeof t.date!=='string'}))throw Error('现金流水存档无效');
    return b;
  }
  function reconcile(state){
    var b=ensure(state),delta=state.cash-b.balance;
    if(delta)b.pending.push({date:state.year+'年'+state.month+'月',amount:delta,category:'未分类变动'});
    b.balance=state.cash;
    return b;
  }
  function change(state,amount,category){
    if(!Number.isFinite(amount)||!Number.isFinite(state.cash)||!Number.isFinite(state.cash+amount))throw Error('收付款金额无效');
    // 2026-11-30 修复审查 P2：类别必须在写入时就校验——否则无类别的流水会进存档，读档时 ensure() 才抛「现金流水存档无效」，
    // 错误现场（哪个调用点漏传）已经丢失。这里直接拒绝，把错误定位在调用点。
    if(typeof category!=='string'||!category)throw Error('Cash.change 缺少流水类别（amount='+amount+'）');
    var b=reconcile(state);
    if(amount){state.cash+=amount;b.balance=state.cash;b.pending.push({date:state.year+'年'+state.month+'月',amount:amount,category:category})}
    return state.cash;
  }
  function close(state){
    var b=reconcile(state),rows=b.pending,summary={opening:b.opening,closing:state.cash,income:0,expense:0,inflow:Object.create(null),outflow:Object.create(null),transactions:rows};
    rows.forEach(function(t){var group=t.amount>0?summary.inflow:summary.outflow,key=t.amount>0?'income':'expense',amount=Math.abs(t.amount);group[t.category]=(group[t.category]||0)+amount;summary[key]+=amount});
    summary.net=summary.income-summary.expense;b.opening=state.cash;b.pending=[];
    // 经营口径（2026-11-30 修复审查 P1-A2）：summary.income 是「全部现金流入」，含贷款/融资/卖楼/押金退回等。
    // 把它当「营业收入」用会出错——零经营收入只靠借款就能把年度目标刷到 90%。
    // 这里同时给出经营口径，供年度目标 / 年报 / 高新返还 / 股权池使用；income 保持原义不动（账必平的等式靠它）。
    summary.operatingIncome=operatingIncomeOf(summary.inflow);
    summary.operatingNet=summary.operatingIncome-summary.expense;
    return summary;
  }
  // 非经营流入：融资、资产/股权处置、本金返还、资本操作、系统奖励、营业外。
  // 用「黑名单」而非白名单：非经营流入是有限可枚举的，而未来新增的经营性收入不应被漏算。
  // 口径依据 2026-11-30 对全仓 128 个 Cash 类别的逐一归类；新增非经营流入类别时必须登记到这里。
  var NON_OPERATING_INFLOW={
    // 融资
    '银行放款':1,'上市融资':1,'私有化':1,
    // 资产 / 股权处置与退出（收回的是投资本金与利得）
    '地产出售':1,'企业出售':1,'股权退出':1,'海外退出':1,'敌意收购对价':1,
    // 本金返还（押金 / 存单 / 预付款退回，当初流出时也不计费用）
    '办公退款':1,'办公预付退款':1,'租赁退还':1,'代理退还':1,'存单取回':1,'理财赎回':1,
    // 资本操作净额
    '上市公司资本操作':1,'证券卖出':1,'证券买入':1,
    // 系统奖励（玩法激励，非经营所得）
    '成就奖励':1,'阶段目标奖励':1,'年度目标达成奖励':1,'经营节余':1,
    // 营业外 / 财务性收益
    '证券分红':1,'高新税收优惠':1
  };
  function operatingIncomeOf(inflow){
    var total=0;
    if(!inflow)return 0;
    Object.keys(inflow).forEach(function(k){if(!NON_OPERATING_INFLOW[k])total+=Number(inflow[k])||0});
    return total;
  }
  // 从单条账本行取经营口径（纯读）。三档回退，保证任何年代的存档与测试夹具都得到合理值：
  //   ① 新行自带 operatingIncome / operatingNet 字段 → 直接用
  //   ② 旧行有 inflow 分类 → 按非经营清单现算
  //   ③ 行里没有分类信息（极老档 / 简化夹具）→ 回退到该行原本的 income / net
  //      （缺分类时按 0 算会比旧口径更错：真实经营收入被当成没有）
  function rowOperating(row){
    if(!row)return {income:0,net:0};
    if(Number.isFinite(row.operatingIncome)&&Number.isFinite(row.operatingNet))return {income:row.operatingIncome,net:row.operatingNet};
    if(row.inflow&&typeof row.inflow==='object'){
      var opInc=operatingIncomeOf(row.inflow);
      return {income:opInc,net:opInc-(Number(row.expense)||0)};
    }
    return {income:Number(row.income)||0,net:Number(row.net)||0};
  }
  // 任意状态的经营口径查询（纯读）：已入账月份 + 当月在途（cashbook.pending）。
  // monthRows: report.months；inflight: 是否把 cashbook.pending 的经营流入并入（年度目标 12 月结算前用）。
  function operatingIncome(state,opts){
    var rows=(state&&state.report&&state.report.months)||[],year=opts&&opts.year,inflight=!!(opts&&opts.inflight),total=0;
    rows.forEach(function(m){
      if(year!==undefined&&m.year!==year)return;
      // 新账本行自带 operatingIncome；旧行（本字段加入前）按 inflow 现算，保证旧档口径一致
      total+=Number.isFinite(m.operatingIncome)?m.operatingIncome:operatingIncomeOf(m.inflow);
    });
    if(inflight&&state.cashbook&&Array.isArray(state.cashbook.pending)){
      state.cashbook.pending.forEach(function(t){if(t.amount>0&&!NON_OPERATING_INFLOW[t.category])total+=t.amount});
    }
    return total;
  }
  root.GameCash={ensure:ensure,change:change,close:close,operatingIncome:operatingIncome,operatingIncomeOf:operatingIncomeOf,rowOperating:rowOperating,NON_OPERATING_INFLOW:NON_OPERATING_INFLOW};
  if(typeof module==='object'&&module.exports)module.exports=root.GameCash;
})(typeof window==='object'?window:globalThis);

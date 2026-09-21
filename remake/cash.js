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
    var b=reconcile(state);
    if(amount){state.cash+=amount;b.balance=state.cash;b.pending.push({date:state.year+'年'+state.month+'月',amount:amount,category:category})}
    return state.cash;
  }
  function close(state){
    var b=reconcile(state),rows=b.pending,summary={opening:b.opening,closing:state.cash,income:0,expense:0,inflow:Object.create(null),outflow:Object.create(null),transactions:rows};
    rows.forEach(function(t){var group=t.amount>0?summary.inflow:summary.outflow,key=t.amount>0?'income':'expense',amount=Math.abs(t.amount);group[t.category]=(group[t.category]||0)+amount;summary[key]+=amount});
    summary.net=summary.income-summary.expense;b.opening=state.cash;b.pending=[];
    return summary;
  }
  root.GameCash={ensure:ensure,change:change,close:close};
  if(typeof module==='object'&&module.exports)module.exports=root.GameCash;
})(typeof window==='object'?window:globalThis);

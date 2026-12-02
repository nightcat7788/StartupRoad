// 音效引擎单测：只验证"纯逻辑 + 降级安全"，不验证听感（听感必须真机人工判断）。
// 三条必须守住的性质：
//   1) 偏好存独立 localStorage key，绝不进 state（存档结构与体积断言不该被音频污染）；
//   2) 无 AudioContext 的环境（Node / headless / 隐私模式）全部静默返回 false，绝不抛错；
//   3) 音量/开关的边界被钳制，脏数据不会让 masterGain 爆音。
const assert=require('assert');

function makeWindow(store){
  return {
    localStorage:{
      getItem:function(k){return Object.prototype.hasOwnProperty.call(store,k)?store[k]:null},
      setItem:function(k,v){store[k]=String(v)},
      removeItem:function(k){delete store[k]}
    },
    addEventListener:function(){},
    removeEventListener:function(){}
  };
}
function load(store){
  // audio.js 在加载时就读偏好，所以必须先装好 window 再 require；用独立 cache key 保证每次都是新实例。
  const path=require('path').resolve(__dirname,'audio.js');
  delete require.cache[path];
  global.window=makeWindow(store||{});
  const mod=require('./audio.js');
  return mod;
}

// 1) 默认状态：默认开、默认 45%、未解锁、无 AudioContext 时 supported=false
let sfx=load({});
let st=sfx.status();
assert.equal(st.on,true,'#1 默认应开启音效');
assert.equal(st.volume,45,'#2 默认音量应为 45%');
assert.equal(st.unlocked,false,'#3 未发生用户手势前不应解锁');
assert.equal(st.supported,false,'#4 Node 环境没有 AudioContext，应判定为不支持');
assert.equal(sfx.play('click'),false,'#5 不支持时播放必须静默失败而不是抛错');
assert.equal(sfx.play('不存在的音效'),false,'#6 未知音效名必须静默失败');

// 2) 偏好持久化：开关与音量写入独立 key，且不产生任何 state 字段
const store={};
sfx=load(store);
assert.equal(sfx.setEnabled(false),false,'#7 关闭音效应返回 false');
assert.equal(sfx.status().on,false,'#8 关闭后状态应为关');
assert.ok(store['zgc_remake_audio_v1'],'#9 偏好应写入独立 localStorage key');
assert.equal(JSON.parse(store['zgc_remake_audio_v1']).on,false,'#10 关闭状态应被持久化');
assert.equal(sfx.play('monthUp'),false,'#11 关闭后播放必须静默失败');
assert.equal(sfx.setEnabled(true),true,'#12 重新开启应返回 true');

// 3) 音量边界钳制：负数 / 超界 / 非数字 / 脏字符串都不能把增益顶爆
assert.equal(sfx.setVolume(200),100,'#13 音量上限应钳到 100');
assert.equal(sfx.setVolume(-50),0,'#14 音量下限应钳到 0');
assert.equal(sfx.setVolume('abc'),45,'#15 非数字音量应回落默认值');
assert.equal(sfx.setVolume(63.6),64,'#16 音量应取整');

// 4) 重新加载后偏好被记住（换存档不丢音量设置）
sfx=load(store);
assert.equal(sfx.status().on,true,'#17 重新加载应记住开关状态');
assert.equal(sfx.status().volume,64,'#18 重新加载应记住音量');

// 5) 脏存档：localStorage 里是坏 JSON 时不能崩，回落到默认
sfx=load({'zgc_remake_audio_v1':'{坏数据'});
assert.equal(sfx.status().on,true,'#19 坏数据应回落默认开启');
assert.equal(sfx.status().volume,45,'#20 坏数据应回落默认音量');

// 6) 音效表必须覆盖全部接入点（漏一个就会静默无声，.Node 单测抓不到）
const needed=['click','tap','monthUp','monthFlat','monthDown','achieve','release','hire','fail','alert','success','cashIn','cashOut','build'];
const voices=sfx.voices();
needed.forEach(function(n){assert.ok(voices.indexOf(n)>=0,'#21 缺少接入点音效：'+n)});

// 7) reset 回到出厂设置
sfx=load(store);
sfx.setVolume(80);sfx.setEnabled(false);
const r=sfx.reset();
assert.equal(r.on,true,'#22 reset 应恢复默认开启');
assert.equal(r.volume,45,'#23 reset 应恢复默认音量');

console.log('AUDIO TEST PASS · 23 项（默认态 / 持久化 / 边界钳制 / 脏数据 / 降级静默 / 音效表完整性）');

// 8) V2 五幕氛围 BGM + 新增换幕/名人堂音效
{
  const store2={};
  const sfx2=load(store2);
  assert.equal(sfx2.status().bgmOn,false,'#24 BGM 默认关闭');
  assert.equal(sfx2.status().bgmVolume,30,'#25 BGM 默认音量 30%');
  assert.equal(sfx2.setBgmEnabled(true),true,'#26 开启 BGM 应返回 true');
  assert.equal(sfx2.setBgmVolume(180),100,'#27 BGM 音量上限钳到 100');
  assert.equal(sfx2.setBgmVolume(-10),0,'#28 BGM 音量下限钳到 0');
  assert.equal(sfx2.setBgmVolume(42),42,'#29 BGM 音量正常设置');
  assert.equal(sfx2.setEraAct(4),4,'#30 时代幕数可切换到 4');
  assert.equal(sfx2.setEraAct(99),4,'#31 非法幕数被忽略');
  const reloaded=load(store2);
  assert.equal(reloaded.status().bgmOn,true,'#32 BGM 开关跨刷新持久化');
  assert.equal(reloaded.status().bgmVolume,42,'#33 BGM 音量跨刷新持久化');
  const v2=reloaded.voices();
  assert.ok(v2.includes('actChange')&&v2.includes('hallOfFame'),'#34 应包含换幕与名人堂音效');
  const rr=reloaded.reset();
  assert.equal(rr.bgmOn,false,'#35 reset 恢复 BGM 默认关闭');
  assert.equal(rr.bgmVolume,30,'#36 reset 恢复 BGM 默认音量 30%');
}
console.log('AUDIO V2 PASS · 五幕氛围 BGM 状态/持久化/钳制 + 换幕/名人堂音效');

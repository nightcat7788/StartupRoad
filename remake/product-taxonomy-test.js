const assert=require('node:assert/strict');
global.window=global;
require('./progression.js');
require('./history.js');
require('./report.js');
require('./estate.js');
require('./talent.js');
require('./company.js');
require('./operations.js');

const state={year:1984,month:1,months:0,cash:10000000,ability:80};
OperationsGame.ensure(state);
const groups=OperationsGame.productLineGroups(state);
assert.deepEqual(groups.map(x=>x.name),['软件','硬件','游戏','游戏机'],'玩家只看到四条产品线');
assert.deepEqual(groups.flatMap(x=>x.types.map(t=>t.id)),['software','hardware-pc','game-pc','game-gameconsole','hardware-game'],'内部五轨保持兼容');
assert.equal(OperationsGame.productLineOf('game'),'game','旧 game 键归入游戏线');
assert.equal(OperationsGame.productLineOf('hardware'),'hardware','旧 hardware 键归入硬件线');
assert.equal(OperationsGame.productLineOf('hardware-game'),'console','游戏硬件归入游戏机线');

assert.equal(OperationsGame.themeUnlocked(state,'hardware-pc','hanzi').ok,false,'汉卡不能晚于史实出现');
state.year=1985;assert.equal(OperationsGame.themeUnlocked(state,'hardware-pc','hanzi').ok,true,'1985 年可研发汉卡');
state.year=2002;assert.equal(OperationsGame.themeUnlocked(state,'hardware-pc','hanzi').ok,false,'汉卡到期后停止新立项');
state.year=1984;assert.equal(OperationsGame.themeUnlocked(state,'software','expert').ok,false,'专家智能有年代门');
state.year=1986;assert.equal(OperationsGame.themeUnlocked(state,'software','expert').ok,true,'专家智能到期开放');
state.year=1984;assert.equal(OperationsGame.themeUnlocked(state,'game-pc','actionrpg').ok,false,'动作 RPG 按年代开放');
state.year=1994;assert.equal(OperationsGame.themeUnlocked(state,'game-pc','actionrpg').ok,true,'1994 年开放动作 RPG');

state.year=1984;
const contents=OperationsGame.availableGameContents(state,'game-pc');
assert.equal(contents.length,12,'游戏内容题材库完整');
assert.equal(contents.filter(x=>x.unlocked).length,6,'开局只显示六个早期内容题材');
assert.equal(OperationsGame.availableGameContents(state,'software').length,0,'非游戏线不显示内容题材');

const base={theme:'strategy',route:'balanced',audience:'business',platform:'desktop'};
const fantasy=OperationsGame.conceptPreview('game-pc',{...base,content:'fantasy'},1984,state);
const business=OperationsGame.conceptPreview('game-pc',{...base,content:'business'},1984,state);
assert.equal(fantasy.contentName,'奇幻幻想');
assert.equal(business.contentName,'商业经营');
assert.equal(business.score-fantasy.score,7,'内容题材必须真实改变组合契合');
assert(business.demandMultiplier>fantasy.demandMultiplier,'内容题材通过契合影响需求');
const hardware=OperationsGame.conceptPreview('hardware-pc',{...base,theme:'storage',content:'fantasy'},1984,state);
assert.equal(hardware.content,'','硬件不会误存游戏内容');
assert.equal(hardware.productLine,'hardware');
assert.equal(hardware.themeName,'存储设备');

const started=OperationsGame.startProduct(state,'奇幻经营测试','game-pc',{...base,content:'fantasy'});
assert(started.ok,started.message);
assert.equal(state.operations.project.content,'fantasy','在研项目写入内容键');
assert.equal(state.operations.project.contentName,'奇幻幻想','在研项目写入内容名');
state.operations.project.status='ready';
const released=OperationsGame.release(state,'quiet');
assert(released.ok,released.message);
assert.equal(released.product.content,'fantasy','发布产品保留内容键');
assert.equal(released.product.contentName,'奇幻幻想','发布产品保留内容名');

const legacy={year:1984,month:1,months:0,cash:100000,operations:{products:[{id:'OLD',name:'旧游戏',type:'game',theme:'strategy',status:'active'}]}};
OperationsGame.ensure(legacy);
assert.equal(legacy.operations.products[0].type,'game-pc','旧档继续迁移既有类型');
assert.equal(legacy.operations.products[0].content,undefined,'旧档不伪造历史内容选择');

console.log('PRODUCT TAXONOMY PASS · 四线分组 / 五轨兼容 / 品类年代 / 游戏类型内容平台 / 立项发布与旧档');

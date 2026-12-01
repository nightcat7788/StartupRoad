// 共享 CDP 客户端（2026-11-30，审查 P0 修复）
//
// 为什么存在：此前 18 个浏览器测试/工具各自内联一份 25 行的 CDP 客户端，全都有同一个漏洞——
// `send()` 把 Promise 放进 pending 等响应；Chrome 一旦崩溃/被杀/机器休眠，连接断开，没人拒绝这些
// Promise，Node 事件循环空了，进程以退出码 0 正常结束。结果是：该测试零断言执行却报 PASS，
// 后面的 `&&` 链照跑，release:gate 全绿。
//
// 这个模块保证：
//   1. 连接关闭 → 所有挂起请求立即 reject；之后再 send 也直接 reject（不会静默挂死）。
//   2. 测试结束前必须显式调用 done(PASS_MESSAGE)：没走到就置 exitCode=1。
//      这样「中途断线」再也无法伪装成「全部通过」。
//
// 用法：
//   const {connect, done} = require('./cdp-client.cjs');
//   const c = await connect(target.webSocketDebuggerUrl);   // 已 await open + Runtime.enable
//   ... 断言 ...
//   await done(c, 'MY TEST PASS · ...');                      // 打印并把 exitCode 置 0
//   catch 分支里不调用 done → exitCode 保持 1（或在 finally 前 fail()）
const CLOSED = 'Chrome 调试连接已关闭（Chrome 崩溃、被杀或机器休眠？）';

class CDP {
  constructor(url) {
    this.id = 0;
    this.pending = new Map();
    this.errors = [];           // Runtime.exceptionThrown + console.error
    this.closed = false;
    this.ws = new WebSocket(url);
    this.ws.onmessage = e => {
      const m = JSON.parse(e.data);
      if (m.id) {
        const p = this.pending.get(m.id);
        if (p) { this.pending.delete(m.id); m.error ? p.reject(Error(m.error.message)) : p.resolve(m.result); }
      } else if (m.method === 'Runtime.exceptionThrown') {
        this.errors.push(m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text);
      } else if (m.method === 'Runtime.consoleAPICalled' && m.params.type === 'error') {
        this.errors.push('console.error: ' + (m.params.args || []).map(a => a.value || a.description || '').join(' ').slice(0, 300));
      }
    };
    this.ws.onclose = () => this._abort();
    this.ws.onerror = () => { /* onerror 后必跟 onclose，由 onclose 统一处理 */ };
  }
  _abort() {
    this.closed = true;
    for (const {reject} of this.pending.values()) reject(Error(CLOSED));
    this.pending.clear();
  }
  open() { return new Promise((r, j) => { this.ws.onopen = r; this.ws.onerror = () => j(Error(CLOSED)); }); }
  send(method, params = {}) {
    if (this.closed || this.ws.readyState !== 1) return Promise.reject(Error(CLOSED));
    return new Promise((resolve, reject) => {
      const id = ++this.id;
      this.pending.set(id, {resolve, reject});
      this.ws.send(JSON.stringify({id, method, params}));
    });
  }
  async eval(expression) {
    const r = await this.send('Runtime.evaluate', {expression, returnByValue: true, awaitPromise: true, userGesture: true});
    if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
    return r.result.value;
  }
  // 函数形式（release-safety-test / package-remake-test 的用法）：evaluate(()=>…)
  // 注意它的返回值语义与 eval 一致，只是把函数转成字符串再调用。
  async evaluate(fn, ...args) {
    if (typeof fn !== 'function') return this.eval(fn);
    const r = await this.send('Runtime.evaluate', {expression: '(' + fn.toString() + ')(' + args.map(a => JSON.stringify(a)).join(',') + ')', returnByValue: true, awaitPromise: true, userGesture: true});
    if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
    return r.result.value;
  }
  async goto(url) {
    this.address = url;
    await this.send('Page.navigate', {url});
    for (let i = 0; i < 80; i++) { if (await this.evaluate(() => !!window.GameRemake)) return; await new Promise(r => setTimeout(r, 50)); }
    throw Error('Game did not load: ' + url);
  }
  url() { return this.address; }
  setViewport({width, height}) { return this.send('Emulation.setDeviceMetricsOverride', {width, height, deviceScaleFactor: 1, mobile: false}); }
}

// 建连：await open + Runtime.enable。连接失败直接抛，调用方 catch 后 exitCode=1。
// 首次建连即启用退出码守卫：测试没走到 done() → 进程退出时 exitCode=1（见下方 installExitGuard）。
async function connect(url) {
  const c = new CDP(url);
  await c.open();
  await c.send('Runtime.enable');
  installExitGuard();
  return c;
}

// 测试通过的唯一出口。没被调用 → 进程 exitCode=1。
let passed = false;
async function done(client, message) {
  if (client && client.closed) throw Error('测试结束前 Chrome 连接已断开：' + CLOSED);
  passed = true;
  console.log(message);
  return true;
}
function checkPassed() {
  if (!passed) {
    console.error('FAIL · 测试未走到 PASS 出口就结束了（Chrome 连接中断或断言链被跳过）');
    process.exitCode = 1;
  }
}
// 退出码检查只在「测试」里启用：首次调用 connect() 时注册（见上）。
// 只 import 工具函数（cleanupProfile）的巡检脚本不调 connect，不会被这个钩子误判为「没走到 PASS」——
// 2026-12-01 给 layout-pathology 加清理时就踩过：import 即注册 → 工具永远 EXIT=1。
let exitGuardInstalled = false;
function installExitGuard() {
  if (exitGuardInstalled) return;
  exitGuardInstalled = true;
  process.on('beforeExit', checkPassed);
}

// 清理 Chrome 临时 profile（2026-12-01，审查 P2）：16 个浏览器脚本此前从不删 profile，每跑一次全链泄留 13+ 个目录，
// 实测 %TEMP% 累计 8.7GB。Windows 上 Chrome 退出后文件仍可能被占用片刻，rmSync 会 EBUSY——必须带重试。
// 用法：在 finally 里 `cleanupProfile(profile)`；不抛错（清理失败只警告，不能让测试结果被污染）。
function cleanupProfile(dir) {
  if (!dir) return false;
  const fs = require('node:fs');
  for (let attempt = 0; attempt < 6; attempt++) {
    try { fs.rmSync(dir, {recursive: true, force: true}); return true; }
    catch (e) {
      if (!/EBUSY|EPERM|ENOTEMPTY/.test(e.code || '')) { console.error('WARN 清理 Chrome profile 失败：' + e.message); return false; }
      // 同步等待后重试：Chrome 进程退出需要一点时间
      const until = Date.now() + 150;
      while (Date.now() < until) { /* spin */ }
    }
  }
  console.error('WARN 清理 Chrome profile 多次重试仍失败：' + dir);
  return false;
}

module.exports = {CDP, connect, done, cleanupProfile, CLOSED};

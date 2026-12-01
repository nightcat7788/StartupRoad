// 存档编解码回归（2026-11-30 修复审查）：SaveCodec 此前 5 个导出零测试直接引用。
const assert = require('node:assert/strict'), fs = require('node:fs'), vm = require('node:vm');
const context = { window: {}, TextEncoder, TextDecoder };
vm.createContext(context);
vm.runInContext(fs.readFileSync(__dirname + '/save-codec.js', 'utf8'), context);
const SaveCodec = context.window.SaveCodec;

// ── 往返无损：中文 / emoji 代理对 / 控制字符 / 空对象 / 大对象 ──
{
  const cases = [
    {}, '', 'a', '中文存档', 'emoji 😀 代理对', '控制\u0000\u0001\u001f字符', '孤立代理 \ud83d',
    { version: 2, company: '启示科技', ceoName: '林远', cash: 0, nested: { deep: [1, 2, { x: null, y: true }] } },
    Array.from({ length: 5000 }, (_, i) => ({ id: i, name: '产品' + i, v: i * 1.5 })).slice(0, 2000),
  ];
  for (const c of cases) {
    const back = SaveCodec.deserialize(SaveCodec.serialize(c));
    assert.equal(JSON.stringify(back), JSON.stringify(c), '往返无损失败：' + JSON.stringify(c).slice(0, 40));
  }
  // 空数据
  assert.equal(SaveCodec.encodeBytes(new Uint8Array(0)), '');
  assert.equal(SaveCodec.decodeBytes('').length, 0);
}

// ── 内容校验：损坏的存档必须返回 null，而不是解出一个「合法但不同」的对象 ──
{
  const sample = { version: 2, company: '启示科技', year: 1997, month: 6, cash: 1234567, market: { share: 12.5, agencies: [{ id: 'calc', inventory: 187 }] } };
  const enc = SaveCodec.serialize(sample);
  assert.equal(typeof enc.zgcHash, 'string', '信封必须带 zgcHash');
  assert.equal(enc.zgcEncoding, SaveCodec.ENCODING);
  // 单字符变异 N 次：不得有任何一次解出与原文不同的对象
  let x = 7, silent = 0, rejected = 0;
  for (let i = 0; i < 1500; i++) {
    x = (x * 1103515245 + 12345) & 0x7fffffff; const pos = Math.floor(x / 0x7fffffff * enc.data.length);
    x = (x * 1103515245 + 12345) & 0x7fffffff; let nch = 32 + Math.floor(x / 0x7fffffff * 32700);
    if (nch === enc.data.charCodeAt(pos)) nch = nch === 32 ? 33 : nch - 1;
    const mutated = Object.assign({}, enc, { data: enc.data.slice(0, pos) + String.fromCharCode(nch) + enc.data.slice(pos + 1) });
    const out = SaveCodec.deserialize(mutated);
    if (out === null) rejected++; else if (JSON.stringify(out) !== JSON.stringify(sample)) silent++;
  }
  assert.equal(silent, 0, '单字符变异不得静默改写存档（旧实现 1500 次中约 6 次）');
  assert.ok(rejected > 1400, '绝大多数变异应被拒绝（实际 ' + rejected + '）');
  // 明确篡改 hash
  const tampered = Object.assign({}, enc, { zgcHash: 'deadbeef' });
  assert.equal(SaveCodec.deserialize(tampered), null, 'hash 不匹配必须返回 null');
  // 去掉 hash 字段 = 旧存档，照常读取
  const legacy = Object.assign({}, enc); delete legacy.zgcHash;
  assert.equal(JSON.stringify(SaveCodec.deserialize(legacy)), JSON.stringify(sample), '旧存档（无 zgcHash）必须向后兼容');
}

// ── 损坏输入不抛错 ──
{
  const bad = ['', 'x', '!!!!', String.fromCharCode(32).repeat(50), '\ud83d', null, undefined, 123, {}, [], 'abc'.repeat(1000)];
  const show = v => (() => { try { return JSON.stringify(v) || String(v); } catch (_) { return String(v); } })().slice(0, 20);
  for (const b of bad) assert.doesNotThrow(() => SaveCodec.deserialize({ zgcEncoding: SaveCodec.ENCODING, zgcHash: '0', data: b }), '损坏输入不得抛错：' + show(b));
  // 非 LZW 信封原样返回（旧明文存档路径）
  const plain = { version: 2, company: 'x' };
  assert.equal(SaveCodec.deserialize(plain), plain, '非压缩信封原样返回');
  assert.equal(SaveCodec.deserialize(null), null);
}

console.log('PASS 存档编解码：往返无损（含中文/emoji/控制字符）· 内容校验挡住静默改写 · 旧存档向后兼容 · 损坏输入不抛错');

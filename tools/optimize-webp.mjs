// 零外部依赖：直接使用本地 Chrome（remake/chrome-path.cjs）的原生 WebP 编码器，
// 对 remake/assets/ 中超宽或高体积 WebP 做等比缩放（最长边 ≤1920px）与 Q=82 重编码。
// 保持透明通道与宽高比不变（全部图集均使用百分比定位，等比缩放无偏移）。
import {readdir, readFile, stat, writeFile, mkdtemp, rm} from 'node:fs/promises';
import {dirname, join, resolve} from 'node:path';
import {tmpdir} from 'node:os';
import {spawn} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {createRequire} from 'node:module';

const require = createRequire(import.meta.url);
const chromePath = require('../remake/chrome-path.cjs');

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const ASSETS_DIR = join(ROOT, 'remake', 'assets');
const MAX_DIM = 1920;
const QUALITY = 0.82;
const MIN_BYTES = 350 * 1024;
const DRY_RUN = process.argv.includes('--dry-run');

async function walk(dir) {
  const out = [];
  for (const ent of await readdir(dir, {withFileTypes: true})) {
    const full = join(dir, ent.name);
    if (ent.isDirectory()) out.push(...await walk(full));
    else if (ent.name.endsWith('.webp')) out.push(full);
  }
  return out;
}

const files = await walk(ASSETS_DIR);
const targets = [];
let totalBefore = 0;
for (const f of files) {
  const s = await stat(f);
  totalBefore += s.size;
  if (s.size >= MIN_BYTES) targets.push({path: f, size: s.size});
}

if (!targets.length) {
  console.log('No WebP assets exceed threshold.');
  process.exit(0);
}

const userDataDir = await mkdtemp(join(tmpdir(), 'zgc-opt-webp-'));
const port = 19222 + Math.floor(Math.random() * 1000);
const proc = spawn(chromePath(), [
  '--headless=new', '--disable-gpu', '--no-sandbox',
  `--remote-debugging-port=${port}`,
  `--user-data-dir=${userDataDir}`,
  'about:blank'
], {stdio: 'ignore'});

async function waitForWs() {
  for (let i = 0; i < 60; i++) {
    try {
      const res = await fetch(`http://127.0.0.1:${port}/json/list`);
      const list = await res.json();
      const page = list.find(x => x.type === 'page' && x.webSocketDebuggerUrl);
      if (page) return page.webSocketDebuggerUrl;
    } catch (_) {}
    await new Promise(r => setTimeout(r, 150));
  }
  throw new Error('Chrome CDP failed to start');
}

let ws;
try {
  const wsUrl = await waitForWs();
  ws = new WebSocket(wsUrl);
  await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
  let seq = 1;
  const pending = new Map();
  ws.onmessage = (ev) => {
    const msg = JSON.parse(ev.data);
    if (msg.id && pending.has(msg.id)) {
      const {resolve, reject} = pending.get(msg.id);
      pending.delete(msg.id);
      if (msg.error) reject(new Error(msg.error.message));
      else resolve(msg.result);
    }
  };
  const send = (method, params = {}) => new Promise((resolve, reject) => {
    const id = seq++;
    pending.set(id, {resolve, reject});
    ws.send(JSON.stringify({id, method, params}));
  });
  await send('Runtime.enable');

  let totalAfter = totalBefore;
  for (const item of targets) {
    const buf = await readFile(item.path);
    const dataUrl = 'data:image/webp;base64,' + buf.toString('base64');
    const expr = `(async()=>{
      const img = new Image();
      await new Promise((r,j)=>{img.onload=r;img.onerror=j;img.src=${JSON.stringify(dataUrl)};});
      const scale = Math.min(1, ${MAX_DIM} / Math.max(img.naturalWidth, img.naturalHeight));
      const w = Math.max(1, Math.round(img.naturalWidth * scale));
      const h = Math.max(1, Math.round(img.naturalHeight * scale));
      const c = document.createElement('canvas');
      c.width = w; c.height = h;
      const ctx = c.getContext('2d');
      ctx.imageSmoothingEnabled = true;
      ctx.imageSmoothingQuality = 'high';
      ctx.drawImage(img, 0, 0, w, h);
      return JSON.stringify({origW:img.naturalWidth,origH:img.naturalHeight,w,h,outUrl:c.toDataURL('image/webp', ${QUALITY})});
    })()`;
    const evalRes = await send('Runtime.evaluate', {expression: expr, awaitPromise: true, returnByValue: true});
    const res = JSON.parse(evalRes.result.value);
    const outBuf = Buffer.from(res.outUrl.split(',')[1], 'base64');
    const rel = item.path.slice(ASSETS_DIR.length + 1);
    if (outBuf.length < item.size && outBuf.length > 8192) {
      totalAfter -= (item.size - outBuf.length);
      if (!DRY_RUN) await writeFile(item.path, outBuf);
      const pct = Math.round((1 - outBuf.length / item.size) * 100);
      console.log(`OPTIMIZED ${rel.padEnd(46)} ${res.origW}x${res.origH} -> ${res.w}x${res.h} | ${(item.size/1024).toFixed(0)}KB -> ${(outBuf.length/1024).toFixed(0)}KB (-${pct}%)`);
    } else {
      console.log(`KEPT      ${rel.padEnd(46)} ${(item.size/1024).toFixed(0)}KB`);
    }
  }
  console.log(`\nTOTAL remake/assets WebP: ${(totalBefore/1024/1024).toFixed(2)} MB -> ${(totalAfter/1024/1024).toFixed(2)} MB (-${Math.round((1-totalAfter/totalBefore)*100)}%)`);
} finally {
  if (ws) ws.close();
  proc.kill();
  await rm(userDataDir, {recursive: true, force: true}).catch(() => {});
}

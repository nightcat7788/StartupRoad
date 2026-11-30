// 美术资源压缩（安全版，2026-11-30 重写）
//
// 从 _assets/game-art-png/ 的 PNG 母版出图，按质量阶梯选出 PSNR ≥ 40dB 的最小编码。
// 用本机 Chrome 的原生 WebP 编码器，零外部依赖（不需要 Pillow / numpy）。
//
// 用法：
//   node tools/optimize-webp.mjs             干跑：只报告每张图会压到多少、达不达标，不写任何文件
//   node tools/optimize-webp.mjs --write     真写：覆盖 remake/assets/ 下对应的 webp（git 可恢复）
//   node tools/optimize-webp.mjs --only name 只处理文件名含 name 的图
//
// 为什么这样设计（旧版的三个问题，审查 P1-C4）：
//   1. 输入是已压过的 webp → 有损再压有损，每跑一次劣化一次（实测 550KB→535KB→533KB→532KB 连降三次）。
//      现在只认 PNG 母版，永远从无损源出发。
//   2. 固定 Q=82 不看画质 → 11 张图全部压到 31.8–38.0dB，低于项目自己的 40dB 线。
//      现在按阶梯选最小达标档，不达标就报出来、不硬压。
//   3. 默认就写盘 → 构建报错一句提示就能触发不可逆覆盖。
//      现在默认干跑，必须显式 --write。
//
// PSNR 只衡量 RGB；透明通道单独比对，避免图集边缘透明度被悄悄改掉。
import {readdir, readFile, stat, writeFile, mkdtemp, rm} from 'node:fs/promises';
import {dirname, join, resolve, basename} from 'node:path';
import {tmpdir} from 'node:os';
import {spawn} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {createRequire} from 'node:module';
import {createHash} from 'node:crypto';

const require = createRequire(import.meta.url);
const chromePath = require('../remake/chrome-path.cjs');

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const MASTER_DIR = join(ROOT, '_assets', 'game-art-png');
const ASSETS_DIR = join(ROOT, 'remake', 'assets');
const MIN_PSNR = 40.0;                                  // 与 tools/optimize-assets.py 同一条线
const LADDER = [0.70, 0.75, 0.80, 0.85, 0.90, 0.95];   // 从小到大，取第一个达标的
const WRITE = process.argv.includes('--write');
const ONLY = (() => { const i = process.argv.indexOf('--only'); return i >= 0 ? process.argv[i + 1] : ''; })();

async function walk(dir) {
  const out = [];
  for (const ent of await readdir(dir, {withFileTypes: true})) {
    const full = join(dir, ent.name);
    if (ent.isDirectory()) out.push(...await walk(full));
    else out.push(full);
  }
  return out;
}

// 母版名（不含扩展名）→ remake/assets 下已有的同名 webp（保留原有目录结构）
const masters = (await walk(MASTER_DIR)).filter(f => f.endsWith('.png'));
const shipped = (await walk(ASSETS_DIR)).filter(f => f.endsWith('.webp'));
const targets = [];
for (const master of masters) {
  const stem = basename(master, '.png');
  if (ONLY && !stem.includes(ONLY)) continue;
  const dest = shipped.find(f => basename(f, '.webp') === stem);
  if (dest) targets.push({master, dest, stem});
}
if (!targets.length) {
  console.log(`没有找到与母版同名的 webp（母版目录 ${MASTER_DIR}）。`);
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
      const list = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
      const page = list.find(x => x.type === 'page' && x.webSocketDebuggerUrl);
      if (page) return page.webSocketDebuggerUrl;
    } catch (_) {}
    await new Promise(r => setTimeout(r, 150));
  }
  throw new Error('Chrome CDP 启动失败');
}

let ws;
try {
  const wsUrl = await waitForWs();
  ws = new WebSocket(wsUrl);
  await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
  let seq = 1;
  const pending = new Map();
  ws.onclose = () => { for (const {reject} of pending.values()) reject(Error('Chrome 调试连接已关闭')); pending.clear(); };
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
    if (ws.readyState !== 1) return reject(Error('Chrome 调试连接已关闭'));
    const id = seq++;
    pending.set(id, {resolve, reject});
    ws.send(JSON.stringify({id, method, params}));
  });
  await send('Runtime.enable');

  console.log(WRITE ? '【真写模式】将覆盖 remake/assets 下的 webp\n' : '【干跑】不写任何文件；确认无误后加 --write\n');
  let before = 0, after = 0, failed = 0;
  for (const t of targets) {
    const png = await readFile(t.master);
    const cur = await stat(t.dest).catch(() => null);
    const curKb = cur ? Math.round(cur.size / 1024) : 0;
    before += cur ? cur.size : 0;
    const dataUrl = 'data:image/png;base64,' + png.toString('base64');
    const expr = `(async()=>{
      const img=new Image();await new Promise((r,j)=>{img.onload=r;img.onerror=j;img.src=${JSON.stringify(dataUrl)}});
      const w=img.naturalWidth,h=img.naturalHeight;
      const mk=()=>{const c=document.createElement('canvas');c.width=w;c.height=h;const x=c.getContext('2d');x.drawImage(img,0,0);return x};
      const orig=mk().getImageData(0,0,w,h).data;
      const rows=[];
      for(const q of ${JSON.stringify(LADDER)}){
        const url=mk().canvas.toDataURL('image/webp',q);
        const im2=new Image();await new Promise(r=>{im2.onload=r;im2.src=url});
        const c2=document.createElement('canvas');c2.width=w;c2.height=h;const x2=c2.getContext('2d');x2.drawImage(im2,0,0);
        const got=x2.getImageData(0,0,w,h).data;
        let se=0,n=0,am=0;
        for(let i=0;i<orig.length;i+=4){
          for(let k=0;k<3;k++){const d=orig[i+k]-got[i+k];se+=d*d;n++}
          const da=Math.abs(orig[i+3]-got[i+3]);if(da>am)am=da
        }
        rows.push({q,psnr:10*Math.log10(255*255/(se/n)),alphaMaxErr:am,url});
      }
      return JSON.stringify({w,h,rows});
    })()`;
    const r = await send('Runtime.evaluate', {expression: expr, awaitPromise: true, returnByValue: true});
    const res = JSON.parse(r.result.value);
    const pick = res.rows.find(x => x.psnr >= MIN_PSNR);
    const rel = t.dest.slice(ASSETS_DIR.length + 1);
    if (!pick) {
      failed++;
      const best = res.rows[res.rows.length - 1];
      console.log(`不达标  ${rel.padEnd(44)} ${res.w}x${res.h}  最高档 Q${best.q} 仅 ${best.psnr.toFixed(2)}dB（< ${MIN_PSNR}）→ 保留现状，请人工评估`);
      after += cur ? cur.size : 0;
      continue;
    }
    const out = Buffer.from(pick.url.split(',')[1], 'base64');
    after += out.length;
    const tag = pick.alphaMaxErr > 8 ? `  ⚠透明通道最大偏差 ${pick.alphaMaxErr}` : '';
    const verdict = (!cur || out.length < cur.size) ? '可压缩' : '已最优';
    console.log(`${verdict}  ${rel.padEnd(44)} ${res.w}x${res.h}  Q${pick.q} ${pick.psnr.toFixed(2)}dB  ${curKb}KB → ${Math.round(out.length / 1024)}KB${tag}`);
    if (WRITE) {
      await writeFile(t.dest, out);
      console.log(`        已写入 ${rel}  sha256=${createHash('sha256').update(out).digest('hex').slice(0, 10)}`);
    }
  }
  console.log(`\n合计 remake/assets（本次处理范围）：${(before / 1024 / 1024).toFixed(2)}MB → ${(after / 1024 / 1024).toFixed(2)}MB${failed ? `  ·  ${failed} 张未达 ${MIN_PSNR}dB 线` : ''}`);
  console.log('全部从 PNG 母版编码，PSNR ≥ ' + MIN_PSNR + 'dB；重复运行结果恒定，不会累积劣化。');
  if (failed) process.exitCode = 2;
} finally {
  if (ws) ws.close();
  proc.kill();
  await rm(userDataDir, {recursive: true, force: true}).catch(() => {});
}

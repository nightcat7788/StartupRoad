// 把 remake/ 已构建的发布产物（index.html、bundle.css、bundle.js 与被引用的 assets/）
// 同步到 android/app/src/main/assets/，供 Android WebView 离线壳直接打包。
//
// 用法：
//   node tools/sync-android-assets.mjs
import {access, copyFile, mkdir, readFile, rm, stat} from 'node:fs/promises';
import {constants} from 'node:fs';
import {dirname, join, resolve} from 'node:path';
import {fileURLToPath} from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const sourceDir = join(root, 'remake');
const targetDir = join(root, 'android', 'app', 'src', 'main', 'assets');

async function main() {
  const html = await readFile(join(sourceDir, 'index.html'), 'utf8');
  const declared = ['index.html', ...new Set([...html.matchAll(/(?:src|href)="([^"#]+)"/g)].map(m => m[1]))];
  const external = f => /^(data|https?):/i.test(f);
  const disk = f => f.split('?')[0];
  const local = declared.filter(f => !external(f)).map(disk);

  const assets = new Set();
  for (const name of local) {
    if (!/\.(css|js|html)$/.test(name)) continue;
    const text = await readFile(join(sourceDir, name), 'utf8');
    for (const match of text.matchAll(/assets\/[A-Za-z0-9._-]+(?:\/[A-Za-z0-9._-]+)*/g)) {
      assets.add(match[0]);
    }
  }

  await rm(targetDir, {recursive: true, force: true});
  await mkdir(targetDir, {recursive: true});

  let totalBytes = 0;
  let copied = 0;
  for (const file of local) {
    const src = join(sourceDir, file);
    const dst = join(targetDir, file);
    await access(src, constants.R_OK);
    await copyFile(src, dst);
    totalBytes += (await stat(dst)).size;
    copied++;
  }
  for (const rel of assets) {
    if (rel.includes('..')) throw Error('Refusing to copy asset outside assets/: ' + rel);
    const src = join(sourceDir, rel);
    const dst = join(targetDir, rel);
    await access(src, constants.R_OK);
    await mkdir(dirname(dst), {recursive: true});
    await copyFile(src, dst);
    totalBytes += (await stat(dst)).size;
    copied++;
  }

  console.log(`ANDROID SYNC PASS · ${copied} 个文件同步至 android/app/src/main/assets/（${(totalBytes / 1024 / 1024).toFixed(2)} MB）`);
}

main().catch(err => {
  console.error('ANDROID SYNC FAIL:', err.message);
  process.exit(1);
});

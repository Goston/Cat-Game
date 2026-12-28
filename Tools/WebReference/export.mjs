// 用網頁版自己的程式碼匯出素材、世界資料與基準圖。
// 用法：node Tools/WebReference/export.mjs [assets] [golden] [audio]（不給參數就全部匯出）
import http from 'node:http';
import { spawn } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..', '..');
const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const parts = process.argv.slice(2).length ? process.argv.slice(2) : ['assets', 'golden', 'audio'];
const targets = { assets: join(root, 'CatGame', 'Resources'), golden: join(root, 'CatGameTests', 'Golden') };

// 注入點：在原作的區塊範圍內開一個 eval 入口，其餘程式碼一字不改
const HOOK = 'const hot=window.claude?.hot;';
function page() {
  const html = readFileSync(join(here, 'index.html'), 'utf8');
  if (html.split(HOOK).length !== 2) throw new Error('找不到唯一的注入點');
  return html
    .replace('<script>', '<script src="/pre.js"></script><script>')
    .replace(HOOK, () => 'window.__E=c=>eval(c);' + HOOK)
    .replace('</body>', '<script type="module" src="/run.js"></script></body>');
}

const server = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://localhost');
  if (req.method === 'POST') {
    const chunks = [];
    req.on('data', c => chunks.push(c));
    req.on('end', () => {
      const body = Buffer.concat(chunks);
      if (url.pathname === '/log') console.log(body.toString());
      else if (url.pathname === '/done') { console.log(body.toString()); setTimeout(finish, 100, body.toString().startsWith('失敗') ? 1 : 0); }
      else {
        const [, kind, ...rest] = url.pathname.split('/');
        const file = normalize(join(targets[kind], decodeURIComponent(rest.join('/'))));
        if (!targets[kind] || !file.startsWith(targets[kind])) { res.writeHead(400).end(); return; }
        mkdirSync(dirname(file), { recursive: true });
        // 文字檔統一使用 CRLF
        writeFileSync(file, file.endsWith('.json') ? body.toString().replace(/\r?\n/g, '\r\n') : body);
      }
      res.end('ok');
    });
    return;
  }
  const send = (type, data) => { res.writeHead(200, { 'content-type': type, 'cache-control': 'no-store' }); res.end(data); };
  if (url.pathname === '/') send('text/html; charset=utf-8', page());
  else if (['/pre.js', '/run.js', '/audio.js'].includes(url.pathname)) send('text/javascript; charset=utf-8', readFileSync(join(here, url.pathname)));
  else if (url.pathname === '/scenes.json') send('application/json', readFileSync(join(here, 'scenes.json')));
  else res.writeHead(404).end();
});

let chrome;
function finish(code) { chrome?.kill(); server.close(); process.exit(code); }
server.listen(0, '127.0.0.1', () => {
  const profile = mkdtempSync(join(tmpdir(), 'catgame-export-'));
  chrome = spawn(CHROME, ['--headless=new', '--disable-gpu', '--no-first-run', '--hide-scrollbars', '--force-color-profile=srgb',
    `--user-data-dir=${profile}`, `http://127.0.0.1:${server.address().port}/?parts=${parts.join(',')}`], { stdio: 'ignore' });
  setTimeout(() => { console.error('逾時'); finish(1); }, 240000);
});

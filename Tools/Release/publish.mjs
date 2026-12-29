// 釋出 package.mjs 打包好的版本。
// 用法：node Tools/Release/publish.mjs <版本> <Release 說明.md>
// 順序固定：推送程式碼 → 建立 Release → 確認下載檔可用 → 把 appcast.xml 放到專案根目錄。
// 最後要自己提交並推送 appcast.xml，玩家的 App 才會收到更新。先推送清單的話，玩家會下載到不存在的檔案。
import { execFileSync } from 'node:child_process';
import { copyFileSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..'), repo = 'Goston/Cat-Game';
const [version, notes] = process.argv.slice(2);
if (!version || !notes) throw new Error('用法：node Tools/Release/publish.mjs <版本> <Release 說明.md>');
const run = (cmd, ...args) => execFileSync(cmd, args, { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
const remote = ref => run('git', 'ls-remote', 'origin', ref).split('\t')[0];
const check = (ok, message) => { if (!ok) throw new Error(message); };

const feed = join(root, 'dist', version, 'update'), zip = join(feed, `CatGame-${version}-macos-arm64.zip`), local = readFileSync(zip);
const url = readFileSync(join(feed, 'appcast.xml'), 'utf8').match(/<enclosure url="([^"]+)"/)[1];
check(!run('git', 'status', '--porcelain'), '有還沒提交的變更');
const head = run('git', 'rev-parse', 'HEAD');

for (let i = 1; remote('refs/heads/main') !== head; i++) {
  try { run('git', 'push', 'origin', 'main'); } catch (e) { check(i < 3, `推送失敗：${e.stderr}`); console.log('推送失敗，重試…'); }
}
console.log(`程式碼已推送：${head}`);

run('gh', 'release', 'create', `v${version}`, zip, '-R', repo, '--target', head, '--title', `v${version}`, '--notes-file', notes);
check(remote(`refs/tags/v${version}`) === head, '標籤沒有指到這個 commit');
console.log(`已建立 https://github.com/${repo}/releases/tag/v${version}`);

const online = await fetch(url);
check(online.ok && Buffer.from(await online.arrayBuffer()).equals(local), `線上的下載檔和本機不同：${url}`);
copyFileSync(join(feed, 'appcast.xml'), join(root, 'appcast.xml'));
console.log('下載檔已確認。提交並推送 appcast.xml 之後，玩家就會收到更新。');

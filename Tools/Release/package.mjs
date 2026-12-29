// 建置 Release 版並打包成可以自動更新的檔案。
// 用法：node Tools/Release/package.mjs <更新說明.md>
// 結果放在 dist/<版本>/：App、zip 與 appcast.xml。zip 和 appcast.xml 要一起附到同一個 GitHub Release，
// App 會從最新的 Release 讀 appcast.xml，少了它就查不到更新。
// 簽章私鑰存在登入鑰匙圈（帳號 tw.home.catgame），遺失就無法再推送更新。
import { execFileSync } from 'node:child_process';
import { createPublicKey, verify } from 'node:crypto';
import { copyFileSync, existsSync, mkdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..'), repo = 'https://github.com/Goston/Cat-Game';
const notes = process.argv[2];
if (!notes || !existsSync(notes)) throw new Error('請指定更新說明的 Markdown 檔');
const run = (cmd, ...args) => execFileSync(cmd, args, { cwd: root, encoding: 'utf8', maxBuffer: 1 << 28, stdio: ['ignore', 'pipe', 'pipe'] });

console.log('建置 Release 版…');
const derived = join(root, 'build', 'Release');
run('xcodebuild', '-project', 'CatGame.xcodeproj', '-scheme', 'CatGame', '-configuration', 'Release', '-derivedDataPath', derived, '-destination', 'generic/platform=macOS', 'build');
const built = join(derived, 'Build', 'Products', 'Release', '小紫躲貓貓.app');
const info = key => run('plutil', '-extract', key, 'raw', join(built, 'Contents', 'Info.plist')).trim();
const version = info('CFBundleShortVersionString'), name = `CatGame-${version}-macos-arm64`, out = join(root, 'dist', version);
if (existsSync(out)) throw new Error(`${out} 已經存在；要重新打包請先移走它`);

console.log(`打包 ${version}（${info('CFBundleVersion')}）…`);
const feed = join(out, 'update');
mkdirSync(feed, { recursive: true });
run('ditto', built, join(out, '小紫躲貓貓.app'));
run('codesign', '--verify', '--strict', '--deep', join(out, '小紫躲貓貓.app'));
run('ditto', '-c', '-k', '--norsrc', '--keepParent', join(out, '小紫躲貓貓.app'), join(feed, `${name}.zip`));
copyFileSync(notes, join(feed, `${name}.md`));

console.log('簽署並產生 appcast.xml…（鑰匙圈可能會詢問是否允許使用私鑰）');
run(join(derived, 'SourcePackages', 'artifacts', 'sparkle', 'Sparkle', 'bin', 'generate_appcast'), '--account', 'tw.home.catgame', '--maximum-deltas', '0',
  '--embed-release-notes', '--link', repo, '--download-url-prefix', `${repo}/releases/download/v${version}/`, feed);

// 用 App 內的公鑰驗證簽章，確定玩家的 App 會接受這個檔案
const xml = readFileSync(join(feed, 'appcast.xml'), 'utf8'), zip = readFileSync(join(feed, `${name}.zip`));
const field = r => { const m = xml.match(r); if (!m) throw new Error(`appcast.xml 缺少 ${r}`); return m[1]; };
const key = createPublicKey({ key: Buffer.concat([Buffer.from('302a300506032b6570032100', 'hex'), Buffer.from(info('SUPublicEDKey'), 'base64')]), format: 'der', type: 'spki' });
if (!verify(null, zip, key, Buffer.from(field(/sparkle:edSignature="([^"]+)"/), 'base64'))) throw new Error('簽章和 App 內的公鑰不符');
if (Number(field(/\blength="(\d+)"/)) !== zip.length) throw new Error('檔案大小不符');
if (field(/<sparkle:version>([^<]+)</) !== info('CFBundleVersion')) throw new Error('版本不符');
console.log(`完成，簽章驗證通過：${feed}\n${field(/<enclosure url="([^"]+)"/)}`);

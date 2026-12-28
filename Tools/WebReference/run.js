// 列舉素材狀態、匯出圖集與世界資料、繪製基準圖
const E = window.__E;
const parts = new URL(location.href).searchParams.get('parts').split(',');
const post = (path, body) => fetch(path, { method: 'POST', body }).then(r => { if (!r.ok) throw new Error(path); });
const log = t => post('/log', t);
const png = c => new Promise(r => c.toBlob(r, 'image/png'));

// ── 依固定順序先把所有狀態畫過一次：少數素材沿用全域亂數，順序固定結果才固定 ──
const range = (a, b) => Array.from({ length: b - a + 1 }, (_, i) => a + i);
function prewarm() {
  const st = E('st');
  for (const o of range(0, 4)) for (const h of [false, true]) {
    st.out = o; st.hat = h;
    for (const d of ['d', 'u', 'r']) for (const f of [0, 1, 2]) for (const bl of [0, 1]) {
      E('person')(d, f, false, bl);
      if (f === 0) E('person')(d, 0, true, bl);
    }
    E('person')('d', 0, false, 0, 1);
  }
  st.out = 0; st.hat = false;
  const all = (fn, ...sets) => { const go = (i, a) => i === sets.length ? E(fn)(...a) : sets[i].forEach(v => go(i + 1, [...a, v])); go(0, []); };
  const b = [false, true], t3 = [0, 1, 2], f4 = [0, 1, 2, 3];
  all('deskSpr', b, t3, b, t3); all('winSpr', t3); all('curSpr', range(8, 33), [0]); E('curSpr')(9, 1);
  all('caseSpr', b, b); all('drySpr', b); all('fanSpr', f4, range(-2, 2)); all('bedS', b, b); all('lampSpr', b); all('robeSpr', b);
  all('bwinSpr', t3, b); all('tvS', f4, f4, t3); all('acSpr', b); all('vinS', f4, b); all('lcurS', b, [0, 1]); all('bathW', t3); all('sconS', [0, 1]);
  all('washSpr', [0, 1, 2, 3, 4, 5, 9]); all('lineSpr', f4); all('flampSpr', b); all('brkSpr', b); all('tubSpr', [0, 1]); all('showSpr', b); all('frSpr', b);
  all('cRSpr', b, b); all('pendSpr', b); all('shoeSpr', b); all('potS', [0, 1]); all('petSide', f4); all('petFront', [0, 1]); all('petBack', [0, 1]);
  E('ES=endSprites()');
}

function sprites() {
  const m = new Map(), add = (k, c) => { if (m.has(k)) throw new Error('重複的素材名稱 ' + k); m.set(k, c); };
  const SP = E('SP');
  for (const [k, c] of Object.entries(SP)) add(k, c);
  for (const [k, c] of Object.entries(E('memo'))) add(k, c);
  for (const [k, c] of Object.entries(E('PSI'))) add('i.' + k, c);
  for (const [k, c] of Object.entries(E('PS'))) add('p.' + k, c);
  for (const [k, c] of Object.entries(E('ES'))) Array.isArray(c) ? c.forEach((x, i) => add(`e.${k}${i}`, x)) : add('e.' + k, c);
  E('CLD').forEach((a, t) => a.forEach((c, i) => add(`cld${t}${i}`, c)));
  E('SKB').forEach((c, t) => add('skb' + t, c)); E('SKF').forEach((c, t) => add('skf' + t, c));
  add('arrow', E('ARW')); add('doorL', E('DOORL')); add('doorO', E('DOORO'));
  add('c.desk', E('CLOSE').desk.img); add('c.shelf', E('CLOSE').shelf.img); add('c.piano', E('pianoImg')); add('c.mask', E('scopeMask'));
  E('scopeImg').forEach((c, t) => add('c.scope' + t, c)); E('mfan').forEach((c, f) => add('c.mfan' + f, c)); add('c.cup', E('cupS'));
  return m;
}
const image = src => new Promise((ok, no) => { const i = new Image(); i.onload = () => ok(i); i.onerror = no; i.src = src; });
async function uiSprites(m) {
  const css = k => document.documentElement.style.getPropertyValue(k).match(/url\("?(.*?)"?\)/)[1];
  const list = [['u.paper', css('--paperF')], ['u.wood', css('--woodF')], ...E('TICON').map((u, i) => ['u.tod' + i, u]), ...E('SNDI').map((u, i) => ['u.snd' + i, u]), ['u.book', E("$('bbook')").firstElementChild.src]];
  for (const [k, u] of list) m.set(k, await image(u));
}

async function exportAssets() {
  const m = sprites(); await uiSprites(m);
  // 層架式排版：依高度排序，每張留 1 像素間隔
  const W = 2048, list = [...m].sort((a, b) => b[1].height - a[1].height || b[1].width - a[1].width || (a[0] < b[0] ? -1 : 1)), pos = {};
  let x = 0, y = 0, rh = 0;
  for (const [k, c] of list) { if (x + c.width > W) { x = 0; y += rh + 1; rh = 0; } pos[k] = [x, y, c.width, c.height]; x += c.width + 1; rh = Math.max(rh, c.height); }
  const a = document.createElement('canvas'); a.width = W; a.height = y + rh; const g = a.getContext('2d');
  for (const [k, c] of list) g.drawImage(c, pos[k][0], pos[k][1]);
  await post('/assets/Sprites/atlas.png', await png(a));
  await post('/assets/Sprites/atlas.json', '{\n' + Object.keys(pos).sort().map(k => `${JSON.stringify(k)}:${JSON.stringify(pos[k])}`).join(',\n') + '\n}\n');
  for (const t of [0, 1, 2]) await post(`/assets/Sprites/bg${t}.png`, await png(E('BGS')[t]));
  const font = [...document.styleSheets].flatMap(s => [...s.cssRules]).find(r => r instanceof CSSFontFaceRule).style.getPropertyValue('src').match(/base64,([^"')]+)/)[1];
  await post('/assets/Font/HousePixel.woff2', Uint8Array.from(atob(font), c => c.charCodeAt(0)));
  await log(`素材 ${m.size} 張，圖集 ${W}×${a.height}`);
  // 世界資料：供 Swift 端產生與核對資料表
  const name = new Map(Object.entries(E('SP')).map(([k, c]) => [c, k])), IT = E('IT');
  const world = { rooms: E('ROOM'), doors: E('DOORS'), gaps: E('GAPS'), grid: E('grid').map(r => r.map(c => c ?? ' ')), items: Object.entries(IT).map(([id, i]) => ({ id, r: i.r, n: i.n, t: i.t })),
    spots: E('SPOT').map(s => ({ k: s.k, p: s.p, z: s.z, at: s.at, h: s.h, n: s.n, a: s.a, c: s.c, f: s.f, need: s.need?.toString() })),
    solid: E('SOLID'), see: E('SEE'), code: E('CODE'), song: E('SONG'), close: Object.fromEntries(Object.entries(E('CLOSE')).map(([k, c]) => [k, c.items])),
    obj: E('OBJ').map(o => { const { s, sol, id, ...r } = o; let v; try { v = o.s(); } catch { v = null; } return { id, ...r, sol: typeof sol === 'function' ? sol.toString() : sol, sprite: name.get(v) ?? null, src: s.toString() }; }) };
  await post('/golden/world.json', JSON.stringify(world, null, 1) + '\n');
}

// ── 基準圖 ──
const fresh = JSON.stringify(E('st')), freshLit = JSON.stringify(E('lit'));
function applyScene(q) {
  __size(q.w ?? 1280, q.h ?? 800, q.dpr ?? 1); E('resize()'); __seedRandom(1);
  const st = E('st'), lit = E('lit'), lk = E('lk'), me = E('me'), pet = E('pet'), tw = E('tw'), save = E('save');
  Object.assign(st, JSON.parse(fresh), { lift: null, sit: null, cupY: 0, fanV: 0, feed: 0, gust: 0 }, q.st ?? {}); st.tod = q.tod ?? 1; st.t0 = Date.now();
  Object.assign(lit, JSON.parse(freshLit), q.lit ?? {}); Object.assign(lk, lit);
  const w = q.tw ?? [0, 1, 2].map(i => +(i === st.tod)); w.forEach((v, i) => tw[i] = v);
  Object.assign(me, { x: 640, y: 458, d: 'u', f: 0 }, q.me ?? {}); me.e = [0, 0, 0];
  Object.assign(pet, { on: false, x: 0, y: 0, d: 'r', w: 0, mv: false, idle: 0, j: null, perch: null, e: [0, 0, 0] }, q.pet ? { on: true, ...q.pet } : {});
  Object.assign(save, { cat: 0, seen: [], order: [...Array(12).keys()], t: 0, best: 0, round: 1, tod: 1, out: 0, hat: false, calls: 0, end: 0 }, q.save ?? {});
  if (q.allSeen) save.seen = Object.keys(E('IT'));
  E('parts').length = 0; E('bubs').length = 0; E('conf').length = 0; E('prints').length = 0; E('food').length = 0;
  E(`mode=${JSON.stringify(q.mode ?? 'play')};time=${q.time ?? 10};en=null;exT=${q.exT ?? 0};closeK=null;closeT=false;target=null;path=null;hop=null;room=roomAt(me.x,me.y)`);
  E('document.body').classList.remove('closeup');
  for (const p of q.parts ?? []) E('parts').push({ vx: 0, vy: 0, g: 0, l: 1.2, t: 0, ...p });
  if (q.near) E('target=pickNear()');
  if (q.scope) Object.assign(E('scv'), { x: q.scope[0], y: q.scope[1] });
  if (q.close) { E('openClose')(q.close, !!q.typing); if (q.sel) E(`sel=${JSON.stringify(q.sel)}`); }
  if (q.ending !== undefined) { E('beginEnding()'); for (let i = 0; i < Math.round(q.ending / .05); i++) E('time+=.05;step(.05)'); }
  else E('exposure(100)');
}
async function exportGolden() {
  const scenes = await (await fetch('/scenes.json')).json();
  await document.fonts.load('12px HousePixel', '貓');
  await post('/golden/scenes.json', JSON.stringify(scenes, null, 1) + '\n');
  for (const q of scenes) {
    applyScene(q);
    if ((q.mode ?? 'play') === 'play' && !q.st?.sit && q.ending === undefined && !E('free(me.x,me.y)')) throw new Error(`${q.name} 的位置不能站`);
    E('render()'); await post(`/golden/${q.name}.png`, await png(E('canvas')));
  }
  await log(`基準圖 ${scenes.length} 張`);
}

prewarm();
if (parts.includes('assets')) await exportAssets();
if (parts.includes('golden')) await exportGolden();
if (parts.includes('audio')) await (await import('/audio.js')).exportAudio?.(E, post, log);
await post('/done', '匯出完成');

// 讓網頁版可重現：固定亂數、時間、視窗大小，並停用主迴圈
let s = 20261228;
Math.random = () => { s = (s * 48271) % 2147483647; return (s - 1) / 2147483646; };
window.__seedRandom = v => { s = v; };
const T0 = 1767225600000;
Date.now = () => T0;
window.__dev = () => {};
window.__size = (w, h, d) => {
  for (const [k, v] of [['innerWidth', w], ['innerHeight', h], ['devicePixelRatio', d]])
    Object.defineProperty(window, k, { value: v, configurable: true });
};
__size(1280, 800, 1);
localStorage.clear();
window.onerror = (m, u, l, c, e) => { fetch('/done', { method: 'POST', body: `失敗：${m} ${l}:${c} ${e?.stack ?? ''}` }); };
window.onunhandledrejection = e => { fetch('/done', { method: 'POST', body: `失敗：${e.reason?.stack ?? e.reason}` }); };

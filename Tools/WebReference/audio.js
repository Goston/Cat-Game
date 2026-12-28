// 用網頁版的聲音程式碼離線算出每個音效，匯出每 10 毫秒的音量（RMS），供原生版比對。
const RATE = 48000, SECONDS = 2.4, STEP = RATE / 100, RUNS = 8;
const SOUNDS = {
  sine: A => A.o(440, 440, .6, .3), glide: A => A.o(420, 980, .13, .25), triangle: A => A.o(620, 980, .3, .3, 'triangle'), square: A => A.o(520, 520, .3, .3, 'square'),
  sawtooth: A => A.o(92, 104, 1.5, .3, 'sawtooth'), delayed: A => A.o(440, 440, .3, .3, 'sine', .5),
  bandpass: A => A.n(1100, .9, .5, 'bandpass', .5), lowpass: A => A.n(500, 1.2, .5, 'lowpass'), highpass: A => A.n(3000, .5, .5, 'highpass'),
  chime: A => A.chime(), bell: A => A.bell(), meow: A => A.meow(), pour: A => A.pour(),
};
export async function exportAudio(E, post, log) {
  const A = E('A'), Real = window.AudioContext, out = {};
  for (const [name, play] of Object.entries(SOUNDS)) {
    // 噪音是隨機的，取 8 次平均才能穩定比較
    const power = [];
    let zero = 0;
    for (let n = 0; n < RUNS; n++) {
      const ctx = new OfflineAudioContext(1, RATE * SECONDS, RATE);
      window.AudioContext = function () { return ctx; };
      for (const k of ['x', 'm', 'nb', 'fan', 'air', 'lo', 'nx']) delete A[k];
      A.on = true; A.init(); play(A);
      const d = (await ctx.startRendering()).getChannelData(0);
      for (let i = 0; (i + 1) * STEP <= d.length; i++) { let s = 0; for (let j = 0; j < STEP; j++) s += d[i * STEP + j] ** 2; power[i] = (power[i] ?? 0) + s / STEP / RUNS; }
      // 過零次數可以看出音高
      for (let i = 1; i < d.length; i++) if (d[i - 1] < 0 !== d[i] < 0) zero += 1 / RUNS;
    }
    out[name] = { rms: power.map(v => +Math.sqrt(v).toFixed(5)), zero };
  }
  window.AudioContext = Real;
  await post('/golden/audio.json', JSON.stringify(out) + '\n');
  await log(`音效 ${Object.keys(out).length} 種`);
}

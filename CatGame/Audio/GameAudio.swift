import AVFAudio
import Foundation

/// 遊戲用到的全部聲音，都是即時合成。呼叫 start() 之前不會發聲。
final class GameAudio {
    private let engine = AVAudioEngine()
    private var synth: Synth?
    private(set) var isOn = true
    private var observer: NSObjectProtocol?
    private var isPaused = false

    // 背景音樂與蟲鳴的排程
    private var beat = 0, nextBeat = 0.0, cricketWait = 0.0

    /// 供測試使用：直接接上合成核心，不開啟音訊裝置。
    convenience init(offline synth: Synth) { self.init(); self.synth = synth }
    init() {}

    func start() {
        if synth != nil { if observer != nil, !engine.isRunning { startEngine() }; return }
        let rate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        let core = Synth(sampleRate: rate > 0 ? rate : 48000)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: core.sampleRate, channels: 1) else { return }
        let node = Self.makeNode(core, format)
        engine.attach(node)
        do { try engine.connectNode(node, to: engine.mainMixerNode, format: format) } catch { NSLog("音訊節點無法連接：%@", String(describing: error)); return }
        synth = core
        core.setMaster(isOn ? 0.8 : 0)
        // 換耳機或喇叭時，系統會停下引擎，要重新啟動
        observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.startEngine() }
        }
        startEngine()
    }
    private func startEngine() {
        guard !isPaused else { return }
        do { try engine.start() } catch { NSLog("音訊引擎無法啟動：%@", String(describing: error)) }
    }
    /// 音訊執行緒會呼叫這個區塊，所以不能綁在主執行緒上。
    /// Apple 只對 C／C++ 保證即時安全，因此 Synth 的計算路徑刻意不配置記憶體、不上鎖。
    private nonisolated static func makeNode(_ core: Synth, _ format: AVAudioFormat) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { @Sendable _, _, _, list in
            for b in UnsafeMutableAudioBufferListPointer(list) { core.render(into: UnsafeMutableBufferPointer(b)) }
            return noErr
        }
    }

    /// 視窗看不見時暫停，避免在背景發聲。
    func setPaused(_ paused: Bool) {
        isPaused = paused
        guard observer != nil else { return }
        if paused { engine.pause() } else { startEngine() }
    }
    func toggleMute() { isOn.toggle(); synth?.setMaster(isOn ? 0.8 : 0) }

    // MARK: 基本音源

    func tone(_ f0: Double, _ f1: Double, _ duration: Double, _ volume: Double, _ wave: Waveform = .sine, delay: Double = 0, musicBus: Bool = false) {
        synth?.tone(f0, f1, duration, volume, wave, delay: delay, musicBus: musicBus)
    }
    func noise(_ frequency: Double, _ duration: Double, _ volume: Double, _ kind: FilterKind = .bandpass, q: Double = 1.2) {
        synth?.noiseBurst(frequency, duration, volume, kind, q: q)
    }

    // MARK: 音效

    func click() { noise(2600, 0.04, 0.5); tone(900, 300, 0.04, 0.12, .square) }
    func key() { noise(1500 + .random(in: 0..<1400), 0.05, 0.42, .bandpass, q: 2.5); noise(320, 0.06, 0.3) }
    func step() { noise(190 + .random(in: 0..<60), 0.11, 0.32, .lowpass) }
    func wood() { tone(170, 110, 0.16, 0.25, .triangle); noise(420, 0.12, 0.25) }
    func slide() { noise(800, 0.45, 0.16, .bandpass, q: 0.7) }
    func motor() { tone(92, 104, 1.5, 0.07, .sawtooth) }
    func pop() { tone(420, 980, 0.13, 0.25) }
    func meow(_ v: Double = 1) { tone(620, 980, 0.16, 0.16 * v, .triangle); tone(980, 520, 0.34, 0.16 * v, .triangle, delay: 0.15) }
    func drip() { tone(900, 1500, 0.06, 0.06) }
    func chime() { for (i, f) in [523.0, 659, 784, 1047].enumerated() { tone(f, f, 0.9, 0.12, delay: Double(i) * 0.12) } }
    func water(_ t: Double, _ v: Double) { noise(1100, t, v, .bandpass, q: 0.5); noise(2600, t, v * 0.5, .bandpass, q: 0.6) }
    func pour() { water(1.6, 0.12); for i in 0..<6 { tone(300 + Double(i) * 60, 420 + Double(i) * 70, 0.12, 0.03, delay: Double(i) * 0.2) } }
    func bell(_ f: Double = 1568, _ v: Double = 0.07) { tone(f, f, 1.4, v); tone(f * 2.76, f * 2.76, 0.7, v * 0.35) }

    // MARK: 持續的聲音

    func update(_ dt: Double, fan: Double, air: Double, music: Double, room: RoomID, timeOfDay: TimeOfDay) {
        guard let synth else { return }
        synth.setLoops(fan: fan, air: air, music: music)
        ambience(dt, room, timeOfDay)
        if music > 0 { scheduleMusic(synth.currentTime) }
    }
    func fadeOutLoops() { synth?.setLoops(fan: 0, air: 0, music: 0) }

    /// 白天與黃昏的鳥叫、黃昏與夜晚的蟲鳴；離窗戶越遠越小聲
    private func ambience(_ dt: Double, _ room: RoomID, _ t: TimeOfDay) {
        let distance: [RoomID: Double] = [.balc: 1, .study: 0.35, .bed: 0.4, .living: 0.4], k = distance[room] ?? 0.12
        if t != .night, .random(in: 0..<1) < dt * (t == .dusk ? 0.12 : 0.4) {
            let f = 2400 + Double.random(in: 0..<900)
            for i in 0..<Int.random(in: 2...5) { tone(f, f * 1.25, 0.07, 0.035 * k, delay: Double(i) * 0.11) }
        }
        guard t != .day else { return }
        cricketWait -= dt
        if cricketWait < 0 {
            cricketWait = .random(in: 0.9..<2.3)
            for i in 0..<4 { tone(4300, 4250, 0.03, 0.012 * k * (t == .night ? 1 : 0.5), .square, delay: Double(i) * 0.055) }
        }
    }

    private static let chords = [[261.6, 329.6, 392, 493.9], [220, 261.6, 329.6, 392], [174.6, 220, 261.6, 329.6], [196, 246.9, 293.7, 349.2]]
    /// 即時編排的背景音樂：先排好接下來 0.3 秒
    private func scheduleMusic(_ now: Double) {
        if nextBeat < now { nextBeat = now + 0.05 }
        while nextBeat < now + 0.3 {
            let b = beat, wait = nextBeat - now, chord = Self.chords[b / 8 % 4]
            beat += 1
            if b % 8 == 0 || b % 8 == 5 {
                for (i, f) in chord.enumerated() { tone(f, f * 0.999, 1.7, 0.055, .triangle, delay: wait + Double(i) * 0.018, musicBus: true) }
                tone(chord[0] / 2, chord[0] / 2, 0.8, 0.16, delay: wait, musicBus: true)
            }
            if .random(in: 0..<1) < 0.42 { tone(chord.randomElement()! * 2, chord[0] * 2, 0.6, 0.035, delay: wait, musicBus: true) }
            if b % 4 == 0 { tone(120, 45, 0.18, 0.3, delay: wait, musicBus: true) }
            nextBeat += b % 2 == 1 ? 0.31 : 0.37
        }
    }
}

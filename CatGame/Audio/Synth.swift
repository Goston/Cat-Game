import Foundation
import Synchronization

nonisolated enum Waveform { case sine, square, triangle, sawtooth }
nonisolated enum FilterKind { case lowpass, bandpass, highpass }

/// 即時合成核心。主執行緒把聲音指令放進環狀佇列，音訊執行緒取出後逐樣本計算。
/// 音訊執行緒的路徑不配置記憶體、不上鎖。
nonisolated final class Synth: @unchecked Sendable {
    /// 一個正在發聲（或等待發聲）的聲音；全部是純數值，可以直接複製。
    struct Voice {
        var active = false
        var startFrame = 0
        var isNoise = false, toMusicBus = false
        var wave = Waveform.sine
        // 振盪器
        var phase = 0.0, increment = 0.0, incrementRatio = 1.0
        // 噪音與濾波器
        var noiseIndex = 0
        var filter = Biquad()
        // 音量包絡：起音 → 衰減 → 收尾
        var gain = 0.0, attackRatio = 1.0, decayRatio = 1.0
        var attackLeft = 0, decayLeft = 0, tailLeft = 0
    }

    /// 二階濾波器，係數與 Web Audio 的 BiquadFilterNode 相同。
    struct Biquad {
        var b0 = 1.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0

        init() {}
        init(_ kind: FilterKind, frequency: Double, q: Double, sampleRate: Double) {
            let w = 2 * Double.pi * min(frequency, sampleRate / 2) / sampleRate, c = cos(w)
            // 低通與高通的 Q 以分貝表示，帶通則是線性值
            let alpha = sin(w) / (2 * (kind == .bandpass ? q : pow(10, q / 20))), a0 = 1 + alpha
            switch kind {
            case .lowpass: (b0, b1, b2) = ((1 - c) / 2, 1 - c, (1 - c) / 2)
            case .highpass: (b0, b1, b2) = ((1 + c) / 2, -(1 + c), (1 + c) / 2)
            case .bandpass: (b0, b1, b2) = (alpha, 0, -alpha)
            }
            (a1, a2) = (-2 * c, 1 - alpha)
            b0 /= a0; b1 /= a0; b2 /= a0; a1 /= a0; a2 /= a0
        }
        mutating func process(_ x: Double) -> Double {
            let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            (x2, x1, y2, y1) = (x1, x, y1, y)
            return y
        }
    }

    let sampleRate: Double
    private let capacity = 1024, voiceCount = 192
    private let queue: UnsafeMutablePointer<Voice>
    private let voices: UnsafeMutablePointer<Voice>
    private let noise: UnsafeMutablePointer<Float>
    private let noiseLength: Int
    private let head = Atomic<Int>(0), tail = Atomic<Int>(0)
    private let rendered = Atomic<Int>(0)
    // 由主執行緒設定的目標音量（Float 的位元樣式）
    private let masterTarget = Atomic<UInt32>(Float(0.8).bitPattern), fanTarget = Atomic<UInt32>(0), airTarget = Atomic<UInt32>(0), musicTarget = Atomic<UInt32>(0)

    // 只有音訊執行緒會用到
    private var fanFilter, airFilter: Biquad
    private var fanGain = 0.0, airGain = 0.0, musicGain = 0.0, loopIndex = 0

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        queue = .allocate(capacity: capacity)
        queue.initialize(repeating: Voice(), count: capacity)
        voices = .allocate(capacity: voiceCount)
        voices.initialize(repeating: Voice(), count: voiceCount)
        noiseLength = Int(sampleRate * 2)
        noise = .allocate(capacity: noiseLength)
        for i in 0..<noiseLength { noise[i] = .random(in: -1..<1) }
        fanFilter = Biquad(.lowpass, frequency: 340, q: 0.9, sampleRate: sampleRate)
        airFilter = Biquad(.lowpass, frequency: 1400, q: 0.5, sampleRate: sampleRate)
    }
    deinit { queue.deallocate(); voices.deallocate(); noise.deallocate() }

    // MARK: 主執行緒

    /// 已經播放的秒數
    var currentTime: Double { Double(rendered.load(ordering: .relaxed)) / sampleRate }

    func setMaster(_ v: Double) { masterTarget.store(Float(v).bitPattern, ordering: .relaxed) }
    func setLoops(fan: Double, air: Double, music: Double) {
        fanTarget.store(Float(fan).bitPattern, ordering: .relaxed)
        airTarget.store(Float(air).bitPattern, ordering: .relaxed)
        musicTarget.store(Float(music).bitPattern, ordering: .relaxed)
    }

    /// 音高由 f0 滑到 f1，音量在 12 毫秒內升到 volume，再衰減到幾乎無聲。
    func tone(_ f0: Double, _ f1: Double, _ duration: Double, _ volume: Double, _ wave: Waveform, delay: Double, musicBus: Bool) {
        let attack = Int(0.012 * sampleRate), total = max(attack + 1, Int(duration * sampleRate))
        var v = Voice()
        v.wave = wave
        v.toMusicBus = musicBus
        v.increment = f0 / sampleRate
        v.incrementRatio = pow(f1 / f0, 1 / Double(total))
        v.gain = 0.0001
        v.attackLeft = attack
        v.attackRatio = pow(volume / 0.0001, 1 / Double(attack))
        v.decayLeft = total - attack
        v.decayRatio = pow(0.0001 / volume, 1 / Double(total - attack))
        v.tailLeft = Int(0.02 * sampleRate)
        enqueue(v, delay)
    }

    /// 經過濾波的噪音，音量一路衰減。
    func noiseBurst(_ frequency: Double, _ duration: Double, _ volume: Double, _ kind: FilterKind, q: Double) {
        let total = max(1, Int(duration * sampleRate))
        var v = Voice()
        v.isNoise = true
        v.noiseIndex = Int.random(in: 0..<noiseLength / 2)
        v.filter = Biquad(kind, frequency: frequency, q: q, sampleRate: sampleRate)
        v.gain = volume
        v.decayLeft = total
        v.decayRatio = pow(0.0001 / volume, 1 / Double(total))
        enqueue(v, 0)
    }

    private func enqueue(_ voice: Voice, _ delay: Double) {
        let t = tail.load(ordering: .relaxed)
        guard t - head.load(ordering: .acquiring) < capacity else { return } // 佇列滿了就放棄這個聲音
        var v = voice
        v.active = true
        v.startFrame = rendered.load(ordering: .relaxed) + Int(delay * sampleRate)
        queue[t % capacity] = v
        tail.store(t + 1, ordering: .releasing)
    }

    // MARK: 音訊執行緒

    func render(into out: UnsafeMutableBufferPointer<Float>) {
        let now = rendered.load(ordering: .relaxed)
        acceptCommands()
        out.update(repeating: 0)

        let fanTo = target(fanTarget), airTo = target(airTarget), musicTo = target(musicTarget), master = target(masterTarget)
        let loopRate = 1 - exp(-1 / (0.1 * sampleRate)), musicRate = 1 - exp(-1 / (0.3 * sampleRate))
        let musicStart = musicGain
        for i in 0..<out.count {
            fanGain += (fanTo - fanGain) * loopRate
            airGain += (airTo - airGain) * loopRate
            musicGain += (musicTo - musicGain) * musicRate
            let n = Double(noise[loopIndex])
            loopIndex = loopIndex + 1 == noiseLength ? 0 : loopIndex + 1
            out[i] = Float(fanFilter.process(n) * fanGain + airFilter.process(n) * airGain)
        }
        for k in 0..<voiceCount where voices[k].active { mix(&voices[k], out, now, musicStart, musicTo, musicRate) }
        for i in 0..<out.count { out[i] = max(-1, min(1, out[i] * Float(master))) }
        rendered.store(now + out.count, ordering: .relaxed)
    }

    private func target(_ a: borrowing Atomic<UInt32>) -> Double { Double(Float(bitPattern: a.load(ordering: .relaxed))) }

    private func acceptCommands() {
        var h = head.load(ordering: .relaxed)
        let t = tail.load(ordering: .acquiring)
        var slot = 0
        while h < t {
            while slot < voiceCount, voices[slot].active { slot += 1 }
            if slot < voiceCount { voices[slot] = queue[h % capacity] }
            h += 1
        }
        head.store(h, ordering: .releasing)
    }

    private func mix(_ v: inout Voice, _ out: UnsafeMutableBufferPointer<Float>, _ now: Int, _ musicStart: Double, _ musicTo: Double, _ musicRate: Double) {
        var bus = musicStart
        for i in 0..<out.count {
            bus += (musicTo - bus) * musicRate
            if now + i < v.startFrame { continue }
            var s: Double
            if v.isNoise {
                s = v.filter.process(Double(noise[v.noiseIndex]))
                v.noiseIndex = v.noiseIndex + 1 == noiseLength ? 0 : v.noiseIndex + 1
            } else {
                s = oscillator(v.wave, v.phase, v.increment)
                v.phase += v.increment
                if v.phase >= 1 { v.phase -= 1 }
            }
            s *= v.gain
            if v.attackLeft > 0 { v.attackLeft -= 1; v.gain *= v.attackRatio; v.increment *= v.incrementRatio }
            else if v.decayLeft > 0 { v.decayLeft -= 1; v.gain *= v.decayRatio; v.increment *= v.incrementRatio }
            else if v.tailLeft > 0 { v.tailLeft -= 1 }
            else { v.active = false; return }
            out[i] += Float(v.toMusicBus ? s * bus : s)
        }
    }

    private func oscillator(_ w: Waveform, _ p: Double, _ dp: Double) -> Double {
        switch w {
        case .sine: sin(2 * .pi * p)
        case .triangle: p < 0.25 ? 4 * p : p < 0.75 ? 2 - 4 * p : 4 * p - 4
        // 方波與鋸齒波在轉折處修平，避免高頻摺疊；係數讓音量與瀏覽器的帶限波形一致
        case .square: 0.848 * ((p < 0.5 ? 1 : -1) + smooth(p, dp) - smooth((p + 0.5).truncatingRemainder(dividingBy: 1), dp))
        case .sawtooth: 0.848 * ((p < 0.5 ? 2 * p : 2 * p - 2) - smooth((p + 0.5).truncatingRemainder(dividingBy: 1), dp))
        }
    }
    private func smooth(_ p: Double, _ dp: Double) -> Double {
        if p < dp { let t = p / dp; return t + t - t * t - 1 }
        if p > 1 - dp { let t = (p - 1) / dp; return t * t + t + t + 1 }
        return 0
    }
}

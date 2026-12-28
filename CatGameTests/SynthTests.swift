import Foundation
import Testing
@testable import CatGame

/// 合成器的輸出要和網頁版 Web Audio 算出來的一致。
struct SynthTests {
    private static let rate = 48000.0, seconds = 2.4, step = 480

    private func render(_ play: (GameAudio) -> Void) -> [Float] {
        let synth = Synth(sampleRate: Self.rate)
        play(GameAudio(offline: synth))
        var out: [Float] = []
        // 用不整齊的長度分段計算，確認跨緩衝區也連續
        let total = Int(Self.rate * Self.seconds)
        while out.count < total {
            var block = [Float](repeating: 0, count: min(out.count % 3 == 0 ? 512 : 333, total - out.count))
            block.withUnsafeMutableBufferPointer { synth.render(into: $0) }
            out += block
        }
        return out
    }

    private static let sounds: [(String, (GameAudio) -> Void)] = [
        ("sine", { $0.tone(440, 440, 0.6, 0.3) }), ("glide", { $0.tone(420, 980, 0.13, 0.25) }), ("triangle", { $0.tone(620, 980, 0.3, 0.3, .triangle) }), ("square", { $0.tone(520, 520, 0.3, 0.3, .square) }),
        ("sawtooth", { $0.tone(92, 104, 1.5, 0.3, .sawtooth) }), ("delayed", { $0.tone(440, 440, 0.3, 0.3, delay: 0.5) }),
        ("bandpass", { $0.noise(1100, 0.9, 0.5, .bandpass, q: 0.5) }), ("lowpass", { $0.noise(500, 1.2, 0.5, .lowpass) }), ("highpass", { $0.noise(3000, 0.5, 0.5, .highpass) }),
        ("chime", { $0.chime() }), ("bell", { $0.bell() }), ("meow", { $0.meow() }), ("pour", { $0.pour() }),
    ]

    @Test("音量變化與音高和網頁版相同")
    func matchesWebAudio() throws {
        let web = try JSONSerialization.jsonObject(with: Data(contentsOf: SceneFixture.resource("audio", "json"))) as! [String: [String: Any]]
        #expect(web.count == Self.sounds.count)
        for (name, play) in Self.sounds {
            let expected = (web[name]!["rms"] as! [NSNumber]).map(\.doubleValue), zero = (web[name]!["zero"] as! NSNumber).doubleValue
            // 噪音是隨機的，兩邊都取 8 次平均
            let runs = 8
            var power = [Double](repeating: 0, count: expected.count), crossings = 0.0
            for _ in 0..<runs {
                let out = render(play)
                #expect(out.allSatisfy { $0.isFinite && abs($0) <= 1 })
                for i in power.indices { power[i] += out[i * Self.step..<(i + 1) * Self.step].reduce(0) { $0 + Double($1 * $1) } / Double(Self.step * runs) }
                crossings += Double(zip(out, out.dropFirst()).count { ($0 < 0) != ($1 < 0) }) / Double(runs)
            }
            let rms = power.map { $0.squareRoot() }, noisy = ["bandpass", "lowpass", "highpass", "pour"].contains(name)
            // 整體能量
            let energy = (rms.reduce(0) { $0 + $1 * $1 } / expected.reduce(0) { $0 + $1 * $1 }).squareRoot()
            // 逐段音量的平均誤差（相對於最大音量）
            let error = zip(rms, expected).reduce(0) { $0 + abs($1.0 - $1.1) } / Double(rms.count) / expected.max()!
            print(String(format: "SYNTH %@ energy %.3f error %.4f pitch %.3f", name, energy, error, crossings / zero))
            #expect(abs(energy - 1) < (noisy ? 0.12 : 0.03), "\(name) 的音量比例是 \(energy)")
            #expect(error < (noisy ? 0.03 : 0.01), "\(name) 的音量變化誤差是 \(error)")
            if !noisy { #expect(abs(crossings / zero - 1) < 0.02, "\(name) 的音高比例是 \(crossings / zero)") }
        }
    }

    @Test("大量聲音同時播放也不會爆音或當掉")
    func overload() {
        let out = render { a in for i in 0..<2000 { a.tone(200 + Double(i), 300, 0.5, 0.3, .square) } }
        #expect(out.allSatisfy { $0.isFinite && abs($0) <= 1 })
        #expect(out.suffix(4800).allSatisfy { abs($0) < 0.001 }, "聲音結束後要安靜下來")
    }
}

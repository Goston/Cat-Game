import Metal

/// 可供取樣的貼圖來源：點陣圖（第一次使用時才上傳）或離屏畫布。
class TextureSource {
    fileprivate(set) var texture: MTLTexture?
    func resolve(_ device: MTLDevice) -> MTLTexture? { texture }
}

final class PixelTexture: TextureSource {
    let pixels: PixelBuffer
    init(_ pixels: PixelBuffer) { self.pixels = pixels }

    override func resolve(_ device: MTLDevice) -> MTLTexture? {
        if let texture { return texture }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: pixels.width, height: pixels.height, mipmapped: false)
        d.usage = .shaderRead
        texture = device.makeTexture(descriptor: d)
        pixels.data.withUnsafeBytes {
            texture?.replace(region: MTLRegionMake2D(0, 0, pixels.width, pixels.height), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: pixels.width * 4)
        }
        return texture
    }
}

final class RenderTarget: TextureSource {
    private(set) var width = 0, height = 0
    func resize(_ device: MTLDevice, _ w: Int, _ h: Int) {
        guard w != width || h != height else { return }
        (width, height) = (w, h)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        d.usage = [.shaderRead, .renderTarget]
        d.storageMode = .shared
        texture = device.makeTexture(descriptor: d)
    }
}

/// 一張素材：指向貼圖中的一塊區域，並保存由它衍生的影子、倒影等圖片。
final class Sprite {
    let source: PixelTexture
    let x, y, width, height: Int
    private var derived: [String: Sprite] = [:]

    init(source: PixelTexture, x: Int, y: Int, width: Int, height: Int) {
        self.source = source; self.x = x; self.y = y; self.width = width; self.height = height
    }
    convenience init(_ pixels: PixelBuffer) {
        self.init(source: PixelTexture(pixels), x: 0, y: 0, width: pixels.width, height: pixels.height)
    }

    var w: Double { Double(width) }
    var h: Double { Double(height) }

    /// 取出自己的像素（從圖集裁切）。
    func pixels() -> PixelBuffer {
        if x == 0, y == 0, width == source.pixels.width, height == source.pixels.height { return source.pixels }
        var p = PixelBuffer(width: width, height: height)
        for j in 0..<height {
            let s = ((y + j) * source.pixels.width + x) * 4
            p.data.replaceSubrange(j * width * 4..<(j + 1) * width * 4, with: source.pixels.data[s..<s + width * 4])
        }
        return p
    }

    /// 衍生圖只算一次。
    func derive(_ key: String, _ make: (PixelBuffer) -> PixelBuffer) -> Sprite {
        if let s = derived[key] { return s }
        let s = Sprite(make(pixels()))
        derived[key] = s
        return s
    }
    var mirrored: Sprite { derive("mirror") { $0.mirrored() } }
}

/// 由圖集載入的全部素材。
final class SpriteStore {
    static let shared = SpriteStore()
    private var sprites: [String: Sprite] = [:]
    /// 三個時段的房屋底圖
    let backgrounds: [Sprite]

    private init() {
        do {
            func url(_ name: String, _ ext: String) throws -> URL {
                guard let u = Bundle.main.url(forResource: name, withExtension: ext) else { throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: "\(name).\(ext)"]) }
                return u
            }
            let atlas = PixelTexture(try PixelBuffer(contentsOf: url("atlas", "png")))
            backgrounds = try (0..<3).map { Sprite(try PixelBuffer(contentsOf: url("bg\($0)", "png"))) }
            let table = try JSONDecoder().decode([String: [Int]].self, from: Data(contentsOf: url("atlas", "json")))
            sprites = table.mapValues { Sprite(source: atlas, x: $0[0], y: $0[1], width: $0[2], height: $0[3]) }
        } catch {
            fatalError("素材載入失敗：\(error)")
        }
    }

    subscript(name: String) -> Sprite {
        guard let s = sprites[name] else { fatalError("找不到素材 \(name)") }
        return s
    }
    func has(_ name: String) -> Bool { sprites[name] != nil }
}

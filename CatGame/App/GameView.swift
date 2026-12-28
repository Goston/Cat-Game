import MetalKit
import SwiftUI

/// 承載遊戲畫面的 Metal 視圖，並把鍵盤與滑鼠轉交給遊戲。
struct GameView: NSViewRepresentable {
    let game: Game

    func makeNSView(context: Context) -> GameNSView { GameNSView(game: game) }
    func updateNSView(_ view: GameNSView, context: Context) {}
}

final class GameNSView: MTKView, MTKViewDelegate {
    private let game: Game
    private var frames: FrameRenderer?
    private var lastFrame = 0.0
    private var occlusionObserver: NSObjectProtocol?, resignObserver: NSObjectProtocol?, screenObserver: NSObjectProtocol?

    init(game: Game) {
        self.game = game
        super.init(frame: .zero, device: nil)
        do {
            let f = try FrameRenderer(game: game)
            frames = f
            device = f.renderer.device
        } catch {
            fatalError("無法建立 Metal 繪圖環境：\(error)")
        }
        colorPixelFormat = .bgra8Unorm
        colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        delegate = self
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("點陣風格的家")
    }
    @available(*, unavailable) required init(coder: NSCoder) { fatalError("不支援從 Interface Builder 建立") }

    // MARK: 視窗

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        for o in [occlusionObserver, resignObserver, screenObserver].compactMap({ $0 }) { NotificationCenter.default.removeObserver(o) }
        (occlusionObserver, resignObserver, screenObserver) = (nil, nil, nil)
        guard let window else { return }
        window.makeFirstResponder(self)
        window.acceptsMouseMovedEvents = true
        preferredFramesPerSecond = window.screen?.maximumFramesPerSecond ?? 60
        // 視窗完全看不見時暫停，不耗電也不出聲
        occlusionObserver = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateVisibility() }
        }
        resignObserver = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.game.held.removeAll() }
        }
        // 移到另一台螢幕時改用那台的更新率
        screenObserver = NotificationCenter.default.addObserver(forName: NSWindow.didChangeScreenNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.preferredFramesPerSecond = self?.window?.screen?.maximumFramesPerSecond ?? 60 }
        }
    }
    private func updateVisibility() {
        let hidden = !(window?.occlusionState.contains(.visible) ?? false)
        guard hidden != isPaused else { return }
        isPaused = hidden
        lastFrame = 0
        game.sound.setPaused(hidden)
        if hidden, game.mode == .play { game.keep() }
    }

    // MARK: 每一格

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    func draw(in view: MTKView) {
        guard bounds.width > 0, bounds.height > 0, drawableSize.width > 0 else { return }
        let now = CACurrentMediaTime()
        game.viewport.width = bounds.width
        game.viewport.height = bounds.height
        game.viewport.density = drawableSize.width / bounds.width
        game.advance(lastFrame == 0 ? 0 : now - lastFrame)
        lastFrame = now
        guard let drawable = currentDrawable else { return }
        frames?.draw(to: drawable.texture, present: drawable)
    }

    // MARK: 鍵盤

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func keyDown(with event: NSEvent) {
        // 組合鍵留給選單
        if !event.modifierFlags.isDisjoint(with: [.command, .control, .option]) { return super.keyDown(with: event) }
        let scalar = event.characters?.unicodeScalars.first?.value ?? 0
        let isText = scalar >= 0x20 && scalar != 0x7f && !(0xf700...0xf8ff).contains(scalar)
        // 沒用到的按鍵也不往上傳，否則系統會發出警告聲
        game.keyDown(event.keyCode, isRepeat: event.isARepeat, isText: isText)
    }
    override func keyUp(with event: NSEvent) { game.keyUp(event.keyCode) }
    override func flagsChanged(with event: NSEvent) {
        // 按住 Command 時系統不會送出其他鍵的放開事件，先全部放開，角色才不會一直走
        if event.modifierFlags.contains(.command) { game.held.removeAll() }
        // 兩個 Shift 共用同一個旗標：旗標消失就代表兩邊都放開了
        let shifts: Set<UInt16> = [Key.leftShift, Key.rightShift]
        if !event.modifierFlags.contains(.shift) { game.held.subtract(shifts) } else if shifts.contains(event.keyCode) { game.held.insert(event.keyCode) }
        super.flagsChanged(with: event)
    }

    // MARK: 滑鼠

    private func location(_ event: NSEvent) -> (x: Double, y: Double) {
        let p = convert(event.locationInWindow, from: nil)
        return (p.x, bounds.height - p.y)
    }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let p = location(event)
        game.pointerDown(p.x, p.y)
    }
    override func mouseDragged(with event: NSEvent) { let p = location(event); game.pointerMoved(p.x, p.y) }
    override func mouseUp(with event: NSEvent) { let p = location(event); game.pointerUp(p.x, p.y) }
    override func mouseMoved(with event: NSEvent) {
        let p = location(event)
        guard bounds.contains(CGPoint(x: p.x, y: p.y)) else { return }
        if game.closeUp != nil { game.pointerMoved(p.x, p.y) }
        guard !ButtonHover.active else { return } // 游標由按鈕決定
        (game.closeUp == .scope ? NSCursor.openHand : game.isClickable(p.x, p.y) ? .pointingHand : .arrow).set()
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect], owner: self))
    }
}

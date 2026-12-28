import Foundation

/// 書桌螢幕上會打出來的程式碼。
nonisolated enum StudyCode {
    static let text = """
    package tw.home.study;

    import org.springframework.web.bind.annotation.*;

    /** 深夜十一點十分的書房 */
    @RestController
    @RequestMapping("/study")
    public class StudyController {

        private final StudyRoom room;
        private final CatFinder catFinder;

        public StudyController(StudyRoom room, CatFinder catFinder) {
            this.room = room;
            this.catFinder = catFinder;
        }

        /** 推開門，看看今晚的房間 */
        @GetMapping
        public RoomView enter() {
            return room.currentView();
        }

        /** 小紫又躲起來了，問問線索 */
        @GetMapping("/cat/clue")
        public Clue clue() {
            return catFinder.nextClue();
        }

        /** 坐太久了，把桌子升起來 */
        @PutMapping("/desk/{height}")
        public Desk raise(@PathVariable int height) {
            return room.desk().moveTo(height);
        }
    }

    // ── StudyRoom.vue ─────────────────────
    <script setup>
    import { computed, ref } from 'vue'

    const deskHeight = ref(74)
    const standing = computed(() => deskHeight.value > 100)

    // 站著寫程式，比較不會睡著
    function toggleDesk() {
      deskHeight.value = standing.value ? 74 : 108
    }
    </script>

    <template>
      <button @click="toggleDesk">
        目前 {{ deskHeight }} 公分
      </button>
    </template>

    // 夜深了，存檔，關燈，晚安。

    """
    static let length = text.count
}

extension StudyCode {
    /// 打到這裡以後，視窗標題換成第二個檔案
    static let secondFileStart = text.range(of: "// ── StudyRoom").map { text.distance(from: text.startIndex, to: $0.lowerBound) } ?? 0

    struct Token { let text: String; let color: RGB }
    /// 依序是註解、字串、標註（annotation）、關鍵字、標籤
    private static let colors: [RGB] = [0x8fae7c, 0xe2b56b, 0xe3c36a, 0xa9a0f0, 0x7fb6e8]
    private static let pattern = try! NSRegularExpression(pattern: #"(/\*\*.*?\*/|//.*$)|("[^"]*"|'[^']*')|(@[A-Za-z0-9_]+)|"#
        + #"(?<![A-Za-z0-9_])(package|import|public|private|class|final|return|this|new|const|function|from|int)(?![A-Za-z0-9_])|(</?[A-Za-z0-9_-]+|>)"#)

    /// 簡單的語法上色
    static func highlight(_ line: String) -> [Token] {
        let ns = line as NSString, plain: RGB = 0xd6d9ea
        var tokens: [Token] = [], at = 0
        for m in pattern.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
            if m.range.location > at { tokens.append(Token(text: ns.substring(with: NSRange(location: at, length: m.range.location - at)), color: plain)) }
            let group = (1...5).first { m.range(at: $0).location != NSNotFound } ?? 1
            tokens.append(Token(text: ns.substring(with: m.range), color: colors[group - 1]))
            at = m.range.location + m.range.length
        }
        if at < ns.length { tokens.append(Token(text: ns.substring(from: at), color: plain)) }
        return tokens
    }
}

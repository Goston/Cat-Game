# 小紫躲貓貓

紫色小貓公仔小紫又不見了。牠最會躲，整個家都是牠的地盤。

這是一款點陣風格的居家躲貓貓小遊戲，用 Swift 寫成的 macOS 原生 App。在八個房間裡走動、翻箱倒櫃，把小紫找出來；找齊以後牠會跟著你走，看完整本圖鑑就能打開大門，一起出門看結局。

![標題畫面](docs/screenshots/title.png)

| | |
|---|---|
| ![黃昏的書房，小紫躲在窗簾後面](docs/screenshots/study.png) | ![夜晚的客廳，小紫跟在身邊](docs/screenshots/living.png) |
| ![坐在書桌前寫程式](docs/screenshots/desk.png) | ![居家圖鑑](docs/screenshots/book.png) |
| ![結局：黃昏散步](docs/screenshots/ending-walk.png) | ![結局：山坡上看星星](docs/screenshots/ending-stars.png) |

## 特色

- 8 個房間、12 個躲藏點、99 件可以互動的物品，每一件都收在圖鑑裡
- 白天、黃昏、夜晚三個時段，窗光與影子的角度、長度跟著改變
- 可以彈電子琴、用望遠鏡找東西、換衣服、泡澡、坐下來寫程式
- 音樂與音效全部即時合成，沒有任何錄音檔
- 進度自動儲存；系統開啟「減少動態效果」時會減少動畫

## 系統需求

- macOS 27 以上
- Apple 晶片的 Mac

## 安裝

1. 到 [Releases](https://github.com/Goston/Cat-Game/releases/latest) 下載 `CatGame-<版本>-macos-arm64.zip` 並解壓縮。
2. 把「小紫躲貓貓」拖進「應用程式」。
3. 打開 App。第一次會被 macOS 擋下來，請看下面的說明。

> [!IMPORTANT]
> 這個 App 只有本機簽章，**沒有 Apple Developer ID 簽章，也沒有經過 Apple 公證**，所以第一次打開時 macOS 會阻擋。確定要執行的話，請依 [Apple 的說明](https://support.apple.com/zh-tw/guide/mac-help/mh40616/mac)操作：
>
> 1. 先打開一次 App，關掉警告。
> 2. 打開「系統設定」>「隱私權與安全性」，捲動到「安全性」。
> 3. 按「強制打開」，再輸入登入密碼。這個按鈕在你嘗試打開 App 後約一小時內有效。
>
> 不放心的話，可以自己從原始碼建置，做法在下面。

## 操作

| 按鍵 | 動作 |
|---|---|
| `W` `A` `S` `D` 或方向鍵 | 走動 |
| `Shift` | 快跑 |
| `E`、`空白鍵` 或 `Return` | 互動 |
| `Q` | 叫小紫 |
| `T` | 切換時段 |
| `B` | 圖鑑 |
| `Esc` | 離開特寫、站起來 |
| 滑鼠 | 點地板走過去，點物品直接使用；按住拖曳可以連續走動 |

按鍵以鍵盤上的實體位置判斷，開著注音輸入法也能玩。

## 從原始碼建置

需要 Xcode 27。不需要另外安裝套件，也不需要 Metal Toolchain。

```bash
git clone https://github.com/Goston/Cat-Game.git
```

用 Xcode 打開 `CatGame.xcodeproj` 按執行，或在專案資料夾裡用指令建置：

```bash
xcodebuild -project CatGame.xcodeproj -scheme CatGame -configuration Release -derivedDataPath build build
```

App 會在 `build/Build/Products/Release/`。執行測試：

```bash
xcodebuild -project CatGame.xcodeproj -scheme CatGame -derivedDataPath build test
```

## 技術

| 部分 | 做法 |
|---|---|
| 場景 | Metal，自製 2D 批次繪圖器，支援 `multiply`、`screen`、`color-dodge` 等混色 |
| 介面 | SwiftUI |
| 聲音 | `AVAudioEngine` 加上自製合成器：四種波形、噪音、二階濾波器 |
| 存檔 | `UserDefaults` |

```
CatGame/
  App/        程式入口、Metal 視圖、鍵盤與滑鼠
  Model/      房屋平面、物品、擺設、躲藏點、存檔
  Engine/     主迴圈、移動與尋路、互動、小紫跟隨、特寫、結局
  Render/     Metal 繪圖器、場景、燈光、窗光、特寫、結局背景
  Audio/      合成器、音效、環境音、音樂
  UI/         標題、遊戲中介面、圖鑑、結局字幕
CatGameTests/ 單元測試與基準圖
Tools/        素材與基準圖匯出工具、圖示產生工具
```

### 與網頁版的關係

這個遊戲原本是一個[單一 HTML 檔的網頁遊戲](https://claude.ai/artifact/UuLqj6kzuCRrMvHJaSUSng)，用 Canvas 2D 與 Web Audio 寫成，原始檔保留在 `Tools/WebReference/index.html`。原生版沒有使用任何網頁元件，玩法、畫面與文字以網頁版為準：

- **畫面**：測試會以相同的時間、位置與狀態畫出 83 個場景，和網頁版的截圖逐像素比對。目前 82 個場景有 99.5% 以上的像素每色差在 3 以內（滿分 255），剩下一個是 99.46%。
- **聲音**：13 種代表性音效和網頁版的離線輸出比對音量變化，單音音效另外比對音高。
- **資料**：物品、擺設、躲藏點與文字逐項核對。

兩個版本的進度不互通。

修改網頁版以後，可以重新匯出素材與基準圖（需要 Node.js 與 Google Chrome）：

```bash
node Tools/WebReference/export.mjs
```

## 授權

- 程式碼與美術素材採用 [MIT 授權](LICENSE)。
- 點陣字型不在 MIT 授權範圍內。它是 [Cubic 11（俐方體 11 號）](https://github.com/ACh-K/Cubic-11)的子集，採用 SIL Open Font License 1.1，全文在 [OFL.txt](CatGame/Resources/Font/OFL.txt)。

<p align="center">
  <img src="docs/icon.png" width="128" alt="Yukimachi Timer のアイコン">
</p>

<h1 align="center">Yukimachi Timer</h1>

<p align="center">時間がたつほど、町に雪が積もる。<br>雪の町のタイマー「ゆきまちタイマー」（macOS）</p>

---

## できること

- **町に雪が積もる** — はじめると雪が降りだし、屋根や地面に少しずつ積もって、終わるころには雪景色に
- **フリップ時計** — 残り時間が、パタパタめくれる札で出ます（隠すこともできます）
- **集中と休憩のくり返し** — 集中のあいだに積もった雪が、休憩のあいだにゆっくり溶けていきます
- **町の小さな鐘** — 時間になると「カンカンカンカン」。Mac の通知でも知らせます
- **昼と夜** — 夜にすると空が紺色になり、町の窓に灯りがともります

鐘の音も、町並みも、すべてコードの中で作っています。

## ダウンロード

[Releases](../../releases/latest) から `YukimachiTimer.zip` をダウンロードしてください。macOS 14 以降（Apple シリコン / Intel）。

Apple の有料の署名を受けていないため、**はじめて開くときだけ** Mac が確認の画面を出します。
一度開こうとしたあと、**システム設定 → プライバシーとセキュリティ** のいちばん下にある **「このまま開く」** を押してください。
くわしい手順は[配布ページ](https://crp45dy5w2-bit.github.io/YukimachiTimer/)にあります。

## 操作

| キー | すること |
| --- | --- |
| スペース | はじめる／一時停止／つづける |
| ⌘ . | やめる |
| ⌘ → | 集中・休憩を切り上げて次へ進む |
| ⌃ ⌘ F | 全画面にする／やめる |

はかっている途中に窓を閉じても、タイマーは続きます。Dock のアイコンを押すと窓が戻ります。

## 自分でビルドする

1. Xcode（16 以降）で `YukimachiTimer.xcodeproj` を開く
2. ⌘R で実行

コマンドでビルドする場合:

```bash
xcodebuild -project YukimachiTimer.xcodeproj -scheme YukimachiTimer -configuration Release build
```

## フォルダの中身

| 場所 | 中身 |
| --- | --- |
| `YukimachiTimer/YukimachiTimerApp.swift` | 画面とボタン（SwiftUI） |
| `YukimachiTimer/TimerStore.swift` | 時間をはかるしくみと、雪の量 |
| `YukimachiTimer/FlipClock.swift` | フリップ時計 |
| `YukimachiTimer/CityscapeView.swift` | 町並みと、積もった雪 |
| `YukimachiTimer/SnowView.swift` | 降る雪 |
| `YukimachiTimer/Bell.swift` | 鐘の音の合成 |
| `docs/` | 配布ページ（GitHub Pages） |
| `Tools/make_icon.swift` | アイコンを描くスクリプト |
| `Tools/package_free.sh` | 配布用の zip を作るスクリプト |

姉妹アプリ：雪の町で書くエディタ [Yukimachi](https://github.com/crp45dy5w2-bit/Yukimachi)、雪の町で読む青空文庫 [Yukimachi Bunko](https://github.com/crp45dy5w2-bit/YukimachiBunko)

## ライセンス

[MIT License](LICENSE)

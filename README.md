# FrameTap

原生 macOS 影片抽幀工具——**不需 ffmpeg、免裝任何系統工具**。

`FrameTap` 只用 Apple 的 **AVFoundation** 框架與 Xcode 內建的 Swift 工具鏈，把影片
（`.mp4` / `.mov`、H.264 / HEVC）轉成一連串 PNG / JPEG 影格。它是為了把影格餵給 LLM
視覺模型而做的（例如逐格逆向 UI 動畫）——這件大家通常為了它而拖進整個 ffmpeg 的窄差事。

說明網頁：<https://unpxretw.github.io/FrameTap/>（概觀、常用範例與指令參考）

## 為什麼

「影片 → 影格」的業界標準是 `ffmpeg`，但你其實只用到它的一個 filter（`-vf fps=N`）。在
macOS 上，`AVAssetImageGenerator` 原生就能做同一件事，而且抽幀時間**精確**（zero
tolerance、不 snap 到 keyframe），免安裝、免 Homebrew、免 40 MB 二進位檔。

取捨：AVFoundation 解 H.264 / HEVC（多數平台、包含 X / Twitter 給的就是這個），但
**不解 VP9 / webm**。那類來源請改用 ffmpeg。

## 安裝

從 [Releases](../../releases) 下載二進位檔，或從原始碼編譯：

```bash
git clone https://github.com/UnpxreTW/FrameTap.git
cd FrameTap
swift build -c release
cp .build/release/frametap /usr/local/bin/   # 或任何在 $PATH 上的位置
```

需要 macOS 13 以上。

### Shell 自動補完

`frametap --generate-completion-script <shell>` 會把補完檔印到標準輸出，`<shell>` 可填 `zsh`、`bash` 或 `fish`。
影片參數只補 `.mp4`、`.mov` 檔與資料夾，`--out` 只補資料夾。副檔名區分大小寫，`.MOV` 這類大寫的檔名不算符合。
在 zsh，影片參數或 `--out` 找不到符合的項目時，會改列所有檔案，大寫副檔名的影片這時才會出現。

zsh：

```bash
mkdir -p ~/.zfunc
frametap --generate-completion-script zsh > ~/.zfunc/_frametap
```

在 `~/.zshrc` 加上下面兩行，再重開終端機：

```bash
fpath=(~/.zfunc $fpath)
autoload -Uz compinit && compinit
```

bash：

```bash
frametap --generate-completion-script bash > ~/.frametap-completion.bash
```

在 `~/.bash_profile` 加上下面這行，再重開終端機。原本用 `~/.bash_login` 或 `~/.profile` 的，加到原本那個檔，不要另外新增 `~/.bash_profile`：

```bash
source ~/.frametap-completion.bash
```

fish：

```bash
mkdir -p ~/.config/fish/completions
frametap --generate-completion-script fish > ~/.config/fish/completions/frametap.fish
```

## 用法

```bash
frametap <影片> [選項]
```

```bash
# 在 0:02–0:03 區間以 60fps 抽 60 幀（精確檢視 easing）
frametap clip.mp4 --start 0:02 --end 0:03 --fps 60

# 整支影片、512px 寬 PNG，輸出到 ./clip-frames/
frametap clip.mp4
```

| 選項 | 預設 | 說明 |
| --- | --- | --- |
| `--start <S>` | `0` | `S` / `MM:SS` / `HH:MM:SS` |
| `--end <S>` | 影片結尾 | |
| `--fps <N>` | `30` | 每秒目標影格數 |
| `--max-frames <N>` | `100` | 輸出張數硬上限；`interval` 模式超過時自動降 fps 均勻鋪滿，`still` 模式見下節 |
| `--width <PX>` | `512` | 輸出寬度、高度依比例自動 |
| `--format <fmt>` | `png` | `png` 或 `jpg` |
| `--quality <0-1>` | `0.9` | 僅 jpg |
| `--out <DIR>` | `<影片>-frames` | 輸出目錄 |
| `--mode <mode>` | `interval` | `interval`（等時間間隔）或 `still`（畫面停下來才取，見下節） |
| `-h`, `--help` | | 顯示說明 |

影格命名為 `frame_%04d_t<秒>.<副檔名>`、時間戳對齊**原始影片**時間軸；工具會把影格路徑
以 markdown 清單印到 stdout，方便 agent 依序讀取。

工具只讀指定的那一個檔案：QuickTime 影片若帶指向其他檔案的資料參照，參照一律不跟隨，這類影片取不到影格。

## 靜止畫面模式（`--mode still`）

給帶動畫的簡報類影片用：內容出現或換頁時畫面在動，動畫跑完、畫面停下來的那一格才是要的資料。
`--mode still` 先把區間掃過一遍，找出畫面靜止的區段，每段取一張。

```bash
# 每個場景只取最後一個靜止段（預設）
frametap slides.mp4 --mode still

# 每個靜止段都取
frametap slides.mp4 --mode still --every-still
```

做法：

1. 每秒取 6 格、縮到 96 px 寬，只看亮度，算相鄰兩格的平均絕對差（0–1）。
2. 門檻預設依這支影片的差異分布自動定：差異值取對數後分成「靜止」與「變動」兩群，兩群分不開時
   改用固定值 0.006。可用 `--still-threshold` 指定。
3. 差異連續低於門檻、且持續至少 0.8 秒的區段算一個靜止段。
4. 相鄰兩個靜止段的代表格比較變動區塊（8 × 8 px）的比例，達 70% 算換了場景；預設每個場景只輸出最後
   一個靜止段（同一張畫面上逐步出現的內容，最後一段最完整）。
5. 選出的張數超過 `--max-frames`（預設 100）時，把選出的清單依序切成上限數量的等長區間、每個區間留正中間
   那一張，並在 stderr 印一行選出與留下的張數。
6. 每個要輸出的靜止段取段長 80% 位置那一格，照 `--width` 與 `--format` 以精確取格輸出。

診斷訊息（實際門檻與來源、掃描格數、靜止段數、選出張數）印到 stderr。這個模式不使用 `--fps`；
`--max-frames`、`--start`、`--end`、`--width`、`--format`、`--quality`、`--out` 照常生效。

| 選項 | 預設 | 說明 |
| --- | --- | --- |
| `--still-threshold <0-1>` | 自動 | 相鄰掃描格的亮度差低於此值算靜止 |
| `--min-still <S>` | `0.8` | 靜止段的最短秒數 |
| `--scene-change <0-1>` | `0.7` | 相鄰靜止段的變動區塊比例達此值算換場景 |
| `--every-still` | | 每個靜止段都輸出，不只每個場景的最後一段 |

這四個選項只能搭配 `--mode still`。

已知限制（目前只針對「文字不動、背景慢慢動、換頁時整面大幅變化」這類短片調過）：

- 背景完全靜止、內容逐條出現的投影片：同一張投影片上逐條出現的內容可能被當成同一個場景合併，
  只留最後一張；需要每一步都留時用 `--every-still`。
- 畫面裡有講者小視窗、游標或進度條一直在動：會讓差異一直高於門檻、切不出靜止段。
- 螢幕操作示範：畫面變化小而零碎，門檻與場景判定都沒有針對它調整。
- 可變幀率的螢幕錄影：靜止時可能沒有新影格，不在這一版的調整範圍內。
- 畫面裡嵌影片或動圖：嵌入的區域一直在動，同講者小視窗。
- 10 位元 HEVC：不在這一版的調整範圍內。
- 長片會慢：掃描每一格都是精確取格（從最近的 keyframe 解碼），耗時大致與片長成正比。

## 開發

純 Swift Package，不需 Xcode 專案：

```bash
swift build   # 建置（含 SwiftStyleLint plugin 自動掃 house-style，違規印 warning、預設不擋 build）
swift test    # 跑 FrameTapKit 的單元測試
```

格式化（[SwiftStyleKit](https://github.com/UnpxreTW/SwiftStyleKit) 的 SwiftFormat 包裝）：

```bash
swift package plugin --allow-writing-to-package-directory format-source-code
```

產生說明網頁（DocC 靜態網站；指令參考由程式的參數定義產生，不手寫）：

```bash
bash scripts/build-docs.sh   # 輸出到 .build/docs-site
```

CI（GitHub Actions）：`build.yml` 每次 PR／push main 跑 `swift build`；`test.yml` 跑 `swift test`；
`reuse.yml` 檢查 REUSE／SPDX 授權合規；`release.yml` 在打 tag 時建置 arm64 二進位並發 GitHub Release；
`docs.yml` 在 PR 產生說明網頁確認沒有錯誤，在 main 上執行時發佈到 GitHub Pages。

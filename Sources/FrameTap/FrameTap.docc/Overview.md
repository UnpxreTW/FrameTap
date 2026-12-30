# FrameTap

原生 macOS 影片取格工具：把 `.mp4`、`.mov` 影片轉成一連串 PNG 或 JPEG 影格，不需要 ffmpeg。

@Metadata {
	@TechnologyRoot
}

## 概觀

FrameTap 是指令列工具，指令名稱是 `frametap`。它用 macOS 內建的 AVFoundation 解碼 H.264 與 HEVC 影片，依指定的時間點精確取格，並把每張影格的路徑與時間以 Markdown 清單印到標準輸出，方便其他程式或視覺模型依序讀取。

取格方式有兩種：

- `interval`（預設）：在區間內等時間間隔取格，適合逐格檢視動畫。
- `still`：只在畫面停下來時取格，適合帶動畫的簡報類影片。

### 為什麼做這個工具

它是為了把影格交給視覺模型而做的，例如逐格分析 UI 動畫。這件事通常會用 `ffmpeg`，但只用得到它的一個濾鏡（`-vf fps=N`）。在 macOS 上，`AVAssetImageGenerator` 就能做同一件事，而且取格時間精確（容忍度設為零，不會改取鄰近的 keyframe），不必安裝 Homebrew 或約 40 MB 的執行檔。

代價是能讀的格式比較少：AVFoundation 能解 H.264 與 HEVC，不能解 VP9 與 WebM。包括 X 在內，多數平台提供的影片都是 H.264 或 HEVC；VP9 與 WebM 的影片請改用 `ffmpeg`。

### 安裝

需要 macOS 13 以上。

從 [Releases](https://github.com/UnpxreTW/FrameTap/releases) 下載壓縮檔，解開後把 `frametap` 放到 `$PATH` 上的任一目錄。壓縮檔裡的執行檔只供 Apple Silicon（arm64）使用；Intel Mac 請從原始碼編譯：

```bash
git clone https://github.com/UnpxreTW/FrameTap.git
cd FrameTap
swift build -c release
cp .build/release/frametap /usr/local/bin/
```

### 常用範例

整支影片取格，輸出到目前目錄下的 `clip-frames`：

```bash
frametap clip.mp4
```

在 0:02 到 0:03 之間以每秒 60 格取格，逐格檢視動畫：

```bash
frametap clip.mp4 --start 0:02 --end 0:03 --fps 60
```

簡報類影片只取畫面停下來的那幾格，存成 JPEG：

```bash
frametap slides.mp4 --mode still --format jpg --out slides
```

各選項的預設值與影格的命名方式見 <doc:Options>，程式產生的完整清單見 <doc:frametap>。內容不一致時，以 `frametap --help` 列出的為準。

## Topics

### 使用說明

- <doc:Options>
- <doc:StillMode>
- <doc:ShellCompletion>

### 指令參考

- <doc:frametap>

### 開發

- <doc:Development>

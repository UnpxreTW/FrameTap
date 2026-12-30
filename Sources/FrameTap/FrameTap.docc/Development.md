# 開發

建置、測試、格式化，以及產生說明網頁。

## 概觀

FrameTap 是純 Swift Package，不需要 Xcode 專案：

```bash
swift build   # 建置；SwiftStyleLint 外掛會一併檢查程式風格，違規印警告，預設不擋建置
swift test    # 執行測試
```

### 格式化

使用 [SwiftStyleKit](https://github.com/UnpxreTW/SwiftStyleKit) 包裝的 SwiftFormat：

```bash
swift package plugin --allow-writing-to-package-directory format-source-code
```

### 說明網頁

說明網頁是 DocC 產生的靜態網站，指令參考由程式的參數定義產生，不手寫：

```bash
bash scripts/build-docs.sh   # 輸出到 .build/docs-site
```

### README 的介紹圖

README 最上面的圖會依語言顯示英文或繁體中文。文字在 `docs/readme/frametap.json`，改完後重新產生：

```bash
python3 docs/readme/readme_intro.py docs/readme/frametap.json docs/readme
```

改了 `height` 時，`README.md` 圖片標籤的 `height` 也要改成同一個值。

### CI

| 工作流程 | 做什麼 |
| --- | --- |
| `build.yml` | 每次 PR 與推送到 `main` 時執行 `swift build` |
| `test.yml` | 執行 `swift test` |
| `reuse.yml` | 檢查 REUSE／SPDX 授權標示 |
| `release.yml` | 打 tag 時建置 arm64 執行檔，並發佈 GitHub Release |
| `docs.yml` | PR 時產生說明網頁，確認沒有錯誤；在 `main` 上執行時發佈到 GitHub Pages |

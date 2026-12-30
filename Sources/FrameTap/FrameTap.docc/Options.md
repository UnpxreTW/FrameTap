# 選項與輸出

各選項的預設值、影格的命名方式，以及讀取檔案的限制。

## 概觀

```bash
frametap <影片> [選項]
```

| 選項 | 預設 | 說明 |
| --- | --- | --- |
| `--start <S>` | `0` | 起點，格式為 `S`、`MM:SS` 或 `HH:MM:SS` |
| `--end <S>` | 影片結尾 | 終點，格式同上 |
| `--fps <N>` | `30` | 每秒目標影格數 |
| `--max-frames <N>` | `100` | 輸出張數上限；`interval` 模式超過時自動降低 fps，讓影格平均分布在整個區間，`still` 模式見 <doc:StillMode> |
| `--width <PX>` | `512` | 輸出寬度，高度依比例自動計算 |
| `--format <fmt>` | `png` | `png` 或 `jpg` |
| `--quality <0-1>` | `0.9` | JPEG 品質，只用於 `jpg` |
| `--out <DIR>` | `<影片>-frames` | 輸出目錄 |
| `--mode <mode>` | `interval` | `interval`（等時間間隔）或 `still`（畫面停下來才取，見 <doc:StillMode>） |
| `-h`、`--help` | | 顯示說明 |

`--still-threshold`、`--min-still`、`--scene-change` 與 `--every-still` 只能搭配 `--mode still`，說明見 <doc:StillMode>。

### 影格的檔名與清單

影格命名為 `frame_%04d_t<秒>.<副檔名>`，時間對齊原始影片的時間軸。工具會把影格路徑以 Markdown 清單印到標準輸出，方便 agent 依序讀取。

### 只讀指定的檔案

工具只讀指定的那一個檔案。QuickTime 影片若帶有指向其他檔案的資料參照，參照一律不跟隨，這類影片取不到影格。

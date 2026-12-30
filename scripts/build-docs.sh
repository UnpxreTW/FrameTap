#!/bin/bash
# SPDX-FileCopyrightText: 2026 Unpxre (GitHub: UnpxreTW)
# SPDX-License-Identifier: MIT
#
# 產生說明網頁（靜態網站）。
# 用法：bash scripts/build-docs.sh [輸出目錄]，預設 .build/docs-site。CI 使用 Xcode 27.2。
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
output="${1:-$root/.build/docs-site}"
catalog="$root/Sources/FrameTap/FrameTap.docc"
reference="$catalog/frametap.md"

# 指令參考由程式的參數定義產生。先刪舊檔：外掛找不到對應的執行檔時會略過而不報錯。
rm -f "$reference"
swift package --package-path "$root" --allow-writing-to-package-directory generate-docc-reference --style docc
[ -s "$reference" ] || { echo "error: $reference was not generated" >&2; exit 1; }

# 外掛的輸出直接交給 DocC 會顯示錯誤的內容，先修正：
# - 參數名稱改成標題，並把 `--` 加上跳脫，否則會被排版成一個破折號（–）。
# - 說明文字裡的 `<` 與 `>` 加上跳脫，否則 `<video>` 會被當成 HTML 標籤而消失。
# - 去掉 `help` 子指令：外掛固定會列出，但 frametap 沒有子指令。
awk '
	/^## frametap\.help$/ { exit }
	/^```/ { fenced = !fenced }
	/^- term \*\*.*\*\*:$/ {
		sub(/^- term \*\*/, "### ")
		sub(/\*\*:$/, "")
		gsub(/--/, "\\-\\-")
		print
		next
	}
	!fenced && !/^<!--/ {
		gsub(/</, "\\<")
		gsub(/>/, "\\>")
	}
	{ print }
' "$reference" > "$reference.tmp"
mv "$reference.tmp" "$reference"
grep -q '^### \\-\\-' "$reference" || { echo "error: unexpected format in $reference" >&2; exit 1; }

# 兩個實驗選項：程式碼區塊加上複製鈕；內容直接寫進網頁，不執行 JavaScript 也讀得到。
xcrun docc convert "$catalog" \
	--enable-experimental-code-block-annotations \
	--experimental-transform-for-static-hosting-with-content \
	--fallback-display-name FrameTap \
	--fallback-bundle-identifier io.github.unpxretw.FrameTap \
	--transform-for-static-hosting \
	--hosting-base-path FrameTap \
	--warnings-as-errors \
	--output-path "$output"

# DocC 的內容都在 documentation/ 底下，網站首頁原本會顯示找不到頁面，改成轉到概觀頁。
cat > "$output/index.html" <<'HTML'
<!doctype html>
<html lang="zh-Hant-TW">
<head>
<meta charset="utf-8">
<meta http-equiv="refresh" content="0; url=documentation/overview/">
<title>FrameTap</title>
</head>
<body><a href="documentation/overview/">FrameTap 說明網頁</a></body>
</html>
HTML

# theme-settings.json 沒有側欄列與單行程式碼區塊的圓角設定，所以在每一頁另外加上樣式。
# 覆寫變數而不是直接設 border-radius：原本沒有圓角的元件才不會跟著改變。
# `sed -i ''` 是 macOS 內建版本的寫法，所以指定路徑。
style='<style>.head-wrapper,.technology-title,.sidenav-toggle,.sidenav-icon-wrapper{--border-radius:6px}.code-listing.single-line{--border-radius:15px}</style>'
find "$output" -name index.html -exec /usr/bin/sed -i '' "s|</head>|$style</head>|" {} +
while IFS= read -r page; do
	count="$(grep -oF "$style" "$page" | wc -l)" || true
	[ "$count" -eq 1 ] || { echo "error: expected exactly one style block in $page, found $count" >&2; exit 1; }
done < <(find "$output" -name index.html)

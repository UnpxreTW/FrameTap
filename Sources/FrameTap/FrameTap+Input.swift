//
//  FrameTap
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import AVFoundation
import Foundation
import FrameTapKit

extension FrameTap {

	/// 補完影片參數時列出的副檔名，含 `mp4` 與 `mov` 的每一種大小寫寫法。
	///
	/// zsh、bash、fish 比對副檔名都區分大小寫；fish 的補完檔把副檔名當成純文字，`[mM]` 這類寫法在 fish 不會生效，
	/// 所以逐一列出，不寫成萬用字元。
	internal static let completedVideoExtensions: [String] = [
		"mp4", "Mp4", "mP4", "MP4",
		"mov", "Mov", "mOv", "moV", "MOv", "MoV", "mOV", "MOV"
	]

	/// 開啟來源影片，並禁止它經由資料參照讀取任何其他檔案。
	///
	/// QuickTime 影片可以只帶指向別處的資料參照、不含影像資料本身；未設限制時，開一支外來的 `.mov`
	/// 實際解碼的可能是參照指到的另一支本機影片。這個工具只處理指定的那一個檔案，所以一律帶
	/// `AVURLAssetReferenceRestrictionsKey` 為 `forbidAll`，掃描與輸出共用這一個 asset。
	internal static func makeAsset(url: URL) -> AVURLAsset {
		let options: [String: Any] = [
			AVURLAssetReferenceRestrictionsKey: AVAssetReferenceRestrictions.forbidAll.rawValue
		]
		return AVURLAsset(url: url, options: options)
	}

	/// 以 24、30、60 kHz 和 90 kHz 的公倍數表示影格邊界，保留 1001/60000 秒等格距。
	/// 先四捨五入到最近的刻度，避免浮點誤差讓剛好落在格首的時間向下截斷到前一格。
	internal static func frameTime(seconds: Double) -> CMTime {
		let scale: CMTimeScale = 360_000_000
		guard let ticks: CMTimeValue = .init(exactly: (seconds * Double(scale)).rounded()) else {
			return CMTime(seconds: seconds, preferredTimescale: scale)
		}
		return CMTime(value: ticks, timescale: scale)
	}

	/// 把 `still` 模式選出的時間點收斂到 `maxFrames` 張內：超過時由 `OutputCap` 平均留下上限張數，
	/// 並在 stderr 印出選出與留下的張數。
	internal static func capStillTimestamps(_ timestamps: [Double], maxFrames: Int) -> [Double] {
		let kept: [Double] = OutputCap.keptIndices(count: timestamps.count, limit: maxFrames).map { index in
			timestamps[index]
		}
		if kept.count < timestamps.count {
			printError(
				"[frametap] still: \(timestamps.count) selected exceeds --max-frames \(maxFrames); "
					+ "keeping \(kept.count) evenly spaced"
			)
		}
		return kept
	}
}

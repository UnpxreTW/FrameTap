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

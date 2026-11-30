//
//  FrameTapKit
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import Foundation

// MARK: - StillSegmentDetector

/// 從相鄰取樣的差異序列找出畫面靜止的區段、決定每個場景要輸出哪一段的純函式命名空間，不碰 I/O。
///
/// 用於帶動畫的簡報類影片：內容逐項出現或換頁時差異升高，停下來後差異落到接近 0。
/// 差異序列由呼叫端以 ``LumaFrame/meanAbsoluteDifference(to:)`` 算出，第一筆沒有前一格可比、為 `nil`。
public enum StillSegmentDetector {

	// MARK: Public

	/// ``automaticThreshold(differences:)`` 分不出兩群時，呼叫端改用的固定門檻。
	public static let fallbackThreshold: Double = 0.006

	/// 自動門檻需要的最少有效差異值筆數；少於這個數量不估計。
	public static let minimumSampleCount: Int = 8

	/// 自動門檻要求的兩群平均倍數下限；低於這個倍數視為分不出兩群。
	public static let minimumClassMeanRatio: Double = 4

	/// 差異值取對數前的下限，避免完全相同的畫面（差異 0）取對數得到負無限大。
	public static let logarithmFloor: Double = 1e-5

	/// 找出差異值持續低於門檻、且持續時間夠長的靜止段。
	///
	/// 第 `i` 筆取樣「安靜」＝`differences[i]` 有值且**小於** `threshold`；第 0 筆不參與判定。
	/// 連續安靜的第 `i` 到第 `j` 筆形成一段，段的起點是 `i − 1`（安靜開始前的那一筆）、終點是 `j`；
	/// `times[j] − times[i − 1]` 大於等於 `minimumDuration` 時才成立。
	///
	/// - Important: `times` 與 `differences` 長度須相同，否則視為程式錯誤而中止。
	/// - Note: 序列中段的 `nil` 與非有限值（NaN、無限大）都不算安靜，會把靜止段截斷。
	/// - Parameters:
	///   - times: 各取樣的時間（秒），由小到大。
	///   - differences: 各取樣與前一筆的差異值，第一筆通常為 `nil`。
	///   - threshold: 判定安靜的差異門檻。
	///   - minimumDuration: 靜止段的最短持續時間（秒）。
	/// - Returns: 依時間先後排列的靜止段。
	public static func segments(
		times: [Double],
		differences: [Double?],
		threshold: Double,
		minimumDuration: Double
	) -> [StillSegment] {
		precondition(times.count == differences.count, "times and differences must have the same count")
		var result: [StillSegment] = []
		var index: Int = 1
		while index < times.count {
			guard isQuiet(differences[index], threshold: threshold) else {
				index += 1
				continue
			}
			var lastQuiet: Int = index
			while lastQuiet + 1 < times.count, isQuiet(differences[lastQuiet + 1], threshold: threshold) {
				lastQuiet += 1
			}
			let start: Int = index - 1
			if times[lastQuiet] - times[start] >= minimumDuration {
				result.append(StillSegment(startIndex: start, endIndex: lastQuiet))
			}
			index = lastQuiet + 1
		}
		return result
	}

	/// 把差異值分成「靜止」與「變動」兩群，估計兩群之間的門檻。
	///
	/// 差異值取 `log10(max(值, 1e-5))` 後排序，逐一嘗試切點 `k`（`1 ..< n`），取使
	/// `(k / n) × ((n − k) / n) × (低群平均 − 高群平均)²` 最大的第一個 `k`。門檻是切點兩側對數值中點的
	/// 10 次方，兩群平均的倍數是 `10^(高群平均 − 低群平均)`。
	///
	/// - Note: `nil` 與非有限值（NaN、無限大）略過不計。
	/// - Parameter differences: 差異序列，可直接傳入 ``segments(times:differences:threshold:minimumDuration:)``
	/// 用的同一份。
	/// - Returns: 估計結果；有效值少於 ``minimumSampleCount`` 筆、或兩群平均倍數小於
	/// ``minimumClassMeanRatio`` 時回傳 `nil`，呼叫端改用 ``fallbackThreshold``。
	public static func automaticThreshold(differences: [Double?]) -> AutomaticThreshold? {
		let logarithms: [Double] = differences
			.compactMap(\.self)
			.filter(\.isFinite)
			.map { value in log10(max(value, logarithmFloor)) }
			.sorted()
		guard logarithms.count >= minimumSampleCount else { return nil }
		let count: Double = .init(logarithms.count)
		let total: Double = logarithms.reduce(0, +)
		var lowSum: Double = 0
		var bestScore: Double = -.infinity
		var bestSplit: Int = 0
		var bestMeans: (low: Double, high: Double) = (0, 0)
		for split in 1 ..< logarithms.count {
			lowSum += logarithms[split - 1]
			let lowMean: Double = lowSum / Double(split)
			let highMean: Double = (total - lowSum) / Double(logarithms.count - split)
			let gap: Double = lowMean - highMean
			let score: Double = (Double(split) / count) * ((count - Double(split)) / count) * (gap * gap)
			if score > bestScore {
				bestScore = score
				bestSplit = split
				bestMeans = (lowMean, highMean)
			}
		}
		let classMeanRatio: Double = pow(10, bestMeans.high - bestMeans.low)
		guard classMeanRatio >= minimumClassMeanRatio else { return nil }
		return AutomaticThreshold(
			threshold: pow(10, (logarithms[bestSplit - 1] + logarithms[bestSplit]) / 2),
			classMeanRatio: classMeanRatio,
			lowCount: bestSplit,
			highCount: logarithms.count - bestSplit
		)
	}

	/// 依選擇方式決定要輸出哪些靜止段。
	///
	/// ``Selection/lastPerScene(sceneThreshold:)`` 時，第 `k` 段是該場景的最後一段＝`k` 是最後一段，或
	/// `changedBlockRatios[k]` 大於等於 `sceneThreshold`（下一段的代表格已換到另一張畫面）。
	///
	/// - Important: `changedBlockRatios` 的長度須為 `max(segmentCount − 1, 0)`，否則視為程式錯誤而中止。
	/// - Parameters:
	///   - segmentCount: 靜止段數量。
	///   - changedBlockRatios: 相鄰兩段代表格之間的變動區塊比例，由
	///   ``LumaFrame/changedBlockRatio(to:blockSize:changeLevel:)`` 算出；第 `k` 個是第 `k` 段與第 `k + 1` 段之間。
	///   - selection: 選擇方式。
	/// - Returns: 要輸出的段索引，由小到大。
	public static func selectedSegmentIndices(
		segmentCount: Int,
		changedBlockRatios: [Double],
		selection: Selection
	) -> [Int] {
		precondition(segmentCount >= 0, "segmentCount must not be negative")
		precondition(
			changedBlockRatios.count == max(segmentCount - 1, 0),
			"changedBlockRatios must have one fewer element than segmentCount"
		)
		switch selection {
		case .all:
			return Array(0 ..< segmentCount)
		case let .lastPerScene(sceneThreshold):
			return (0 ..< segmentCount).filter { index in
				index == segmentCount - 1 || changedBlockRatios[index] >= sceneThreshold
			}
		}
	}

	// MARK: Private

	/// 判斷一筆差異值是否安靜：有值、為有限值且小於門檻。
	private static func isQuiet(_ difference: Double?, threshold: Double) -> Bool {
		guard let value: Double = difference else { return false }
		return value.isFinite && value < threshold
	}
}

extension StillSegmentDetector {

	/// ``StillSegmentDetector/automaticThreshold(differences:)`` 的估計結果。
	public struct AutomaticThreshold {

		/// 估計出的門檻；差異值小於它的取樣算安靜。
		public let threshold: Double

		/// 高群平均除以低群平均的倍數（在對數尺度上相減後取 10 次方），越大代表兩群分得越開。
		public let classMeanRatio: Double

		/// 歸入低群（靜止）的有效差異值筆數。
		public let lowCount: Int

		/// 歸入高群（變動）的有效差異值筆數。
		public let highCount: Int
	}

	/// ``StillSegmentDetector/selectedSegmentIndices(segmentCount:changedBlockRatios:selection:)`` 的選擇方式。
	public enum Selection {

		/// 輸出全部靜止段。
		case all

		/// 每個場景只輸出最後一段：同一張畫面上內容逐項出現時，最後一段內容最完整。
		///
		/// `sceneThreshold` 是判定「下一段已換到另一張畫面」的變動區塊比例下限。
		case lastPerScene(sceneThreshold: Double = 0.7)
	}
}

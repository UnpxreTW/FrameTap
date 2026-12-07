//
//  FrameTapKit
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

// MARK: - OutputCap

/// 把已選出的輸出清單收斂到張數上限內的純函式命名空間，不碰 I/O。
///
/// 超過上限時不截掉尾巴，而是把清單依序切成上限數量的等長區間、每個區間取正中間那一筆，讓留下的項目仍分布在
/// 整份清單上。
public enum OutputCap {

	// MARK: Public

	/// 決定要留下清單中的哪些索引。
	///
	/// `count` 不大於 `limit` 時全部留下；否則第 `i` 個留下的索引是 `⌊(2i + 1) × count ÷ (2 × limit)⌋`，
	/// 也就是第 `i` 個等長區間的中點。區間長度不小於 1，所以留下的索引嚴格遞增、不重複。
	///
	/// - Parameters:
	///   - count: 清單長度，不得為負。
	///   - limit: 張數上限，須為正值。
	/// - Returns: 要留下的索引，由小到大，數量為 `min(count, limit)`。
	public static func keptIndices(count: Int, limit: Int) -> [Int] {
		precondition(count >= 0, "count must not be negative")
		precondition(limit > 0, "limit must be positive")
		guard count > limit else { return Array(0 ..< count) }
		return (0 ..< limit).map { index in
			Int((Double(2 * index + 1) * Double(count) / Double(2 * limit)).rounded(.down))
		}
	}
}

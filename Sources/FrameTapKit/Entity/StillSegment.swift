//
//  FrameTapKit
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

/// 取樣序列中一段畫面靜止的區間，以取樣索引表示。
///
/// `startIndex` 是靜止開始前的最後一筆取樣（它與下一筆之間已幾乎沒有差異），`endIndex` 是仍與前一筆
/// 幾乎相同的最後一筆取樣；兩端都包含在段內。
public struct StillSegment {

	/// 代表格在段內的相對位置：從起點算起、段長的 80% 處。
	///
	/// 取靠後的位置而不取中點：段首緊接在上一次變動之後，越靠段尾、離上一次變動越遠。
	public static let representativePosition: Double = 0.8

	/// 代表這一段的取樣索引，即 `startIndex + round(0.8 × (endIndex − startIndex))`。
	///
	/// - Note: 段長為整數時 `0.8 × 段長` 的小數部分只會是 0、0.2、0.4、0.6、0.8，不會剛好落在 0.5，
	/// 因此四捨五入的進位方向不影響結果。
	public var representativeIndex: Int {
		startIndex + Int((Self.representativePosition * Double(endIndex - startIndex)).rounded())
	}

	/// 段的起點索引（含）。
	public let startIndex: Int

	/// 段的終點索引（含），恆不小於 `startIndex`。
	public let endIndex: Int

	/// 以起點與終點索引建立靜止段。
	///
	/// - Important: `startIndex` 須為非負值且不大於 `endIndex`，否則視為程式錯誤而中止。
	/// - Parameters:
	///   - startIndex: 段的起點索引（含）。
	///   - endIndex: 段的終點索引（含）。
	public init(startIndex: Int, endIndex: Int) {
		precondition(startIndex >= 0 && startIndex <= endIndex, "StillSegment requires 0 <= startIndex <= endIndex")
		self.startIndex = startIndex
		self.endIndex = endIndex
	}
}

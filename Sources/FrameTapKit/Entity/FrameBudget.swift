//
//  FrameTapKit
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

/// 由區間長度、目標 fps 與幀數上限算出實際抽取的幀數，不碰 I/O。
///
/// 期望幀數以 `Double` 保留、不先轉成 `Int`：`--fps` 給極大的有限值時，`span * fps` 會超出 `Int`
/// 的範圍，`Int(_:)` 轉換會讓整個程式中止。這裡只在期望幀數能精確轉成 `Int` 時才轉換，超出上限
/// 或無法表示時一律取 `maxFrames`。
public struct FrameBudget {

	/// 給診斷訊息用的期望幀數文字：能以 `Int` 表示時印成整數，否則印 `Double` 的預設文字（如 `1e+19`）。
	public var requestedFramesText: String {
		guard let whole: Int = Int(exactly: requestedFrames) else { return "\(requestedFrames)" }
		return "\(whole)"
	}

	/// 期望幀數，即 `span * framesPerSecond` 四捨五入後的值，至少為 1；可能大於 `Int.max`。
	public let requestedFrames: Double

	/// 實際抽取的幀數，恆不大於建立時傳入的 `maxFrames`。
	public let frameCount: Int

	/// 期望幀數是否超過上限；為 `true` 時呼叫端需降低 fps，讓 `frameCount` 幀鋪滿整個區間。
	public let exceedsLimit: Bool

	/// 依區間長度、目標 fps 與上限算出幀數。
	///
	/// - Parameters:
	///   - span: 區間長度（秒），應為正值。
	///   - framesPerSecond: 目標每秒影格數。
	///   - maxFrames: 幀數上限，應為正值。
	public init(span: Double, framesPerSecond: Double, maxFrames: Int) {
		let requested: Double = max(1, (span * framesPerSecond).rounded())
		self.requestedFrames = requested
		if let whole: Int = Int(exactly: requested), whole <= maxFrames {
			self.frameCount = whole
			self.exceedsLimit = false
		} else {
			self.frameCount = maxFrames
			self.exceedsLimit = true
		}
	}
}

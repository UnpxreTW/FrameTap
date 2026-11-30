//
//  FrameTapKit
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

/// 一張以 8 位元亮度值表示的畫面，逐列排列（第 `y` 列第 `x` 欄位於 `pixels[y * width + x]`）。
///
/// 只承載比較所需的亮度，不碰檔案與解碼；呼叫端負責把影格縮放、轉成亮度後再建立。
public struct LumaFrame {

	// MARK: Public

	/// 畫面寬度（像素），恆為正值。
	public let width: Int

	/// 畫面高度（像素），恆為正值。
	public let height: Int

	/// 逐列排列的亮度值，長度恆為 `width * height`。
	public let pixels: [UInt8]

	/// 與另一張同尺寸畫面的平均絕對亮度差，正規化到 `0 ... 1`。
	///
	/// 全部像素相同時為 0，全黑對全白時為 1。
	///
	/// - Important: 兩張畫面須同尺寸，否則視為程式錯誤而中止。
	/// - Parameter other: 要比較的畫面。
	/// - Returns: 逐像素亮度差絕對值的平均，除以 255。
	public func meanAbsoluteDifference(to other: LumaFrame) -> Double {
		precondition(width == other.width && height == other.height, "LumaFrame sizes must match")
		var total: Int = 0
		for (lhs, rhs) in zip(pixels, other.pixels) {
			total += abs(Int(lhs) - Int(rhs))
		}
		return Double(total) / (255.0 * Double(width * height))
	}

	/// 與另一張同尺寸畫面相比、內容有變動的區塊所占比例。
	///
	/// 畫面從左上角切成 `blockSize` × `blockSize` 的區塊，右緣與下緣不足一整塊的像素不納入計算。
	/// 區塊內的平均絕對亮度差（正規化到 `0 ... 1`）**大於** `changeLevel` 時算變動。
	/// 這個比例量的是變動範圍、不是變動量，用來區分「同一張畫面上逐項出現的內容」與「換到另一張畫面」。
	///
	/// - Important: 兩張畫面須同尺寸、`blockSize` 須為正值，否則視為程式錯誤而中止。
	/// - Note: 畫面寬或高小於 `blockSize`、切不出任何完整區塊時回傳 0。
	/// - Parameters:
	///   - other: 要比較的畫面。
	///   - blockSize: 區塊邊長（像素）。
	///   - changeLevel: 判定區塊變動的平均絕對亮度差門檻（`0 ... 1`）。
	/// - Returns: 變動區塊數除以完整區塊總數。
	public func changedBlockRatio(to other: LumaFrame, blockSize: Int = 8, changeLevel: Double = 0.04) -> Double {
		precondition(width == other.width && height == other.height, "LumaFrame sizes must match")
		precondition(blockSize > 0, "blockSize must be positive")
		let columns: Int = width / blockSize
		let rows: Int = height / blockSize
		guard
			columns > 0,
			rows > 0
		else { return 0 }
		let blockScale: Double = 255.0 * Double(blockSize * blockSize)
		var changedBlocks: Int = 0
		for row in 0 ..< rows {
			for column in 0 ..< columns {
				let difference: Int = blockDifference(to: other, top: row * blockSize, left: column * blockSize, size: blockSize)
				if Double(difference) / blockScale > changeLevel {
					changedBlocks += 1
				}
			}
		}
		return Double(changedBlocks) / Double(columns * rows)
	}

	/// 以寬、高與逐列排列的亮度值建立畫面。
	///
	/// - Important: 寬、高須為正值，且 `pixels` 的長度須等於 `width * height`，否則視為程式錯誤而中止。
	/// - Parameters:
	///   - width: 畫面寬度（像素）。
	///   - height: 畫面高度（像素）。
	///   - pixels: 逐列排列的 8 位元亮度值。
	public init(width: Int, height: Int, pixels: [UInt8]) {
		precondition(width > 0 && height > 0, "LumaFrame requires a positive width and height")
		precondition(pixels.count == width * height, "LumaFrame pixel count must equal width * height")
		self.width = width
		self.height = height
		self.pixels = pixels
	}

	// MARK: Private

	/// 單一區塊內逐像素亮度差絕對值的總和。
	private func blockDifference(to other: LumaFrame, top: Int, left: Int, size: Int) -> Int {
		var total: Int = 0
		for line in top ..< top + size {
			let rowStart: Int = line * width
			for offset in rowStart + left ..< rowStart + left + size {
				total += abs(Int(pixels[offset]) - Int(other.pixels[offset]))
			}
		}
		return total
	}
}

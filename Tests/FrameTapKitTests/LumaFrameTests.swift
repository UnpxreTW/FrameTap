//
//  FrameTapKitTests
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import FrameTapKit
import Testing

// MARK: - LumaFrameTests

private final class LumaFrameTests {

	/// 完全相同的畫面差異為 0。
	@Test
	private func `identical frames have zero difference`() {
		let frame: LumaFrame = .filled(width: 4, height: 3, value: 128)
		#expect(frame.meanAbsoluteDifference(to: frame) == 0)
	}

	/// 全黑對全白差異為 1，交換比較順序結果相同。
	@Test
	private func `black against white has difference one`() {
		let black: LumaFrame = .filled(width: 4, height: 3, value: 0)
		let white: LumaFrame = .filled(width: 4, height: 3, value: 255)
		#expect(black.meanAbsoluteDifference(to: white) == 1)
		#expect(white.meanAbsoluteDifference(to: black) == 1)
	}

	/// 平均以全部像素為分母：四個像素中一個全黑對全白，差異為 0.25。
	@Test
	private func `difference averages over every pixel`() {
		let base: LumaFrame = .init(width: 2, height: 2, pixels: [0, 0, 0, 0])
		let changed: LumaFrame = .init(width: 2, height: 2, pixels: [255, 0, 0, 0])
		#expect(base.meanAbsoluteDifference(to: changed) == 0.25)
	}

	/// 相同畫面沒有變動區塊，全黑對全白每一塊都變動。
	@Test
	private func `ratio spans zero to one`() {
		let black: LumaFrame = .filled(width: 16, height: 16, value: 0)
		let white: LumaFrame = .filled(width: 16, height: 16, value: 255)
		#expect(black.changedBlockRatio(to: black) == 0)
		#expect(black.changedBlockRatio(to: white) == 1)
	}

	/// 16×16 畫面切成 4 個 8×8 區塊，只改其中一塊時比例為 1／4。
	@Test
	private func `one changed block counts as one over the block total`() {
		let base: LumaFrame = .filled(width: 16, height: 16, value: 0)
		let changed: LumaFrame = base.replacing(columns: 8 ..< 16, rows: 0 ..< 8, value: 255)
		#expect(base.changedBlockRatio(to: changed) == 0.25)
	}

	/// 右緣與下緣不足一整塊的像素不納入計算：12×12 畫面只有左上一個完整的 8×8 區塊。
	@Test
	private func `partial edge blocks are ignored`() {
		let base: LumaFrame = .filled(width: 12, height: 12, value: 0)
		let edgeOnly: LumaFrame = base.replacing(columns: 8 ..< 12, rows: 0 ..< 12, value: 255)
		let bottomOnly: LumaFrame = base.replacing(columns: 0 ..< 12, rows: 8 ..< 12, value: 255)
		let inside: LumaFrame = base.replacing(columns: 0 ..< 8, rows: 0 ..< 8, value: 255)
		#expect(base.changedBlockRatio(to: edgeOnly) == 0)
		#expect(base.changedBlockRatio(to: bottomOnly) == 0)
		#expect(base.changedBlockRatio(to: inside) == 1)
	}

	/// 區塊平均差須「大於」判定值才算變動：亮度差 51 正好是 0.2，差 52 才超過。
	@Test
	private func `block change level is exclusive`() {
		let base: LumaFrame = .filled(width: 8, height: 8, value: 0)
		let atLevel: LumaFrame = .filled(width: 8, height: 8, value: 51)
		let aboveLevel: LumaFrame = .filled(width: 8, height: 8, value: 52)
		#expect(base.changedBlockRatio(to: atLevel, changeLevel: 0.2) == 0)
		#expect(base.changedBlockRatio(to: aboveLevel, changeLevel: 0.2) == 1)
	}

	/// 預設判定值 0.04：亮度差 10（約 0.039）不算變動，差 11（約 0.043）算變動。
	@Test
	private func `default change level is four percent`() {
		let base: LumaFrame = .filled(width: 8, height: 8, value: 100)
		#expect(base.changedBlockRatio(to: .filled(width: 8, height: 8, value: 110)) == 0)
		#expect(base.changedBlockRatio(to: .filled(width: 8, height: 8, value: 111)) == 1)
	}

	/// 區塊大小可調：同一組畫面以 1×1 區塊計算時，比例等於變動像素占比。
	@Test
	private func `block size is configurable`() {
		let base: LumaFrame = .filled(width: 4, height: 2, value: 0)
		let changed: LumaFrame = base.replacing(columns: 0 ..< 2, rows: 0 ..< 1, value: 255)
		#expect(base.changedBlockRatio(to: changed, blockSize: 1) == 0.25)
		#expect(base.changedBlockRatio(to: changed, blockSize: 2) == 0.5)
	}

	/// 畫面小於一個區塊、切不出完整區塊時回傳 0。
	@Test
	private func `frame smaller than a block has zero ratio`() {
		let black: LumaFrame = .filled(width: 4, height: 4, value: 0)
		let white: LumaFrame = .filled(width: 4, height: 4, value: 255)
		#expect(black.changedBlockRatio(to: white) == 0)
	}
}

// MARK: - 測試輔助

/// 建立測試用畫面的便利方法。
extension LumaFrame {

	/// 建立每個像素都是同一亮度的畫面。
	fileprivate static func filled(width: Int, height: Int, value: UInt8) -> LumaFrame {
		LumaFrame(width: width, height: height, pixels: [UInt8](repeating: value, count: width * height))
	}

	/// 回傳把指定欄、列範圍內的像素改成指定亮度後的新畫面。
	fileprivate func replacing(columns: Range<Int>, rows: Range<Int>, value: UInt8) -> LumaFrame {
		var copy: [UInt8] = pixels
		for row in rows {
			for column in columns {
				copy[row * width + column] = value
			}
		}
		return LumaFrame(width: width, height: height, pixels: copy)
	}
}

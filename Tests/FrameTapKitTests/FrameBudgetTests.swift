//
//  FrameTapKitTests
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import FrameTapKit
import Testing

private final class FrameBudgetTests {

	// MARK: - 未超過上限

	/// 期望幀數在上限內時照算，不觸發降 fps。
	@Test
	private func `keeps the requested count within the limit`() {
		let budget: FrameBudget = .init(span: 2, framesPerSecond: 30, maxFrames: 100)
		#expect(budget.frameCount == 60)
		#expect(!budget.exceedsLimit)
		#expect(budget.requestedFramesText == "60")
	}

	/// 期望幀數剛好等於上限不算超過。
	@Test
	private func `treats a count equal to the limit as within it`() {
		let budget: FrameBudget = .init(span: 2, framesPerSecond: 50, maxFrames: 100)
		#expect(budget.frameCount == 100)
		#expect(!budget.exceedsLimit)
	}

	/// 區間短到四捨五入後為 0 幀時，至少抽 1 幀。
	@Test
	private func `extracts at least one frame`() {
		let budget: FrameBudget = .init(span: 0.01, framesPerSecond: 1, maxFrames: 100)
		#expect(budget.frameCount == 1)
		#expect(!budget.exceedsLimit)
	}

	// MARK: - 超過上限

	/// 期望幀數仍在 `Int` 範圍內時，取上限並以整數印出期望幀數。
	@Test
	private func `caps a large count that still fits in int`() {
		let budget: FrameBudget = .init(span: 1, framesPerSecond: 1e15, maxFrames: 3)
		#expect(budget.frameCount == 3)
		#expect(budget.exceedsLimit)
		#expect(budget.requestedFramesText == "1000000000000000")
	}

	/// 期望幀數超出 `Int` 範圍時不中止，與上一例同樣取上限。
	@Test
	private func `caps a count beyond the range of int`() {
		let budget: FrameBudget = .init(span: 1, framesPerSecond: 1e19, maxFrames: 3)
		#expect(budget.frameCount == 3)
		#expect(budget.exceedsLimit)
		#expect(budget.requestedFramesText == "1e+19")
	}

	/// 期望幀數為 2^63（`Double(Int.max)` 進位後的值）時，上限取 `Int.max` 也不中止。
	@Test
	private func `caps a count of two to the sixty-third at int max`() {
		let budget: FrameBudget = .init(span: 1, framesPerSecond: 0x1p63, maxFrames: .max)
		#expect(budget.frameCount == .max)
		#expect(budget.exceedsLimit)
		#expect(budget.requestedFramesText == "9.223372036854776e+18")
	}
}

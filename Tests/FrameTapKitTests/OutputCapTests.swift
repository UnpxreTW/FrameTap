//
//  FrameTapKitTests
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import FrameTapKit
import Testing

private final class OutputCapTests {

	// MARK: - 未超過上限

	/// 清單長度不大於上限時全部留下。
	@Test(arguments: [(0, 1), (1, 1), (3, 3), (3, 100)])
	private func `keeps every index within the limit`(count: Int, limit: Int) {
		#expect(OutputCap.keptIndices(count: count, limit: limit) == Array(0 ..< count))
	}

	// MARK: - 超過上限

	/// 上限為 1 時留下正中間那一筆。
	@Test
	private func `keeps the middle index with a limit of one`() {
		#expect(OutputCap.keptIndices(count: 3, limit: 1) == [1])
		#expect(OutputCap.keptIndices(count: 4, limit: 1) == [2])
	}

	/// 三筆留兩筆時取頭尾，不是只留前兩筆。
	@Test
	private func `spreads two of three over both ends`() {
		#expect(OutputCap.keptIndices(count: 3, limit: 2) == [0, 2])
	}

	/// 十筆留三筆時取三個等長區間的中點。
	@Test
	private func `keeps the midpoint of each equal part`() {
		#expect(OutputCap.keptIndices(count: 10, limit: 3) == [1, 5, 8])
	}

	/// 只比上限多一筆時，留下的仍是上限數量、嚴格遞增且不重複。
	@Test(arguments: [(2, 1), (5, 4), (101, 100), (1000, 999)])
	private func `keeps exactly the limit in strictly increasing order`(count: Int, limit: Int) {
		let kept: [Int] = OutputCap.keptIndices(count: count, limit: limit)
		#expect(kept.count == limit)
		#expect(zip(kept, kept.dropFirst()).allSatisfy { pair in pair.0 < pair.1 })
		#expect(kept.allSatisfy { index in (0 ..< count).contains(index) })
	}
}

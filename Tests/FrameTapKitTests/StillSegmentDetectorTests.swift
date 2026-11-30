//
//  FrameTapKitTests
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import FrameTapKit
import Testing

// MARK: - StillSegmentDetectorTests

private final class StillSegmentDetectorTests {

	/// 全部安靜時整段成為一個靜止段，起點是第 0 筆。
	@Test
	private func `all quiet samples form one segment`() {
		let segments: [StillSegment] = StillSegmentDetector.segments(
			times: [0, 0.25, 0.5, 0.75, 1],
			differences: [nil, 0, 0, 0, 0],
			threshold: 0.5,
			minimumDuration: 0.5
		)
		#expect(segments.indexTriples == [[0, 4, 3]])
	}

	/// 全部都在變動時沒有靜止段。
	@Test
	private func `all moving samples form no segment`() {
		let segments: [StillSegment] = StillSegmentDetector.segments(
			times: [0, 0.25, 0.5, 0.75, 1],
			differences: [nil, 1, 1, 1, 1],
			threshold: 0.5,
			minimumDuration: 0
		)
		#expect(segments.isEmpty)
	}

	/// 持續時間不足的安靜段被剔除；剛好等於最短秒數的保留。
	@Test
	private func `segments shorter than the minimum duration are dropped`() {
		let segments: [StillSegment] = StillSegmentDetector.segments(
			times: [0, 0.25, 0.5, 0.75, 1, 1.25, 1.5],
			differences: [nil, 0, 1, 0, 0, 1, 1],
			threshold: 0.5,
			minimumDuration: 0.5
		)
		#expect(segments.indexTriples == [[2, 4, 4]])
	}

	/// 差異值恰等於門檻不算安靜，小於門檻才算。
	@Test
	private func `difference equal to the threshold is not quiet`() {
		let atThreshold: [StillSegment] = StillSegmentDetector.segments(
			times: [0, 0.25, 0.5],
			differences: [nil, 0.25, 0.25],
			threshold: 0.25,
			minimumDuration: 0
		)
		let belowThreshold: [StillSegment] = StillSegmentDetector.segments(
			times: [0, 0.25, 0.5],
			differences: [nil, 0.125, 0.125],
			threshold: 0.25,
			minimumDuration: 0
		)
		#expect(atThreshold.isEmpty)
		#expect(belowThreshold.indexTriples == [[0, 2, 2]])
	}

	/// 序列中段的缺值、NaN 與正負無限大都不算安靜，會把靜止段截斷。
	@Test
	private func `missing and non-finite differences split a segment`() {
		let segments: [StillSegment] = StillSegmentDetector.segments(
			times: [0, 1, 2, 3, 4, 5, 6, 7, 8],
			differences: [nil, 0, 0, nil, 0, .nan, 0, -.infinity, .infinity],
			threshold: 0.5,
			minimumDuration: 0
		)
		#expect(segments.indexTriples == [[0, 2, 2], [3, 4, 4], [5, 6, 6]])
	}

	/// 代表格位於段長 80% 處並四捨五入。
	@Test(arguments: [(0, 0, 0), (0, 1, 1), (0, 2, 2), (0, 3, 2), (3, 8, 7), (10, 25, 22)])
	private func `representative index sits at eighty percent`(start: Int, end: Int, expected: Int) {
		#expect(StillSegment(startIndex: start, endIndex: end).representativeIndex == expected)
	}

	/// 兩群分得開時，門檻落在兩群對數值的中點、倍數是兩群平均的比值。
	@Test
	private func `two separated clusters yield a threshold between them`() throws {
		let differences: [Double?] = [nil] + [Double](repeating: 0.001, count: 6) + [Double](repeating: 0.1, count: 6)
		let estimate: StillSegmentDetector.AutomaticThreshold = try #require(
			StillSegmentDetector.automaticThreshold(differences: differences)
		)
		#expect(abs(estimate.threshold - 0.01) < 1e-12)
		#expect(abs(estimate.classMeanRatio - 100) < 1e-9)
		#expect(estimate.lowCount == 6)
		#expect(estimate.highCount == 6)
	}

	/// 差異 0 先拉到下限 1e-5 再取對數，否則會得到負無限大。
	@Test
	private func `zero differences are clamped before the logarithm`() throws {
		let differences: [Double?] = [Double](repeating: 0, count: 6) + [Double](repeating: 0.1, count: 6)
		let estimate: StillSegmentDetector.AutomaticThreshold = try #require(
			StillSegmentDetector.automaticThreshold(differences: differences)
		)
		#expect(abs(estimate.threshold - 0.001) < 1e-15)
		#expect(abs(estimate.classMeanRatio - 10_000) < 1e-6)
	}

	/// 缺值與非有限值略過不計，結果與只有有效值時相同。
	@Test
	private func `missing and non-finite differences are skipped`() throws {
		let differences: [Double?] = [nil, .nan, .infinity, -.infinity]
			+ [Double](repeating: 0.001, count: 6)
			+ [Double](repeating: 0.1, count: 6)
		let estimate: StillSegmentDetector.AutomaticThreshold = try #require(
			StillSegmentDetector.automaticThreshold(differences: differences)
		)
		#expect(abs(estimate.threshold - 0.01) < 1e-12)
		#expect(estimate.lowCount + estimate.highCount == 12)
	}

	/// 只有一群雜訊時兩群平均倍數不足 4，回傳分不出兩群。
	@Test
	private func `single noisy cluster cannot be split`() {
		let differences: [Double?] = [0.010, 0.011, 0.012, 0.013, 0.014, 0.015, 0.016, 0.017, 0.018, 0.019]
		#expect(StillSegmentDetector.automaticThreshold(differences: differences) == nil)
	}

	/// 分數平手時取第一個切點：三群等距時切在第一、二群之間與第二、三群之間分數相同，取前者。
	@Test
	private func `ties keep the first split`() throws {
		let differences: [Double?] = [Double](repeating: 0.0001, count: 3)
			+ [Double](repeating: 0.01, count: 3)
			+ [Double](repeating: 1, count: 3)
		let estimate: StillSegmentDetector.AutomaticThreshold = try #require(
			StillSegmentDetector.automaticThreshold(differences: differences)
		)
		#expect(estimate.lowCount == 3)
		#expect(estimate.highCount == 6)
	}

	/// 有效值至少要 8 筆：8 筆可以估計，7 筆回傳分不出兩群。
	@Test
	private func `at least eight samples are required`() {
		let eight: [Double?] = [Double](repeating: 0.001, count: 4) + [Double](repeating: 0.1, count: 4)
		let seven: [Double?] = [Double](repeating: 0.001, count: 4) + [Double](repeating: 0.1, count: 3)
		#expect(StillSegmentDetector.automaticThreshold(differences: eight) != nil)
		#expect(StillSegmentDetector.automaticThreshold(differences: seven) == nil)
	}

	/// 分不出兩群時呼叫端改用的固定門檻為 0.006。
	@Test
	private func `fallback threshold is fixed`() {
		#expect(StillSegmentDetector.fallbackThreshold == 0.006)
	}

	/// 全部輸出時回傳每一段的索引。
	@Test
	private func `all selection keeps every segment`() {
		let indices: [Int] = StillSegmentDetector.selectedSegmentIndices(
			segmentCount: 4,
			changedBlockRatios: [0.25, 0.75, 0.5],
			selection: .all
		)
		#expect(indices == [0, 1, 2, 3])
	}

	/// 每場景只取最後一段：比例大於等於場景門檻的段與最後一段被輸出。
	@Test
	private func `last per scene keeps segments before a scene change`() {
		let indices: [Int] = StillSegmentDetector.selectedSegmentIndices(
			segmentCount: 4,
			changedBlockRatios: [0.25, 0.75, 0.5],
			selection: .lastPerScene(sceneThreshold: 0.5)
		)
		#expect(indices == [1, 2, 3])
	}

	/// 場景門檻預設 0.7。
	@Test
	private func `default scene threshold is seventy percent`() {
		let indices: [Int] = StillSegmentDetector.selectedSegmentIndices(
			segmentCount: 3,
			changedBlockRatios: [0.7, 0.69],
			selection: .lastPerScene()
		)
		#expect(indices == [0, 2])
	}

	/// 沒有靜止段時兩種選擇方式都回傳空陣列，只有一段時輸出那一段。
	@Test
	private func `empty and single segment lists`() {
		#expect(StillSegmentDetector.selectedSegmentIndices(segmentCount: 0, changedBlockRatios: [], selection: .all).isEmpty)
		#expect(
			StillSegmentDetector.selectedSegmentIndices(
				segmentCount: 0,
				changedBlockRatios: [],
				selection: .lastPerScene()
			)
			.isEmpty
		)
		#expect(
			StillSegmentDetector.selectedSegmentIndices(
				segmentCount: 1,
				changedBlockRatios: [],
				selection: .lastPerScene()
			) == [0]
		)
	}
}

// MARK: - 測試輔助

/// 把靜止段轉成可直接比對的索引三元組。
extension [StillSegment] {

	/// 每段的 `[startIndex, endIndex, representativeIndex]`。
	fileprivate var indexTriples: [[Int]] {
		map { segment in [segment.startIndex, segment.endIndex, segment.representativeIndex] }
	}
}

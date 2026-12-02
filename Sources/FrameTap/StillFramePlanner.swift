//
//  FrameTap
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import AVFoundation
import CoreGraphics
import FrameTapKit

// MARK: - StillFramePlanner

/// `--mode still` 的取樣規劃：以低解析度掃過區間、找出畫面靜止的區段，決定要輸出哪些時間點。
///
/// 掃描沿用與輸出相同的精確取格（前後容忍度 0），每秒取 ``probesPerSecond`` 格、縮到 ``probeWidth`` 像素寬，
/// 算相鄰兩格的平均絕對亮度差；切段、自動門檻與場景分組交給 `StillSegmentDetector`。預設門檻、最短靜止時間與
/// 場景門檻是在這個取樣密度與寬度下量出來的，改動這兩個常數前要重新量。
internal struct StillFramePlanner {

	// MARK: Internal

	/// 掃描時每秒取幾格；與 `--fps` 無關。
	internal static let probesPerSecond: Double = 6

	/// 掃描用影格的寬度（像素），高度依原始長寬比。
	internal static let probeWidth: Int = 96

	/// 區間 `start ... end` 內各掃描格的時間：格數為區間秒數乘 ``probesPerSecond`` 四捨五入、至少 1，
	/// 第 `i` 格在 `start + i × (區間 ÷ 格數)`。
	///
	/// - Parameters:
	///   - start: 區間起點（秒）。
	///   - end: 區間終點（秒），應大於 `start`。
	/// - Returns: 由小到大的掃描時間。
	internal static func probeTimes(start: Double, end: Double) -> [Double] {
		let span: Double = end - start
		let count: Int = FrameBudget(span: span, framesPerSecond: probesPerSecond, maxFrames: .max).frameCount
		return (0 ..< count).map { index in start + Double(index) * (span / Double(count)) }
	}

	/// 判定靜止的差異門檻；`nil` 表示依這支影片的差異分布自動估計。
	internal let threshold: Double?

	/// 靜止段的最短持續時間（秒）。
	internal let minimumDuration: Double

	/// 要輸出哪些靜止段。
	internal let selection: StillSegmentDetector.Selection

	/// 掃描區間、切出靜止段並決定要輸出的時間點。
	///
	/// 單格取格失敗不中止：那一格前後的差異值記為缺值，會把靜止段截斷。
	///
	/// - Parameters:
	///   - asset: 來源影片。
	///   - start: 區間起點（秒）。
	///   - end: 區間終點（秒），應大於 `start`。
	/// - Returns: 要輸出的時間點與判定過程的摘要。
	/// - Throws: 每一格都取格失敗時拋出 `FrameTapError`。
	internal func makePlan(asset: AVAsset, start: Double, end: Double) async throws -> Plan {
		let generator: AVAssetImageGenerator = Self.makeProbeGenerator(for: asset)
		let times: [Double] = Self.probeTimes(start: start, end: end)
		var differences: [Double?] = []
		var previous: LumaFrame?
		var failedCount: Int = 0
		for time in times {
			let current: LumaFrame? = await Self.probe(generator, at: time)
			if current == nil {
				failedCount += 1
			}
			differences.append(Self.difference(between: previous, and: current))
			previous = current
		}
		guard failedCount < times.count else { throw FrameTapError("still mode could not decode any frame") }
		let resolved: (value: Double, source: ThresholdSource) = resolveThreshold(differences: differences)
		let segments: [StillSegment] = StillSegmentDetector.segments(
			times: times,
			differences: differences,
			threshold: resolved.value,
			minimumDuration: minimumDuration
		)
		let ratios: [Double] = await Self.changedBlockRatios(
			generator: generator,
			times: segments.map { segment in times[segment.representativeIndex] }
		)
		let selected: [Int] = StillSegmentDetector.selectedSegmentIndices(
			segmentCount: segments.count,
			changedBlockRatios: ratios,
			selection: selection
		)
		return Plan(
			timestamps: selected.map { index in times[segments[index].representativeIndex] },
			threshold: resolved.value,
			thresholdSource: resolved.source,
			probeCount: times.count,
			failedProbeCount: failedCount,
			segmentCount: segments.count
		)
	}

	// MARK: Private

	/// 掃描用的取格器：精確取格、縮到 ``probeWidth`` 像素寬。
	private static func makeProbeGenerator(for asset: AVAsset) -> AVAssetImageGenerator {
		let generator: AVAssetImageGenerator = .init(asset: asset)
		generator.appliesPreferredTrackTransform = true
		generator.requestedTimeToleranceBefore = .zero
		generator.requestedTimeToleranceAfter = .zero
		generator.maximumSize = CGSize(width: CGFloat(probeWidth), height: .greatestFiniteMagnitude)
		return generator
	}

	/// 取一格並轉成亮度畫面；取格或轉換失敗回傳 `nil`，由呼叫端當成缺值。
	private static func probe(_ generator: AVAssetImageGenerator, at time: Double) async -> LumaFrame? {
		do {
			let requestedTime: CMTime = .init(seconds: time, preferredTimescale: 600)
			let (image, _): (image: CGImage, actualTime: CMTime) = try await generator.image(at: requestedTime)
			return try LumaFrame(image: image)
		} catch {
			return nil
		}
	}

	/// 兩格的平均絕對亮度差；任一格缺值或尺寸不同時回傳 `nil`。
	private static func difference(between previous: LumaFrame?, and current: LumaFrame?) -> Double? {
		guard
			let previous,
			let current,
			previous.width == current.width,
			previous.height == current.height
		else { return nil }
		return current.meanAbsoluteDifference(to: previous)
	}

	/// 相鄰兩個代表格之間的變動區塊比例，長度比 `times` 少 1。
	///
	/// 代表格重新取格而不在掃描時留存，免得長片把每一格都留在記憶體裡。任一格取不到時比例記為 1，當成換了
	/// 場景：寧可多輸出一張，也不要把可能有資料的畫面合併掉。
	private static func changedBlockRatios(generator: AVAssetImageGenerator, times: [Double]) async -> [Double] {
		var frames: [LumaFrame?] = []
		for time in times {
			await frames.append(probe(generator, at: time))
		}
		return zip(frames, frames.dropFirst()).map { pair in
			guard
				let previous: LumaFrame = pair.0,
				let next: LumaFrame = pair.1,
				previous.width == next.width,
				previous.height == next.height
			else { return 1 }
			return next.changedBlockRatio(to: previous)
		}
	}

	/// 決定門檻：有指定就用指定值，否則自動估計，估計不出來時用固定值。
	private func resolveThreshold(differences: [Double?]) -> (value: Double, source: ThresholdSource) {
		if let threshold {
			return (threshold, .option)
		}
		guard
			let estimate: StillSegmentDetector.AutomaticThreshold = StillSegmentDetector.automaticThreshold(
				differences: differences
			)
		else { return (StillSegmentDetector.fallbackThreshold, .fallback) }
		return (estimate.threshold, .automatic(classMeanRatio: estimate.classMeanRatio))
	}
}

extension StillFramePlanner {

	/// 門檻的來源，印在診斷訊息裡。
	internal enum ThresholdSource: Equatable {

		/// 由 `--still-threshold` 指定。
		case option

		/// 依差異分布自動估計；`classMeanRatio` 是兩群平均的倍數。
		case automatic(classMeanRatio: Double)

		/// 分不出兩群，改用固定值。
		case fallback
	}

	/// ``StillFramePlanner/makePlan(asset:start:end:)`` 的結果。
	internal struct Plan {

		/// 要輸出的時間點（秒），由小到大，對齊原始影片時間軸。
		internal let timestamps: [Double]

		/// 實際使用的差異門檻。
		internal let threshold: Double

		/// 門檻的來源。
		internal let thresholdSource: ThresholdSource

		/// 掃描的格數。
		internal let probeCount: Int

		/// 取格失敗的掃描格數。
		internal let failedProbeCount: Int

		/// 找到的靜止段數量（選擇前）。
		internal let segmentCount: Int
	}
}

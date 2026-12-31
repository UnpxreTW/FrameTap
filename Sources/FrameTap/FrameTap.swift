//
//  FrameTap
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import ArgumentParser
import AVFoundation
import CoreGraphics
import Foundation
import FrameTapKit
import ImageIO
import UniformTypeIdentifiers

// MARK: - FrameTap

/// 原生 macOS 影片抽幀 CLI，只靠 `AVFoundation` 解 H.264 / HEVC、不依賴 ffmpeg 二進位。
///
/// 抽幀結果（影格清單、每幀時間戳）以 markdown 清單印到 stdout，診斷訊息（降 fps 提示、
/// 單幀失敗原因）一律走 stderr——讓依序讀取 stdout 的下游（含 agent）不用過濾雜訊。
@main
struct FrameTap: AsyncParsableCommand {

	// MARK: Internal

	/// ArgumentParser 的指令設定：CLI 名稱與 `--help` 摘要。
	static let configuration: CommandConfiguration = .init(
		commandName: "frametap",
		abstract: "Native macOS video frame extractor (AVFoundation, no ffmpeg)."
	)

	/// 把診斷訊息印到 stderr，讓 stdout 全程只留給機器可讀的抽幀產物清單。
	static func printError(_ message: String) {
		FileHandle.standardError.write(Data((message + "\n").utf8))
	}

	/// 來源影片路徑，僅支援 AVFoundation 可解的 `.mp4` / `.mov`（H.264 / HEVC）；VP9 / webm 不受支援。
	@Argument(
		help: "Path to the video file (.mp4 / .mov, H.264 / HEVC).",
		completion: .file(extensions: Self.completedVideoExtensions)
	)
	var video: String

	/// 抽幀區間起點，接受 `TimeParser.parse(_:)` 的三種時間格式；未指定則從影片開頭起算。
	@Option(help: "Start time: seconds, MM:SS, or HH:MM:SS.")
	var start: String?

	/// 抽幀區間終點，格式同 `start`；未指定則到影片結尾。
	@Option(help: "End time: seconds, MM:SS, or HH:MM:SS.")
	var end: String?

	/// 目標每秒影格數；區間內實際幀數若超過 `maxFrames`，會被 `makePlan(duration:)` 自動降 fps。
	@Option(help: "Target frames per second.")
	var fps: Double = 30

	/// 輸出影格數硬上限，防止長區間高 fps 組合把磁碟塞爆；必須為正值，見 `validate()`。
	///
	/// `interval` 模式超過時降 fps（見 `makePlan(range:)`）；`still` 模式超過時由 `OutputCap` 在選出的時間點裡
	/// 平均留下這個數量。
	@Option(
		name: .customLong("max-frames"),
		help: "Hard cap on output frames; interval mode lowers fps to fit, still mode keeps evenly spaced stills."
	)
	var maxFrames: Int = 100

	/// 輸出影格寬度（像素），高度依原始長寬比自動縮放（見 `makeGenerator(for:)` 的 `maximumSize`）。
	@Option(help: "Output width in pixels; height keeps the aspect ratio.")
	var width: Int = 512

	/// 輸出影像格式，`png`（預設、無損）或 `jpg`（有損、可調 `quality`）。
	@Option(help: "Output image format.")
	var format: ImageFormat = .png

	/// JPEG 壓縮品質（0–1），僅在 `format == .jpg` 時生效。
	@Option(help: "JPEG quality, between 0 and 1.")
	var quality: Double = 0.9

	/// 輸出目錄；未指定則預設為 `<影片檔名（不含副檔名）>-frames`。
	@Option(help: "Output directory (default: <video>-frames).", completion: .directory)
	var out: String?

	/// 取樣方式：`interval`（預設、等時間間隔）或 `still`（畫面停下來才取，見 `StillFramePlanner`）。
	@Option(help: "Sampling mode: interval (evenly spaced) or still (one frame per still segment).")
	internal var mode: SamplingMode = .interval

	/// `still` 模式判定畫面靜止的差異門檻（相鄰掃描格的平均絕對亮度差，0–1）；未指定則依影片自動估計。
	@Option(
		name: .customLong("still-threshold"),
		help: "Still mode: luma difference below which the picture counts as still (0-1, default: automatic)."
	)
	internal var stillThreshold: Double?

	/// `still` 模式靜止段的最短持續秒數；未指定時用 `defaultMinimumStillDuration`。
	@Option(name: .customLong("min-still"), help: "Still mode: minimum still duration in seconds (default: 0.8).")
	internal var minimumStillDuration: Double?

	/// `still` 模式判定換場景的變動區塊比例（0–1）；未指定時用 `defaultSceneChange`。
	@Option(
		name: .customLong("scene-change"),
		help: "Still mode: changed-block ratio at which the next still counts as a new scene (0-1, default: 0.7)."
	)
	internal var sceneChange: Double?

	/// `still` 模式改成每個靜止段都輸出一張，而不是每個場景只輸出最後一段。
	@Flag(
		name: .customLong("every-still"),
		help: "Still mode: output every still segment, not only the last one per scene."
	)
	internal var everyStill: Bool = false

	/// 在 parse 階段攔下數值選項的不合法值，統一提早失敗，不留給使用者自行踩到。
	///
	/// - `--max-frames`：負值會讓後續 `Range` 建構崩潰、`0` 會靜默印出 0 幀後正常結束。
	/// - `--fps`：`0` 與負值會被 `makePlan(range:)` 的 `max(1, …)` 夾成 1 幀；`nan` 與 `inf`
	///   則無法換算成幀數（`Int(_:)` 不接受非有限值）。
	/// - `--width`：零或負的輸出寬度沒有意義。
	/// - `--quality`：help 文字宣告區間為 0–1。
	/// - `still` 模式專用選項：見 `validateStillOptions()`。
	mutating func validate() throws {
		guard maxFrames > 0 else {
			throw ValidationError("--max-frames must be positive (got \(maxFrames))")
		}
		guard
			fps.isFinite,
			fps > 0
		else { throw ValidationError("--fps must be a positive finite number (got \(fps))") }
		guard width > 0 else { throw ValidationError("--width must be positive (got \(width))") }
		guard (0 ... 1).contains(quality) else { throw ValidationError("--quality must be between 0 and 1 (got \(quality))") }
		try validateStillOptions()
	}

	/// CLI 主流程：驗證來源檔存在、讀取影片長度、算出抽幀計畫、逐幀抽取並落盤、印出摘要。
	func run() async throws {
		let videoURL: URL = .init(fileURLWithPath: video)
		guard FileManager.default.fileExists(atPath: videoURL.path) else {
			throw FrameTapError("file not found: \(video)")
		}
		let asset: AVURLAsset = Self.makeAsset(url: videoURL)
		let duration: Double = try await asset.load(.duration).seconds
		guard duration.isFinite, duration > 0 else {
			throw FrameTapError("cannot read duration — unsupported codec? AVFoundation has no VP9 / webm")
		}

		let range: (start: Double, end: Double) = try makeRange(duration: duration)
		let sampling: (timestamps: [Double], rateText: String) = try await makeTimestamps(asset: asset, range: range)
		let outputDirectory: URL = makeOutputDirectory(for: videoURL)
		try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

		let extracted: (lines: [String], pixelSize: String) = try await extractFrames(
			from: asset,
			at: sampling.timestamps,
			into: outputDirectory
		)
		printSummary(
			extracted,
			requestedCount: sampling.timestamps.count,
			rateText: sampling.rateText,
			range: range,
			outputDirectory: outputDirectory
		)
	}

	// MARK: Private

	/// `--min-still` 未指定時的最短靜止秒數。
	private static let defaultMinimumStillDuration: Double = 0.8

	/// `--scene-change` 未指定時的換場景變動區塊比例。
	private static let defaultSceneChange: Double = 0.7

	/// 把 `still` 模式的判定過程整理成一行診斷訊息（門檻、門檻來源、掃描格數、靜止段數與輸出張數）。
	private static func describe(_ plan: StillFramePlanner.Plan) -> String {
		let source: String = switch plan.thresholdSource {
		case .option:
			"--still-threshold"
		case let .automatic(classMeanRatio):
			"automatic, classes " + String(format: "%.1f", classMeanRatio) + "x apart"
		case .fallback:
			"fallback, no clear split"
		}
		let failed: String = plan.failedProbeCount > 0 ? " (\(plan.failedProbeCount) failed)" : ""
		return "[frametap] still: threshold " + String(format: "%.5f", plan.threshold) + " (\(source)); "
			+ "\(plan.probeCount) probes\(failed), \(plan.segmentCount) still segments, \(plan.timestamps.count) selected"
	}

	/// JPEG 落盤時的壓縮品質字典；`png` 格式不需要壓縮參數，回傳 `nil`。
	private var imageProperties: CFDictionary? {
		guard format == .jpg else { return nil }
		return [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
	}

	/// `still` 模式專用選項的檢查：只能搭配 `--mode still`，數值須在各自的範圍內。
	///
	/// 在 `interval` 模式下給這些選項不會有任何作用，直接拒絕，免得使用者以為已經生效。
	private func validateStillOptions() throws {
		let stillOptionGiven: Bool = stillThreshold != nil || minimumStillDuration != nil || sceneChange != nil
		guard mode == .still || !(stillOptionGiven || everyStill) else {
			throw ValidationError("--still-threshold, --min-still, --scene-change and --every-still require --mode still")
		}
		if let stillThreshold {
			guard
				stillThreshold > 0,
				stillThreshold <= 1
			else { throw ValidationError("--still-threshold must be greater than 0 and at most 1 (got \(stillThreshold))") }
		}
		if let minimumStillDuration {
			guard
				minimumStillDuration.isFinite,
				minimumStillDuration > 0
			else { throw ValidationError("--min-still must be a positive finite number (got \(minimumStillDuration))") }
		}
		if let sceneChange {
			guard
				sceneChange > 0,
				sceneChange <= 1
			else { throw ValidationError("--scene-change must be greater than 0 and at most 1 (got \(sceneChange))") }
		}
	}

	/// 解析 `--start` / `--end`，收斂成影片時間軸上的區間；終點超過影片長度時夾到結尾。
	private func makeRange(duration: Double) throws -> (start: Double, end: Double) {
		let startSeconds: Double = try start.map(TimeParser.parse) ?? 0
		let endSeconds: Double = try min(end.map(TimeParser.parse) ?? duration, duration)
		guard endSeconds > startSeconds else {
			throw FrameTapError("--end (\(endSeconds)s) must be greater than --start (\(startSeconds)s)")
		}
		return (startSeconds, endSeconds)
	}

	/// 依 `--mode` 決定要輸出的時間點，並附上摘要行用的取樣說明（`30.0fps` 或 `still`）。
	///
	/// 兩種模式的輸出張數都不超過 `--max-frames`：`interval` 模式降 fps，`still` 模式在選出的時間點裡平均留下
	/// 上限張數，並在 stderr 印出選出與留下的張數。
	private func makeTimestamps(
		asset: AVAsset,
		range: (start: Double, end: Double)
	) async throws -> (timestamps: [Double], rateText: String) {
		switch mode {
		case .interval:
			let plan: FramePlan = makePlan(range: range)
			let timestamps: [Double] = (0 ..< plan.frameCount).map { index in
				plan.start + Double(index) * (plan.span / Double(plan.frameCount))
			}
			return (timestamps, String(format: "%.1f", plan.effectiveFps) + "fps")
		case .still:
			let planner: StillFramePlanner = .init(
				threshold: stillThreshold,
				minimumDuration: minimumStillDuration ?? Self.defaultMinimumStillDuration,
				selection: everyStill ? .all : .lastPerScene(sceneThreshold: sceneChange ?? Self.defaultSceneChange)
			)
			let plan: StillFramePlanner.Plan = try await planner.makePlan(asset: asset, start: range.start, end: range.end)
			Self.printError(Self.describe(plan))
			if plan.timestamps.isEmpty {
				Self.printError("[frametap] still: no still segment found, no frames written")
			}
			return (Self.capStillTimestamps(plan.timestamps, maxFrames: maxFrames), "still")
		}
	}

	/// 把區間與 `--fps` / `--max-frames` 收斂成一份等間隔抽幀計畫。
	///
	/// 核心邏輯是 frame budget 超量時的降 fps 演算法：期望幀數（見 `FrameBudget`）超過 `maxFrames` 時，
	/// 不是截斷尾巴（丟掉超出範圍的幀），而是重算 `effectiveFps` 讓 `maxFrames` 幀數均勻鋪滿整個
	/// 區間——確保拿到的影格仍覆蓋完整時間跨度，只是取樣密度變低。
	private func makePlan(range: (start: Double, end: Double)) -> FramePlan {
		let startSeconds: Double = range.start
		let endSeconds: Double = range.end
		let span: Double = endSeconds - startSeconds
		let budget: FrameBudget = .init(span: span, framesPerSecond: fps, maxFrames: maxFrames)
		let frameCount: Int = budget.frameCount
		let effectiveFps: Double = .init(frameCount) / span
		if budget.exceedsLimit {
			let lowered: String = .init(format: "%.1f", effectiveFps)
			let message: String = "[frametap] \(budget.requestedFramesText) frames exceeds --max-frames \(maxFrames); "
				+ "lowering to \(lowered)fps (\(frameCount) frames)"
			Self.printError(message)
		}
		return FramePlan(
			start: startSeconds, end: endSeconds, span: span,
			frameCount: frameCount, effectiveFps: effectiveFps
		)
	}

	/// 決定輸出目錄：`--out` 未指定時，預設為 `<影片檔名>-frames`（相對於目前工作目錄，非影片
	/// 所在目錄——`lastPathComponent` 已砍掉路徑前綴，`URL(fileURLWithPath:)` 對相對路徑一律
	/// 依 process CWD 解析）。
	private func makeOutputDirectory(for videoURL: URL) -> URL {
		let defaultName: String = videoURL.deletingPathExtension().lastPathComponent + "-frames"
		return URL(fileURLWithPath: out ?? defaultName, isDirectory: true)
	}

	/// 依 `timestamps` 逐幀 `await` 抽取並落盤，單幀失敗只印診斷、不中止整體流程。
	///
	/// 影格命名 `frame_%04d_t<秒>.<副檔名>` 同時編入序號與原始影片時間戳，讓每張影格檔名自帶
	/// 時間語義；`lines` 依序累積 markdown 清單供 `printSummary` 印到 stdout。
	private func extractFrames(
		from asset: AVAsset,
		at timestamps: [Double],
		into outputDirectory: URL
	) async throws -> (lines: [String], pixelSize: String) {
		let generator: AVAssetImageGenerator = makeGenerator(for: asset)
		let fileExtension: String = format == .jpg ? "jpg" : "png"
		var lines: [String] = []
		var pixelSize: String = ""
		for (index, timestamp) in timestamps.enumerated() {
			let requestedTime: CMTime = .init(seconds: timestamp, preferredTimescale: 600)
			do {
				let (image, _): (image: CGImage, actualTime: CMTime) = try await generator.image(at: requestedTime)
				if pixelSize.isEmpty {
					pixelSize = "\(image.width)x\(image.height)"
				}
				let name: String = .init(format: "frame_%04d_t%.3f.\(fileExtension)", index + 1, timestamp)
				let url: URL = outputDirectory.appendingPathComponent(name)
				try write(image, to: url)
				lines.append("- \(url.path) (t=\(String(format: "%.3f", timestamp))s)")
			} catch {
				let stamp: String = .init(format: "%.3f", timestamp)
				Self.printError("[frametap] frame \(index + 1) t=\(stamp)s failed: \(error.localizedDescription)")
			}
		}
		return (lines, pixelSize)
	}

	/// 把抽幀結果彙整成一行摘要＋輸出目錄＋逐幀清單，依序印到 stdout。
	///
	/// `rateText` 在 `interval` 模式是實際 fps（如 `30.0fps`），在 `still` 模式是 `still`。
	private func printSummary(
		_ extracted: (lines: [String], pixelSize: String),
		requestedCount: Int,
		rateText: String,
		range: (start: Double, end: Double),
		outputDirectory: URL
	) {
		let startText: String = .init(format: "%.3f", range.start)
		let endText: String = .init(format: "%.3f", range.end)
		let fileExtension: String = format == .jpg ? "jpg" : "png"
		let summary: String = "# frames: \(extracted.lines.count)/\(requestedCount) @ \(rateText) · "
			+ "\(extracted.pixelSize)px · \(fileExtension) · span \(startText)–\(endText)s"
		print(summary)
		print("# out: \(outputDirectory.path)")
		for line in extracted.lines {
			print(line)
		}
	}

	/// 建立抽幀用的 `AVAssetImageGenerator`，鎖定精確逐格取樣（見下方各屬性）。
	///
	/// `requestedTimeToleranceBefore`／`After` 兩者皆須設 `.zero`——只設一邊仍可能 snap 到鄰近
	/// keyframe，逐格逆向動畫 / easing 這類需求需要兩者同時歸零才能保證取到指定時間點那一幀，
	/// 代價是強迫解碼器從最近 keyframe 重建，比容忍 snap 慢。
	private func makeGenerator(for asset: AVAsset) -> AVAssetImageGenerator {
		let generator: AVAssetImageGenerator = .init(asset: asset)
		// Respect track rotation and pull exact frames (no keyframe snapping).
		generator.appliesPreferredTrackTransform = true
		generator.requestedTimeToleranceBefore = .zero
		generator.requestedTimeToleranceAfter = .zero
		generator.maximumSize = CGSize(width: CGFloat(width), height: .greatestFiniteMagnitude)
		return generator
	}

	/// 用 `ImageIO` 的 `CGImageDestination` 把單一 `CGImage` 落盤，比 `NSBitmapImageRep` 更底層可控
	/// （直接控制壓縮參數與目的地類型，不經 AppKit 橋接層）。
	private func write(_ image: CGImage, to url: URL) throws {
		let type: CFString = (format == .jpg ? UTType.jpeg : UTType.png).identifier as CFString
		guard let destination: CGImageDestination = CGImageDestinationCreateWithURL(url as CFURL, type, 1, nil) else {
			throw FrameTapError("cannot create image destination for \(url.lastPathComponent)")
		}
		CGImageDestinationAddImage(destination, image, imageProperties)
		guard CGImageDestinationFinalize(destination) else {
			throw FrameTapError("failed to write \(url.lastPathComponent)")
		}
	}

}

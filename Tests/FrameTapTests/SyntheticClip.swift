//
//  FrameTapTests
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

@testable import FrameTap
import AVFoundation
import CoreVideo
import Foundation
import FrameTapKit
import ImageIO
import Testing

/// 以程式產生的灰階短片（192 × 112、30 fps、5.5 秒、Photo-JPEG）跑 `--mode still`，回傳輸出檔名。
///
/// 片段設計（格號以 30 fps 計）：
/// - 0–46 格：背景亮度 40，靜止。
/// - 47–61 格：左側 80 像素寬（40%）的方塊從 40 漸亮到 220。
/// - 62–106 格：背景 40、方塊 220，靜止。
/// - 107–121 格：整面漸變成亮度 200（方塊消失）。
/// - 122–164 格：整面 200，靜止。
///
/// 每秒掃 6 格時第 `i` 格在 `i ÷ 6` 秒、對到影片第 `5i` 格。漸變的起訖格都不落在掃描格上，取格在邊界上
/// 回傳前一格或該格都不影響結果。三個靜止段的掃描格範圍是 0–9（1.5 秒）、13–21（約 1.33 秒）、
/// 25–32（約 1.17 秒），80% 位置是第 7、19、31 格。
internal enum SyntheticClip {

	// MARK: Internal

	/// 寫出短片；寫入失敗時拋出錯誤。
	internal static func write(to url: URL) async throws {
		try await write(to: url, count: frameCount, step: CMTime(value: 1, timescale: framesPerSecond), brightness: luma)
	}

	/// 以精確的單格時長寫入各格，讓測試能指定非整數格率和每格的亮度。
	fileprivate static func write(
		to url: URL, count: Int, step: CMTime, brightness: (Int, Int) -> UInt8
	) async throws {
		let writer: AVAssetWriter = try .init(outputURL: url, fileType: .mov)
		let input: AVAssetWriterInput = .init(
			mediaType: .video,
			outputSettings: [
				AVVideoCodecKey: AVVideoCodecType.jpeg,
				AVVideoWidthKey: width,
				AVVideoHeightKey: height
			]
		)
		writer.movieTimeScale = step.timescale
		input.mediaTimeScale = step.timescale
		input.expectsMediaDataInRealTime = false
		let adaptor: AVAssetWriterInputPixelBufferAdaptor = .init(
			assetWriterInput: input,
			sourcePixelBufferAttributes: [
				kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
				kCVPixelBufferWidthKey as String: width,
				kCVPixelBufferHeightKey as String: height
			]
		)
		writer.add(input)
		#expect(writer.startWriting())
		writer.startSession(atSourceTime: .zero)
		for frame in 0 ..< count {
			while !input.isReadyForMoreMediaData {
				try await Task.sleep(nanoseconds: 5_000_000)
			}
			let buffer: CVPixelBuffer = try makeBuffer(frame: frame, brightness: brightness)
			let time: CMTime = CMTimeMultiply(step, multiplier: Int32(frame))
			#expect(adaptor.append(buffer, withPresentationTime: time))
		}
		input.markAsFinished()
		writer.endSession(atSourceTime: CMTimeMultiply(step, multiplier: Int32(count)))
		await writer.finishWriting()
		#expect(writer.status == .completed, "\(String(describing: writer.error))")
	}

	/// 產生短片、以 `frametap <短片> --mode still --width 96` 加上 `extraArguments` 執行，回傳排序後的輸出檔名。
	internal static func run(extraArguments: [String]) async throws -> [String] {
		let directory: URL = FileManager.default
			.temporaryDirectory
			.appendingPathComponent("frametap-still-\(UUID().uuidString)", isDirectory: true)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		defer {
			// 清理暫存目錄失敗不影響測試結果，只會留下系統暫存區的殘檔。
			try? FileManager.default.removeItem(at: directory)
		}
		let clip: URL = directory.appendingPathComponent("clip.mov")
		let output: URL = directory.appendingPathComponent("frames", isDirectory: true)
		try await write(to: clip)
		let arguments: [String] = [clip.path, "--mode", "still", "--width", "96", "--out", output.path] + extraArguments
		let command: FrameTap = try FrameTap.parse(arguments)
		try await command.run()
		return try FileManager.default.contentsOfDirectory(atPath: output.path).sorted()
	}

	// MARK: File Private

	/// 影格寬度（像素）。
	fileprivate static let width: Int = 192

	/// 影格高度（像素）。
	fileprivate static let height: Int = 112

	/// 方塊寬度（像素）：畫面寬的 40%，掃描時（96 像素寬）占 12 欄區塊中的 5 欄。
	fileprivate static let boxWidth: Int = 80

	/// 每秒格數。
	fileprivate static let framesPerSecond: Int32 = 30

	/// 總格數。
	fileprivate static let frameCount: Int = 165

	/// 第 `frame` 格第 `column` 欄的亮度；同一欄上下各列相同。
	fileprivate static func luma(frame: Int, column: Int) -> UInt8 {
		let inBox: Bool = column < boxWidth
		switch frame {
		case ..<47:
			return 40
		case 47 ..< 62:
			return inBox ? UInt8(40 + 180 * (frame - 46) / 15) : 40
		case 62 ..< 107:
			return inBox ? 220 : 40
		case 107 ..< 122:
			let from: Int = inBox ? 220 : 40
			return UInt8(from + (200 - from) * (frame - 106) / 15)
		default:
			return 200
		}
	}

	/// 建一格 BGRA 像素緩衝區，三個色版填同一個亮度。
	fileprivate static func makeBuffer(frame: Int, brightness: (Int, Int) -> UInt8) throws -> CVPixelBuffer {
		var created: CVPixelBuffer?
		CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, nil, &created)
		let buffer: CVPixelBuffer = try #require(created)
		CVPixelBufferLockBaseAddress(buffer, [])
		defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
		let base: UnsafeMutableRawPointer = try #require(CVPixelBufferGetBaseAddress(buffer))
		let bytesPerRow: Int = CVPixelBufferGetBytesPerRow(buffer)
		for row in 0 ..< height {
			let line: UnsafeMutablePointer<UInt8> = (base + row * bytesPerRow).assumingMemoryBound(to: UInt8.self)
			for column in 0 ..< width {
				let value: UInt8 = brightness(frame, column)
				line[column * 4] = value
				line[column * 4 + 1] = value
				line[column * 4 + 2] = value
				line[column * 4 + 3] = 255
			}
		}
		return buffer
	}
}

// MARK: - IntervalModeEndToEndTests

private final class IntervalModeEndToEndTests {

	/// 用左右半格的亮度編碼格號，每側八階，相鄰兩階相差 28，容許 JPEG 壓縮造成的小幅誤差。
	/// 以原格率抽回 60 格，逐一核對檔名與像素，避免只比檔名而漏掉取到前一格的情形。
	@Test(arguments: [(60_000, 59.94), (30_000, 29.97), (24_000, 23.976), (30, 30.0)])
	private func `extracts each source frame at its own rate`(scale: Int, fps: Double) async throws {
		let directory: URL = FileManager.default.temporaryDirectory
			.appendingPathComponent("frametap-interval-\(UUID().uuidString)", isDirectory: true)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: directory) }
		let source: URL = directory.appendingPathComponent("clip.mov")
		let output: URL = directory.appendingPathComponent("frames", isDirectory: true)
		let step: CMTime = .init(value: scale == 30 ? 1 : 1001, timescale: CMTimeScale(scale))
		func level(_ index: Int) -> UInt8 { UInt8(30 + index % 8 * 28) }
		try await SyntheticClip.write(to: source, count: 60, step: step) { index, column in
			level(column < SyntheticClip.width / 2 ? index : index / 8)
		}
		try await FrameTap.parse([source.path, "--fps", String(fps), "--width", "96", "--out", output.path]).run()
		let names: [String] = try FileManager.default.contentsOfDirectory(atPath: output.path).sorted()
		try #require(names.count == 60)
		let interval: Double = CMTimeMultiply(step, multiplier: 60).seconds / 60
		for (index, name) in names.enumerated() {
			let seconds: Double = Double(index) * interval
			#expect(name == String(format: "frame_%04d_t%.3f.png", index + 1, seconds))
			let url: URL = output.appendingPathComponent(name)
			let data: CGImageSource = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
			let image: CGImage = try #require(CGImageSourceCreateImageAtIndex(data, 0, nil))
			let frame: LumaFrame = try .init(image: image)
			let left: UInt8 = try #require(frame.pixels.first)
			let right: UInt8 = try #require(frame.pixels.last)
			let matches: Bool = abs(Int(left) - Int(level(index))) < 14 && abs(Int(right) - Int(level(index / 8))) < 14
			#expect(matches, "\(fps) fps, \(name)")
		}
	}
}

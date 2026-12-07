//
//  FrameTapTests
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

@testable import FrameTap
import AVFoundation
import Foundation
import Testing

private final class ReferenceRestrictionTests {

	// MARK: - 測試

	/// 開檔用的 asset 禁止一切資料參照。
	@Test
	private func `opens the video with every reference forbidden`() {
		let asset: AVURLAsset = FrameTap.makeAsset(url: URL(fileURLWithPath: "/tmp/clip.mov"))
		#expect(asset.referenceRestrictions == .forbidAll)
	}

	/// 只帶資料參照、影像資料在另一個檔案的影片：不設限制時解得出畫面，經 `frametap` 開啟時一張都不輸出；
	/// 同一組參數開影像資料所在的那支影片則照常輸出，確認零輸出來自參照被擋、不是別的原因。
	@Test
	private func `does not read frames through a reference movie`() async throws {
		let directory: URL = FileManager.default
			.temporaryDirectory
			.appendingPathComponent("frametap-reference-\(UUID().uuidString)", isDirectory: true)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		defer {
			// 清理暫存目錄失敗不影響測試結果，只會留下系統暫存區的殘檔。
			try? FileManager.default.removeItem(at: directory)
		}
		let source: URL = directory.appendingPathComponent("source.mov")
		let reference: URL = directory.appendingPathComponent("reference.mov")
		let output: URL = directory.appendingPathComponent("frames", isDirectory: true)
		try await SyntheticClip.write(to: source)
		try await writeReferenceMovie(to: reference, pointingAt: source)

		let control: URL = directory.appendingPathComponent("control", isDirectory: true)
		try await FrameTap.parse([source.path, "--fps", "1", "--out", control.path]).run()
		#expect(try !FileManager.default.contentsOfDirectory(atPath: control.path).isEmpty)

		let unrestricted: AVAssetImageGenerator = .init(asset: AVURLAsset(url: reference))
		_ = try await unrestricted.image(at: CMTime(seconds: 1, preferredTimescale: 600))

		let command: FrameTap = try FrameTap.parse([reference.path, "--fps", "1", "--out", output.path])
		// 參照被擋時可能在讀時長就拋錯、也可能逐格失敗後照常結束；兩者都算沒有輸出，錯誤本身不檢查。
		try? await command.run()
		// 提早拋錯時輸出目錄可能還沒建立，讀不到目錄即視為零張。
		let written: [String] = (try? FileManager.default.contentsOfDirectory(atPath: output.path)) ?? []
		#expect(written.isEmpty)
	}

	// MARK: - 輔助

	/// 寫出只含影片標頭、樣本資料留在 `source` 的參照影片。
	private func writeReferenceMovie(to url: URL, pointingAt source: URL) async throws {
		let sourceMovie: AVMovie = .init(url: source)
		let movie: AVMutableMovie = try .init(settingsFrom: sourceMovie, options: nil)
		let duration: CMTime = try await sourceMovie.load(.duration)
		try movie.insertTimeRange(
			CMTimeRange(start: .zero, duration: duration),
			of: sourceMovie,
			at: .zero,
			copySampleData: false
		)
		try movie.writeHeader(to: url, fileType: .mov, options: .addMovieHeaderToDestination)
	}
}

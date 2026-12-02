//
//  FrameTapTests
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

@testable import FrameTap
import Testing

private final class OptionValidationTests {

	/// 不帶任何數值選項時採預設值，必須通過驗證。
	@Test
	private func `accepts the default options`() throws {
		_ = try FrameTap.parse(["clip.mp4"])
	}

	/// 區間端點與小於 1 的正數都是合法值，不得被誤擋。
	@Test(arguments: [
		["--fps", "0.5"],
		["--width", "1"],
		["--quality", "0"],
		["--quality", "1"]
	])
	private func `accepts boundary values`(options: [String]) throws {
		_ = try FrameTap.parse(["clip.mp4"] + options)
	}

	/// `still` 模式的專用選項搭配 `--mode still` 時接受區間端點與一般值。
	@Test(arguments: [
		["--mode", "still"],
		["--mode", "still", "--still-threshold", "1"],
		["--mode", "still", "--still-threshold", "0.006", "--min-still", "0.1"],
		["--mode", "still", "--scene-change", "1", "--every-still"],
		["--mode", "interval"]
	])
	private func `accepts still mode options with the still mode`(options: [String]) throws {
		_ = try FrameTap.parse(["clip.mp4"] + options)
	}

	/// `--fps` 只接受有限的正數；`0` 與負值原本會被夾成 1 幀而照常輸出，`nan` 與 `inf` 則無法換算成幀數。
	@Test(arguments: ["0", "-1", "nan", "inf"])
	private func `rejects a non-positive or non-finite fps`(value: String) {
		#expect(throws: (any Error).self) { try FrameTap.parse(["clip.mp4", "--fps=\(value)"]) }
	}

	/// `--width` 只接受正整數。
	@Test(arguments: ["0", "-1"])
	private func `rejects a non-positive width`(value: String) {
		#expect(throws: (any Error).self) { try FrameTap.parse(["clip.mp4", "--width=\(value)"]) }
	}

	/// `--quality` 只接受 help 文字宣告的 0–1 區間。
	@Test(arguments: ["-0.1", "1.1", "nan"])
	private func `rejects a quality outside zero to one`(value: String) {
		#expect(throws: (any Error).self) { try FrameTap.parse(["clip.mp4", "--quality=\(value)"]) }
	}

	/// `still` 模式的專用選項在預設的 `interval` 模式下沒有作用，給了就拒絕。
	@Test(arguments: [
		["--still-threshold", "0.01"],
		["--min-still", "1"],
		["--scene-change", "0.5"],
		["--every-still"],
		["--mode", "interval", "--every-still"]
	])
	private func `rejects still mode options without the still mode`(options: [String]) {
		#expect(throws: (any Error).self) { try FrameTap.parse(["clip.mp4"] + options) }
	}

	/// `--still-threshold` 與 `--scene-change` 只接受大於 0、不大於 1 的值，`--min-still` 只接受有限的正數。
	@Test(arguments: [
		["--still-threshold=0"],
		["--still-threshold=1.5"],
		["--still-threshold=nan"],
		["--scene-change=0"],
		["--scene-change=-0.5"],
		["--scene-change=inf"],
		["--min-still=0"],
		["--min-still=-1"],
		["--min-still=inf"]
	])
	private func `rejects out of range still mode values`(options: [String]) {
		#expect(throws: (any Error).self) { try FrameTap.parse(["clip.mp4", "--mode", "still"] + options) }
	}

	/// `--mode` 只接受 `interval` 與 `still`。
	@Test
	private func `rejects an unknown mode`() {
		#expect(throws: (any Error).self) { try FrameTap.parse(["clip.mp4", "--mode", "keyframe"]) }
	}
}

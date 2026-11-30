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

	// MARK: - 合法輸入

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

	// MARK: - 非法輸入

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
}

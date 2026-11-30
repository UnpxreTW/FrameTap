//
//  FrameTapKitTests
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import FrameTapKit
import Testing

private final class TimeParserTests {

	// MARK: - 合法輸入

	/// 三種文件承諾的格式（秒、分:秒、時:分:秒）各自換算成正確秒數。
	@Test
	private func `parses the three documented formats`() throws {
		#expect(try TimeParser.parse("90") == 90)
		#expect(try TimeParser.parse("1:30") == 90)
		#expect(try TimeParser.parse("1:2:3") == 3723)
		#expect(try TimeParser.parse("0") == 0)
	}

	/// 最後一個欄位（秒）可帶小數，用於次秒級的抽幀起點。
	@Test
	private func `accepts a fractional seconds field`() throws {
		#expect(try TimeParser.parse("1:05.5") == 65.5)
		#expect(try TimeParser.parse("7.25") == 7.25)
	}

	/// 最前面的欄位不設上限——`90:00` 是 90 分鐘、不是格式錯誤。
	@Test
	private func `accepts an unbounded leading field`() throws {
		#expect(try TimeParser.parse("90:00") == 5400)
		#expect(try TimeParser.parse("100:0:0") == 360_000)
	}

	// MARK: - 非法輸入

	/// 拒收 `Double(_:)` 認得的非有限值——這類輸入原本過得了段數檢查，要到後續的區間檢查與幀數換算才失敗。
	@Test(arguments: ["nan", "inf", "-inf", "NaN", "Infinity", "1:nan", "inf:30"])
	private func `rejects non-finite literals`(input: String) {
		#expect(throws: FrameTapError.self) { try TimeParser.parse(input) }
	}

	/// 拒收正負號與科學記號——`1e3` 原本會被解析成 1000 秒。
	@Test(arguments: ["-30", "+90", "1e3", "1E3", "0x10", "1:-30", "-1:30"])
	private func `rejects signs and alternative number literals`(input: String) {
		#expect(throws: FrameTapError.self) { try TimeParser.parse(input) }
	}

	/// 拒收小數形式的時、分欄位——`1.5:30` 原本會被算成 120 秒。
	@Test(arguments: ["1.5:30", "1.5:2:3", "1:2.5:3", ".5", "5."])
	private func `rejects fractional non-seconds fields`(input: String) {
		#expect(throws: FrameTapError.self) { try TimeParser.parse(input) }
	}

	/// 拒收超出 0–59 的分、秒欄位（最前面的欄位不設上限）——`1:70` 原本會被算成 130 秒。
	@Test(arguments: ["1:70", "1:60", "0:99:00", "1:60:00", "1:2:99"])
	private func `rejects out of range fields`(input: String) {
		#expect(throws: FrameTapError.self) { try TimeParser.parse(input) }
	}

	/// 拒收欄位缺漏、段數過多、含空白或非 ASCII 數字的字串。
	@Test(arguments: ["", ":", "1:", ":30", "1:2:3:4", "abc", "1: 30", " 90", "１２"])
	private func `rejects malformed structures`(input: String) {
		#expect(throws: FrameTapError.self) { try TimeParser.parse(input) }
	}
}

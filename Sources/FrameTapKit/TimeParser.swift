//
//  FrameTapKit
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

/// 把 `S` / `MM:SS` / `HH:MM:SS` 三種時間字串解析成秒數的純函式命名空間。
///
/// - Important: 格式本身也在驗證範圍內，不只是「每段都轉得出數字」。`Double(_:)` 會接受
/// `nan`、`inf`、`-inf` 與科學記號（`1e3`），因此「逐段 `Double(_:)` 後比對段數」擋不住這些
/// 輸入。其中換算得出有限值的（`1e3`、`1:70`）會靜默變成使用者沒要求的秒數，抽出的影格落在
/// 錯誤的時間區間；`nan` 與 `-inf` 則要到後續的區間檢查與幀數換算才失敗，訊息指不出真正的病因。
public enum TimeParser {

	/// 解析時間字串並回傳秒數，格式不合即拋 `FrameTapError`。
	///
	/// 依冒號分段，最多三段，欄位規則如下：
	/// - 每個欄位只接受 ASCII 數字，故 `nan`、`inf`、`1e3`、`-30`、全形數字一律拒收。
	/// - 只有**最前面**的欄位不設上限（`90:00` 合法，代表 90 分鐘），其餘欄位須落在 `0 ..< 60`。
	/// - 只有**最後**一個欄位（秒）可帶小數，其餘欄位須為整數，故 `1.5:30` 拒收。
	///
	/// - Parameter value: 使用者輸入的時間字串，例如 `90`、`1:30`、`0:01:05.5`。
	/// - Returns: 換算後的秒數，恆為有限的非負值。
	public static func parse(_ value: String) throws -> Double {
		let fields: [String] = value.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
		guard fields.count <= 3 else { throw FrameTapError("invalid time '\(value)' (too many ':' components)") }
		var seconds: Double = 0
		for (position, field) in fields.enumerated() {
			let isSecondsField: Bool = position == fields.count - 1
			let parsed: Double? = isSecondsField ? unsignedDecimal(field) : unsignedInteger(field)
			guard let number: Double = parsed else {
				throw FrameTapError("invalid time '\(value)' (expected S, MM:SS, or HH:MM:SS)")
			}
			guard position == 0 || number < 60 else {
				throw FrameTapError("invalid time '\(value)' (component '\(field)' must be below 60)")
			}
			seconds = seconds * 60 + number
		}
		guard seconds.isFinite else { throw FrameTapError("invalid time '\(value)' (out of representable range)") }
		return seconds
	}

	// MARK: Private

	/// 解析無號整數欄位（時、分）；空字串、正負號、小數點與非 ASCII 數字一律回 `nil`。
	private static func unsignedInteger(_ text: String) -> Double? {
		guard
			!text.isEmpty,
			text.allSatisfy(isASCIIDigit)
		else { return nil }
		return Double(text)
	}

	/// 解析無號十進位欄位（秒），可帶小數點；小數點兩側都須有 ASCII 數字，故 `.5` 與 `5.` 皆回 `nil`。
	private static func unsignedDecimal(_ text: String) -> Double? {
		let components: [Substring] = text.split(separator: ".", omittingEmptySubsequences: false)
		guard components.count <= 2 else { return nil }
		let isPlainDecimal: Bool = components.allSatisfy { component in
			!component.isEmpty && component.allSatisfy(isASCIIDigit)
		}
		guard isPlainDecimal else { return nil }
		return Double(text)
	}

	/// 判斷字元是否為 ASCII 數字——`Character.isNumber` 連全形與其他書寫系統的數字都算，單用會把它們一併誤收。
	private static func isASCIIDigit(_ character: Character) -> Bool {
		character.isASCII && character.isNumber
	}
}

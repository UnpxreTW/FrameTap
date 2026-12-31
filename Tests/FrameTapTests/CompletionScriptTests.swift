//
//  FrameTapTests
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

@testable import FrameTap
import Testing

private final class CompletionScriptTests {

	/// zsh 補完檔裡，影片參數只列出 mp4、mov 檔與資料夾，副檔名的大小寫不拘。
	@Test
	private func `zsh completes the video argument with movie files`() {
		let script: String = FrameTap.completionScript(for: .zsh)
		let expected: String =
			#":video:_files -g '\''*.mp4 *.Mp4 *.mP4 *.MP4 *.mov *.Mov *.mOv *.moV *.MOv *.MoV *.mOV *.MOV'\''"#
		#expect(script.contains(expected))
	}

	/// bash 補完檔裡，影片參數只列出 mp4、mov 檔與資料夾，副檔名的大小寫不拘。
	@Test
	private func `bash completes the video argument with movie files`() {
		let script: String = FrameTap.completionScript(for: .bash)
		let expected: String = "-o plusdirs -fX '!*.@(mp4|Mp4|mP4|MP4|mov|Mov|mOv|moV|MOv|MoV|mOV|MOV)'"
		#expect(script.contains(expected))
	}

	/// fish 補完檔裡，影片參數只列出 mp4、mov 檔與資料夾，副檔名的大小寫不拘。
	@Test
	private func `fish completes the video argument with movie files`() {
		let script: String = FrameTap.completionScript(for: .fish)
		let expected: String =
			#"set -l exts \'mp4\' \'Mp4\' \'mP4\' \'MP4\' \'mov\' \'Mov\' \'mOv\' \'moV\' \'MOv\' \'MoV\' \'mOV\' \'MOV\';"#
		#expect(script.contains(expected))
	}

	/// zsh 補完檔裡，`--out` 只列出資料夾。
	@Test
	private func `zsh completes the output option with directories`() throws {
		let script: String = FrameTap.completionScript(for: .zsh)
		let line: Substring = try #require(script.split(separator: "\n").first { $0.contains("'--out[") })
		#expect(line.contains(":out:_files -/'"))
	}
}

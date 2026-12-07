//
//  FrameTapTests
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import Testing

// MARK: - StillModeEndToEndTests

private final class StillModeEndToEndTests {

	// MARK: - 測試

	/// 預設每個場景只輸出最後一段：第一段與第二段只差左側 40% 的方塊、屬同一場景，只留第二段；
	/// 第三段整面換掉、自成一個場景。兩張分別在第二、三段的 80% 位置（第 19、31 個掃描格）。
	@Test
	private func `outputs the last still of each scene by default`() async throws {
		let names: [String] = try await SyntheticClip.run(extraArguments: [])
		#expect(names == ["frame_0001_t3.167.png", "frame_0002_t5.167.png"])
	}

	/// `--every-still` 時三個靜止段各輸出一張，位置是各段的 80%（第 7、19、31 個掃描格）。
	@Test
	private func `outputs every still with the every-still flag`() async throws {
		let names: [String] = try await SyntheticClip.run(extraArguments: ["--every-still"])
		#expect(names == ["frame_0001_t1.167.png", "frame_0002_t3.167.png", "frame_0003_t5.167.png"])
	}

	/// `--scene-change` 調到比方塊占的區塊比例（約 40%）還低時，第一段與第二段被判成不同場景，三段都輸出。
	@Test
	private func `a lower scene change ratio splits the box step into its own scene`() async throws {
		let names: [String] = try await SyntheticClip.run(extraArguments: ["--scene-change", "0.3"])
		#expect(names == ["frame_0001_t1.167.png", "frame_0002_t3.167.png", "frame_0003_t5.167.png"])
	}

	/// `--min-still` 比最長的靜止段（1.5 秒）還長時沒有任何靜止段，不輸出影格。
	@Test
	private func `a minimum still longer than every still outputs nothing`() async throws {
		let names: [String] = try await SyntheticClip.run(extraArguments: ["--min-still", "2", "--every-still"])
		#expect(names.isEmpty)
	}

	/// 門檻設得比任何轉場的差異都高時，整段都算靜止、只剩一個靜止段，輸出它 80% 位置的那一格。
	@Test
	private func `a threshold above every transition merges the clip into one still`() async throws {
		let names: [String] = try await SyntheticClip.run(extraArguments: ["--still-threshold", "1", "--every-still"])
		#expect(names == ["frame_0001_t4.333.png"])
	}

	/// 選出的靜止段比 `--max-frames` 多時，只輸出上限張數：三段取兩段時留第 0、2 段（第 7、31 個掃描格），
	/// 序號依留下的張數重排。
	@Test
	private func `keeps at most max frames when more stills are selected`() async throws {
		let names: [String] = try await SyntheticClip.run(extraArguments: ["--every-still", "--max-frames", "2"])
		#expect(names == ["frame_0001_t1.167.png", "frame_0002_t5.167.png"])
	}

	/// `--max-frames 1` 時三個靜止段只輸出中間那一段（第 19 個掃描格）。
	@Test
	private func `keeps a single frame with a max frames of one`() async throws {
		let names: [String] = try await SyntheticClip.run(extraArguments: ["--every-still", "--max-frames", "1"])
		#expect(names == ["frame_0001_t3.167.png"])
	}

	/// 選出的張數不超過 `--max-frames` 時照常輸出全部，不受上限影響。
	@Test
	private func `keeps every selected still within max frames`() async throws {
		let names: [String] = try await SyntheticClip.run(extraArguments: ["--every-still", "--max-frames", "3"])
		#expect(names == ["frame_0001_t1.167.png", "frame_0002_t3.167.png", "frame_0003_t5.167.png"])
	}
}

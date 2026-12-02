//
//  FrameTap
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import ArgumentParser

/// `--mode` 選項接受的取樣方式。
internal enum SamplingMode: String, ExpressibleByArgument {

	/// 區間內等時間間隔取樣，張數由 `--fps` 與 `--max-frames` 決定；預設方式。
	case interval

	/// 只在畫面停下來時取樣：先以低解析度掃過整段找出靜止段，每段取一張，用於帶動畫的簡報類影片。
	case still
}

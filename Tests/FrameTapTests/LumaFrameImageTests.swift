//
//  FrameTapTests
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

@testable import FrameTap
import CoreGraphics
import Foundation
import FrameTapKit
import Testing

// MARK: - LumaFrameImageTests

private final class LumaFrameImageTests {

	/// 純紅、純綠、純藍、白、中灰、黑六個像素依 `(77R + 150G + 29B) >> 8` 換算成 76、149、28、255、128、0，
	/// 排列順序與來源影像相同（逐列、由上而下）。
	@Test
	private func `converts RGB pixels with the integer luma weights`() throws {
		let RGBA: [UInt8] = [
			255, 0, 0, 255,
			0, 255, 0, 255,
			0, 0, 255, 255,
			255, 255, 255, 255,
			128, 128, 128, 255,
			0, 0, 0, 255
		]
		let image: CGImage = try #require(ImageFixture.makeImage(width: 3, height: 2, RGBA: RGBA))
		let frame: LumaFrame = try .init(image: image)
		#expect(frame.width == 3)
		#expect(frame.height == 2)
		#expect(frame.pixels == [76, 149, 28, 255, 128, 0])
	}
}

// MARK: - ImageFixture

/// 以 sRGB 色彩空間的 8 位元 RGBA 位元組建立測試用影像。
private enum ImageFixture {

	/// 逐列排列的 RGBA 位元組建成 `CGImage`；建立失敗回傳 `nil`。
	fileprivate static func makeImage(width: Int, height: Int, RGBA: [UInt8]) -> CGImage? {
		guard
			let colorSpace: CGColorSpace = .init(name: CGColorSpace.sRGB),
			let provider: CGDataProvider = .init(data: Data(RGBA) as CFData)
		else { return nil }
		return CGImage(
			width: width,
			height: height,
			bitsPerComponent: 8,
			bitsPerPixel: 32,
			bytesPerRow: width * 4,
			space: colorSpace,
			bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
			provider: provider,
			decode: nil,
			shouldInterpolate: false,
			intent: .defaultIntent
		)
	}
}

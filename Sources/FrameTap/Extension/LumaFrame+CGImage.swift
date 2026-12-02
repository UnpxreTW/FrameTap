//
//  FrameTap
//
//  Copyright © 2026 Unpxre (GitHub: UnpxreTW)
//  Licensed under the MIT License. See LICENSE for details.
//
//  SPDX-License-Identifier: MIT

import CoreGraphics
import FrameTapKit

extension LumaFrame {

	/// 把 `CGImage` 轉成同尺寸的亮度畫面。
	///
	/// 先以影像自己的 RGB 色彩空間畫進 8 位元 RGBA 緩衝區（不是 RGB、或該色彩空間建不出 8 位元繪圖
	/// 緩衝區時改用 sRGB），再逐像素以
	/// `(77 × R + 150 × G + 29 × B) >> 8` 換算亮度。用整數係數而不畫進灰階 context：灰階 context
	/// 會依色彩空間做色彩管理，算出的亮度與預設門檻量測時用的換算方式不同。
	///
	/// - Parameter image: 來源影像，應為不透明影像；alpha 不參與計算。
	/// - Throws: 無法建立繪圖緩衝區時拋出 `FrameTapError`。
	internal init(image: CGImage) throws {
		let width: Int = image.width
		let height: Int = image.height
		let bytesPerRow: Int = width * 4
		let sRGB: CGColorSpace = .init(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
		let candidates: [CGColorSpace] = (image.colorSpace.flatMap { space in
			space.model == .rgb ? [space] : nil
		} ?? []) + [sRGB]
		var RGBA: [UInt8] = .init(repeating: 0, count: bytesPerRow * height)
		let drawn: Bool = RGBA.withUnsafeMutableBytes { buffer in
			for colorSpace in candidates {
				guard
					let context: CGContext = .init(
						data: buffer.baseAddress,
						width: width,
						height: height,
						bitsPerComponent: 8,
						bytesPerRow: bytesPerRow,
						space: colorSpace,
						bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
					)
				else { continue }
				context.interpolationQuality = .none
				context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
				return true
			}
			return false
		}
		guard drawn else { throw FrameTapError("cannot create a bitmap context for luma conversion") }
		var pixels: [UInt8] = .init(repeating: 0, count: width * height)
		for index in 0 ..< width * height {
			let red: Int = .init(RGBA[index * 4])
			let green: Int = .init(RGBA[index * 4 + 1])
			let blue: Int = .init(RGBA[index * 4 + 2])
			pixels[index] = UInt8((77 * red + 150 * green + 29 * blue) >> 8)
		}
		self.init(width: width, height: height, pixels: pixels)
	}
}

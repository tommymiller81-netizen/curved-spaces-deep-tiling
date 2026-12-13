//	make-icon.swift  (optional helper)
//
//	Makes the ten images of the Mac's AppIcon set from a square part of an image:  the picture
//	in the rounded square of macOS 11 and later (824 of 1024 pixels, corners of radius 185.4),
//	a soft shadow below it and a thin light line along its edge.  The shape, shadow and line
//	were measured from the icon of version 6.2.1 (icon_512x512@2x.png):  the shadow matches it
//	within a few levels in 255, row by row below the icon and column by column beside it.  The
//	picture is reduced by halves and then to the size, so that each step averages pixels;  its
//	colors are not converted (the parts in this folder are sRGB).  It writes only the ten files,
//	and gives the same bytes each time.
//
//	To build and run it, in Terminal:
//
//		swiftc -O make-icon.swift -o /tmp/make-icon
//		/tmp/make-icon <image> <x> <y> <side> <folder>
//
//	(x, y) is the top left pixel of the square, counted from the image's top left corner, and
//	side its width in pixels.  For a whole part saved in this folder, give 0 0 1500.

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let a = CommandLine.arguments
if a.count != 6 {
	FileHandle.standardError.write("usage:  make-icon <image> <x> <y> <side> <folder>\n".data(using: .utf8)!)
	exit(2)
}
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!
let whole = CGImageSourceCreateImageAtIndex(src, 0, nil)!
let side = Int(a[4])!
let photo = whole.cropping(to: CGRect(x: Int(a[2])!, y: Int(a[3])!, width: side, height: side))!
let outDir = a[5]

func scaled(_ img: CGImage, _ s: Int) -> CGImage {
	let ctx = CGContext(data: nil, width: s, height: s, bitsPerComponent: 8, bytesPerRow: 0, space: srgb,
						bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
	ctx.interpolationQuality = .high
	ctx.draw(img, in: CGRect(x: 0, y: 0, width: s, height: s))
	return ctx.makeImage()!
}

//	Reduce by halves first, so that each step averages its pixels.
func reduced(_ img: CGImage, to s: Int) -> CGImage {
	var cur = img
	while cur.width / 2 >= s * 2 { cur = scaled(cur, cur.width / 2) }
	return scaled(cur, s)
}

func roundedSquare(_ r: CGRect, _ radius: CGFloat) -> CGPath {
	return CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

for (name, s) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128),
				  ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
	let k = CGFloat(s) / 1024
	let ctx = CGContext(data: nil, width: s, height: s, bitsPerComponent: 8, bytesPerRow: 0, space: srgb,
						bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
	ctx.interpolationQuality = .high
	let body = CGRect(x: 100 * k, y: 100 * k, width: 824 * k, height: 824 * k)
	let path = roundedSquare(body, 185.4 * k)
	//	the shadow, below the body
	ctx.saveGState()
	ctx.setShadow(offset: CGSize(width: 0, height: -10 * k), blur: 10 * k, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.3))
	ctx.addPath(path); ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)); ctx.fillPath()
	ctx.restoreGState()
	//	the picture
	let p = reduced(photo, to: Int((824 * k).rounded()))
	ctx.saveGState()
	ctx.addPath(path); ctx.clip()
	ctx.draw(p, in: body)
	ctx.restoreGState()
	//	the thin light line along the edge
	ctx.saveGState()
	ctx.addPath(path); ctx.clip()
	ctx.addPath(path)
	ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.42))
	ctx.setLineWidth(4 * k)		//	half of it is inside the clip:  2 pixels at 1024
	ctx.strokePath()
	ctx.restoreGState()
	let url = URL(fileURLWithPath: "\(outDir)/icon_\(name).png")
	let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
	CGImageDestinationAddImage(d, ctx.makeImage()!, nil)
	CGImageDestinationFinalize(d)
	print("icon_\(name).png  \(s) x \(s)")
}

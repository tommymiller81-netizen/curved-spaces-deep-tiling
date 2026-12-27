#!/usr/bin/env python3
#	measure-picture.py
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.13).  See "Read Me - Tests.txt".
#
#	Measures the published picture of the Hubble Ultra Deep Field (2004), for the numbers with which
#	CurvedSpacesSynthetic.c gives its picture the same sky and the same average color:
#
#	1.	The sky:  its brightness and its grain, in ten dark parts of the picture, away from the galaxies.  The
#		grain also with 2 × 2 and 4 × 4 pixels averaged, as in pictures of 0.06 and 0.12 arcseconds a pixel.
#	2.	The colors:  how much red, green and blue the pixels between 50 and 160 of 255 above the sky hold.
#
#	Usage:	python3 measure-picture.py <HUDF_2004.tif>			(needs numpy and Pillow;  about 15 seconds)
#	The file is the 6200 × 6200 pixel picture, 0.03 arcseconds a pixel, that comes with the program's
#	"Deep Fields".  Its colors are in Adobe RGB;  the program draws in sRGB, so they are converted first.
#	It isn't part of the tests' run:  the program has its numbers, and test 21 compares the sky that it draws.

import sys
import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None

#	from linear Adobe RGB (1998) to linear sRGB, which has the same white
ADOBE_TO_SRGB = np.array([	[1.39828340, -0.39828312, 0.0],
							[0.0,         1.0,        0.0],
							[0.0,        -0.04293829, 1.04293825]], np.float32)
DARK_PARTS = [	(1500, 1500), (1500, 3000), (1500, 4200), (3000, 1400), (3000, 3000),		#	top, left
				(3000, 4300), (4300, 1700), (4300, 3100), (4300, 4200), (2300, 2300)]
PART_SIZE = 800


def read_as_srgb(path):
	picture = np.asarray(Image.open(path).convert("RGB"))
	decode = ((np.arange(256) / 255.0) ** (563.0 / 256.0)).astype(np.float32)
	result = np.empty(picture.shape, np.uint8)
	for top in range(0, picture.shape[0], 500):
		linear = np.clip(decode[picture[top:top + 500]] @ ADOBE_TO_SRGB.T, 0.0, 1.0)
		encoded = np.where(linear <= 0.0031308, 12.92 * linear, 1.055 * linear ** (1.0 / 2.4) - 0.055)
		result[top:top + 500] = (255.0 * encoded + 0.5).astype(np.uint8)
	return result


def smooth(a, sigma):
	reach = int(4.0 * sigma + 0.5)
	kernel = np.exp(-0.5 * (np.arange(-reach, reach + 1) / sigma) ** 2)
	kernel = (kernel / kernel.sum()).astype(np.float32)
	for axis in (0, 1):
		padded = np.pad(a, [(reach, reach) if i == axis else (0, 0) for i in (0, 1)], mode="reflect")
		total = np.zeros_like(a)
		for k, w in enumerate(kernel):
			total += w * (padded[k:k + a.shape[0], :] if axis == 0 else padded[:, k:k + a.shape[1]])
		a = total
	return a


def shrink(mask, times):
	#	leaves out what lies next to anything outside the mask
	for _ in range(times):
		m = np.pad(mask, 1)
		mask = m[1:-1, 1:-1] & m[:-2, 1:-1] & m[2:, 1:-1] & m[1:-1, :-2] & m[1:-1, 2:]
	return mask


if __name__ == "__main__":
	if len(sys.argv) != 2:
		sys.exit("usage:  measure-picture.py <HUDF_2004.tif>")
	picture = read_as_srgb(sys.argv[1])
	np.set_printoptions(precision=2, suppress=True, floatmode="fixed")

	levels, grains, neighbors = [], {1: [], 2: [], 4: []}, []
	for top, left in DARK_PARTS:
		a = picture[top:top + PART_SIZE, left:left + PART_SIZE].astype(np.float32)
		s = smooth(a.mean(2), 4.0)
		dark = shrink(s < np.percentile(s, 45.0), 3)		#	the darker half of it, where there are no galaxies to see
		levels.append(a[dark].mean(0))
		d = a - levels[-1]
		for n in grains:
			h = PART_SIZE // n
			whole = dark.reshape(h, n, h, n).all((1, 3))
			grains[n].append(d.reshape(h, n, h, n, 3).mean((1, 3))[whole].std(0))
		both = dark[:, 1:] & dark[:, :-1]
		neighbors.append((d[:, 1:][both] * d[:, :-1][both]).mean(0) / grains[1][-1] ** 2)
	level = np.mean(levels, 0)
	print("The sky in ten dark parts, red, green and blue, in steps of 255:")
	print("    brightness            ", level, "   of white: ", " ".join("%.4f" % v for v in level / 255.0))
	for n in grains:
		g = np.mean(grains[n], 0)
		print("    grain at %.2f\" a pixel " % (0.03 * n), g, "   of white: ", " ".join("%.4f" % v for v in g / 255.0))
	print("    a pixel and the next one go together by", np.mean(neighbors, 0))

	total, number = np.zeros(3), 0
	for top in range(1000, 5000, 500):
		#	(smoothed a little, or the brightest grains would count and not their neighbors)
		a = picture[top:top + 500, 1000:5000].astype(np.float32)
		a = np.stack([smooth(a[..., c], 1.5) for c in range(3)], 2) - level
		mean = a.mean(2)
		chosen = (mean > 50.0) & (mean < 160.0)
		total += a[chosen].sum(0)
		number += int(chosen.sum())
	print("The colors of its %d pixels between 50 and 160 above the sky:  red, green and blue as" % number, 3.0 * total / total.sum())

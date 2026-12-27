#!/usr/bin/env python3
#	fit-picture.py
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.13).  See "Read Me - Tests.txt".
#
#	Finds the starting values with which the synthetic deep field comes closest to the published picture of the
#	Hubble Ultra Deep Field (2004):  the factor on the galaxies' sizes, the young stars' share of their light,
#	how much each band adds to its color, and where each color's tone curve begins to bend
#	(CurvedSpacesSynthetic.c, gBandWeights, gToneKnees and StartSyntheticSettings()).
#
#	The program's galaxies give the light.  This script adds the published picture's sky, cuts it off at
#	black, bends it by the tone curve, rounds it to whole steps of 255 and averages 2 × 2 pixels.  Then it
#	measures the result and the published picture in the same way:
#
#		colors		how much red, green and blue the pixels hold, in eight steps of brightness above the sky
#		hues		in the same steps, the shares of pixels with more green, less green, or more blue than the others
#		shares		how much of the picture is brighter than each of eleven levels
#		patches		how many patches brighter than each of five levels there are, larger than each of nine sizes
#
#	A pair of pictures scores the root mean square difference of each (of the logarithms, for shares and
#	patches), the colors counting twice.  An evolution search finds the band weights and the bends with the lowest score.
#
#	Usage:	python3 fit-picture.py <test-synthetic> <Hyperbolic First.gen> <HUDF_2004.tif> [<size>,<young> ...]
#		or	python3 fit-picture.py <test-synthetic> <Hyperbolic First.gen> <HUDF_2004.tif> own
#	"test-synthetic" is test 21's program, which run-tests.sh leaves in its build folder.  Each pair is a factor
#	on the sizes and a share of young stars to try;  without any it tries 2,0.05, the program's own.
#	With "own" it looks for nothing:  it measures the program's two sets of starting values as they are, and the
#	four quarters of the published picture against the whole, for the numbers in "Read Me - Deep Tiling.txt"
#	(about 15 seconds).
#	Needs numpy, scipy and Pillow, 200 MB of free disk space in the temporary folder, and with four processors
#	about a minute for each pair.  The score moves by about 0.03 with the fields and the grain that chance brings.
#	It isn't part of the tests' run:  the program has its numbers.

import importlib.util
import os
import subprocess
import sys
import tempfile
from multiprocessing import Pool

import numpy as np
from scipy import ndimage, optimize, stats

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("measure_picture", os.path.join(HERE, "measure-picture.py"))
measure_picture = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(measure_picture)

#	The published picture's sky, after the cut at black (measure-picture.py), as parts of white.
SKY_LEVEL = (0.0497, 0.0431, 0.0366)
SKY_GRAIN = (0.0578, 0.0395, 0.0691)

SIZE = 2200			#	pixels of 0.03 arcseconds along each side of a synthetic picture
FIELDS = (1, 2, 3)
NAMES = ("green weight", "blue weight", "red knee", "green knee", "blue knee")
START = np.array((1.4, 3.2, 0.3, 0.2, 0.5))		#	the program's own
SPREAD = np.array((0.12, 0.35, 0.12, 0.10, 0.12))
CHILDREN, PARENTS, GENERATIONS = 16, 4, 8

STEPS = ((8, 15), (15, 25), (25, 50), (50, 80), (80, 120), (120, 160), (160, 200), (200, 235))
SHARE_LEVELS = (12, 20, 30, 40, 65, 90, 110, 140, 170, 200, 220)
PATCH_LEVELS = (20, 40, 65, 110, 170)
PATCH_SIZES = (5, 12, 25, 50, 125, 250, 500, 1250, 2500)		#	pixels of 0.06 arcseconds


def before_the_cut(level, grain):
	#	The mean and the scatter of the normal distribution that has this mean and scatter once its negative part is set to 0.
	def cut(t):
		p, d = stats.norm.cdf(t), stats.norm.pdf(t)
		mean = t * p + d
		return mean, np.sqrt((t * t + 1.0) * p + t * d - mean * mean)
	t = optimize.brentq(lambda t: cut(t)[1] / cut(t)[0] - grain / level, -3.0, 8.0)
	scatter = level / cut(t)[0]
	return t * scatter, scatter


def average_2_by_2(a):
	return 0.25 * (a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2])


def measure(picture):
	#	picture:  in steps of 255, 0.06 arcseconds a pixel
	bands = [ndimage.gaussian_filter(picture[..., c], 0.75) for c in range(3)]
	bands = [b - float(np.median(b[::5, ::5])) for b in bands]
	mean = (bands[0] + bands[1] + bands[2]) / 3.0
	colors, hues = np.ones((len(STEPS), 3)), np.zeros((len(STEPS), 3))
	for i, (low, high) in enumerate(STEPS):
		chosen = (mean > low) & (mean <= high)
		if chosen.any():
			r, g, b = (x[chosen] for x in bands)
			colors[i] = 3.0 * np.array((r.sum(), g.sum(), b.sum())) / (r.sum() + g.sum() + b.sum())
			hues[i] = ((g > r) & (g > b)).mean(), ((g < r) & (g < b)).mean(), ((b > 1.05 * r) & (b > 1.05 * g)).mean()
	shares = np.array([(mean > t).mean() for t in SHARE_LEVELS])
	patches = np.empty((len(PATCH_LEVELS), len(PATCH_SIZES)))
	for i, t in enumerate(PATCH_LEVELS):
		areas = np.bincount(ndimage.label(mean > t)[0].ravel())[1:]
		patches[i] = [(areas > a).sum() / mean.size for a in PATCH_SIZES]
	return colors, hues, shares, patches


def average(measures):
	return [np.mean([m[k] for m in measures], 0) for k in range(4)]


def score(real, ours):
	#	(What a picture of 0.7 square arcminutes holds of an amount too small to count is no difference.)
	parts = (	ours[0] - real[0], ours[1] - real[1],
				np.log((ours[2] + 3e-5) / (real[2] + 3e-5)),
				np.log((ours[3] * 2.4e6 + 0.75) / (real[3] * 2.4e6 + 0.75)))
	parts = [float(np.sqrt((p ** 2).mean())) for p in parts]
	return 2.0 * parts[0] + parts[1] + parts[2] + parts[3], parts


def light_file(folder, size, young, field):
	return os.path.join(folder, "light-%g-%g-%d.f32" % (size, young, field))


def make_light(job):
	program, space, folder, size, young, field = job
	subprocess.run([program, "picture", space, "-", "light=" + light_file(folder, size, young, field), "width=%d" % SIZE,
					"height=%d" % SIZE, "view=%.8f" % (SIZE * 0.03 / 3600.0), "size=%g" % size, "young=%g" % young, "field=%d" % field],
					check=True, stdout=subprocess.DEVNULL)


def synthetic(job):
	folder, size, young, field, values = job
	light = np.memmap(light_file(folder, size, young, field), np.float32, "r", shape=(SIZE, SIZE, 3))
	grain = np.random.default_rng(5)
	weights, knees = (1.0, values[0], values[1]), values[2:]
	picture = np.empty((SIZE // 2, SIZE // 2, 3), np.float32)
	for c in range(3):
		level, scatter = before_the_cut(SKY_LEVEL[c], SKY_GRAIN[c])
		x = np.maximum(light[..., c] * np.float32(weights[c]) + np.float32(level)
						+ np.float32(scatter) * grain.standard_normal((SIZE, SIZE), np.float32), 0.0)
		k = np.float32(knees[c])
		x = np.where(x <= k, x, 1.0 - (1.0 - k) * np.exp(-np.maximum(x - k, 0.0) / (1.0 - k)))
		picture[..., c] = average_2_by_2(np.round(255.0 * x))
	return measure(picture)


def search(pool, real, folder, size, young):
	random = np.random.default_rng(7)
	middle, spread, best = START.copy(), SPREAD.copy(), None
	for _ in range(GENERATIONS):
		children = [middle] + [middle + spread * random.standard_normal(len(middle)) for _ in range(CHILDREN - 1)]
		for child in children:
			child[2:] = np.clip(child[2:], -0.5, 0.9)
		results = pool.map(synthetic, [(folder, size, young, f, child) for child in children for f in FIELDS], chunksize=1)
		scored = []
		for i, child in enumerate(children):
			ours = average(results[i * len(FIELDS):(i + 1) * len(FIELDS)])
			scored.append(score(real, ours) + (child, ours))
		scored.sort(key=lambda s: s[0])
		if best is None or scored[0][0] < best[0]:
			best = scored[0]
		chosen = np.array([s[2] for s in scored[:PARENTS]])
		middle = chosen.mean(0)
		spread = np.sqrt(0.5 * spread ** 2 + 0.8 * chosen.var(0)) + 1e-4
	return best


def show(real, ours):
	np.set_printoptions(precision=2, suppress=True, linewidth=200)
	print("    Above the sky, red, green and blue, and the shares with more green, less green, more blue;  the published picture | ours")
	for step, a, b, c, d in zip(STEPS, real[0], real[1], ours[0], ours[1]):
		print("        %3d to %3d " % step, a, b, "|", c, d)
	print("    Ten-thousandths of the picture brighter than", SHARE_LEVELS)
	print("        published ", 1e4 * real[2])
	print("        ours      ", 1e4 * ours[2])
	print("    Patches in the whole picture larger than", PATCH_SIZES, "pixels")
	for level, a, b in zip(PATCH_LEVELS, 9.61e6 * real[3], 9.61e6 * ours[3]):
		print("        brighter than %3d " % level, np.round(a).astype(int), "|", np.round(b).astype(int))


def compare_with_whole(real, ours):
	#	How many times as much of each as in the published picture.
	print("        area brighter than each level  ", ours[2] / real[2])
	print("        patches brighter than", PATCH_LEVELS[1], "      ", ours[3][1] / real[3][1])


def measure_own(pool, parts, real, folder, program, space):
	#	The program's own starting values, and what chance alone changes from one quarter of the picture to another.
	np.set_printoptions(precision=2, suppress=True, linewidth=200)
	for name, size, young in (("Closest to the Ultra Deep Field", 2.0, 0.05), ("Measured nearby, unchanged", 1.0, 0.0)):
		pool.map(make_light, [(program, space, folder, size, young, f) for f in FIELDS], chunksize=1)
		ours = average(pool.map(synthetic, [(folder, size, young, f, START) for f in FIELDS], chunksize=1))
		total, scores = score(real, ours)
		print("%s (sizes times %g, young stars %g):  score %.3f" % (name, size, young, total))
		print("    (colors %.3f, hues %.3f, shares %.3f, patches %.3f;" % tuple(scores), "the largest difference of a color %.3f)" % np.abs(ours[0] - real[0]).max())
		show(real, ours)
		print("    How many times as much as in the published picture:")
		compare_with_whole(real, ours)
	print("The published picture's own four quarters, each against the whole:")
	for part in parts:
		compare_with_whole(real, part)


if __name__ == "__main__":
	if len(sys.argv) < 4:
		sys.exit("usage:  fit-picture.py <test-synthetic> <Hyperbolic First.gen> <HUDF_2004.tif> [<size>,<young> ... | own]")
	program, space, published = os.path.abspath(sys.argv[1]), sys.argv[2], sys.argv[3]
	own = (sys.argv[4:] == ["own"])
	pairs = [] if own else [tuple(float(v) for v in a.split(",")) for a in sys.argv[4:]] or [(2.0, 0.05)]
	with tempfile.TemporaryDirectory() as folder, Pool() as pool:
		picture = measure_picture.read_as_srgb(published)
		quarters = [average_2_by_2(picture[y:y + 3100, x:x + 3100].astype(np.float32)) for y in (0, 3100) for x in (0, 3100)]
		parts = pool.map(measure, quarters, chunksize=1)
		real = average(parts)
		del picture, quarters
		if own:
			measure_own(pool, parts, real, folder, program, space)
			sys.exit()
		found = []
		for size, young in pairs:
			pool.map(make_light, [(program, space, folder, size, young, f) for f in FIELDS], chunksize=1)
			ours = average(pool.map(synthetic, [(folder, size, young, f, START) for f in FIELDS], chunksize=1))
			own = score(real, ours)
			best = search(pool, real, folder, size, young)
			found.append((best[0], size, young, best))
			print("Sizes times %g, young stars %g:  the program's weights and bends score %.3f;  the best ones found %.3f" % (size, young, own[0], best[0]))
			print("    (colors %.3f, hues %.3f, shares %.3f, patches %.3f)" % tuple(best[1]),
					",  ".join("%s %.2f" % pair for pair in zip(NAMES, best[2])), flush=True)
			for f in FIELDS:
				os.remove(light_file(folder, size, young, f))
		score_, size, young, best = min(found, key=lambda f: f[0])
		print("Sizes times %g, young stars %g, beside the published picture:" % (size, young))
		show(real, best[3])

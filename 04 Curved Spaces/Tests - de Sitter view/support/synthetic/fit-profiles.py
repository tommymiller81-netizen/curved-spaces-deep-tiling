#!/usr/bin/env python3
#	fit-profiles.py
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.13).  See "Read Me - Tests.txt".
#
#	Works out the tables of numbers that CurvedSpacesSynthetic.c draws its galaxies with:
#
#	1.	An exponential disk and de Vaucouleurs' law for ellipticals and bulges, each as a sum of round
#		Gaussians, which stay Gaussians when a galaxy is tilted and when a telescope blurs it (the idea of
#		Hogg & Lang 2013, PASP 125, 719;  the numbers here are this script's own).  De Vaucouleurs' law is
#		cut off smoothly between 7 and 8 half-light radii, as the Sloan Digital Sky Survey's fits cut it.
#	2.	How much smaller than its true half-light radius a galaxy measures when it is seen at an angle and
#		measured in a circle, as the Sloan survey measured the galaxies whose sizes the program uses.
#
#	Usage:	python3 fit-profiles.py			(prints the tables;  needs numpy)
#	It isn't part of the tests' run:  the program has its numbers, and test 21 checks what they draw.

import numpy as np

EXPONENTIAL_B	= 1.6783469900166605		#	half the light within r = 1:  (1 + b) exp(-b) = 1/2
DE_VAUCOULEURS_B = 7.669249442500805


def exponential(r):
	return np.exp(-EXPONENTIAL_B * r)


def de_vaucouleurs(r):
	#	smoothly to zero from 7 to 8 half-light radii
	t = np.clip(r - 7.0, 0.0, 1.0)
	return np.exp(-DE_VAUCOULEURS_B * (r ** 0.25 - 1.0)) * (1.0 - t * t * (3.0 - 2.0 * t))


def nonnegative_least_squares(A, b):
	#	Lawson and Hanson's active-set method.
	m, n = A.shape
	x = np.zeros(n)
	passive = np.zeros(n, bool)
	w = A.T @ (b - A @ x)
	tolerance = 1e-12 * np.abs(A.T @ b).max()
	for _ in range(20 * n):
		if passive.all() or w[~passive].max() <= tolerance:
			break
		j = np.argmax(np.where(passive, -np.inf, w))
		passive[j] = True
		while True:
			s = np.zeros(n)
			s[passive] = np.linalg.lstsq(A[:, passive], b, rcond=None)[0]
			if s[passive].min() > 0.0:
				break
			mask = passive & (s <= 0.0)
			alpha = (x[mask] / (x[mask] - s[mask])).min()
			x = x + alpha * (s - x)
			passive &= x > 1e-14
			x[~passive] = 0.0
		x = s
		w = A.T @ (b - A @ x)
	return x


def fit(profile, count, r, floor, sigma_range, ratio_range):
	#	Gaussians with widths in a geometric progression.  Each radius counts by the error relative to the
	#	profile there, or to `floor` times the profile at r = 1 where the profile is fainter than that.
	y = profile(r)
	scale = np.maximum(y, floor * profile(np.array([1.0]))[0])
	best = None
	for s0 in sigma_range:
		for ratio in ratio_range:
			sigma = s0 * ratio ** np.arange(count)
			A = np.exp(-0.5 * (r[:, None] / sigma[None, :]) ** 2) / scale[:, None]
			x = nonnegative_least_squares(A, y / scale)
			e = np.abs(A @ x - y / scale).max()
			if best is None or e < best[0]:
				best = (e, sigma, x)
	return best


def light_within(profile, r_max, n=200000):
	r = np.linspace(0.0, r_max, n + 1)
	y = profile(r) * r
	c = np.concatenate([[0.0], np.cumsum(0.5 * (y[1:] + y[:-1]) * np.diff(r))])
	return r, 2.0 * np.pi * c


def report(name, profile, best, r, r_max):
	e, sigma, x = best
	radii, light = light_within(profile, r_max)
	total = light[-1]
	half = np.interp(0.5 * total, light, radii)
	weight = 2.0 * np.pi * sigma ** 2 * x
	model = lambda q: (x[None, :] * np.exp(-0.5 * (np.atleast_1d(q)[:, None] / sigma[None, :]) ** 2)).sum(1)
	print("%s:  half its light within r = %.4f;  the fit's light / the profile's = %.5f;  largest error %.3f of the profile (or of its floor)"
		% (name, half, weight.sum() / total, e))
	for q in (0.0, 0.05, 0.1, 0.3, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0):
		print("    r = %4.2f:  profile %.4g, fit %.4g" % (q, profile(np.array([q]))[0], model(q)[0]))
	weight = weight / weight.sum()
	keep = weight > 0.0
	weight, variance = weight[keep], sigma[keep] ** 2
	#	in units of the half-light radius of the sum itself
	half = half_light(weight, variance)
	variance = variance / half ** 2
	print("    half the sum's light within r = %.5f;  in units of that radius:" % half)
	print("    { share of the light, variance }")
	for w, v in zip(weight, variance):
		print("    {%.8f, %.8e}," % (w, v))
	print("    central brightness, over the mean within the half-light radius:  %.3f" % (2.0 * (weight / (2.0 * variance)).sum()))
	return weight, variance


def half_light(weights, variances):
	#	the radius that holds half the light of a sum of round Gaussians of total light 1
	lo, hi = 0.0, 20.0
	for _ in range(80):
		mid = 0.5 * (lo + hi)
		if (weights * (1.0 - np.exp(-0.5 * mid * mid / variances))).sum() < 0.5 * weights.sum():
			lo = mid
		else:
			hi = mid
	return 0.5 * (lo + hi)


def circular_half_light(weights, variances, axis_ratios):
	#	The radius of the circle about the center that holds half the light of a sum of elliptical Gaussians
	#	(variances v along the major axis and v q^2 along the minor, each with its own axis ratio q).
	axis_ratios = np.broadcast_to(axis_ratios, np.shape(weights))
	phi = (np.arange(720) + 0.5) * (np.pi / 2.0) / 720
	c2 = np.cos(phi)[None, :] ** 2 + np.sin(phi)[None, :] ** 2 / axis_ratios[:, None] ** 2
	scale = weights[:, None] / (c2 * axis_ratios[:, None])
	def inside(R):
		#	light within R of a Gaussian:  the mean over angle of (1 - exp(-R² c2 / 2v)) / (c2 q), from polar coordinates
		return (scale * (1.0 - np.exp(-0.5 * R * R * c2 / variances[:, None]))).mean(1).sum()
	lo, hi = 0.0, 12.0
	for _ in range(60):
		mid = 0.5 * (lo + hi)
		if inside(mid) < 0.5:
			lo = mid
		else:
			hi = mid
	return 0.5 * (lo + hi)


if __name__ == "__main__":
	r = np.concatenate([[0.0], np.geomspace(0.01, 8.0, 300)])
	exp_fit = fit(exponential, 7, r, 2e-4, np.geomspace(0.05, 0.4, 25), np.linspace(1.4, 2.2, 33))
	w_exp, v_exp = report("Exponential disk", exponential, exp_fit, r, 30.0)
	r = np.concatenate([[0.005], np.geomspace(0.006, 7.0, 400)])
	dev_fit = fit(de_vaucouleurs, 9, r, 1e-3, np.geomspace(0.002, 0.02, 15), np.linspace(1.7, 3.0, 40))
	w_dev, v_dev = report("De Vaucouleurs", de_vaucouleurs, dev_fit, r, 8.0)

	#	2.	The mean of the logarithm of the circular half-light radius over every direction of view
	#		(the cosine of the tilt uniform from 0 to 1), for a flattened spheroid whose thickness is q0
	#		of its width:  the apparent axis ratio is sqrt(q0² + (1 - q0²) cos²).
	n = 40
	cosine = (np.arange(n) + 0.5) / n
	def tilted(name, w, v, thicknesses):
		#	thicknesses:  a list of kinds, each a thickness or an array with one for each Gaussian
		face_on = half_light(w, v)
		means, spreads = [], []
		for q0 in thicknesses:
			q0 = np.asarray(q0)
			logs = [np.log(circular_half_light(w, v, np.sqrt(q0 ** 2 + (1.0 - q0 ** 2) * c * c)) / face_on) for c in cosine]
			means.append(np.mean(logs))
			spreads.append(np.std(logs))
		print("%s:  measured in circles, exp(mean ln R50) = %.4f of the true half-light radius, with a spread of %.3f in ln R50"
			% (name, np.exp(np.mean(means)), np.sqrt(np.mean(np.square(spreads)) + np.var(means))))
	tilted("Ellipticals and S0, thickness evenly from 0.4 to 1", w_dev, v_dev, np.linspace(0.4, 1.0, 13))

	#	3.	Spirals:  a disk of thickness 0.2 with a bulge of thickness 0.6, whose light is de Vaucouleurs'.
	#		The disk's own half-light radius, in units of the whole galaxy's (both face on), for the bulge's
	#		share of the light and its half-light radius.
	for name, share, bulge in (("S0/a to Sb", 0.25, 0.25), ("Sbc to Sd", 0.08, 0.20), ("Im", 0.0, 0.2)):
		def parts(k):
			w = np.concatenate([share * w_dev, (1.0 - share) * w_exp])
			v = np.concatenate([bulge ** 2 * v_dev, k ** 2 * v_exp])
			q = np.concatenate([np.full(len(w_dev), 0.6), np.full(len(w_exp), 0.2)])
			return w[w > 0.0], v[w > 0.0], q[w > 0.0]
		lo, hi = 1.0, 2.0
		for _ in range(50):
			mid = 0.5 * (lo + hi)
			if half_light(*parts(mid)[:2]) < 1.0:
				lo = mid
			else:
				hi = mid
		print("%s, a bulge with %.2f of the light and %.2f of the half-light radius:  the disk's half-light radius is %.5f of the whole's" % (name, share, bulge, lo))
		w, v, q = parts(lo)
		tilted("    " + name, w, v, [q])

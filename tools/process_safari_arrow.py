"""Convert the red down-arrow JPG to PoT transparent TGA for the Safari worn overlay.

Preserves saturated red (chroma-safe keying). Near-white / low-chroma bright
pixels become alpha; red paint is never keyed out.

Defaults write under the addon media/ tree (repo-relative). Override with CLI
flags or environment variables when inputs live elsewhere.
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[1]
POT = 128


def next_pot(n: int) -> int:
	p = 1
	while p < n:
		p *= 2
	return p


def chroma(r: int, g: int, b: int) -> int:
	return max(r, g, b) - min(r, g, b)


def key_white_preserve_red(im: Image.Image) -> Image.Image:
	"""White / light gray / checkerboard noise -> alpha; keep red RGB intact."""
	out = Image.new("RGBA", im.size)
	px_in = im.load()
	px_out = out.load()
	w, h = im.size
	for y in range(h):
		for x in range(w):
			r, g, b, a = px_in[x, y]
			c = chroma(r, g, b)
			bright = (r + g + b) / 3.0
			# Strong red paint: keep fully opaque with original color.
			if r >= 120 and r > g + 25 and r > b + 25:
				px_out[x, y] = (r, g, b, 255)
				continue
			# Low-chroma bright = background (white / gray checker).
			if c <= 18 and bright >= 200:
				px_out[x, y] = (0, 0, 0, 0)
				continue
			if c <= 28 and bright >= 220:
				px_out[x, y] = (0, 0, 0, 0)
				continue
			# Soft fringe: low-chroma mid-bright -> soft alpha, no brown mud.
			if c <= 22 and bright >= 170:
				alpha = int(max(0, min(255, (255 - bright) * 4)))
				px_out[x, y] = (r, g, b, alpha)
				continue
			# Everything else (dark strokes, textured red) keep.
			px_out[x, y] = (r, g, b, 255)
	return out


def resolve_path(value: str | None, env_name: str, default: Path) -> Path:
	raw = value or os.environ.get(env_name)
	if raw:
		return Path(raw).expanduser().resolve()
	return default


def parse_args() -> argparse.Namespace:
	parser = argparse.ArgumentParser(
		description="Key a red down-arrow image to a PoT TGA for the Safari worn overlay."
	)
	parser.add_argument(
		"--src",
		help="Source JPG/PNG (or set FIGHTCLUB_SAFARI_ARROW_SRC). Default: media/safari-down-arrow-src.jpg",
	)
	parser.add_argument(
		"--out-tga",
		help="Output TGA path (or set FIGHTCLUB_SAFARI_ARROW_TGA). Default: media/safari-down-arrow.tga",
	)
	parser.add_argument(
		"--preview-png",
		help="Preview PNG path (or set FIGHTCLUB_SAFARI_ARROW_PREVIEW). Default: media/safari-down-arrow-preview.png",
	)
	return parser.parse_args()


def main() -> None:
	args = parse_args()
	src_path = resolve_path(
		args.src,
		"FIGHTCLUB_SAFARI_ARROW_SRC",
		REPO_ROOT / "media" / "safari-down-arrow-src.jpg",
	)
	out_tga = resolve_path(
		args.out_tga,
		"FIGHTCLUB_SAFARI_ARROW_TGA",
		REPO_ROOT / "media" / "safari-down-arrow.tga",
	)
	preview_png = resolve_path(
		args.preview_png,
		"FIGHTCLUB_SAFARI_ARROW_PREVIEW",
		REPO_ROOT / "media" / "safari-down-arrow-preview.png",
	)

	src = Image.open(src_path).convert("RGBA")
	print("src", src.size, "center", src.getpixel((src.size[0] // 2, src.size[1] // 2)))
	im = key_white_preserve_red(src)

	bbox = im.getbbox()
	print("bbox", bbox)
	if not bbox:
		raise SystemExit("keyed image empty")
	im = im.crop(bbox)

	w, h = im.size
	pad = max(4, int(max(w, h) * 0.06))
	canvas = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
	canvas.paste(im, (pad, pad), im)
	im = canvas

	# Fit into fixed PoT square (scale down, keep aspect, center).
	side = max(POT, next_pot(max(im.size)))
	side = POT  # Safari button is small; 128 is enough.
	# Scale to fit with margin.
	margin = int(side * 0.06)
	fit = side - 2 * margin
	scale = min(fit / im.size[0], fit / im.size[1])
	nw = max(1, int(round(im.size[0] * scale)))
	nh = max(1, int(round(im.size[1] * scale)))
	scaled = im.resize((nw, nh), Image.Resampling.LANCZOS)

	# After resize: clear white bleed; force red paint fully opaque (keep RGB).
	px = scaled.load()
	for y in range(nh):
		for x in range(nw):
			r, g, b, a = px[x, y]
			if a == 0:
				continue
			if chroma(r, g, b) <= 20 and (r + g + b) / 3.0 >= 200:
				px[x, y] = (0, 0, 0, 0)
			elif r >= 100 and r > g + 20 and r > b + 20:
				px[x, y] = (r, g, b, 255)

	out = Image.new("RGBA", (side, side), (0, 0, 0, 0))
	out.paste(scaled, ((side - nw) // 2, (side - nh) // 2), scaled)

	out_tga.parent.mkdir(parents=True, exist_ok=True)
	out.save(out_tga, format="TGA")
	preview_png.parent.mkdir(parents=True, exist_ok=True)
	# Checker preview: composite on mid gray so red is obvious in store media.
	check = Image.new("RGBA", (side, side), (0, 0, 0, 0))
	for yy in range(0, side, 8):
		for xx in range(0, side, 8):
			c = 210 if ((xx // 8) + (yy // 8)) % 2 == 0 else 160
			for dy in range(8):
				for dx in range(8):
					if xx + dx < side and yy + dy < side:
						check.putpixel((xx + dx, yy + dy), (c, c, c, 255))
	preview = Image.alpha_composite(check, out)
	preview.convert("RGB").save(str(preview_png).replace(".png", "-checker.jpg"), quality=95)
	out.save(preview_png, format="PNG")

	print("wrote", out_tga, out_tga.stat().st_size, "pot", side)
	# Sanity: mean RGB of opaque red-ish pixels
	rs = gs = bs = n = 0
	for r, g, b, a in out.getdata():
		if a > 200 and r > g + 20:
			rs += r
			gs += g
			bs += b
			n += 1
	if n:
		print("mean opaque red-ish RGB", rs // n, gs // n, bs // n, "n", n)


if __name__ == "__main__":
	main()

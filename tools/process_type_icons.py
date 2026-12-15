"""Crop generated family badges to circular TGA for Fight Club media/types.

Defaults read source images from a configurable root and write under
media/types/ (repo-relative). Override with CLI flags or environment variables.
"""
from __future__ import annotations

import argparse
import glob
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

REPO_ROOT = Path(__file__).resolve().parents[1]

NAMES = [
	"humanoid",
	"dragonkin",
	"flying",
	"undead",
	"critter",
	"magic",
	"elemental",
	"beast",
	"aquatic",
	"mechanical",
]


def find_src(root: Path, name: str) -> str | None:
	# Prefer regenerated *-2 variants.
	for suffix in (f"{name}-2", name):
		matches = glob.glob(
			os.path.join(str(root), "**", f"type-{suffix}.*"),
			recursive=True,
		)
		matches = [m for m in matches if m.lower().endswith((".jpg", ".jpeg", ".png", ".webp"))]
		if matches:
			# Prefer medias/assets paths.
			matches.sort(key=lambda p: (0 if "medias" in p else 1, len(p)))
			return matches[0]
	return None


def process(path: str, out_path: Path, size: int = 128) -> None:
	im = Image.open(path).convert("RGBA")
	w, h = im.size
	side = min(w, h)
	left = (w - side) // 2
	top = (h - side) // 2
	im = im.crop((left, top, left + side, top + side)).resize(
		(size, size), Image.Resampling.LANCZOS
	)

	cx = cy = size / 2
	r = size * 0.48
	mask = Image.new("L", (size, size), 0)
	draw = ImageDraw.Draw(mask)
	draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
	mask = mask.filter(ImageFilter.GaussianBlur(0.8))

	out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
	out.paste(im, (0, 0))
	out.putalpha(mask)
	out_path.parent.mkdir(parents=True, exist_ok=True)
	out.save(out_path, format="TGA")
	out.save(out_path.with_suffix(".png"), format="PNG")


def resolve_path(value: str | None, env_name: str, default: Path) -> Path:
	raw = value or os.environ.get(env_name)
	if raw:
		return Path(raw).expanduser().resolve()
	return default


def parse_args() -> argparse.Namespace:
	parser = argparse.ArgumentParser(
		description="Crop family badge sources into circular TGA icons under media/types."
	)
	parser.add_argument(
		"--src-root",
		help="Directory to search for type-*.jpg/png sources (or set FIGHTCLUB_TYPE_ICON_SRC_ROOT). "
		"Default: media/type-sources",
	)
	parser.add_argument(
		"--out-dir",
		help="Output directory for *.tga (or set FIGHTCLUB_TYPE_ICON_OUT_DIR). Default: media/types",
	)
	return parser.parse_args()


def main() -> None:
	args = parse_args()
	src_root = resolve_path(
		args.src_root,
		"FIGHTCLUB_TYPE_ICON_SRC_ROOT",
		REPO_ROOT / "media" / "type-sources",
	)
	out_dir = resolve_path(
		args.out_dir,
		"FIGHTCLUB_TYPE_ICON_OUT_DIR",
		REPO_ROOT / "media" / "types",
	)

	out_dir.mkdir(parents=True, exist_ok=True)
	for name in NAMES:
		src = find_src(src_root, name)
		if not src:
			print("MISSING", name)
			continue
		dest = out_dir / f"{name}.tga"
		process(src, dest)
		print("OK", name, dest.stat().st_size, "from", os.path.basename(src))


if __name__ == "__main__":
	main()

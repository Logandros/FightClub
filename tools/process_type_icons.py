"""Crop generated family badges to circular TGA for Fight Club media/types."""
from PIL import Image, ImageDraw, ImageFilter
import glob
import os

ROOT = r"C:\Users\LOGAN\AppData\Local\Cursor\AgentStores\cursor_agent_stores\bc-bc1f3140-6dd2-4ecb-87e5-7b64b03d6a01\files"
OUT_DIR = r"D:\Games\World of Warcraft\_retail_\Interface\AddOns\FightClub\media\types"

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


def find_src(name: str) -> str | None:
	# Prefer regenerated *-2 variants.
	for suffix in (f"{name}-2", name):
		matches = glob.glob(
			os.path.join(ROOT, "**", f"type-{suffix}.*"),
			recursive=True,
		)
		matches = [m for m in matches if m.lower().endswith((".jpg", ".jpeg", ".png", ".webp"))]
		if matches:
			# Prefer medias/assets paths.
			matches.sort(key=lambda p: (0 if "medias" in p else 1, len(p)))
			return matches[0]
	return None


def process(path: str, out_path: str, size: int = 128) -> None:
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
	out.save(out_path, format="TGA")
	out.save(out_path.replace(".tga", ".png"), format="PNG")


def main() -> None:
	os.makedirs(OUT_DIR, exist_ok=True)
	for name in NAMES:
		src = find_src(name)
		if not src:
			print("MISSING", name)
			continue
		dest = os.path.join(OUT_DIR, f"{name}.tga")
		process(src, dest)
		print("OK", name, os.path.getsize(dest), "from", os.path.basename(src))


if __name__ == "__main__":
	main()

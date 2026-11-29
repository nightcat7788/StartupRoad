from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parents[1]
artifacts = root / "artifacts"
page_ids = ["workshop", "projects", "research", "market", "talent", "estate", "finance", "report"]
sheet = Image.new("RGB", (1280, 1600), "#142436")
for index, page_id in enumerate(page_ids):
    source = artifacts / f"v13.3-guide-page-{page_id}.png"
    with Image.open(source) as image:
        tile = image.convert("RGB").resize((640, 400), Image.Resampling.LANCZOS)
    sheet.paste(tile, ((index % 2) * 640, (index // 2) * 400))
target = artifacts / "v13.3-guide-all-pages.png"
sheet.save(target, format="PNG", optimize=True)
print(f"{target} · {target.stat().st_size} bytes")

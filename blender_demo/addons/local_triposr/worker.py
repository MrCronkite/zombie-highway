"""Работает в отдельном окружении TripoSR, пока Blender продолжает рисовать сцену."""
from pathlib import Path
import sys

from PIL import Image, ImageOps
import torch
from tsr.system import TSR


def generate(source, output, runtime):
    with Image.open(source) as raw:
        image = ImageOps.exif_transpose(raw).convert("RGBA")
    bounds = image.getchannel("A").getbbox()
    if bounds is None:
        raise ValueError("Изображение полностью прозрачное")
    image = image.crop(bounds)
    image.thumbnail((660, 660), Image.Resampling.LANCZOS)
    scale = 660 / max(image.size)
    image = image.resize(tuple(max(1, round(n * scale)) for n in image.size), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (768, 768), (128, 128, 128, 255))
    canvas.alpha_composite(image, ((768-image.width)//2, (768-image.height)//2))

    torch.set_num_threads(4)
    device = "mps" if torch.backends.mps.is_available() else "cpu"
    model = TSR.from_pretrained(str(runtime / "model"), config_name="config.yaml", weight_name="model.ckpt")
    model.renderer.set_chunk_size(4096)
    model.to(device).eval()
    with torch.inference_mode():
        codes = model([canvas.convert("RGB")], device=device)
        mesh = model.extract_mesh(codes, True, resolution=256)[0]
    if not len(mesh.faces):
        raise ValueError("TripoSR вернул пустую сетку")
    mesh.export(str(output))


if __name__ == "__main__":
    generate(*(Path(arg) for arg in sys.argv[1:]))

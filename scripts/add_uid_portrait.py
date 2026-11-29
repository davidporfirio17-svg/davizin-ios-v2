"""Register a verified transparent PNG for an exact outfit in Nyxel."""

import argparse
import base64
from io import BytesIO
import json
from pathlib import Path
import re

from PIL import Image

DEFAULT_HTML = Path(__file__).resolve().parent.parent / "DavizinIOS" / "rouk3d.html"
CATALOG = re.compile(r'(<script type="application/json" id="uidPortraitCatalog">\n)(.*?)(\n</script>)', re.DOTALL)


def item_id(value):
    if not re.fullmatch(r"[1-9][0-9]{0,14}", value):
        raise argparse.ArgumentTypeError("Usa un ID numérico del catálogo.")
    return value


def portrait_source(path):
    with Image.open(path, formats=["PNG"]) as original:
        if max(original.size) > 2048:
            raise ValueError("El PNG debe medir como máximo 2048 px por lado.")
        image = original.convert("RGBA")
    if image.getchannel("A").getextrema() != (0, 255):
        raise ValueError("El retrato necesita fondo transparente y píxeles opacos.")
    result = BytesIO()
    image.save(result, "PNG", optimize=True)
    data = base64.b64encode(result.getvalue()).decode("ascii")
    return "data:image/png;base64," + data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("portrait", type=Path, help="PNG verificado del personaje con su conjunto exacto.")
    parser.add_argument("avatar", type=item_id, help="avatarId que devuelve la consulta del jugador.")
    parser.add_argument("items", type=item_id, nargs="*", help="Todos los IDs de profileInfo.clothes.")
    parser.add_argument("--html", type=Path, default=DEFAULT_HTML)
    args = parser.parse_args()

    try:
        html = args.html.read_text(encoding="utf-8")
        match = CATALOG.search(html)
        if match is None:
            raise ValueError("Aplica primero el parche del catálogo a rouk3d.html.")
        portraits = json.loads(match[2])
        key = args.avatar + ":" + ",".join(sorted(set(args.items)))
        portraits[key] = portrait_source(args.portrait)
        updated = html[:match.start(2)] + json.dumps(portraits, indent=2) + html[match.end(2):]
        args.html.write_text(updated, encoding="utf-8")
    except (OSError, ValueError, Image.DecompressionBombError) as exc:
        parser.exit(1, f"Error: {exc}\n")
    print(f"Retrato registrado para {key}")


if __name__ == "__main__":
    main()

"""Validate one local raster image and emit its SHA-256 only on success."""
import hashlib
from pathlib import Path
import sys
import warnings

from PIL import Image


FORMATS = {".jpg": "JPEG", ".jpeg": "JPEG", ".png": "PNG", ".webp": "WEBP", ".gif": "GIF"}


def check(path):
    expected = FORMATS[path.suffix.lower()]
    with path.open("rb") as stream, warnings.catch_warnings():
        warnings.simplefilter("error", Image.DecompressionBombWarning)
        digest = hashlib.sha256()
        for block in iter(lambda: stream.read(65536), b""):
            digest.update(block)
        stream.seek(0)
        with Image.open(stream, formats=[expected]) as image:
            image.verify()
        stream.seek(0)
        with Image.open(stream, formats=[expected]) as image:
            count = getattr(image, "n_frames", 1)
            if count * image.width * image.height > 200_000_000 or count > 1000:
                raise ValueError("frame budget exceeded")
            for index in range(count):
                image.seek(index)
                image.load()
    return digest.hexdigest()


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit("Usage: verify-image.py IMAGE [IMAGE ...]")
    for index, name in enumerate(sys.argv[1:], 1):
        try:
            print(check(Path(name)))
        except (OSError, EOFError, KeyError, ValueError, SyntaxError, Image.DecompressionBombError,
                Image.DecompressionBombWarning) as error:
            print(f"Invalid image #{index}: {error}", file=sys.stderr)
            sys.exit(1)

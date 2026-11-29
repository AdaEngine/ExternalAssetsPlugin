"""Build the Store ZIP for the External Asset Library Studio plugin."""

import argparse
import zipfile
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    destination = parser.parse_args().output
    directory = Path(__file__).resolve().parent
    destination.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(destination, mode="x", compression=zipfile.ZIP_STORED) as archive:
        for name in (
            "plugin.json",
            "Sources/ExternalAssetLibrary.ada",
            "Sources/LibraryController.ada",
            "Sources/FabProvider.ada",
            "Sources/AssetLibrary.ui",
        ):
            entry = zipfile.ZipInfo(name)
            entry.external_attr = 0o100644 << 16
            source = (directory / name).read_text(encoding="utf-8")
            archive.writestr(entry, source.encode("utf-8"))


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Inventory actual APK entries, not a legal-compliance certification."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import zipfile


def digest(data):
    return hashlib.sha256(data).hexdigest()


def audit(path, require_project_notices=False):
    with zipfile.ZipFile(path) as apk:
        bad = apk.testzip()
        if bad:
            raise ValueError(f"Corrupt entry: {bad}")
        names = sorted(apk.namelist())
        if len(set(names)) != len(names):
            raise ValueError("Duplicate APK entries")
        notices = [n for n in names if "license" in n.lower() or "notice" in n.lower()]
        required = ["assets/flutter_assets/NOTICES.Z", "assets/llama-cpp-LICENSE"]
        if require_project_notices:
            required += ["assets/athena-LICENSE", "assets/athena-NOTICE",
                         "assets/athena-THIRD_PARTY_NOTICES.md",
                         "assets/llama-cpp-licenses/LICENSE-jsonhpp"]
        missing = [n for n in required if n not in names or not apk.getinfo(n).file_size]
        if missing:
            raise ValueError(f"Required notices missing: {missing}")
        blocks = gzip.decompress(apk.read(required[0])).decode().split("\n" + "-" * 80 + "\n")
        packages = set()
        mpl = set()
        for block in blocks:
            header, _, body = block.partition("\n\n")
            labels = {n for n in header.splitlines() if n.strip()}
            packages.update(labels)
            if "Mozilla Public License Version 2.0" in body:
                mpl.update(labels)
        native = [n for n in names if n.startswith("lib/") and n.endswith(".so")]
        sdk_models = [n for n in names if n.startswith(
            ("assets/mlkit-google-ocr-models/", "assets/mlkit_barcode_models/")) and not n.endswith("/")]
        weights = [n for n in names if n.endswith((".gguf", ".tzf", ".safetensors", ".onnx"))]
        versions = {n: apk.read(n).decode(errors="replace").strip()
                    for n in names if n.endswith(".version") or
                    (n.endswith(".properties") and "/" not in n and apk.getinfo(n).file_size < 4096)}
        def inventory(items):
            return {n: {"bytes": apk.getinfo(n).file_size, "sha256": digest(apk.read(n))}
                    for n in items}
        with path.open("rb") as stream:
            apk_sha = hashlib.file_digest(stream, "sha256").hexdigest()
        return {
            "apk_sha256": apk_sha,
            "zip_entries": len(names), "crc_ok": True,
            "native_libraries": inventory(native), "notice_files": inventory(notices),
            "flutter_notice_packages": sorted(packages), "mpl_notice_packages": sorted(mpl),
            "embedded_version_metadata": versions,
            "google_sdk_model_assets": inventory(sdk_models), "other_model_files": weights,
            "project_notices_present": all("assets/athena-" + n in names for n in
                                           ("LICENSE", "NOTICE", "THIRD_PARTY_NOTICES.md")),
            "license_clearance": "not established by inventory"
        }


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("apk", type=Path)
    p.add_argument("--require-project-notices", action="store_true")
    args = p.parse_args()
    print(json.dumps(audit(args.apk, args.require_project_notices), indent=2, sort_keys=True))

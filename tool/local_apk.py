"""Build the standalone app without registering native cloud-only plugins."""
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ANDROID = ROOT / "android"


def prepare(folder):
    # Keep app code, assets and dependency versions identical to the main project.
    for item in ("lib", "assets"):
        shutil.copytree(ROOT / item, folder / item)
    shutil.copy2(ROOT / "pubspec.lock", folder)
    spec = (ROOT / "pubspec.yaml").read_text()
    omit = r"^  (?:cloud_\w+|firebase_\w+|mobile_scanner|talker_flutter):[^\n]*\n"
    (folder / "pubspec.yaml").write_text(re.sub(omit, "", spec, flags=re.M))
    shutil.copytree(
        ANDROID, folder / "android",
        ignore=shutil.ignore_patterns(
            "*.jks", "*.keystore", "*signing.properties", "key.properties",
            "google-services*.json", "app-ids.properties", "local.properties",
            "GeneratedPluginRegistrant.java", ".gradle", ".kotlin", "build", ".cxx",
        ),
    )
    # Keep signing files at their original protected paths, outside the staging tree.
    for item in ("local-signing.properties", "foodpoint-local.jks"):
        (folder / "android" / item).symlink_to(ANDROID / item)
    args = ["flutter", "pub", "get"]
    if "--offline" in sys.argv:
        args.append("--offline")
    subprocess.run(args, cwd=folder, check=True)


def main():
    subprocess.run([sys.executable, ROOT / "tool/local_android_key.py"], check=True)
    (ROOT / "build").mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="local-apk-", dir=ROOT / "build") as work:
        folder = Path(work)
        prepare(folder)
        subprocess.run(["flutter", "build", "apk", "--release", "--no-pub",
                        "--flavor", "local", "--target", "lib/main.dart"],
                       cwd=folder, check=True)
        output = ROOT / "build/FoodPoint.apk"
        shutil.copy2(folder / "build/app/outputs/flutter-apk/app-local-release.apk", output)
        print(output)


if __name__ == "__main__":
    main()

"""Prepare the ignored Godot 4.7.2 Android export template for API 37."""
from pathlib import Path
import argparse
import re
import zipfile

project = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("template", type=Path, help="Godot 4.7.2 stable android_source.zip")
args = parser.parse_args()
build = project / "android/build"
marker = build / ".api37-prepared"
if marker.is_file():
    raise SystemExit("API 37 template is already prepared.")
if build.exists():
    raise SystemExit("Android template directory already exists; use a clean checkout.")
build.mkdir(parents=True)
with zipfile.ZipFile(args.template) as archive:
    archive.extractall(build)
def update(name, pattern, value):
    p = build / name
    result, count = re.subn(pattern, value, p.read_text(), flags=re.MULTILINE)
    if count != 1:
        raise SystemExit(f"Unexpected template layout in {p}")
    p.write_text(result)
update("config.gradle", r"(androidGradlePlugin:\s*)'8\.6\.1'", r"\g<1>'9.1.1'")
update("config.gradle", r"(compileSdk\s*:\s*)36,", r"\g<1>'android-37.0',")
update("config.gradle", r"(targetSdk\s*:\s*)36,", r"\g<1>37,")
update("config.gradle", r"(buildTools\s*:\s*)'36\.1\.0'", r"\g<1>'37.0.0'")
update("gradle/wrapper/gradle-wrapper.properties", "gradle-8.11.1-bin.zip", "gradle-9.3.1-all.zip")
with (build / "gradle.properties").open("a") as properties:
    properties.write("\n# Keep the pinned Godot 4.7.2 template's external Kotlin plugin and DSL.\nandroid.builtInKotlin=false\nandroid.newDsl=false\n")
(build / "gradlew").chmod(0o755)
(project / "android/.build_version").write_text("4.7.2.stable")
(project / "android/.gdignore").touch()
marker.touch()

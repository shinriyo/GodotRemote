"""Prepare the Godot 4.7.2 or 4.8 Android export template for API 37."""
from pathlib import Path
import argparse
import re
import zipfile

project = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("template", type=Path, help="Godot 4.7.2 or 4.8 stable android_source.zip")
args = parser.parse_args()
build = project / "android/build"
marker = build / ".api37-prepared"
if marker.is_file():
    raise SystemExit("API 37 template is already prepared.")
if build.exists():
    raise SystemExit("Android template directory already exists; use a clean checkout.")
# Identify the exact template before creating any generated files.
with zipfile.ZipFile(args.template) as archive:
    config = archive.read("config.gradle").decode()
    wrapper = archive.read("gradle/wrapper/gradle-wrapper.properties").decode()
    if "'8.6.1'" in config and "gradle-8.11.1-bin.zip" in wrapper:
        version, agp, gradle = "4.7.2.stable", "8.6.1", "8.11.1"
    elif "'8.13.2'" in config and "gradle-8.14.5-bin.zip" in wrapper:
        version, agp, gradle = "4.8.stable", "8.13.2", "8.14.5"
    else:
        raise SystemExit("Unsupported Godot Android template")
    build.mkdir(parents=True)
    archive.extractall(build)
def update(name, pattern, value):
    p = build / name
    result, count = re.subn(pattern, value, p.read_text(), flags=re.MULTILINE)
    if count != 1:
        raise SystemExit(f"Unexpected template layout in {p}")
    p.write_text(result)
update("config.gradle", rf"(androidGradlePlugin:\s*)'{re.escape(agp)}'", r"\g<1>'9.1.1'")
update("config.gradle", r"(compileSdk\s*:\s*)36,", r"\g<1>'android-37.0',")
update("config.gradle", r"(targetSdk\s*:\s*)36,", r"\g<1>37,")
update("config.gradle", r"(buildTools\s*:\s*)'36\.1\.0'", r"\g<1>'37.0.0'")
update("gradle/wrapper/gradle-wrapper.properties", rf"gradle-{re.escape(gradle)}-bin\.zip", "gradle-9.3.1-all.zip")
if version == "4.8.stable":
    # The new data library's integer property cannot accept an SDK platform ID.
    update("dataLib/build.gradle", r"compileSdk = versions\.compileSdk",
           "compileSdkVersion versions.compileSdk")
    update("fusedDepsLib/build.gradle", r"minSdk = versions\.minSdk",
           "minSdk { version = release(versions.minSdk) }")
with (build / "gradle.properties").open("a") as properties:
    properties.write("\n# Keep Godot's external Kotlin plugin and DSL.\nandroid.builtInKotlin=false\nandroid.newDsl=false\n")
(build / "gradlew").chmod(0o755)
(project / "android/.build_version").write_text(version)
(project / "android/.gdignore").touch()
marker.touch()

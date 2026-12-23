#!/usr/bin/env python3
"""Link the local Bonjour Swift package and attach Godot lifecycle hooks."""
import os
from pathlib import Path
import plistlib
import re
import sys
root = Path(__file__).resolve().parents[1]
export = Path(sys.argv[1])
swift = export / "dummy.swift"
cpp = export / "dummy.cpp"
marker = "// GODOT_REMOTE_BONJOUR"
source = cpp.read_text()
if marker not in source:
    for name, call in [("initialize", "start"), ("deinitialize", "stop")]:
        hook = "void godot_apple_embedded_plugins_" + name + "() {"
        if source.count(hook) != 1:
            raise SystemExit("Godot iOS template lifecycle changed: " + hook)
        source = source.replace(hook, hook + "\n\tgodot_remote_bonjour_" + call + "();")
    source = marker + '\nextern "C" void godot_remote_bonjour_start();\nextern "C" void godot_remote_bonjour_stop();\n' + source
project = export.with_suffix(".xcodeproj") / "project.pbxproj"
settings = project.read_text()
package_id = "B0A000000000000000000001"
product_id = "B0A000000000000000000002"
build_id = "B0A000000000000000000003"


def insert_after(anchor: str, addition: str) -> None:
    global settings
    if settings.count(anchor) != 1:
        raise SystemExit("Godot iOS project template changed: " + anchor)
    settings = settings.replace(anchor, anchor + addition, 1)


if package_id not in settings:
    relative_path = os.path.relpath(root / "native/ios", project.parent.parent)
    insert_after("/* Begin PBXBuildFile section */", f"""
        {build_id} = {{isa = PBXBuildFile; productRef = {product_id}; }};""")
    insert_after("isa = PBXFrameworksBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = (",
                 f"\n                {build_id},")
    insert_after("isa = PBXNativeTarget;",
                 f"\n            packageProductDependencies = ({product_id},);")
    # Godot 4.8 has an existing packageReferences array, even with no packages.
    refs = re.compile(r"(\bpackageReferences\s*=\s*\()")
    if refs.search(settings):
        settings, count = refs.subn(r"\g<1>" + f"\n                {package_id},", settings)
        if count != 1:
            raise SystemExit("Unexpected packageReferences in Godot iOS project")
    else:
        insert_after("isa = PBXProject;",
                     f"\n            packageReferences = ({package_id},);")
    insert_after("/* End PBXProject section */", f"""
        {package_id} = {{isa = XCLocalSwiftPackageReference; relativePath = "{relative_path}"; }};
        {product_id} = {{isa = XCSwiftPackageProductDependency; package = {package_id}; productName = RemoteBonjour; }};
""")

project.write_text(settings)
swift.write_text(swift.read_text().split(marker)[0])
cpp.write_text(source)

# Godot's stock template requires fullscreen. Allow the iOS 27 window to
# resize across the outer and inner displays, as well as iPad windows.
info = export / (export.name + "-Info.plist")
with info.open("rb") as stream:
    plist = plistlib.load(stream)
plist.pop("UIRequiresFullScreen", None)
with info.open("wb") as stream:
    plistlib.dump(plist, stream, sort_keys=False)

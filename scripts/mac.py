#!/usr/bin/env python3
"""Build Draughts for the Mac with the patched goose_gfx, and optionally run it.

    scripts/mac.py                             build build/draughts_ngfx, the app as it ships:
                                               gfx and goose-ngfx (scripts/ngfx.py)
    scripts/mac.py --gfx-only                  build build/draughts, gfx alone
    scripts/mac.py --run -- --board 3d         build, and run it with those flags
    scripts/mac.py tools/pace.goose            build another Goose program, build/pace
    scripts/mac.py --release                   Draughts.app, signed and notarized,
                                               in a disk image for a GitHub release
    scripts/mac.py --release --no-notarize     the same, signed but not notarized
    scripts/mac.py --store [--upload]          the Mac App Store's: Draughts.app, sandboxed,
                                               in a signed .pkg, and uploaded
    scripts/mac.py --store --local [--run]     the same app signed ad hoc, to try in the
                                               sandbox here, and opened
    scripts/mac.py --store --local --dev --run -- --screen game
                                               the same reading the development flags

A release (docs/development.md, "Desktop releases") builds for MIN_MACOS, wraps the
executable in build/mac/release/Draughts.app (Info.plist, the launcher's name per
language, the icon from platform/ios/icon-1024.png compiled by actool), signs it with the
keychain's "Developer ID Application" identity and the hardened runtime, has Apple's
puts it beside a link to /Applications in build/mac/release/Draughts-VERSION-macos-arm64.dmg
(the window where the app is dragged onto Applications, laid out by Finder over
platform/mac/dmg-background.tiff, so the first build asks to let the terminal control Finder),
signs the image, has Apple's
notary service check it (notarytool's keychain profile NOTARY_PROFILE), and staples the
ticket to the image; the ticket covers the app inside. Without the identity it signs both
ad hoc and stops before notarizing, which is enough to try the image on this Mac;
--no-notarize stops there too with the identity. DRAUGHTS_MAC_IDENTITY names an identity,
DRAUGHTS_NOTARY_PROFILE a profile.

The Mac App Store's build (docs/development.md, "The Mac App Store build") goes another
way, iOS's: Goose writes the C, and CMake builds it with goose_gfx, goose-ngfx, and SDL
from source (platform/mac/CMakeLists.txt, platform/apple.cmake, scripts/apple.py), reading
no development flags (DRAUGHTS_STORE). It takes the App Store record's bundle id, the App
Sandbox and no other entitlement the app chose, the profile MAC_PROFILE (or
DRAUGHTS_MAC_PROFILE), its Apple Distribution identity, and the installer identity of the
same team, into build/mac/store/Draughts-VERSION-BUILD.pkg. --local needs none of those: it
signs ad hoc under an id of its own (LOCAL_ID), so its container is never the store app's.

The release's own libgoose_gfx.a presents every frame, so the app at rest spins at the
display's rate. This builds goose_gfx's sources from the submodule (kaitk/goose_gfx's
main, with every change Draughts needs), as Android, iOS, and Windows (scripts/windows.py)
do, into a copy of the release (build/mac/goose/), and builds the program with that copy's
goose: its gfx can present only what was drawn and then wait for an event (WAIT_WHEN_IDLE,
which the app opens with),
and samples ASTC where the GPU takes it (compressed-textures). SDL is the release's own libSDL3.a, which is goose_gfx's SDL submodule's commit.

The copy is made again when the release changes, with goose_gfx's gfx.goose. The release is
build/goose-v2026.6-macos-arm64/, or GOOSE_RELEASE.
"""
import argparse
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

import apple
import native
import ngfx

RELEASE = Path(os.environ.get("GOOSE_RELEASE", native.ROOT / "build/goose-v2026.6-macos-arm64"))
OUT = native.ROOT / "build/mac"


def patched_goose():
    """build/mac/goose/: the release with libgoose_gfx.a rebuilt from the patched sources."""
    return native.patched_goose(
        OUT, RELEASE, "goose", "libgoose_gfx.a",
        lambda c, o: ["clang", "-c", "-O2", "-DNDEBUG", f"-mmacosx-version-min={MIN_MACOS}",
                      "-I", native.SDL / "include", c, "-o", o],
        lambda lib, objs: ["ar", "rcs", lib, *objs])


MIN_MACOS = "13.3"            # every build's deployment target and a release's
                              # LSMinimumSystemVersion: the Goose release's libSDL3.a and
                              # runtime are built for 13.3
NOTARY_PROFILE = os.environ.get("DRAUGHTS_NOTARY_PROFILE", "draughts-notary")
CATEGORY = "public.app-category.board-games"
# The Mac App Store's build: CFBundleVersion, raised for every upload (the Mac's own count,
# apart from iOS's); its profile, outside the repo; the category its App Store record has;
# and the id a --local build takes.
BUILD_NUMBER = "1"
MAC_PROFILE = "~/.config/draughts/draughts-mac-app-store.provisionprofile"
STORE_CATEGORY = "public.app-category.puzzle-games"
LOCAL_ID = apple.BUNDLE_ID + ".local"


def identity():
    """The Developer ID Application identity to sign with, or None."""
    if os.environ.get("DRAUGHTS_MAC_IDENTITY"):
        return os.environ["DRAUGHTS_MAC_IDENTITY"]
    found = native.run("security", "find-identity", "-v", "-p", "codesigning", capture=True)
    m = re.search(r'"(Developer ID Application: [^"]+)"', found)
    return m.group(1) if m else None


def app_icon(out):
    """Assets.car and AppIcon.icns from the iOS icon, compiled by actool from an Icon
    Composer .icon. macOS 26 masks Assets.car's full-bleed icon to its squircle itself; an
    .icns alone, though drawn in the old rounded square, it sets on a grey plate. actool's
    AppIcon.icns is the squircle for macOS 13 to 15."""
    work = out / "icon"
    shutil.rmtree(work, ignore_errors=True)
    icon = work / "AppIcon.icon"
    (icon / "Assets").mkdir(parents=True)
    shutil.copy(native.ROOT / "platform/ios/icon-1024.png", icon / "Assets/icon.png")
    (icon / "icon.json").write_text(json.dumps({
        "fill": "automatic",
        "groups": [{
            "layers": [{"glass": False, "image-name": "icon.png", "name": "icon"}],
            "shadow": {"kind": "neutral", "opacity": 0.5},
            "translucency": {"enabled": False, "value": 0.5},
        }],
        "supported-platforms": {"squares": "shared"},
    }, indent=2))
    compiled = work / "compiled"
    compiled.mkdir()
    native.run("xcrun", "actool", icon, "--compile", compiled, "--app-icon", "AppIcon",
               "--platform", "macosx", "--target-device", "mac",
               "--minimum-deployment-target", MIN_MACOS,
               "--output-partial-info-plist", work / "partial.plist")
    return compiled / "Assets.car", compiled / "AppIcon.icns"


def bundle(exe, out, **more):
    """out/Draughts.app around exe; more: Info.plist keys besides a release's, or in their
    place."""
    app = out / "Draughts.app"
    shutil.rmtree(app, ignore_errors=True)
    (app / "Contents/MacOS").mkdir(parents=True)
    res = app / "Contents/Resources"
    res.mkdir()
    shutil.copy(exe, app / "Contents/MacOS/Draughts")
    for f in app_icon(out):
        shutil.copy(f, res / f.name)
    names = native.app_names()
    for lang, name in names.items():
        (res / f"{lang}.lproj").mkdir()
        (res / f"{lang}.lproj/InfoPlist.strings").write_text(
            f'CFBundleName = "{name}";\nCFBundleDisplayName = "{name}";\n', encoding="utf-8")
    info = {
        "CFBundleDevelopmentRegion": "en",
        "CFBundleExecutable": "Draughts",
        "CFBundleIdentifier": native.APP_ID,
        "CFBundleInfoDictionaryVersion": "6.0",
        "CFBundleName": names["en"],
        "CFBundleDisplayName": names["en"],
        "CFBundleLocalizations": sorted(names),
        "CFBundlePackageType": "APPL",
        "CFBundleShortVersionString": native.VERSION_NAME,
        "CFBundleVersion": native.VERSION_NAME,
        "CFBundleIconFile": "AppIcon",
        "CFBundleIconName": "AppIcon",
        "LSMinimumSystemVersion": MIN_MACOS,
        "LSApplicationCategoryType": CATEGORY,
        "NSHighResolutionCapable": True,
        "NSSupportsAutomaticGraphicsSwitching": True,
        **more,
    }
    with open(app / "Contents/Info.plist", "wb") as f:
        plistlib.dump(info, f)
    return app


DMG_WINDOW = (640, 427)                             # pt, platform/mac/dmg-background.tiff's size
TITLE_BAR = 28                                      # pt: Finder's bounds include it
DMG_ICONS = {"Draughts.app": (160, 185), "Applications": (480, 185)}  # on its card, the arrow between
DMG_LAYOUT = """
tell application "Finder"
  tell disk "{volume}"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {{200, 120, {right}, {bottom}}}
    set o to the icon view options of container window
    set arrangement of o to not arranged
    set icon size of o to 96
    set text size of o to 13
    set background picture of o to file ".background:background.tiff"
    {positions}
    update without registering applications
    delay 1
    close
  end tell
end tell
"""


def disk_image(app, dmg):
    """dmg: a compressed, read-only image holding app and a link to /Applications, laid
    out by Finder over platform/mac/dmg-background.tiff, with the app's icon as the volume's."""
    volume = "Draughts"
    mount = Path("/Volumes") / volume
    if mount.exists():
        sys.exit(f"{mount} is mounted already: eject it first")
    stage = dmg.parent / "dmg"
    shutil.rmtree(stage, ignore_errors=True)
    (stage / ".background").mkdir(parents=True)
    native.run("ditto", app, stage / app.name)
    (stage / "Applications").symlink_to("/Applications")
    shutil.copy(native.ROOT / "platform/mac/dmg-background.tiff", stage / ".background/background.tiff")
    shutil.copy(app / "Contents/Resources/AppIcon.icns", stage / ".VolumeIcon.icns")
    writable = dmg.with_suffix(".rw.dmg")
    writable.unlink(missing_ok=True)
    native.run("hdiutil", "create", "-volname", volume, "-srcfolder", stage, "-fs", "HFS+",
               "-format", "UDRW", "-size", "200m", writable)
    shutil.rmtree(stage)
    native.run("hdiutil", "attach", "-readwrite", "-noverify", "-noautoopen", writable)
    try:
        positions = "\n    ".join(f'set position of item "{n}" of container window to {{{x}, {y}}}'
                                   for n, (x, y) in DMG_ICONS.items())
        w, h = DMG_WINDOW
        layout = DMG_LAYOUT.format(volume=volume, right=200 + w, bottom=120 + h + TITLE_BAR,
                                   positions=positions)
        # Finder can take a few seconds to see a volume just attached (-1728).
        for attempt in range(10):
            if subprocess.run(["osascript", "-e", layout]).returncode == 0:
                break
            time.sleep(1)
        else:
            sys.exit("Finder never saw the disk image's volume")
        native.run("xcrun", "SetFile", "-a", "C", mount)     # use .VolumeIcon.icns; after
                                                             # Finder, which clears it
        native.run("sync")
    finally:
        native.run("hdiutil", "detach", mount)
    dmg.unlink(missing_ok=True)
    # ULMO is LZMA: 1.6 MB smaller than zlib's UDZO, and opens on macOS 10.15 and later
    native.run("hdiutil", "convert", writable, "-format", "ULMO", "-o", dmg)
    writable.unlink()


def check_weak_metal(exe):
    """Stops a release whose Metal 4 classes are imported strongly: before macOS 26 dyld
    would refuse to start it, before it could fall back to gfx. Goose builds a package's
    C once and keeps it, whatever the deployment target (docs/goose-findings.md)."""
    strong = [line.split()[1] for line in native.run("dyld_info", "-imports", exe, capture=True).splitlines()
              if "(from Metal)" in line and "MTL4" in line and "[weak-import]" not in line]
    if strong:
        sys.exit(f"{exe} imports {len(strong)} Metal 4 classes strongly ({strong[0]}...): goose-ngfx's C "
                 f"was built for a newer macOS than {MIN_MACOS}. Delete its build under "
                 "~/.goose/build/pkg/local/ and build again")


def release(program, notarize):
    """The signed, notarized Draughts.app in a disk image (the module's docstring)."""
    out = OUT / "release"
    out.mkdir(parents=True, exist_ok=True)
    exe = out / "draughts"
    native.run(patched_goose(), "build", "-o", exe, program.name, cwd=program.parent)
    check_weak_metal(exe)
    app = bundle(exe, out)
    who = identity()
    dmg = out / f"Draughts-{native.VERSION_NAME}-macos-arm64.dmg"
    if not who:
        native.run("codesign", "--force", "--sign", "-", app)
        disk_image(app, dmg)
        print(f"\nno Developer ID Application identity: {dmg} is signed ad hoc and not notarized"
              " (docs/development.md, \"Desktop releases\")")
        return
    native.run("codesign", "--force", "--options", "runtime", "--timestamp", "--sign", who, app)
    native.run("codesign", "--verify", "--strict", "--verbose=2", app)
    disk_image(app, dmg)
    native.run("codesign", "--force", "--timestamp", "--sign", who, dmg)
    if not notarize:
        print(f"\n{dmg} is signed, not notarized")
        return
    native.run("xcrun", "notarytool", "submit", dmg, "--keychain-profile", NOTARY_PROFILE, "--wait")
    native.run("xcrun", "stapler", "staple", dmg)
    native.run("spctl", "--assess", "--type", "open", "--context", "context:primary-signature",
               "--verbose", dmg)
    print(f"\n{dmg}")


def store_signing(local):
    """The identity that signs the store's app, the installer identity that signs its
    package, the profile, and the entitlements: the sandbox, and in a store build the app's
    id and team, which TestFlight and the store check against the profile."""
    entitlements = {"com.apple.security.app-sandbox": True}
    if local:
        return "-", None, None, entitlements
    path = Path(os.environ.get("DRAUGHTS_MAC_PROFILE", MAC_PROFILE)).expanduser()
    prof = apple.store_profile(path, apple.BUNDLE_ID, "com.apple.")
    sha1, team = apple.distribution_identity(prof, path), prof["TeamIdentifier"][0]
    # Installer identities don't sign code, so -p codesigning would leave them out.
    found = native.run("security", "find-identity", "-v", capture=True)
    m = re.search(r'([0-9A-F]{40}) "(?:3rd Party Mac Developer Installer|Mac Installer Distribution): '
                  rf'[^"]*\({team}\)"', found)
    if not m:
        sys.exit("no Mac Installer Distribution identity of the profile's team in the keychain "
                 "(docs/development.md, \"The Mac App Store build\")")
    for key in ("com.apple.application-identifier", "com.apple.developer.team-identifier"):
        entitlements[key] = prof["Entitlements"][key]
    return sha1, m.group(1), path, entitlements


def store(program, local, dev):
    """The Mac App Store's Draughts.app, and its signed .pkg unless local (the module's
    docstring). Returns the one or the other. dev: a local app that reads the development
    flags. Each kind has a folder of its own, as the store's app doesn't open here."""
    who, installer, profile, entitlements = store_signing(local)
    out = OUT / ("store-dev" if dev else "store-local" if local else "store")
    out.mkdir(parents=True, exist_ok=True)
    native.goose_to_c(program, out / "gen")
    exe = apple.cmake_build(native.ROOT / "platform/mac", out / "native", program, out / "gen", out,
                            ngfx.NGFX if ngfx.uses_ngfx(program) else None, not dev,
                            f"-DCMAKE_OSX_DEPLOYMENT_TARGET={MIN_MACOS}",
                            "-DGOOSE_PROGRAM_DEFINES=" + ";".join(native.sidecar_list(program, "c_defines_macos")))
    check_weak_metal(exe)
    app = bundle(exe, out, CFBundleIdentifier=LOCAL_ID if local else apple.BUNDLE_ID,
                 CFBundleVersion=BUILD_NUMBER, LSApplicationCategoryType=STORE_CATEGORY,
                 **apple.built_with("macosx", "MacOSX"))
    apple.privacy_manifest(app / "Contents/Resources",
                           # SDL's own defaults for the app's keyboard and menus (Cocoa_RegisterApp).
                           NSPrivacyAccessedAPICategoryUserDefaults=["CA92.1"])
    if profile:
        # Readable by all, or App Store Connect refuses the package (90255): the .pkg installs
        # it as root's, with the permissions it has here, and one kept private is 0600.
        (app / "Contents/embedded.provisionprofile").write_bytes(profile.read_bytes())
        (app / "Contents/embedded.provisionprofile").chmod(0o644)
    # App Store Connect refuses a file still marked as downloaded (com.apple.quarantine).
    native.run("xattr", "-cr", app)
    with open(out / "entitlements.plist", "wb") as f:
        plistlib.dump(entitlements, f)
    native.run("codesign", "--force", "--options", "runtime", "--sign", who,
               "--entitlements", out / "entitlements.plist", app)
    native.run("codesign", "--verify", "--strict", "--verbose=2", app)
    if local:
        return app
    pkg = out / f"Draughts-{native.VERSION_NAME}-{BUILD_NUMBER}.pkg"
    pkg.unlink(missing_ok=True)
    native.run("productbuild", "--sign", installer, "--component", app, "/Applications", pkg)
    native.run("pkgutil", "--check-signature", pkg)
    return pkg


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    native.add_program_args(ap)
    ap.add_argument("-o", type=Path, help="the executable (build/<program> by default)")
    ap.add_argument("--run", action="store_true", help="run it after building")
    ap.add_argument("--release", action="store_true", help="Draughts.app, signed and notarized, in a disk image")
    ap.add_argument("--no-notarize", action="store_true", help="with --release: sign, but don't notarize")
    ap.add_argument("--store", action="store_true", help="the Mac App Store's sandboxed app, in a signed .pkg")
    ap.add_argument("--local", action="store_true", help="with --store: signed ad hoc, to run on this Mac")
    ap.add_argument("--dev", action="store_true", help="with --store --local: read the development flags")
    ap.add_argument("--upload", action="store_true", help="with --store: upload the .pkg to App Store Connect")
    a = native.parse_args(ap)
    if a.store and (a.release or a.program):
        sys.exit("--store builds the app alone: give no --release and no program")
    if (a.local or a.upload) and not a.store or a.dev and not a.local:
        sys.exit("--local and --upload go with --store, and --dev with --local")
    if a.store and ((a.local and a.upload) or (a.run and not a.local)):
        sys.exit("a --local build isn't uploaded, and only a --local build runs here: TestFlight "
                 "installs the store's")
    os.environ["MACOSX_DEPLOYMENT_TARGET"] = MIN_MACOS
    program = native.program_to_build(a, ngfx_ships=True)
    ngfx.prepare(program)
    if a.release:
        return release(program, not a.no_notarize)
    if a.store:
        made = store(program, a.local, a.dev)
        print(f"\n{made}, {native.VERSION_NAME} ({BUILD_NUMBER})")
        if a.upload:
            apple.upload(made, "macos")
        if a.run:
            native.run("open", "-n", made, *(["--args", *a.args] if a.args else []))
        return
    exe = (a.o or native.ROOT / "build" / program.stem).resolve()
    native.run(patched_goose(), "build", "-o", exe, program.name, cwd=program.parent)
    if a.run:
        sys.exit(subprocess.run([str(exe), *a.args]).returncode)


if __name__ == "__main__":
    main()

"""What the App Store's two builds share, iPhone and iPad's (ios.py) and the Mac's (mac.py
--store): the app's id there, the CMake build around platform/apple.cmake, the Info.plist
keys Xcode would write, the privacy manifest, the distribution profile and its identity,
and the upload. Not run by itself.
"""
import hashlib
import os
import plistlib
import re
import sys
import time
from pathlib import Path

import native
from native import run

# The bundle id, not Android's native.APP_ID: a free team on a locked Apple ID holds that
# one, and this one is kept for good (2026-11-12, tasks/046-app-store-release.md). The
# Mac's is the same, which puts it on the same App Store record (a universal purchase).
# Another program gets BUNDLE_ID.<name> (native.app_id_of). CFBundleShortVersionString is
# native.VERSION_NAME.
BUNDLE_ID = "io.github.kaitk.draughts.app"
# The upload's API key ids, outside the repo (docs/development.md, "Release builds").
UPLOAD_PROPERTIES = "~/.config/draughts/app-store-connect.properties"
# The privacy manifest (store/app-store.md, "Privacy manifest"): the "required reason"
# APIs the binary imports, each with Apple's reason code; `nm -u` on a build lists them
# (docs/development.md). No tracking, no tracking domains, no data collected.
PRIVACY_APIS = {
    # stat, fstat: the metadata of files in the app's container (the players' files).
    "NSPrivacyAccessedAPICategoryFileTimestamp": ["C617.1"],
    # mach_absolute_time: time between events in the app (frames, animations, clocks).
    "NSPrivacyAccessedAPICategorySystemBootTime": ["35F9.1"],
}


def privacy_manifest(folder, **more):
    """PrivacyInfo.xcprivacy in folder: Apple refuses an iOS upload without it. more:
    further APIs the platform's build uses, with their reasons."""
    manifest = {
        "NSPrivacyTracking": False,
        "NSPrivacyTrackingDomains": [],
        "NSPrivacyCollectedDataTypes": [],
        "NSPrivacyAccessedAPITypes": [
            {"NSPrivacyAccessedAPIType": api, "NSPrivacyAccessedAPITypeReasons": reasons}
            for api, reasons in {**PRIVACY_APIS, **more}.items()],
    }
    with open(folder / "PrivacyInfo.xcprivacy", "wb") as f:
        plistlib.dump(manifest, f)


def built_with(sdk, platform):
    """The Info.plist keys that say what built the app, as Xcode writes them (DTXcode
    "2640", DTXcodeBuild "17E192"): App Store Connect reads them to hold uploads to its
    minimum Xcode and SDK. And that the app uses no encryption of its own."""
    sdk_version = run("xcrun", "--sdk", sdk, "--show-sdk-version", capture=True).strip()
    sdk_build = run("xcrun", "--sdk", sdk, "--show-sdk-build-version", capture=True).strip()
    xcode = run("xcodebuild", "-version", capture=True).split()
    major, minor = (xcode[1].split(".") + ["0", "0"])[:2]
    return {
        "CFBundleSupportedPlatforms": [platform],
        "DTPlatformName": sdk,
        "DTSDKName": f"{sdk}{sdk_version}",
        "DTPlatformVersion": sdk_version,
        "DTPlatformBuild": sdk_build,
        "DTSDKBuild": sdk_build,
        "DTXcode": f"{int(major):02d}{minor}0",
        "DTXcodeBuild": xcode[-1],
        "DTCompiler": "com.apple.compilers.llvm.clang.1_0",
        "BuildMachineOSBuild": run("sw_vers", "-buildVersion", capture=True).strip(),
        "ITSAppUsesNonExemptEncryption": False,
    }


def goose_h(ngfx_dir):
    """The folder of the goose.h the compiler wrote for goose-ngfx's build on the Mac,
    which the ngfx build's C includes: Goose writes it only for the native parts it builds
    itself, so ngfx's Mac build (its blob compiler's, ngfx.prepare) comes first."""
    home = Path(os.environ.get("GOOSE_HOME", Path.home() / ".goose"))
    found = []
    for jit in home.glob("build/pkg/local/*/*/goose_jit_ngfx.dylib"):
        cache = jit.parent / "cmake/CMakeCache.txt"
        header = jit.parent / "include/goose.h"
        if header.exists() and cache.exists() and str(ngfx_dir) in cache.read_text(errors="replace"):
            found.append(header)
    if not found:
        sys.exit(f"no goose.h from a Mac build of {ngfx_dir}: "
                 "build the app with scripts/mac.py first")
    return max(found, key=lambda h: h.stat().st_mtime).parent


def cmake_build(source, build, program, gen, out, ngfx_dir, store, *flags):
    """The executable, build/main: source's CMakeLists.txt (platform/ios, platform/mac) over
    the program's C in gen, goose_gfx's and SDL's patched copies (native.py), and goose-ngfx
    where ngfx_dir names its checkout."""
    gfx_src, sdl_src = native.copy_sources(out, native.ROOT / "build/ios/SDL_src")
    ngfx_flags = [f"-DGOOSE_NGFX={ngfx_dir}", f"-DGOOSE_H_DIR={goose_h(ngfx_dir)}"] if ngfx_dir else []
    run("cmake", "-S", source, "-B", build, "-G", "Ninja",
        "-DCMAKE_OSX_ARCHITECTURES=arm64", "-DCMAKE_BUILD_TYPE=Release", *flags, *ngfx_flags,
        f"-DDRAUGHTS_STORE={'ON' if store else 'OFF'}",
        f"-DGOOSE_PROGRAM_C={gen / 'program.c'}",
        f"-DGOOSE_RUNTIME_C={gen / 'goose_runtime.c'}",
        f"-DGOOSE_GFX_SRC={gfx_src}",
        f"-DSDL_SRC={sdl_src}",
        "-DGOOSE_PROGRAM_SOURCES=" + ";".join(map(str, native.sidecar(program, "c_sources"))),
        "-DGOOSE_PROGRAM_INCLUDE=" + ";".join(map(str, native.sidecar(program, "c_include"))))
    run("cmake", "--build", build, "--target", "main")
    return build / "main"


def store_profile(path, app_id, prefix=""):
    """The App Store distribution profile at path, decoded, checked to be one for app_id and
    still valid. prefix: the Mac's entitlement names the app's id with "com.apple."."""
    if not path.exists():
        sys.exit(f"no App Store profile at {path} (docs/development.md, \"Release builds\")")
    prof = plistlib.loads(run("security", "cms", "-D", "-i", path, capture=True).encode())
    ents = prof["Entitlements"]
    team = ents["com.apple.developer.team-identifier"]
    if ents.get(prefix + "application-identifier") != f"{team}.{app_id}" or prof.get("ProvisionedDevices") \
            or prof.get("ProvisionsAllDevices") or ents.get("get-task-allow"):
        sys.exit(f"{path} isn't an App Store profile for {app_id}")
    if prof["ExpirationDate"].timestamp() < time.time():
        sys.exit(f"{path} expired: make another (Certificates, Identifiers & Profiles)")
    return prof


def distribution_identity(prof, path):
    """The SHA-1 of the keychain's Apple Distribution identity whose certificate the profile
    names."""
    certs = {hashlib.sha1(c).hexdigest().upper() for c in prof["DeveloperCertificates"]}
    out_ids = run("security", "find-identity", "-v", "-p", "codesigning", capture=True)
    sha1 = next((h for h in re.findall(r"([0-9A-F]{40}) \"Apple Distribution", out_ids)
                 if h in certs), None)
    if not sha1:
        sys.exit(f"no Apple Distribution identity in the keychain for {path}'s certificate")
    return sha1


def upload(package, platform):
    """Uploads the .ipa (platform "ios") or .pkg ("macos") to App Store Connect with the API
    key whose ids UPLOAD_PROPERTIES holds; altool finds the key itself in ~/.private_keys/."""
    props = Path(os.environ.get("DRAUGHTS_ASC_PROPERTIES", UPLOAD_PROPERTIES)).expanduser()
    if not props.exists():
        sys.exit(f"no {props}: key_id= and issuer_id= of an App Store Connect API key")
    conf = dict(line.split("=", 1) for line in props.read_text().split() if "=" in line)
    run("xcrun", "altool", "--upload-app", "-t", platform, "-f", package,
        "--apiKey", conf["key_id"], "--apiIssuer", conf["issuer_id"])

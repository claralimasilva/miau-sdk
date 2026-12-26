#!/usr/bin/env python3
"""Read-only worker environment preflight. Run with python3 -B."""
import argparse
import json
import os
import platform
from pathlib import Path
import re
import shutil
import subprocess
import sys

FLUTTER = "3.50.3"
DART_MIN = (3, 14, 3)
# Pins from reviewed workflows; see docs/worker-environment.md.
PROFILES = {
    "miau-sdk": ("flutter", None, None),
    "miauboxd": ("flutter", 21, 34),
    "miaugic": ("flutter", 21, None),
    "miau-treino": ("flutter", 21, 34),
    "miau-remedios": ("flutter", 17, None),
    "miau-croche": ("flutter", 21, None),
    "miauyomi": ("kotlin", 21, 35),
    "miau-decks": ("node", None, None),
}
MODES = ("quality", "android-build", "emulator", "browser")
VERSION = re.compile(r"\d+\.\d+\.\d+")


def read_json(path):
    # Only explicitly identified package/snapshot metadata, never user settings.
    if not path.is_file() or path.stat().st_size > 4 * 1024 * 1024:
        return None
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (ValueError, UnicodeError, OSError):
        return None


def executable(path):
    return path.is_file() and os.access(path, os.X_OK)


def nonempty(path):
    return path.is_file() and path.stat().st_size > 0


def elf(path):
    if not executable(path):
        return False
    with path.open("rb") as source:
        header = source.read(20)
        return len(header) == 20 and header[:6] == b"\x7fELF\x02\x01" and header[18:20] == b"\x3e\x00"


class Probe:
    def __init__(self):
        self.checks = []

    def add(self, name, ok, expected, actual=None, remedy=None, warning=False):
        self.checks.append({
            "check": name, "status": "ok" if ok else ("warning" if warning else "blocked"),
            "expected": expected, "actual": actual,
            "action": None if ok else remedy,
        })

    def version(self, name, args, pattern, required=None, major=False, prefix=None):
        tool = shutil.which(name)
        actual = None
        if tool:
            # No inherited credentials, JVM/Node options, shell, package manager, or raw logs.
            try:
                result = subprocess.run(
                    [tool, *args], env={"PATH": os.defpath, "LANG": "C", "LC_ALL": "C"},
                    stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                    stderr=subprocess.STDOUT, timeout=5, check=False,
                    text=True, errors="replace",
                )
                match = re.search(pattern, result.stdout[:4096]) if result.returncode == 0 else None
                if match:
                    actual = match.group(1)
            except (OSError, subprocess.TimeoutExpired):
                pass
        ok = actual is not None and (required is None or (
            actual.split(".")[0] == str(required) if major else actual == required
        ))
        self.add(prefix or name, ok, str(required) if required is not None else "installed",
                 actual, "Use the pinned toolchain from the reviewed workflow; stop and ask.")
        return tool if ok else None

    def flutter(self):
        found = shutil.which("flutter")
        root = Path(found).resolve().parent.parent if found else None
        cache = root / "bin/cache" if root else None
        meta = read_json(cache / "flutter.version.json") if cache else None
        version = meta.get("frameworkVersion") if isinstance(meta, dict) else None
        # flutter --version can bootstrap/update its cache; never run the wrapper.
        self.add("flutter", version == FLUTTER, FLUTTER,
                 version if isinstance(version, str) and VERSION.fullmatch(version) else None,
                 "Select the prepared Flutter SDK matching the CI pin (cache must already exist).")
        sdk = cache / "dart-sdk" if cache else None
        dart_version = (sdk / "version").read_text(encoding="utf-8").strip() if sdk and nonempty(sdk / "version") else None
        dart_semver = tuple(map(int, dart_version.split("."))) if dart_version and VERSION.fullmatch(dart_version) else None
        self.add("flutter-dart", bool(dart_semver and DART_MIN <= dart_semver < (4, 0, 0) and executable(sdk / "bin/dart")),
                 ">=3.14.3 <4.0.0 (bundled)", dart_version if dart_semver else None,
                 "Prepare matching bundled Dart; do not bootstrap this SDK in preflight.")
        dart = shutil.which("dart")
        dart_path = Path(dart).resolve() if dart else None
        same = bool(root and dart_path in ((root / "bin/dart").resolve(),
                                           (sdk / "bin/dart").resolve()))
        self.add("dart-path", same, "Dart from the same Flutter SDK", None,
                 "Select Flutter bin before other Dart installations in PATH.")
        return root

    def node(self, major_pin=None):
        self.version("node", ["--version"], r"^v(\d+\.\d+\.\d+)", major_pin, major=True)
        npm = shutil.which("npm")
        # Inspect the canonical npm package; never run npm/npx/Corepack.
        path = Path(npm).resolve() if npm else None
        meta = read_json(path.parent.parent / "package.json") if path and path.name == "npm-cli.js" else None
        version = meta.get("version") if isinstance(meta, dict) and meta.get("name") == "npm" else None
        self.add("npm", bool(isinstance(version, str) and VERSION.fullmatch(version)),
                 "installed npm package", version if isinstance(version, str) and VERSION.fullmatch(version) else None,
                 "Select the npm distribution bundled with the approved Node toolchain.")

    def npm_package(self, modules, name, version):
        meta = read_json(modules / name / "package.json")
        found = meta.get("version") if isinstance(meta, dict) and meta.get("name") == name else None
        self.add(name, found == version, version,
                 found if isinstance(found, str) and VERSION.fullmatch(found) else None,
                 "Prepare exact locked dependencies in an approved workspace before running tests.")
        return found == version

    def android(self, args, java, default_api, flutter_root):
        self.version("java", ["-version"], r'version "(\d+(?:\.\d+)*)', java, major=True)
        self.version("javac", ["-version"], r"^javac (\d+(?:\.\d+)*)", java, major=True)
        home = os.environ.get("ANDROID_HOME")
        legacy = os.environ.get("ANDROID_SDK_ROOT")
        consistent = not (home and legacy and Path(home).resolve() != Path(legacy).resolve())
        sdk = Path(home or legacy) if home or legacy else None
        self.add("android-sdk", bool(consistent and sdk and sdk.is_dir()),
                 "ANDROID_HOME/ANDROID_SDK_ROOT (same SDK)", None,
                 "Point both variables at the same previously prepared SDK.")
        if not (consistent and sdk and sdk.is_dir()):
            return
        # SDK platform/NDK values come from the reviewed Gradle source, never from image's API.
        api = args.compile_api
        ndk = args.ndk
        if args.repo == "miauyomi":
            api = 36 if api is None else api
            self.add("compile-pin", api == 36, "36", str(api), "Use AndroidConfig.COMPILE_SDK.")
        elif flutter_root:
            # Exact installed Flutter defaults instead of guessing Android API from its version.
            gradle = flutter_root / "packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt"
            config = gradle.read_text(encoding="utf-8") if nonempty(gradle) else ""
            m = re.search(r"\bcompileSdkVersion\s*(?::\s*Int)?\s*=\s*(\d+)", config)
            n = re.search(r'\bndkVersion\s*(?::\s*String)?\s*=\s*"(\d+\.\d+\.\d+)"', config)
            inferred_api, inferred_ndk = int(m.group(1)) if m else None, n.group(1) if n else None
            api = api if api is not None else inferred_api
            ndk = ndk if ndk is not None else inferred_ndk
            self.add("compile-pin", api is not None and (inferred_api is None or api == inferred_api),
                     "Flutter Gradle compileSdkVersion", str(api) if api else None,
                     "Inspect pinned Flutter Gradle defaults; supply --compile-api if metadata is unavailable.")
            self.add("ndk-pin", ndk is not None and (inferred_ndk is None or ndk == inferred_ndk),
                     "Flutter Gradle ndkVersion", ndk,
                     "Inspect pinned Flutter Gradle defaults; supply --ndk if metadata is unavailable.")
        if api is not None:
            platform_dir = sdk / "platforms" / f"android-{api}"
            self.add("android-platform", nonempty(platform_dir / "android.jar") and nonempty(platform_dir / "package.xml"),
                     f"platforms;android-{api}", None, "Prepare the exact SDK platform.")
        else:
            self.add("android-platform", False, "exact reviewed compile API", None, "Supply --compile-api.")
        # Build Tools version chosen by AGP can differ from compile SDK. Require explicit reviewed pin.
        bt = args.build_tools
        tools = sdk / "build-tools" / bt if bt else None
        self.add("android-build-tools", bool(tools and nonempty(tools / "package.xml") and executable(tools / "aapt2") and executable(tools / "apksigner")),
                 bt or "explicit --build-tools from AGP/workflow", None,
                 "Select the reviewed existing Build Tools package; no sdkmanager install here.")
        if ndk:
            root = sdk / "ndk" / ndk
            self.add("android-ndk", nonempty(root / "package.xml") and executable(root / "toolchains/llvm/prebuilt/linux-x86_64/bin/clang"),
                     ndk, None, "Prepare the exact NDK package; no partial installations.")
        if args.mode != "emulator":
            return
        adb = sdk / "platform-tools/adb"
        emu = sdk / "emulator/emulator"
        self.add("adb", executable(adb) and nonempty(adb.parent / "package.xml"),
                 "SDK platform-tools/adb", None, "Prepare platform-tools; do not start adb server.")
        self.add("emulator", executable(emu) and nonempty(emu.parent / "package.xml"),
                 "SDK emulator", None, "Prepare Android Emulator; do not create/start AVD.")
        image_api = args.image_api if args.image_api is not None else default_api
        image = sdk / "system-images" / f"android-{image_api}" / "google_apis/x86_64"
        self.add("android-image", bool(image_api and platform.machine() == "x86_64" and nonempty(image / "package.xml") and nonempty(image / "system.img")),
                 f"system-images;android-{image_api};google_apis;x86_64" if image_api else "explicit --image-api",
                 None, "Prepare exact existing image for this fixture.")
        kvm = Path("/dev/kvm")
        self.add("kvm", kvm.is_char_device() and os.access(kvm, os.R_OK | os.W_OK),
                 "accessible /dev/kvm", None, "Use a permitted KVM-capable runner; no chmod, sudo or software CPU fallback.")
        gpu = any(p.is_char_device() and os.access(p, os.R_OK | os.W_OK) for p in Path("/dev/dri").glob("renderD*"))
        self.add("gpu", gpu, "accessible host render node (not a renderer test)", None,
                 "Use a known compatible GPU runner or request a reviewed disposable CI test; never retry SwiftShader blindly.")
        # Existing workflows may use software rendering, but presence of an emulator
        # executable proves neither its renderer nor its ability to boot. Do not launch.

    def browser(self, args, modules):
        deck = args.repo == "miau-decks"
        pin = "1.66.1" if deck else "1.58.2"
        if deck:
            lock = read_json(args.directory / "extension/package-lock.json")
            packages = lock.get("packages") if isinstance(lock, dict) else None
            entries = [packages.get(key) for key in ("node_modules/playwright", "node_modules/playwright-core")] if isinstance(packages, dict) else []
            locked = bool(isinstance(lock, dict) and lock.get("lockfileVersion") == 3 and len(entries) == 2 and all(isinstance(x, dict) and x.get("version") == pin for x in entries))
            self.add("extension-npm-lock", locked, f"Playwright/core {pin} in extension/package-lock.json v3", None,
                     "Verify the extension lockfile from the reviewed PR checkout; stop before npm ci.")
        if not self.npm_package(modules, "playwright", pin):
            return
        if not self.npm_package(modules, "playwright-core", pin):
            return
        meta = read_json(modules / "playwright-core/browsers.json")
        entries = meta.get("browsers", []) if isinstance(meta, dict) else []
        revisions = [str(x.get("revision")) for x in entries if isinstance(x, dict) and x.get("name") == ("chromium" if deck else "chromium-headless-shell") and str(x.get("revision")).isdigit()]
        cache = Path(args.browser_cache) if args.browser_cache else (
            Path(os.environ["PLAYWRIGHT_BROWSERS_PATH"]) if os.environ.get("PLAYWRIGHT_BROWSERS_PATH") not in (None, "", "0") else
            (modules / "playwright-core/.local-browsers" if os.environ.get("PLAYWRIGHT_BROWSERS_PATH") == "0" else Path.home() / ".cache/ms-playwright")
        )
        binary_paths = []
        if len(revisions) == 1:
            if deck:
                # Extension test uses launchPersistentContext(channel="chromium"),
                # so full Chromium is required, not only the headless shell.
                root = cache / f"chromium-{revisions[0]}"
                binary_paths = [root / "chrome-linux64/chrome", root / "chrome-linux/chrome"]
            else:
                binary_paths = [cache / f"chromium_headless_shell-{revisions[0]}" / "chrome-headless-shell-linux64/chrome-headless-shell"]
        self.add("chromium", any(elf(p) for p in binary_paths), "pinned Playwright Chromium full ELF" if deck else "pinned Playwright Chromium headless ELF", None,
                 "Prepare the pinned Chromium browser and dependencies; a shell shim is insufficient. Do not download in preflight.")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", required=True, choices=PROFILES)
    parser.add_argument("--directory", required=True, type=Path)
    parser.add_argument("--mode", choices=MODES, default="quality")
    parser.add_argument("--compile-api", type=int)
    parser.add_argument("--build-tools")
    parser.add_argument("--ndk")
    parser.add_argument("--image-api", type=int)
    parser.add_argument("--node-modules", type=Path)
    parser.add_argument("--browser-cache", type=Path)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)
    if any(v and not VERSION.fullmatch(v) for v in (args.build_tools, args.ndk)) or any(v is not None and not (21 <= v <= 100) for v in (args.compile_api, args.image_api)):
        parser.error("invalid SDK package version")
    stack, java, image = PROFILES[args.repo]
    if args.mode in ("android-build", "emulator") and java is None:
        parser.error("Android mode has no reviewed profile for this repo")
    if args.mode == "browser" and args.repo not in ("miauboxd", "miau-decks"):
        parser.error("Browser fixture currently pinned only for Miauboxd and Miau Decks")
    check = Probe()
    try:
        marker = {"flutter": "pubspec.yaml", "kotlin": "gradle/wrapper/gradle-wrapper.properties", "node": "package.json"}[stack]
        check.add("repository", (args.directory / marker).is_file(), marker, None,
                  "Select the authorized checkout; do not search other projects.")
        check.add("python", sys.version_info >= (3, 10), ">=3.10", ".".join(map(str, sys.version_info[:3])),
                  "Select Python 3.10+ from approved environment.")
        check.version("git", ["--version"], r"git version (\d+\.\d+\.\d+)")
        flutter_root = check.flutter() if stack == "flutter" else None
        deck_browser = args.repo == "miau-decks" and args.mode == "browser"
        modules = args.node_modules or args.directory / ("extension/node_modules" if deck_browser else "node_modules")
        if stack == "node" and not deck_browser:
            check.node(22)
            lock = read_json(args.directory / "package-lock.json")
            locked = lock.get("packages", {}).get("node_modules/linkedom", {}).get("version") if isinstance(lock, dict) and isinstance(lock.get("packages"), dict) else None
            check.add("npm-lock", locked == "0.18.12", "linkedom 0.18.12 in package-lock.json", None,
                      "Verify committed package-lock.json; stop before npm ci.")
            check.npm_package(modules, "linkedom", "0.18.12")
        if args.mode in ("android-build", "emulator"):
            check.android(args, java, image, flutter_root)
        if args.mode == "quality" and stack == "kotlin":
            check.version("java", ["-version"], r'version "(\d+(?:\.\d+)*)', java, major=True)
            check.version("javac", ["-version"], r"^javac (\d+(?:\.\d+)*)", java, major=True)
        if args.mode == "browser":
            if deck_browser:
                check.node(22)
            else:
                check.add("browser-python", sys.version_info[:2] == (3, 12), "3.12", ".".join(map(str, sys.version_info[:2])),
                          "Select the Python version used by the Miauboxd browser CI.")
                check.node()
            check.browser(args, modules)
    except (OSError, ValueError, TypeError, AttributeError):
        # Raw exceptions may contain paths or environment data. Stop without retry.
        check.add("probe-error", False, "readable standard tool metadata", None,
                  "Unexpected probe failure; stop and inspect only the selected metadata with approval.")
        code = 3
    else:
        code = 2 if any(x["status"] == "blocked" for x in check.checks) else 0
    result = {"schema_version": 1, "repo": args.repo, "mode": args.mode,
              "status": "ready_for_attempt" if code == 0 else "blocked", "exit_code": code,
              "checks": check.checks, "validation": "preflight_only_not_tested"}
    if args.json:
        print(json.dumps(result, ensure_ascii=False, sort_keys=True))
    else:
        print(f"{args.repo} ({args.mode}): {result['status']}")
        for item in check.checks:
            if item["status"] != "ok":
                print(f"- {item['check']}: {item['expected']} | {item['action']}")
        print("Preflight only; no build, launch, install or physical validation.")
    return code


if __name__ == "__main__":
    sys.exit(main())

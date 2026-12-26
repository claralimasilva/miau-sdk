"""Synthetic, offline preflight checks; no SDK install or emulator starts."""
import contextlib
import importlib.util
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "worker_preflight", Path(__file__).parents[1] / "scripts/worker_preflight.py"
)
preflight = importlib.util.module_from_spec(spec)
spec.loader.exec_module(preflight)


class PreflightTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.repo = self.root / "repo"
        self.repo.mkdir()
        self.env = patch.dict(os.environ, {"PATH": str(self.bin)}, clear=True)
        self.env.start()
        self.addCleanup(self.env.stop)
        self.cmd("git", "git version 2.50.0")
        self.cmd("node", "v22.22.0")
        self.put("npm/package.json", {"name": "npm", "version": "10.9.4"})
        self.put("npm/bin/npm-cli.js", "#!/bin/sh\nexit 99\n", True)
        (self.bin / "npm").symlink_to(self.root / "npm/bin/npm-cli.js")

    def put(self, name, value, executable=False):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(value) if isinstance(value, dict) else value)
        if executable:
            path.chmod(0o755)
        return path

    def cmd(self, name, response):
        return self.put("bin/" + name, "#!/bin/sh\nprintf '%s\\n' '" + response + "'\n", True)

    def run_probe(self, repo, mode="quality", *args):
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            code = preflight.main([
                "--repo", repo, "--directory", str(self.repo), "--mode", mode, "--json", *args
            ])
        data = json.loads(output.getvalue())
        self.assertEqual(code, data["exit_code"])
        self.assertEqual(data["validation"], "preflight_only_not_tested")
        self.assertNotIn(str(self.root), output.getvalue())
        return code, {x["check"]: x for x in data["checks"]}

    def flutter(self, version="3.50.3", dart="3.14.3"):
        self.put("repo/pubspec.yaml", "name: fictional_fixture")
        # Flutter wrappers MUST NOT execute; presence + existing cache is inspected.
        for name in ("flutter", "dart"):
            path = self.put("flutter/bin/" + name, "#!/bin/sh\nexit 99\n", True)
            (self.bin / name).symlink_to(path)
        self.put("flutter/bin/cache/flutter.version.json", {"frameworkVersion": version})
        self.put("flutter/bin/cache/dart-sdk/version", dart)
        self.put("flutter/bin/cache/dart-sdk/bin/dart", "#!/bin/sh\nexit 99\n", True)
        self.put("flutter/packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt",
                 'val compileSdkVersion: Int = 36\nval ndkVersion: String = "28.2.13676358"\n')

    def sdk(self):
        os.environ["ANDROID_HOME"] = str(self.root / "sdk")
        for name in ("java", "javac"):
            response = 'openjdk version "21.0.8"' if name == "java" else "javac 21.0.8"
            self.cmd(name, response)
        for name in ("platforms/android-36/android.jar", "platforms/android-36/package.xml",
                     "build-tools/36.0.0/package.xml", "ndk/28.2.13676358/package.xml"):
            self.put("sdk/" + name, "synthetic package data")
        for name in ("build-tools/36.0.0/aapt2", "build-tools/36.0.0/apksigner",
                     "ndk/28.2.13676358/toolchains/llvm/prebuilt/linux-x86_64/bin/clang"):
            self.put("sdk/" + name, "#!/bin/sh\nexit 99\n", True)

    def test_flutter_pin_without_wrapper_or_android(self):
        self.flutter()
        code, checks = self.run_probe("miaugic")
        self.assertEqual(code, 0)
        self.assertNotIn("android-sdk", checks)
        self.assertNotIn("node", checks)
        self.assertNotIn("chromium", checks)

    def test_wrong_dart_and_flutter_and_path(self):
        self.flutter("3.50.1", "3.14.0")
        (self.bin / "dart").unlink()
        self.cmd("dart", "Dart SDK version: 3.14.0")
        code, checks = self.run_probe("miaugic")
        self.assertEqual(code, 2)
        for name in ("flutter", "flutter-dart", "dart-path"):
            self.assertEqual(checks[name]["status"], "blocked")

    def test_android_build_pins_without_emulator(self):
        self.flutter()
        self.sdk()
        code, checks = self.run_probe("miau-treino", "android-build", "--build-tools", "36.0.0")
        self.assertEqual(code, 0)
        self.assertNotIn("emulator", checks)
        self.assertNotIn("android-image", checks)

    def test_android_different_sdk_roots_blocks(self):
        self.flutter()
        self.sdk()
        os.environ["ANDROID_SDK_ROOT"] = str(self.root / "other")
        code, checks = self.run_probe("miaugic", "android-build", "--build-tools", "36.0.0")
        self.assertEqual(code, 2)
        self.assertEqual(checks["android-sdk"]["status"], "blocked")

    def test_emulator_missing_image_is_not_success(self):
        self.flutter()
        self.sdk()
        code, checks = self.run_probe("miauboxd", "emulator", "--build-tools", "36.0.0")
        self.assertEqual(code, 2)
        for name in ("emulator", "adb", "android-image"):
            self.assertEqual(checks[name]["status"], "blocked")
        self.assertIn("kvm", checks)
        self.assertIn("gpu", checks)
        self.assertIn("android-ndk", checks)

    def test_decks_lock_and_local_dependency(self):
        self.put("repo/package.json", {"name": "miau-decks"})
        self.put("repo/package-lock.json", {"packages": {"node_modules/linkedom": {"version": "0.18.12"}}})
        self.put("repo/node_modules/linkedom/package.json", {"name": "linkedom", "version": "0.18.12"})
        code, checks = self.run_probe("miau-decks")
        self.assertEqual(code, 0)
        self.assertNotIn("chromium", checks)
        self.put("repo/node_modules/linkedom/package.json", {"name": "linkedom", "version": "0.18.10"})
        code, checks = self.run_probe("miau-decks")
        self.assertEqual(code, 2)
        self.assertEqual(checks["linkedom"]["status"], "blocked")

    def test_playwright_cache_requires_binary_not_shim(self):
        self.flutter()
        for pkg in ("playwright", "playwright-core"):
            self.put("repo/node_modules/" + pkg + "/package.json", {"name": pkg, "version": "1.58.2"})
        self.put("repo/node_modules/playwright-core/browsers.json",
                 {"browsers": [{"name": "chromium-headless-shell", "revision": "1234"}]})
        path = self.put("browser/chromium_headless_shell-1234/chrome-headless-shell-linux64/chrome-headless-shell",
                        "#!/bin/sh\nexit 99\n", True)
        code, checks = self.run_probe("miauboxd", "browser", "--browser-cache", str(self.root / "browser"))
        self.assertEqual(code, 2)
        self.assertEqual(checks["chromium"]["status"], "blocked")
        # ELF header marker only; this deliberately does not claim browser launch.
        path.write_bytes(b"\x7fELF\x02\x01" + b"\0" * 12 + b"\x3e\x00")
        code, checks = self.run_probe("miauboxd", "browser", "--browser-cache", str(self.root / "browser"))
        self.assertEqual(checks["chromium"]["status"], "ok")
        self.assertEqual(code, 0 if preflight.sys.version_info[:2] == (3, 12) else 2)

    def test_flutter_exact_pin_but_dart_minimum(self):
        self.flutter(dart="3.14.4")
        code, checks = self.run_probe("miaugic")
        self.assertEqual(code, 0)
        self.assertEqual(checks["flutter-dart"]["status"], "ok")
        self.put("flutter/bin/cache/dart-sdk/version", "4.0.0")
        code, checks = self.run_probe("miaugic")
        self.assertEqual(code, 2)
        self.assertEqual(checks["flutter-dart"]["status"], "blocked")

    def test_decks_browser_extension_lock_and_full_chromium(self):
        self.put("repo/package.json", {"name": "miau-decks"})
        self.put("repo/extension/package-lock.json", {
            "lockfileVersion": 3,
            "packages": {f"node_modules/{pkg}": {"version": "1.66.1"}
                         for pkg in ("playwright", "playwright-core")}
        })
        for pkg in ("playwright", "playwright-core"):
            self.put("repo/extension/node_modules/" + pkg + "/package.json",
                     {"name": pkg, "version": "1.66.1"})
        self.put("repo/extension/node_modules/playwright-core/browsers.json",
                 {"browsers": [{"name": "chromium-headless-shell", "revision": "1234"},
                               {"name": "chromium", "revision": "1235"}]})
        header = b"\x7fELF\x02\x01" + b"\0" * 12 + b"\x3e\x00"
        shell = self.put("browser/chromium_headless_shell-1234/chrome-headless-shell-linux64/chrome-headless-shell",
                         "", True)
        shell.write_bytes(header)
        code, checks = self.run_probe("miau-decks", "browser", "--browser-cache", str(self.root / "browser"))
        self.assertEqual(code, 2)
        self.assertEqual(checks["chromium"]["status"], "blocked")
        self.assertNotIn("linkedom", checks)
        browser = self.put("browser/chromium-1235/chrome-linux64/chrome", "", True)
        browser.write_bytes(header)
        code, checks = self.run_probe("miau-decks", "browser", "--browser-cache", str(self.root / "browser"))
        self.assertEqual(code, 0)
        self.assertEqual(checks["extension-npm-lock"]["status"], "ok")
        self.assertEqual(checks["chromium"]["status"], "ok")
        self.put("repo/extension/node_modules/playwright-core/package.json",
                 {"name": "playwright-core", "version": "1.58.2"})
        code, checks = self.run_probe("miau-decks", "browser", "--browser-cache", str(self.root / "browser"))
        self.assertEqual(code, 2)
        self.assertEqual(checks["playwright-core"]["status"], "blocked")
        self.put("repo/extension/node_modules/playwright-core/package.json",
                 {"name": "playwright-core", "version": "1.66.1"})
        self.put("repo/extension/package-lock.json", {"lockfileVersion": 3, "packages": {}})
        code, checks = self.run_probe("miau-decks", "browser", "--browser-cache", str(self.root / "browser"))
        self.assertEqual(code, 2)
        self.assertEqual(checks["extension-npm-lock"]["status"], "blocked")

    def test_version_output_has_no_raw_log(self):
        self.flutter()
        self.cmd("git", "unexpected synthetic credential DO-NOT-PRINT")
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            code = preflight.main(["--repo", "miaugic", "--directory", str(self.repo), "--json"])
        self.assertEqual(code, 2)
        self.assertNotIn("DO-NOT-PRINT", output.getvalue())


if __name__ == "__main__":
    unittest.main()

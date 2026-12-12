import pathlib
import tempfile
import unittest

from ci_prepare_android import bump_compile_sdk, patch_gradle, patch_manifest


class AndroidPreparationTests(unittest.TestCase):
    def test_bumps_low_kotlin_compile_sdk(self):
        text = "android {\n    compileSdk = 33\n    targetSdk = 34\n}\n"
        changed, count = bump_compile_sdk(text, 36)
        self.assertEqual(count, 1)
        self.assertIn("compileSdk = 36", changed)

    def test_does_not_touch_symbolic_or_current_sdk(self):
        text = "compileSdk = flutter.compileSdkVersion\ncompileSdk = 36\n"
        changed, count = bump_compile_sdk(text, 36)
        self.assertEqual(count, 0)
        self.assertEqual(text, changed)

    def test_patches_app_gradle_and_manifest(self):
        with tempfile.TemporaryDirectory() as tmp:
            app_dir = pathlib.Path(tmp) / "app"
            app_dir.mkdir()
            gradle = app_dir / "build.gradle.kts"
            gradle.write_text(
                "android {\n"
                "    compileSdk = flutter.compileSdkVersion\n"
                "    targetSdk = flutter.targetSdkVersion\n"
                "    minSdk = flutter.minSdkVersion\n"
                "}\n",
                encoding="utf-8",
            )
            manifest_dir = app_dir / "src" / "main"
            manifest_dir.mkdir(parents=True)
            manifest = manifest_dir / "AndroidManifest.xml"
            manifest.write_text(
                "<manifest><application android:name=\"App\" /></manifest>",
                encoding="utf-8",
            )

            patch_gradle(app_dir)
            patch_manifest(app_dir)

            gradle_text = gradle.read_text(encoding="utf-8")
            manifest_text = manifest.read_text(encoding="utf-8")
            self.assertIn("compileSdk = 36", gradle_text)
            self.assertIn("targetSdk = 36", gradle_text)
            self.assertIn("minSdk = 24", gradle_text)
            self.assertIn("RECORD_AUDIO", manifest_text)


if __name__ == "__main__":
    unittest.main()

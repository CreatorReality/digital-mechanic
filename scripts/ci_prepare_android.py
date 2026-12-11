"""CI-подготовка Android-платформенной папки (запускается в GitHub Actions
после `flutter create . --platforms=android`).

Делает две вещи:
 1. Ставит minSdk = 24 в android/app/build.gradle(.kts) — нативные библиотеки
    nobodywho и ONNX Runtime не работают ниже API 24.
 2. Добавляет разрешение RECORD_AUDIO в AndroidManifest.xml — нужно пакету
    record для записи голоса с микрофона.

Скрипт идемпотентен: повторный запуск ничего не ломает.
"""

import pathlib
import re
import sys


def patch_gradle(app_dir: pathlib.Path) -> bool:
    gradle = None
    for name in ('build.gradle.kts', 'build.gradle'):
        candidate = app_dir / name
        if candidate.exists():
            gradle = candidate
            break
    if gradle is None:
        print('WARN: android/app/build.gradle(.kts) не найден')
        return False

    text = gradle.read_text(encoding='utf-8')
    changed = False

    # Kotlin DSL: minSdk = flutter.minSdkVersion
    if 'minSdk = flutter.minSdkVersion' in text:
        text = text.replace('minSdk = flutter.minSdkVersion', 'minSdk = 24')
        changed = True
    # Groovy DSL: minSdkVersion flutter.minSdkVersion
    elif re.search(r'minSdkVersion\s+flutter\.minSdkVersion', text):
        text = re.sub(
            r'minSdkVersion\s+flutter\.minSdkVersion',
            'minSdkVersion 24',
            text,
        )
        changed = True
    elif re.search(r'minSdk\s*=?\s*24|minSdkVersion\s+24', text):
        print('minSdk уже 24')
    else:
        print('WARN: строка minSdk не найдена — проверьте вручную')

    if changed:
        gradle.write_text(text, encoding='utf-8')
        print(f'OK: minSdk = 24 записан в {gradle}')
    return True


def patch_manifest(app_dir: pathlib.Path) -> None:
    manifest = app_dir / 'src' / 'main' / 'AndroidManifest.xml'
    if not manifest.exists():
        print('WARN: AndroidManifest.xml не найден')
        return
    text = manifest.read_text(encoding='utf-8')
    if 'RECORD_AUDIO' in text:
        print('Разрешение RECORD_AUDIO уже есть')
        return
    if '<application' in text:
        text = text.replace(
            '<application',
            '    <uses-permission android:name="android.permission.RECORD_AUDIO"/>\n'
            '    <application',
            1,
        )
        manifest.write_text(text, encoding='utf-8')
        print('OK: RECORD_AUDIO добавлен в AndroidManifest.xml')
    else:
        print('WARN: тег <application> не найден в манифесте')


def main() -> int:
    app_dir = pathlib.Path('android') / 'app'
    if not app_dir.exists():
        print('ERROR: каталог android/app не найден — сначала выполните '
              'flutter create . --platforms=android')
        return 1
    patch_gradle(app_dir)
    patch_manifest(app_dir)
    print('Android-подготовка завершена')
    return 0


if __name__ == '__main__':
    sys.exit(main())

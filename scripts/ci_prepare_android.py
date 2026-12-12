"""CI-подготовка Android-платформенной папки (запускается в GitHub Actions
после `flutter create . --platforms=android`). Версия 2.

Что делает:
 1. `flutter pub get` — заполняет кэш пакетов pub.dev (нужен для шага 2;
    повторный вызов в workflow мгновенно проходит по кэшу).
 2. Поднимает compileSdk до 36 во ВСЕХ пакетах из pub-кэша, где он ниже:
    часть пакетов (например rag_engine_flutter из mobile_rag_engine) собрана
    под android-33, а их androidx-зависимости (fragment 1.7.1, activity 1.8.1,
    lifecycle 2.7.0, core-ktx 1.13.1 и др.) требуют компиляции с API 34+ —
    без этого Gradle падает на задаче checkReleaseAarMetadata.
 3. Ставит minSdk = 24 в android/app/build.gradle(.kts) — нативные библиотеки
    nobodywho и ONNX Runtime не работают ниже API 24.
 4. Добавляет разрешение RECORD_AUDIO в AndroidManifest.xml — нужно пакету
    record для записи голоса с микрофона.

Скрипт идемпотентен: повторный запуск ничего не ломает.
"""

import os
import pathlib
import re
import shutil
import subprocess
import sys

TARGET_COMPILE_SDK = 36


def run_pub_get(project_dir: pathlib.Path) -> None:
    """Заполняет pub-кэш, чтобы шаг 2 нашёл build.gradle пакетов."""
    flutter = shutil.which('flutter')
    if flutter is None:
        print('WARN: flutter не найден в PATH — пропускаю pub get')
        return
    try:
        res = subprocess.run(
            [flutter, 'pub', 'get'],
            cwd=str(project_dir),
            capture_output=True,
            text=True,
            timeout=600,
        )
        tail = (res.stdout or '').strip().splitlines()[-5:]
        for line in tail:
            print('  pub get:', line)
        if res.returncode != 0:
            print('WARN: flutter pub get вернул код %d — продолжаю, '
                  'шаг сборки повторит pub get сам' % res.returncode)
    except Exception as exc:  # сеть/таймаут — не роняем CI на подготовке
        print('WARN: flutter pub get не удался: %s' % exc)


def bump_compile_sdk(text: str, target: int = TARGET_COMPILE_SDK):
    """Поднимает все числовые compileSdk ниже target до target.

    Понимает Groovy (compileSdk 33 / compileSdkVersion 33 / compileSdk = 33)
    и Kotlin DSL (compileSdk = 33, в т.ч. дробные версии вида 34.1).
    Символьные значения (flutter.compileSdkVersion) не трогает.
    Возвращает (новый текст, количество замен).
    """
    count = 0

    def repl(match):
        nonlocal count
        value = int(match.group('num'))
        if 21 <= value < target:
            count += 1
            return '%s%s%d' % (match.group('pre'), match.group('sep'), target)
        return match.group(0)

    pattern = re.compile(
        r'(?P<pre>\bcompileSdk(?:Version)?\b)'
        r'(?P<sep>\s*=?\s*)'
        r'(?P<num>\d+)(?:\.\d+)?'
    )
    return pattern.sub(repl, text), count


def patch_pub_cache(target: int = TARGET_COMPILE_SDK) -> None:
    """Поднимает compileSdk в build.gradle всех пакетов из pub-кэша."""
    root = os.environ.get('PUB_CACHE')
    cache = (pathlib.Path(root).expanduser() if root
             else pathlib.Path.home() / '.pub-cache')
    roots = [cache / 'hosted', cache / 'git']
    gradle_files = set()
    for package_root in roots:
        if package_root.is_dir():
            gradle_files.update(package_root.rglob('android/build.gradle'))
            gradle_files.update(package_root.rglob('android/build.gradle.kts'))
    if not gradle_files:
        print('WARN: в pub-кэше нет android/build.gradle — нечего править')
        return
    bumped = []
    for path in gradle_files:
        try:
            text = path.read_text(encoding='utf-8')
        except Exception:
            continue
        if 'compileSdk' not in text:
            continue
        new_text, count = bump_compile_sdk(text, target)
        if count:
            path.write_text(new_text, encoding='utf-8')
            bumped.append('%s (x%d)' % (path.parent.parent.name, count))
    if bumped:
        print('OK: compileSdk -> %d в пакетах: %s' % (target, ', '.join(bumped)))
    else:
        print('Все пакеты pub-кэша уже с compileSdk >= %d' % target)


def patch_cargokit_text(text: str) -> tuple[str, bool]:
    """Переводит CargoKit-плагин с удалённого Project.exec на ExecOperations."""
    if 'project.exec {' not in text:
        return text, False
    if 'org.gradle.process.ExecOperations' not in text:
        text = text.replace(
            'import org.apache.tools.ant.taskdefs.condition.Os',
            'import org.apache.tools.ant.taskdefs.condition.Os\n'
            'import org.gradle.process.ExecOperations\n'
            'import javax.inject.Inject',
        )
    text = text.replace(
        'abstract class CargoKitBuildTask extends DefaultTask {',
        'abstract class CargoKitBuildTask extends DefaultTask {\n'
        '    @Inject abstract ExecOperations getExecOperations()\n',
    )
    text = text.replace('project.exec {', 'execOperations.exec {')
    return text, True


def patch_cargokit_gradle() -> None:
    """Обновляет устаревшие вызовы Project.exec в CargoKit-плагине."""
    root = os.environ.get('PUB_CACHE')
    cache = (pathlib.Path(root).expanduser() if root
             else pathlib.Path.home() / '.pub-cache')
    patched = []
    for package_root in (cache / 'hosted', cache / 'git'):
        if not package_root.is_dir():
            continue
        for path in package_root.rglob('cargokit/gradle/plugin.gradle'):
            try:
                text = path.read_text(encoding='utf-8')
            except Exception:
                continue
            new_text, changed = patch_cargokit_text(text)
            if changed:
                path.write_text(new_text, encoding='utf-8')
                patched.append(str(path))
    if patched:
        print('OK: CargoKit Gradle совместим с актуальным Gradle API')
    else:
        print('CargoKit-плагин уже использует совместимый Gradle API')


def patch_gradle(app_dir: pathlib.Path) -> None:
    """minSdk = 24 и compileSdk >= 36 в android/app/build.gradle(.kts)."""
    gradle = None
    for name in ('build.gradle.kts', 'build.gradle'):
        candidate = app_dir / name
        if candidate.exists():
            gradle = candidate
            break
    if gradle is None:
        print('WARN: android/app/build.gradle(.kts) не найден')
        return

    text = gradle.read_text(encoding='utf-8')
    changed = False

    # Kotlin DSL: minSdk = flutter.minSdkVersion
    if 'minSdk = flutter.minSdkVersion' in text:
        text = text.replace('minSdk = flutter.minSdkVersion', 'minSdk = 24')
        changed = True
        print('OK: minSdk = 24 записан в %s' % gradle)
    # Groovy DSL: minSdkVersion flutter.minSdkVersion
    elif re.search(r'minSdkVersion\s+flutter\.minSdkVersion', text):
        text = re.sub(
            r'minSdkVersion\s+flutter\.minSdkVersion',
            'minSdkVersion 24',
            text,
        )
        changed = True
        print('OK: minSdk = 24 записан в %s' % gradle)
    elif re.search(r'minSdk\s*=?\s*24|minSdkVersion\s+24', text):
        print('minSdk уже 24')
    else:
        print('WARN: строка minSdk не найдена — проверьте вручную')

    # Явно фиксируем числа для приложений с числовым compileSdk/targetSdk.
    text = re.sub(
        r'compileSdk\s*=\s*[^\n]+',
        'compileSdk = %d' % TARGET_COMPILE_SDK,
        text,
    )
    text = re.sub(
        r'targetSdk\s*=\s*[^\n]+',
        'targetSdk = %d' % TARGET_COMPILE_SDK,
        text,
    )

    # Поддерживаем также числовые значения Gradle Groovy.
    text, count = bump_compile_sdk(text)
    if count:
        changed = True
        print('OK: compileSdk -> %d в %s (x%d)'
              % (TARGET_COMPILE_SDK, gradle, count))

    if changed:
        gradle.write_text(text, encoding='utf-8')


def patch_manifest(app_dir: pathlib.Path) -> None:
    """Добавляет разрешение RECORD_AUDIO в AndroidManifest.xml."""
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
    project_dir = pathlib.Path.cwd()
    app_dir = project_dir / 'android' / 'app'
    if not app_dir.exists():
        print('ERROR: каталог android/app не найден — сначала выполните '
              'flutter create . --platforms=android')
        return 1
    run_pub_get(project_dir)
    patch_pub_cache()
    patch_cargokit_gradle()
    patch_gradle(app_dir)
    patch_manifest(app_dir)
    print('Android-подготовка завершена')
    return 0


if __name__ == '__main__':
    sys.exit(main())

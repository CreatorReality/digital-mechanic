import os
import re
import sys

def main():
    # 1. Ищем файл Gradle (Groovy или Kotlin DSL)
    gradle_path = "android/app/build.gradle"
    if not os.path.exists(gradle_path):
        gradle_path = "android/app/build.gradle.kts"
        
    if not os.path.exists(gradle_path):
        print(f"Ошибка: Не найден build.gradle или build.gradle.kts в android/app/")
        sys.exit(1)
        
    print(f"Найден файл конфигурации Gradle: {gradle_path}")
    with open(gradle_path, "r") as f:
        content = f.read()

    # 2. Обновляем версии SDK (compileSdk, targetSdk, minSdk)
    if gradle_path.endswith(".kts"):
        # Для Kotlin DSL (.kts)
        content = re.sub(r'compileSdk\s*=\s*(?:\d+|flutter\.compileSdkVersion)', 'compileSdk = 35', content)
        content = re.sub(r'targetSdk\s*=\s*(?:\d+|flutter\.targetSdkVersion)', 'targetSdk = 35', content)
        content = re.sub(r'minSdk\s*=\s*(?:\d+|flutter\.minSdkVersion)', 'minSdk = 24', content)
    else:
        # Для Groovy (.gradle)
        content = re.sub(r'compileSdkVersion\s+(?:\d+|flutter\.compileSdkVersion)', 'compileSdkVersion 35', content)
        content = re.sub(r'targetSdkVersion\s+(?:\d+|flutter\.targetSdkVersion)', 'targetSdkVersion 35', content)
        content = re.sub(r'minSdkVersion\s+(?:\d+|flutter\.minSdkVersion)', 'minSdkVersion 24', content)

    with open(gradle_path, "w") as f:
        f.write(content)
    print("Версии SDK в Gradle обновлены (compileSdk=35, targetSdk=35, minSdk=24).")

    # 3. Добавляем разрешение на микрофон в AndroidManifest.xml
    manifest_path = "android/app/src/main/AndroidManifest.xml"
    if not os.path.exists(manifest_path):
        print(f"Ошибка: {manifest_path} не найден.")
        sys.exit(1)

    with open(manifest_path, "r") as f:
        manifest_content = f.read()

    if "android.permission.RECORD_AUDIO" not in manifest_content:
        print("Добавляем разрешение RECORD_AUDIO в AndroidManifest.xml")
        # Вставляем перед тегом <application>
        manifest_content = manifest_content.replace(
            '<application',
            '<uses-permission android:name="android.permission.RECORD_AUDIO" />\n    <application',
            1
        )
        with open(manifest_path, "w") as f:
            f.write(manifest_content)
    else:
        print("Разрешение RECORD_AUDIO уже присутствует.")

if __name__ == "__main__":
    main()

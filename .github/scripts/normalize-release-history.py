#!/usr/bin/env python3
"""Normalize every published Lunora GitHub release title and description. Keep assets untouched."""
import json
import os
import urllib.request

REPOSITORY = "IbisClamoris/Lunora"
TOKEN = os.environ["GH_TOKEN"]
API = f"https://api.github.com/repos/{REPOSITORY}"
HEADERS = {"Authorization": f"Bearer {TOKEN}", "Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28"}

NOTES = {
"v1.0.0": ("The first public release of Lunora, bringing everyday planning, notes, collections, and personal interests together.", ["Introduced the dashboard, calendar, diary, books, finance, movies and TV, recipes, shopping lists, wishlist, study planner, planner, and knowledge base.", "Added theme customization for the application interface."], "Первый публичный релиз Lunora, объединяющий повседневное планирование, заметки, коллекции и личные интересы.", ["Добавлены главная панель, календарь, дневник, книги, финансы, фильмы и сериалы, рецепты, списки покупок, желания, учебный план, планер и база знаний.", "Добавлена настройка тем оформления интерфейса."]),
"v1.0.1": ("Improved database migration reliability and fixed a database issue that could prevent application sections from loading.", ["Fixed a migration issue involving the missing shopping-lists table.", "Improved database structure validation and added checks before migrations.", "Improved compatibility with existing user databases and added a regression test."], "Повышена надёжность миграций базы данных и исправлена ошибка, из-за которой могли не загружаться разделы приложения.", ["Исправлена ошибка миграции, связанная с отсутствующей таблицей списков покупок.", "Улучшена проверка структуры базы данных и добавлены проверки перед миграциями.", "Улучшена совместимость с существующими базами данных и добавлен регрессионный тест."]),
"v1.0.2": ("Improved the update workflow and refreshed the Windows installer with additional safeguards for personal data.", ["Added update checks and update installation from application settings.", "Added SHA-256 installer verification and an automatic database backup before updates.", "Refreshed the branded Windows installer and preserved the existing installation directory during updates."], "Улучшен процесс обновления и обновлён установщик Windows; добавлены дополнительные меры защиты пользовательских данных.", ["Добавлены проверка обновлений и запуск установки из настроек приложения.", "Добавлены проверка установщика по SHA-256 и автоматическое резервное копирование базы данных перед обновлением.", "Обновлён фирменный установщик Windows; при обновлении сохраняется существующая папка приложения."]),
"v1.0.3": ("Introduced theme-specific application icons for all six Lunora themes.", ["Added Botanical, Lavender, Rose Garden, Vintage Library, Midnight, and Moonlight icon sets.", "Added light and dark icon variants for each theme.", "Updated icon integration and added SHA-256 checksum generation for the installer."], "Добавлены тематические иконки приложения для всех шести тем Lunora.", ["Добавлены наборы Botanical, Lavender, Rose Garden, Vintage Library, Midnight и Moonlight.", "Для каждой темы предусмотрены светлый и тёмный варианты иконок.", "Обновлена интеграция иконок и добавлена генерация SHA-256 для установщика."]),
"v1.0.4": ("Completed the English interface localization and corrected remaining translation inconsistencies.", ["Translated remaining labels and interface elements in the main sections.", "Fixed Russian text appearing while English was selected.", "Improved localization of dynamic text and verified the application build and automated tests."], "Завершена английская локализация интерфейса и исправлены оставшиеся несоответствия переводов.", ["Переведены оставшиеся подписи и элементы основных разделов.", "Исправлено отображение русского текста при выбранном английском языке.", "Улучшена локализация динамического текста; проверены сборка приложения и автоматические тесты."]),
"v1.0.5": ("Introduced a redesigned branded Windows installer.", ["Added a Windows installer interface matching Lunora's visual style.", "Added installation-directory selection and an option to create a desktop shortcut.", "Added detection of an existing installation and improved the installer build and release process."], "Представлен переработанный фирменный установщик Windows.", ["Добавлен интерфейс установщика в визуальном стиле Lunora.", "Добавлены выбор папки установки и возможность создать ярлык на рабочем столе.", "Добавлено обнаружение установленной версии; улучшены сборка установщика и публикация релизов."]),
"v1.0.6": ("Improved automatic update checks and added safeguards for safer application updates.", ["Added startup update checks with an option to enable or disable them.", "Added release-notes preview and download progress.", "Added SHA-256 verification and automatic database backup before updates."], "Улучшена система автоматических обновлений и добавлены дополнительные меры защиты данных.", ["Добавлена проверка обновлений при запуске с возможностью отключить её в настройках.", "Добавлены предварительный просмотр описания релиза и отображение прогресса загрузки.", "Добавлены проверка SHA-256 и автоматическое резервное копирование базы данных перед обновлением."]),
"v1.0.7": ("Added more ways to personalize the dashboard, quick actions, and reminder timing.", ["Added dashboard widget rearrangement, column movement, and automatic layout saving.", "Added quick-action selection, enable/disable controls, ordering, and display-count settings.", "Added reminder lead-time options of 5, 15, 30, or 60 minutes; the default remains 15 minutes."], "Добавлены новые настройки главной страницы, быстрых действий и времени напоминаний.", ["Добавлены перемещение виджетов и карточек главной страницы, перенос между колонками и автоматическое сохранение расположения.", "Добавлены выбор быстрых действий, их включение и отключение, изменение порядка и настройка количества.", "Добавлен выбор времени напоминания: 5, 15, 30 или 60 минут; значение по умолчанию — 15 минут."]),
"android-v1.0.8": ("The first Android ARM64 release baseline for Lunora.", ["Published the Android ARM64 application package (APK)."], "Первая базовая версия Lunora для Android ARM64.", ["Опубликован установочный пакет приложения (APK) для Android ARM64."]),
"android-v1.0.9": ("Added Android backup import and export.", ["Added the ability to import and export application backups on Android."], "Добавлены импорт и экспорт резервных копий на Android.", ["Добавлена возможность импортировать и экспортировать резервные копии приложения на Android."]),
"android-v1.0.10": ("Fixed SHA-256 checksum parsing in the Android in-app updater.", ["Fixed reading and validation of the SHA-256 checksum during in-app Android updates."], "Исправлено чтение контрольной суммы SHA-256 в системе обновления Android-приложения.", ["Исправлено чтение и проверка контрольной суммы SHA-256 при обновлении Lunora из приложения на Android."]),
"android-v1.0.11": ("Added local backup management to Android Settings.", ["Added a settings entry for managing locally stored application backups."], "Добавлено управление локальными резервными копиями в настройках Android.", ["Добавлен пункт настроек для управления резервными копиями, сохранёнными локально на устройстве."]),
}

def api(url, data=None, method=None):
    req = urllib.request.Request(url, data=data, method=method, headers={**HEADERS, **({"Content-Type": "application/json"} if data else {})})
    with urllib.request.urlopen(req, timeout=30) as response:
        return json.load(response)

def bullets(items):
    return "\n".join("- " + item for item in items)

def main():
    releases = api(f"{API}/releases?per_page=100")
    changed = []
    for release in releases:
        tag = release["tag_name"]
        if tag not in NOTES:
            print(f"SKIP {tag}: no reviewed notes")
            continue
        en, en_items, ru, ru_items = NOTES[tag]
        assets = [a["name"] for a in release.get("assets", [])]
        platform = "Android ARM64" if tag.startswith("android-") else "Windows x64"
        installer = next((a for a in assets if a.lower().endswith((".apk", ".exe"))), None)
        checksum = next((a for a in assets if a.lower().endswith(".sha256")), None)
        en_lines = ["## English", "", en, "", "### What's included", "", bullets(en_items), "", "### Platform and files", "", "- **Platform:** " + platform]
        ru_lines = ["## Русский", "", ru, "", "### Что входит в релиз", "", bullets(ru_items), "", "### Платформа и файлы", "", "- **Платформа:** " + platform]
        if installer:
            en_lines.append("- **Installer:** " + installer)
            ru_lines.append("- **Установочный файл:** " + installer)
        if checksum:
            en_lines.append("- **Checksum:** " + checksum + " (SHA-256)")
            ru_lines.append("- **Контрольная сумма:** " + checksum + " (SHA-256)")
        en_lines += ["", "### Installation", ""]
        ru_lines += ["", "### Установка", ""]
        if installer and installer.lower().endswith(".apk"):
            en_lines.append("Download " + installer + " from the Assets section, open it on your Android device, and confirm installation.")
            ru_lines.append("Скачайте " + installer + " из раздела Assets, откройте файл на устройстве Android и подтвердите установку.")
        elif installer:
            en_lines.append("Download " + installer + " from the Assets section and run it. If Lunora is already installed, run the installer to update the existing installation.")
            ru_lines.append("Скачайте " + installer + " из раздела Assets и запустите его. Если Lunora уже установлена, используйте установщик для обновления существующей версии.")
        else:
            en_lines.append("No installer file is attached to this release.")
            ru_lines.append("В этом релизе установочный файл не приложен.")
        if tag != "v1.0.0":
            if tag == "android-v1.0.8":
                previous = "v1.0.7"
            elif tag.startswith("android-"):
                previous = "android-v1.0." + str(int(tag.rsplit(".", 1)[1]) - 1)
            else:
                previous = "v1.0." + str(int(tag.rsplit(".", 1)[1]) - 1)
            compare = f"https://github.com/{REPOSITORY}/compare/{previous}...{tag}"
            en_lines += ["", "**Full changelog:** [Compare changes](" + compare + ")"]
            ru_lines += ["", "**Полный список изменений:** [Сравнить версии](" + compare + ")"]
        body = "\n".join(en_lines + ["", "---", ""] + ru_lines)
        version = tag.removeprefix("android-").removeprefix("v")
        name = f"Lunora {version} | {platform}"
        update_payload = {"name": name, "body": body}
        # Compatibility: the updater shipped in 1.0.11 only inspects the first
        # stable android-v release returned by GitHub. Mark all historical
        # Android-only releases as prereleases so 1.0.12 is the sole stable
        # android-v candidate. Their pages and assets remain downloadable.
        if tag in {"android-v1.0.8", "android-v1.0.9", "android-v1.0.10", "android-v1.0.11"}:
            update_payload["prerelease"] = True
        updated = api(f"{API}/releases/{release['id']}", json.dumps(update_payload).encode(), "PATCH")
        changed.append(tag)
        print(f"UPDATED {updated['tag_name']}: {updated['name']} (kept {len(assets)} assets)")
    print(f"Completed: {len(changed)} release descriptions standardized.")

if __name__ == "__main__":
    main()

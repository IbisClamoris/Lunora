# Lunora — каталог описаний GitHub Releases

Документ подготовлен по опубликованным GitHub Releases и доступному CHANGELOG.md. Он не меняет карточки релизов, теги, бинарные файлы или статусы публикации.

## Принципы оформления

- Каждый текст релиза должен содержать английскую и русскую версии.
- Стабильные версии остаются стабильными; тестовые сборки явно обозначаются как тестовые.
- В описаниях указываются только подтверждённые изменения и реальные файлы Assets.
- SHA-256 упоминается только там, где соответствующий checksum-файл действительно приложен.
- Полный список изменений ведёт на сравнение соответствующих тегов, если оба тега существуют.

## Подготовленные описания для актуальных стабильных релизов

### v1.0.24 — Windows + Android

**English**

Lunora v1.0.24 restores key Finance functionality and improves data exchange across the application. This release also brings more reliable navigation and import-preview behavior.

#### What's included
- Restored the Finance savings-goals screen and the Savings tab.
- Improved Excel import handling and preview controls across supported sections.
- Added mouse back/forward navigation support.
- Updated the Windows and Android release packages.

#### Platform and files
- Windows x64 installer: `Lunora-Setup-1.0.24.exe`
- Android ARM64 package: `Lunora-Android-arm64.apk`
- SHA-256 checksum files are provided for both packages.

#### Installation
Download the installer or APK from the Assets section. On Windows, run the installer to install or update Lunora. On Android, install the APK on a compatible ARM64 device.

**Full changelog:** [Compare v1.0.23...v1.0.24](https://github.com/IbisClamoris/Lunora/compare/v1.0.23...v1.0.24)

---

**Русский**

Lunora v1.0.24 восстанавливает важные функции финансового раздела и улучшает работу с импортом данных. Также в этой версии доработаны навигация и предварительный просмотр импортируемых таблиц.

#### Что нового
- Восстановлен экран целей накоплений и вкладка «Накопления» в финансовом разделе.
- Улучшена обработка Excel-импорта и элементы управления предварительным просмотром в поддерживаемых разделах.
- Добавлена поддержка навигации кнопками «Назад» и «Вперёд» мыши.
- Обновлены установочные пакеты для Windows и Android.

#### Платформы и файлы
- Установщик Windows x64: `Lunora-Setup-1.0.24.exe`
- Пакет Android ARM64: `Lunora-Android-arm64.apk`
- Для обоих пакетов приложены файлы контрольных сумм SHA-256.

#### Установка
Скачайте установщик или APK из раздела Assets. В Windows запустите установщик для новой установки или обновления Lunora. На Android установите APK на совместимое устройство ARM64.

**Полный список изменений:** [Сравнить v1.0.23...v1.0.24](https://github.com/IbisClamoris/Lunora/compare/v1.0.23...v1.0.24)

### v1.0.23 — Windows + Android

**English**

Lunora v1.0.23 delivers a broad cross-platform update focused on unified section interfaces, cloud backups, recurring budgets, and spreadsheet data exchange.

#### What's included
- Unified section headers, search, filters, toolbars, cards, editor fields, save actions, empty states, and confirmation dialogs across Windows and Android.
- Added Excel import previews and connected import/export workflows across supported sections.
- Added cloud backup provider flows for Google Drive and Dropbox, including connection, backup management, restore, and deletion.
- Added password-protected portable backup archives and safer restore handling.
- Added recurring monthly finance budgets.
- Improved Android sidebar visibility controls and release packaging.

#### Platform and files
- Windows x64 installer: `Lunora-Setup-1.0.23.exe`
- Android ARM64 package: `Lunora-Android-arm64.apk`
- SHA-256 checksum files are provided for both packages.

#### Installation
Download the appropriate package from Assets. Run the Windows installer to install or update Lunora, or install the APK on a compatible Android ARM64 device.

**Full changelog:** [Compare v1.0.22...v1.0.23](https://github.com/IbisClamoris/Lunora/compare/v1.0.22...v1.0.23)

---

**Русский**

Lunora v1.0.23 — крупное кроссплатформенное обновление, посвящённое единому интерфейсу разделов, облачным резервным копиям, регулярным бюджетам и обмену данными через Excel.

#### Что нового
- Унифицированы заголовки разделов, поиск, фильтры, панели инструментов, карточки, поля редакторов, кнопки сохранения, пустые состояния и диалоги подтверждения в Windows и Android.
- Добавлен предварительный просмотр Excel-импорта и подключены сценарии импорта и экспорта в поддерживаемых разделах.
- Добавлены сценарии облачного резервного копирования через Google Drive и Dropbox: подключение, управление копиями, восстановление и удаление.
- Добавлены переносимые архивы резервных копий с защитой паролем и более безопасное восстановление данных.
- Добавлены ежемесячно повторяющиеся бюджеты в финансовом разделе.
- Улучшены настройки видимости разделов боковой панели Android и процесс публикации сборок.

#### Платформы и файлы
- Установщик Windows x64: `Lunora-Setup-1.0.23.exe`
- Пакет Android ARM64: `Lunora-Android-arm64.apk`
- Для обоих пакетов приложены файлы контрольных сумм SHA-256.

#### Установка
Скачайте нужный пакет из раздела Assets. Запустите установщик Windows для установки или обновления Lunora либо установите APK на совместимое устройство Android ARM64.

**Полный список изменений:** [Сравнить v1.0.22...v1.0.23](https://github.com/IbisClamoris/Lunora/compare/v1.0.22...v1.0.23)

### v1.0.22 — Windows + Android

**English**

Lunora v1.0.22 introduces a unified interface system across the application's main sections on Windows and Android.

#### What's included
- Standardized section headers, action buttons, search fields, filters, and toolbars.
- Introduced shared visual components for cards, editor fields, save actions, empty states, and confirmation dialogs.
- Improved consistency of section layouts and touch targets on Android.
- Updated cross-platform release validation and installer publishing workflows.

#### Platform and files
- Windows x64 installer and Android ARM64 APK are available in Assets.
- SHA-256 checksum files accompany the packages.

**Full changelog:** [Compare v1.0.19...v1.0.22](https://github.com/IbisClamoris/Lunora/compare/v1.0.19...v1.0.22)

---

**Русский**

Lunora v1.0.22 представляет единую систему интерфейса для основных разделов приложения на Windows и Android.

#### Что нового
- Унифицированы заголовки разделов, кнопки действий, поля поиска, фильтры и панели инструментов.
- Созданы общие визуальные компоненты карточек, полей редакторов, кнопок сохранения, пустых состояний и диалогов подтверждения.
- Повышена согласованность расположения элементов и удобство сенсорного управления на Android.
- Обновлены процессы кроссплатформенной проверки и публикации установочных пакетов.

#### Платформы и файлы
- Установщик Windows x64 и APK для Android ARM64 доступны в разделе Assets.
- К пакетам приложены файлы контрольных сумм SHA-256.

**Полный список изменений:** [Сравнить v1.0.19...v1.0.22](https://github.com/IbisClamoris/Lunora/compare/v1.0.19...v1.0.22)

## Описания остальных релизов

Ниже приведён реестр всех остальных опубликованных записей. Релизы, у которых уже есть подробное двуязычное описание, следует оставить без изменений. Для коротких записей текст необходимо дополнить после сверки соответствующего сравнения версий, а не угадывать состав изменений.

| Тег | Тип | Действие |
|---|---|---|
| `v1.0.19` | Стабильный, Windows + Android | Подготовить отдельное описание на основе изменений после v1.0.18: развитие библиотеки знаний, вложения, экспорт Excel и кроссплатформенная проверка. |
| `v1.0.18` | Стабильный, Windows + Android | Уточнить изменения финансовых бюджетов и выбранной валюты; сравнить с предыдущей версией. |
| `v1.0.16` | Стабильный, Windows + Android | Уточнить исправления и изменения выбранной валюты в бюджетах. |
| `v1.0.15` | Стабильный, Windows + Android | Проверить точный changelog между тегами; не использовать шаблонное описание только о файлах. |
| `v1.0.14` | Стабильный, Windows + Android | Проверить точный changelog между тегами; не использовать шаблонное описание только о файлах. |
| `v1.0.13` | Стабильный, Windows + Android | Проверить точный changelog между тегами; не использовать шаблонное описание только о файлах. |
| `v1.0.12` | Стабильный, Windows + Android | Проверить точный changelog между тегами; не использовать шаблонное описание только о файлах. |
| `android-v1.0.12` | Android | Оформить отдельное описание Android-пакета и добавить подтверждённые изменения из сравнения android-v1.0.10...android-v1.0.12. |
| `android-v1.0.11` | Android prerelease | Уже содержит подробное двуязычное описание локального управления резервными копиями; сохранить. |
| `android-v1.0.10` | Android prerelease | Уже содержит подробное двуязычное описание исправления проверки SHA-256; сохранить. |
| `android-v1.0.9` | Android prerelease | Уже содержит подробное двуязычное описание импорта и экспорта резервных копий; сохранить. |
| `android-v1.0.8` | Android prerelease | Уже содержит описание первой базовой сборки Android ARM64; унифицировать оформление при необходимости. |
| `v1.0.7` | Стабильный, Windows x64 | Уже содержит подробное двуязычное описание; сохранить. |
| `v1.0.6` | Стабильный, Windows x64 | Уже содержит подробное двуязычное описание; сохранить. |
| `v1.0.5` | Стабильный, Windows x64 | Уже содержит подробное двуязычное описание; сохранить. |
| `v1.0.4` | Стабильный, Windows x64 | Уже содержит подробное двуязычное описание локализации; сохранить. |
| `v1.0.3` | Стабильный, Windows x64 | Уже содержит подробное двуязычное описание тематических иконок; сохранить. |
| `v1.0.2` | Стабильный, Windows x64 | Уже содержит подробное двуязычное описание обновлений и резервного копирования; сохранить. |
| `v1.0.1` | Стабильный, Windows x64 | Уже содержит подробное двуязычное описание исправлений миграции базы данных; сохранить. |
| `v1.0.0` | Первый стабильный релиз | Уже содержит подробное двуязычное описание; сохранить. |

## Тестовые сборки unified UI

Следующие записи являются тестовыми сборками интерфейса. Их описания должны оставаться явно тестовыми и не создавать впечатление стабильного выпуска. Для каждой сборки используется отдельный заголовок с её номером, но общий текст ниже допустим, поскольку назначение этих сборок одинаково и подтверждено их именами и текущими описаниями.

**English**

Lunora Unified UI Test Build `{BUILD}` is a validation build for checking the unified section interface across Windows and Android.

This build is intended for testing and feedback. It is not a stable release and is not recommended as a production update.

**Русский**

Lunora Unified UI Test Build `{BUILD}` — тестовая сборка для проверки единого интерфейса разделов на Windows и Android.

Сборка предназначена для тестирования и сбора обратной связи. Это не стабильный релиз, и её не следует использовать как обычное обновление для повседневной работы.

### Реестр тестовых тегов

- `test-unified-ui-322` (в API отмечен как стабильный, хотя название и описание указывают на тестовую сборку; статус prerelease отдельно проверить)
- `test-unified-ui-339`
- `test-unified-ui-338`
- `test-unified-ui-337`
- `test-unified-ui-336`
- `test-unified-ui-333`
- `test-unified-ui-332`
- `test-unified-ui-331`
- `test-unified-ui-326`
- `test-unified-ui-323`
- `test-unified-ui-320`
- `test-unified-ui-319`
- `test-unified-ui-318`
- `test-unified-ui-317`
- `test-unified-ui-316`
- `test-unified-ui-315`
- `test-unified-ui-314`
- `test-unified-ui-313`
- `test-unified-ui-312`
- `test-unified-ui-311`
- `test-unified-ui-310`
- `test-unified-ui-309`
- `test-unified-ui-308`
- `test-unified-ui-301`
- `test-unified-ui-300`
- `test-unified-ui-297`
- `test-unified-ui-296`
- `test-unified-ui-295`
- `test-unified-ui-294`

## Примечания по проверке

- В GitHub API найдено 54 опубликованные записи Releases.
- В текущем списке есть пропуски в последовательности версий; отсутствующие теги не создавались и не предполагаются.
- Тег `test-unified-ui-322` имеет `prerelease=false`, в отличие от остальных тестовых записей. Это отмечено для ручной проверки, но статус релиза здесь не меняется.
- Существующие подробные описания v1.0.0–v1.0.7 и Android prerelease v1.0.8–v1.0.11 не переписываются без необходимости.
- Этот документ является рабочим каталогом текстов и статусов проверки, а не автоматическим обновлением Release body.

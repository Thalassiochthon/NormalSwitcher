# NormalSwitcher • продолжение работы на другом компьютере

Срез публичного репозитория на 20 декабря 2026 года. SHA ниже обозначают исходный код до добавления документов. После клонирования ориентируйся на актуальную вершину рабочей ветки. [Правила Codex](AGENTS.md) · [План проверок](ROADMAP.md)

## Старт на Windows

Нужны Git, .NET SDK 8 и Windows. В PowerShell из папки для проектов выполни команды для нового клона. Если папка уже существует, сначала проверь её статус и адрес origin. Не клонируй внутрь неё.

```powershell
git clone --branch windows/macos-parity-audit https://github.com/Thalassiochthon/NormalSwitcher.git NormalSwitcher-Windows
cd NormalSwitcher-Windows
git status -sb
git log -3 --oneline
dotnet --list-sdks
dotnet build windows/src/RuSwitcher.Win/RuSwitcher.Win.csproj -c Release
dotnet test windows/tests/RuSwitcher.Win.Tests/RuSwitcher.Win.Tests.csproj -c Release
```

Открой папку NormalSwitcher-Windows как проект Codex. Для отдельной задачи создай ветку, например `git switch -c windows/fix-caret-focus`. Если уже клонировал весь проект и работаешь с чистым деревом, достаточно `git fetch origin`, `git switch windows/macos-parity-audit` и `git pull --ff-only` перед созданием новой ветки.

## Карта веток

| Назначение | Ветка и точка отсчёта | Что содержит |
|---|---|---|
| Разработка Windows | [windows/macos-parity-audit](https://github.com/Thalassiochthon/NormalSwitcher/tree/windows/macos-parity-audit) · 0067f66 | Исходники 0.2.7-beta.63, плашка в составных редакторах, история изображений, задачи, автозапуск. [PR №2](https://github.com/Thalassiochthon/NormalSwitcher/pull/2) открыт как черновик. |
| Разработка macOS | [macos/classic](https://github.com/Thalassiochthon/NormalSwitcher/tree/macos/classic) · bdf206e | От [v1.2.1f](https://github.com/Thalassiochthon/NormalSwitcher/tree/v1.2.1f), сборка 108. Плашка, темы, раздельные настройки задач и буфера, настройка силы исправления опечаток. |
| Канал Windows | windows-preview · 08520cb | windows/version.json и windows/version-beta.json. Публикация сведений о beta.63. |
| Канал macOS | personal · cbfe54d | version.json и version-beta.json. Раздача 1.2.1l приостановлена из-за исчезновения текста. Бета-канал возвращён на 1.2.1k. |
| Документация | main · 3e7487a | Начальная точка и [раннее описание задач](https://github.com/Thalassiochthon/NormalSwitcher/blob/main/docs/tasks/clipboard-to-task-mvp.md). |
| Архив | [archive/macos-caret-2026-12-20](https://github.com/Thalassiochthon/NormalSwitcher/tree/archive/macos-caret-2026-12-20) · 2570cfd | Локальный вариант плашки поверх 864ade4, тесты и отдельный эксперимент docs/archive/NormalSwitcher-autocorrect.1.patch для 3d1e119. Не накладывай его на актуальную версию. |

Ветки release/macos-1.2.1f и release/windows-beta-0.2.7-beta.63 сохранены как исходные снимки. Ветки каналов расходятся с исходниками. Наличие релиза на GitHub само по себе не переключает канал. Universal 0.2.3 — отдельная сборка. Тег её публичного релиза не содержит исходников этой сборки.

## Windows

[Руководство](https://github.com/Thalassiochthon/NormalSwitcher/blob/windows/macos-parity-audit/windows/README.md) · [Сравнение с 1.2.0r](https://github.com/Thalassiochthon/NormalSwitcher/blob/windows/macos-parity-audit/windows/MACOS-PARITY.md) · [Проверки](https://github.com/Thalassiochthon/NormalSwitcher/blob/windows/macos-parity-audit/windows/PAOLA-QA.md)

В windows/src/RuSwitcher.Win смотри Native/KeyboardHook.cs, Core/AutoConverter.cs, AccessibleText.cs, InputTarget.cs, LayoutSwitcher.cs и TextInjector.cs для ввода. За плашку и меню отвечают Tray/CaretBadge.cs и Tray/TrayIcon.cs. Хранилища — Core/ClipboardHistoryStore.cs и Core/QuickTaskStore.cs. Настройки — UI/SettingsForm.cs. Автозапуск — Core/AutoStart.cs.

В .github/workflows/windows-build.yml есть сборка для win-x64 и win-arm64 и проверка обновления на x64. Для установщика используется Inno Setup 6. Скрипт windows/tests/install-upgrade.ps1 требует подготовленной папки publish. NativeInputSmoke меняет буфер и фокус, запускай на отдельном тестовом рабочем столе. Для проверки на Windows открой PR с изменениями windows/** и проверь результаты windows-build. [Исходный прогон](https://github.com/Thalassiochthon/NormalSwitcher/actions/runs/45865861057).

## macOS

На Windows исходники Mac можно открыть рядом командой `git worktree add --detach ../NormalSwitcher-Mac origin/macos/classic`. Для разработки на самом Mac используй отдельный клон с `--branch macos/classic`. Для тестов нужны macOS, Swift 6 и Swift Testing.

```sh
swift build --package-path macos
swift test --package-path macos
```

В macos/Sources/RuSwitcher смотри KeyboardMonitor.swift, AutoSwitch.swift, TextConverter.swift и LayoutSwitcher.swift для ввода. Плашка — CaretIndicator.swift и CaretBadgeView.swift. Задачи и история — QuickTaskStore.swift и ClipboardHistoryStore.swift. Настройки — SettingsNavigationController.swift и SettingsWindowController.swift. [Выпуск беты](https://github.com/Thalassiochthon/NormalSwitcher/blob/macos/classic/release/BETA.md). Текущий macos-checks.yml привязан к personal. На macos/classic проверяй тесты вручную до настройки CI.

## Сверка 20 декабря 2026

- Windows. В истории 0067f66 найдены все 14 и 19 результирующих версий файлов двух локальных патчей. Повторно применять эти патчи не нужно. [windows-build №62](https://github.com/Thalassiochthon/NormalSwitcher/actions/runs/45865861057) завершился успешно. Свежий прогон на машине разработчика и ручная проверка ещё нужны.
- macOS. В чистой копии bdf206e прошли 85 тестов в 12 наборах, в архивном варианте — 5 тестов. При ошибке импорта Testing в Command Line Tools выбери полный Xcode для одного запуска, например `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift test --package-path macos`.
- Плашка и автоисправление. Промежуточный патч в архиве применим к 3d1e119. Более поздний объединённый вариант соответствует 0cdfaed и уже входит в 1.2.1f. Старые патчи фокуса и запоминания исправлений также присутствуют в истории 1.2.1f.

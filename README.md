# Host Guard

[**Скачать / Download Host Guard v1.0.3 (ZIP)**](https://github.com/Civ5NetMods/Host-Guard/releases/download/v1.0.3/HostGuard.zip)

Закройте игру, установите [Net Mod Loader](https://github.com/Civ5NetMods/Net-Mod-Loader/releases/download/v0.9.7/NetModLoaderSetup.exe). Если Host Guard уже установлен через мастерскую Steam, второй экземпляр не нужен. Для ручной установки распакуйте `HostGuard.zip` и поместите папку с `C5ML.module` в MODS под именем `Host Guard (v 1)`.

Close the game and install [Net Mod Loader v0.9.7](https://github.com/Civ5NetMods/Net-Mod-Loader/releases/download/v0.9.7/NetModLoaderSetup.exe). Skip manual installation if Steam Workshop already installed Host Guard. Otherwise, extract `HostGuard.zip` and place the folder containing `C5ML.module` in MODS as `Host Guard (v 1)`.

```text
Documents\My Games\Sid Meier's Civilization 5\MODS\Host Guard (v 1)\C5ML.module
```

A host-side lobby module for Civilization V multiplayer on Windows with Brave New World. Requires [Net Mod Loader](https://github.com/Civ5NetMods/Net-Mod-Loader). Guests can use the regular game.

**Add by SteamID.** In the lobby, open **Ban list → + Add**. Enter a SteamID64 or a Steam profile link, or use **Paste** or Ctrl+V. **Find** looks up the profile on Steam Community. Verify the name and ID before clicking **Ban**. The player does not need to be in the lobby.

**Host controls and privacy.** Host Guard records player names locally by SteamID. Opening a profile requests public aliases from Steam Community. The author's SteamID is exempt from Host Guard bans, including manually entered bans. The standard game kick remains available.

Для Host Guard v1.0.3 нужен Net Mod Loader v0.9.5 или новее. Сначала обновите загрузчик.

Host Guard v1.0.3 позволяет хосту блокировать повторные подключения по SteamID, просматривать недавних игроков и открывать их профили через оверлей Steam. Чёрный список вмещает 1024 записи.

**Ограничение.** Автор мода исключён из блокировок Host Guard. Это исключение распространяется и на записи, добавленные вручную. История ников хранится локально. При открытии карточки мод может запрашивать публичные ники у Steam Community.

[Установка, блокировки и история ников](docs/INSTALL.ru.md)

## Лицензия / License

[Лицензия Civ5NetMods](LICENSE) разрешает некоммерческое использование, доработку и бесплатное распространение, включая неизменённые копии. При перепубликации укажите автора и ссылку на оригинал. Для изменённой версии добавьте пометку «Неофициальная версия» и кратко опишите изменения. Для коммерческого использования нужно отдельное письменное разрешение правообладателя.

The [Civ5NetMods license](LICENSE) permits noncommercial use, modification and free redistribution, including unchanged copies. Credit the original author and link to the project. Label modified versions as unofficial and summarize your changes. Commercial use requires separate written permission from the rights holder.

**Пример для страницы загрузки / Example credit**

> [Host Guard](https://github.com/Civ5NetMods/Host-Guard) — spirit-of-wars (Civ5NetMods) · [Лицензия / License](https://github.com/Civ5NetMods/Host-Guard/blob/main/LICENSE)

## Сборка для разработчиков

Используйте Windows PowerShell 5.1, .NET Framework 4.8, Node.js 24 и LLVM с поддержкой x86 под Windows. В каталоге LLVM должны быть `clang.exe`, `llvm-dlltool.exe` и `ld.lld.exe`. Добавьте его в PATH или задайте переменную среды `CIV5_LLVM`. Для тестов укажите в переменной `$Game` полный путь к вашей копии Civilization V с Brave New World. Игра для тестов не запускается.

Разместите оба проекта в соседних папках. Если загрузчик уже собран под вашей учётной записью Windows, начните со сборки мода. Для подписи модуля и проверки каталога нужен тот же локальный ключ Windows CNG, что и при сборке загрузчика.

~~~powershell
git clone https://github.com/Civ5NetMods/Net-Mod-Loader.git
git clone https://github.com/Civ5NetMods/Host-Guard.git
.\Net-Mod-Loader\installer\build.ps1 -Game $Game -Test
Set-Location Host-Guard
.\src\Build.ps1
$ps32 = "$env:WINDIR\SysWOW64\WindowsPowerShell\v1.0\powershell.exe"
foreach ($test in 'Test','VerifyCatalog','TestStorage') {
    & $ps32 -NoProfile -File ".\tests\$test.ps1" -Game $Game
    if ($LASTEXITCODE) { throw $test }
}
.\tests\TestResident.ps1 -Game $Game -Loader ..\Net-Mod-Loader
.\src\Release.ps1
.\tests\TestVersioning.ps1
~~~

## Подпись выпуска

Для выпуска соберите загрузчик с параметром **-Release**. В Host Guard выполните следующие команды под учётной записью с ключами **Civ5NetMods-Modules** и **Civ5NetMods-Updates**. Для первого выпуска сначала подготовьте каталог Net Mod Loader. Путь к 32-битному PowerShell задан выше.

Сборка с `-Release` использует сетевой обработчик Net Mod Loader и поддерживает выгрузку DLL. Для локальной проверки такого пакета с тестовой подписью используйте `.\src\Build.ps1 -Managed`. Сначала обновите загрузчик до сборки с поддержкой управляемых DLL.

~~~powershell
.\src\Build.ps1 -Release
& $ps32 -NoProfile -File .\tests\VerifyCatalog.ps1 -Game $Game -Release
if ($LASTEXITCODE) { throw 'VerifyCatalog' }
.\src\Release.ps1 -Release -Stage
~~~

В `src/HostGuard.modinfo` хранятся три номера.

| Поле | Назначение | При выпуске |
|---|---|---|
| `Mod version="1"` | Версия пакета Civ V и мастерской | Всегда оставлять 1, папка в ZIP и MODS — `Host Guard (v 1)` |
| `ModuleVersion` | Целый номер в подписанном `C5ML.module` и поле `version` в каталоге | Увеличить |
| `ReleaseVersion` | Версия для игроков, тега GitHub и поля `releaseVersion` в каталоге | Увеличить |

Перед первым выпуском с `ModuleVersion` больше 1 выпустите Net Mod Loader с поддержкой раздельных версий. При одновременном обновлении игроку со старой сборкой сначала нужно обновить загрузчик.

Текст для кнопки «О моде» хранится в `src/About.json` на русском и английском языках. Кратко опишите назначение мода. Список изменений публикуйте отдельно в GitHub Releases.

С параметром `-Stage` команда готовит `releases\official\HostGuard\v1.0.3\HostGuard.zip` и автоматически обновляет `versions.json` в корне соседнего проекта Net Mod Loader. Сначала опубликуйте этот ZIP в выпуске Host Guard с тегом `v1.0.3`, затем обновите `versions.json` в ветке `main` загрузчика. Скрипт ничего не отправляет на GitHub.

Для проверки упаковки можно выполнить `Release.ps1 -Release` без параметра `-Stage`. В этом случае создаётся только `releases\official\Host Guard.zip`, каталог остаётся без изменений. Если оба проекта также собраны в тестовом режиме, запустите VerifyCatalog.ps1 с **-CrossCheck** и затем с **-CrossCheck -Release**. Каждый чужой пакет должен быть отклонён.

## Структура

- **src** содержит интерфейс, метаданные мода, сборку, упаковку и исходники DLL в **src\native**.
- **tests** содержит проверки фильтра, совместимости с загрузчиком, профилей и локальной истории. Тесты DX9, DX11 и Touch используют имитацию лобби.
- **out\package\Host Guard** содержит собранный мод. Архив **releases\Host Guard.zip** и его контрольная сумма создаются после упаковки.

Версия берётся из **src\HostGuard.modinfo**. При выпуске сохраняйте имя папки и идентификатор мода.

# Host Guard

A host-side lobby module for Civilization V multiplayer on Windows with Brave New World. Requires [Civ5 Mod Loader](https://github.com/Civ5NetMods/Civ5-Mod-Loader). Guests can use the regular game.

**Host controls and privacy.** Host Guard records player names locally by SteamID. Opening a profile requests public aliases from Steam Community. The author's SteamID is exempt from Host Guard bans, including manually entered bans. The standard game kick remains available.

Host Guard v1 позволяет хосту блокировать повторные подключения по SteamID, просматривать недавних игроков и открывать их профили через оверлей Steam. Чёрный список вмещает 1024 записи.

**Ограничение.** Автор мода исключён из блокировок Host Guard. Это исключение распространяется и на записи, добавленные вручную. История ников хранится локально. При открытии карточки мод может запрашивать публичные ники у Steam Community.

[Установка, блокировки и история ников](docs/INSTALL.ru.md)

## Сборка

Используйте Windows PowerShell 5.1, .NET Framework 4.8, Node.js 24 и LLVM с поддержкой x86 под Windows. В каталоге LLVM должны быть `clang.exe`, `llvm-dlltool.exe` и `ld.lld.exe`. Добавьте его в PATH или задайте переменную среды `CIV5_LLVM`. Для тестов укажите в переменной `$Game` полный путь к вашей копии Civilization V с Brave New World. Игра для тестов не запускается.

Разместите оба проекта в соседних папках. Если загрузчик уже собран под вашей учётной записью Windows, начните со сборки мода. Для подписи модуля и проверки каталога нужен тот же локальный ключ Windows CNG, что и при сборке загрузчика.

~~~powershell
git clone https://github.com/Civ5NetMods/Civ5-Mod-Loader.git
git clone https://github.com/Civ5NetMods/Host-Guard.git
.\Civ5-Mod-Loader\installer\build.ps1 -Game $Game -Test
Set-Location Host-Guard
.\src\Build.ps1
$ps32 = "$env:WINDIR\SysWOW64\WindowsPowerShell\v1.0\powershell.exe"
foreach ($test in 'Test','VerifyCatalog','TestStorage') {
    & $ps32 -NoProfile -File ".\tests\$test.ps1" -Game $Game
    if ($LASTEXITCODE) { throw $test }
}
.\src\Release.ps1
~~~

## Структура

- **src** содержит интерфейс, метаданные мода, сборку, упаковку и исходники DLL в **src\native**.
- **tests** содержит проверки фильтра, совместимости с загрузчиком, профилей и локальной истории. Тесты DX9, DX11 и Touch используют имитацию лобби.
- **out\package\Host Guard** содержит собранный мод. Архив **releases\Host Guard.zip** и его контрольная сумма создаются после упаковки.

Версия берётся из **src\HostGuard.modinfo**. При выпуске сохраняйте имя папки и идентификатор мода.

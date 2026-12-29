# Host Guard

## Русский

Host Guard помогает хосту управлять интернет-лобби Civilization V и банить нежелательных игроков по SteamID. **Мод нужен только хосту.** Остальным игрокам ничего устанавливать не нужно.

Для работы нужны Windows, дополнение Brave New World и [Net Mod Loader](https://github.com/Civ5NetMods/Net-Mod-Loader).

### Установка

#### Через мастерскую Steam

**Эта инструкция подходит только в том случае, если Net Mod Loader ещё не установлен.**

1. В мастерской Steam сначала подпишитесь на [Net Mod Loader](https://steamcommunity.com/sharedfiles/filedetails/?id=3858250019). Загрузчик позволяет использовать моды в сетевой игре.
2. Затем подпишитесь на [Host Guard](https://steamcommunity.com/sharedfiles/filedetails/?id=3858250185).
3. Запустите Civilization V и откройте **«Модификации»** в главном меню.
4. Дождитесь, пока игра скачает и установит оба мода, затем закройте игру.
5. Откройте папку `Net Mod Loader (v 1)` в «Документах». Обычно она находится по пути `C:\Users\<имя пользователя>\Documents\My Games\Sid Meier's Civilization 5\MODS\Net Mod Loader (v 1)`.
6. Запустите `NetModLoaderSetup.exe` из этой папки. Установщик обычно находит игру автоматически. При необходимости укажите папку с игрой вручную. Нажмите **«Установить»**, затем **«Завершить»**.
7. Снова запустите игру. В главном меню появится пункт **«Сетевые модификации»**, а в созданном вами интернет-лобби — кнопка **«Чёрный список»**.

После установки загрузчика и повторного запуска игры оба мода исчезнут из раздела **«Модификации»**. Это нормально. Управлять ими теперь можно в разделе **«Сетевые модификации»**.

#### Через GitHub (при помощи Net Mod Loader)

1. Если загрузчик ещё не установлен, закройте игру, скачайте и запустите [NetModLoaderSetup.exe](https://github.com/Civ5NetMods/Net-Mod-Loader/releases/latest/download/NetModLoaderSetup.exe). Нажмите **«Установить»**, затем **«Завершить»**.
2. Запустите игру и откройте **«Сетевые модификации»** в главном меню.
3. В строке **Host Guard** нажмите **«Установить»**. После загрузки нажмите **«Активировать моды»** или перезапустите игру.

**Ручная установка.** Если Net Mod Loader уже установлен, вместо шагов 2 и 3 закройте игру и распакуйте [HostGuard.zip](https://github.com/Civ5NetMods/Host-Guard/releases/latest/download/HostGuard.zip) в `Документы\My Games\Sid Meier's Civilization 5\MODS`. Файл `C5ML.module` должен лежать в папке `MODS\Host Guard (v 1)`. Если мод уже установлен через мастерскую Steam, вторая копия не нужна.

### Важно

Без Net Mod Loader мод Host Guard работать не будет.

### Возможности

- Блокировка игроков из лобби и списка недавних игроков.
- В «Недавних игроках» остаются гости всех ваших лобби и партий с момента запуска игры. Повторный вход обновляет ник. После закрытия игры очищается только список недавних игроков. Баны и метки «Ливер» сохраняются.
- В партии нажмите на красный знак запрета со светлой полосой рядом с игроком в таблице счёта и подтвердите бан. Игрок продолжит партию. Блокировка действует со следующего лобби до разбана.
- При первом отключении гостя за партию можно пометить его как ливера. Отключение может быть вызвано обрывом связи. Метка ставится вручную и не блокирует игрока.
- Когда отмеченный игрок заходит в лобби, Host Guard сообщает об этом в общем чате. Уведомления можно отключить в настройках. Чтобы убрать игрока из списка ливеров, откройте вкладку «Ливеры» и нажмите «Снять метку».
- Добавление в чёрный список по SteamID64 или ссылке на профиль Steam, даже если игрока нет в лобби.
- Чёрный список на 1 024 игрока с возможностью снять блокировку. На автора мода блокировка не распространяется.
- Просмотр истории ников и открытие профилей в оверлее Steam.

[Руководство для хоста](docs/GUIDE.ru.md)

## English

Host Guard helps hosts manage online lobbies in Civilization V and ban unwanted players by SteamID. **Only the host needs the mod.** Other players don’t need to install anything.

Requires Windows, the Brave New World expansion and [Net Mod Loader](https://github.com/Civ5NetMods/Net-Mod-Loader).

### Installation

#### Steam Workshop

**These instructions apply only if Net Mod Loader isn’t already installed.**

1. First, subscribe to [Net Mod Loader](https://steamcommunity.com/sharedfiles/filedetails/?id=3858250019) on Steam Workshop. The loader lets you use mods in multiplayer games.
2. Then subscribe to [Host Guard](https://steamcommunity.com/sharedfiles/filedetails/?id=3858250185).
3. Start Civilization V and open **Mods** from the main menu.
4. Wait for the game to download and install both mods, then close the game.
5. Open the `Net Mod Loader (v 1)` folder under Documents. The usual path is `C:\Users\<username>\Documents\My Games\Sid Meier's Civilization 5\MODS\Net Mod Loader (v 1)`.
6. Run `NetModLoaderSetup.exe` from that folder. The installer usually finds the game automatically. If necessary, select the game folder manually. Click **Install**, then **Finish**.
7. Start the game again. You’ll see **Multiplayer Mods** in the main menu and a **Ban list** button in any online lobby you host.

Once you install the loader and restart the game, both mods will disappear from **Mods**. This is normal. You can now manage them under **Multiplayer Mods**.

#### GitHub (using Net Mod Loader)

1. If the loader isn’t installed yet, close the game, download and run [NetModLoaderSetup.exe](https://github.com/Civ5NetMods/Net-Mod-Loader/releases/latest/download/NetModLoaderSetup.exe). Click **Install**, then **Finish**.
2. Start the game and open **Multiplayer Mods** from the main menu.
3. Click **Install** next to **Host Guard**. Once the download finishes, click **Activate mods** or restart the game.

**Manual installation.** With Net Mod Loader installed, you can skip steps 2 and 3. Close the game and extract [HostGuard.zip](https://github.com/Civ5NetMods/Host-Guard/releases/latest/download/HostGuard.zip) into `Documents\My Games\Sid Meier's Civilization 5\MODS`. The `C5ML.module` file should be in `MODS\Host Guard (v 1)`. If Steam Workshop already installed the mod, you don’t need a second copy.

### Important

Host Guard requires Net Mod Loader to work.

### Features

- Ban players from the lobby or the recent players list.
- Recent players includes guests from all your lobbies and games since launch. Rejoining updates their name. Closing Civilization V clears only the recent players list. Bans and leaver marks persist.
- Click the red no-entry sign beside a guest in the scoreboard and confirm to ban them from future lobbies. They can finish the current game. The ban stays in effect until lifted.
- When the first guest disconnects, you can mark them as a leaver. A disconnect can also be a network failure. The label is manual and does not ban the player.
- When a marked player joins your lobby, Host Guard posts a warning in the lobby chat. You can turn these warnings off in settings. To remove a player from the list, open the Leavers tab and select Unmark.
- Add players to the ban list by SteamID64 or Steam profile link, even when they’re outside the lobby.
- Manage up to 1,024 bans and unban players at any time. The mod author is exempt from bans.
- View nickname history and open profiles in the Steam overlay.

[Host guide](docs/GUIDE.en.md)

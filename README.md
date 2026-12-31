# Host Guard

## Русский

Позволяет банить нежелательных игроков по SteamID. Забаненые игроки больше никогда не смогут зайти в лобби, где вы - хост (до разбана). **Мод нужен только хосту.** Остальным игрокам ничего устанавливать не нужно.

Для работы нужны Windows, дополнение Brave New World и [Net Mod Loader](https://github.com/Civ5NetMods/Net-Mod-Loader).

### Возможности

- **В лобби.** Нажмите «Забанить» рядом с ником и подтвердите бан. Мод сразу кикнет игрока.
- **В партии.** Нажмите на знак запрета рядом с ником в таблице счёта справа и подтвердите бан. Игрок останется в партии. Если он выйдет или вы его исключите, Host Guard заблокирует повторный вход в эту партию и вход в ваши следующие лобби до разбана.
- **Чёрный список.** Нажмите «+ Добавить» для бана по SteamID64 или ссылке на профиль Steam. Для снятия бана нажмите «Разбанить». Лимит — 1 024 игрока. Автора мода можно кикнуть, но нельзя забанить.
- **Недавние игроки.** Все, кто заходил в ваши лобби и партии с момента запуска игры. Можно забанить и тех, кто уже вышел.
- **Ливеры.** Когда из партии выходит первый гость, мод предлагает пометить его как ливера. Решать вам — у игрока могла пропасть связь. Метка не блокирует вход. Когда этот игрок заходит в лобби, все видят предупреждение в чате, даже если он сменил ник. Чтобы убрать игрока из списка, нажмите «Снять метку».
- **Проверка DLC.** Мод сравнивает DLC гостей с вашими и сообщает в общем чате, у кого неполный набор.
- **История ников.** Кнопка «i» показывает прошлые ники игрока. Нажатие на SteamID открывает профиль в оверлее Steam.

После закрытия игры список недавних игроков очищается. Баны и метки «Ливер» сохраняются до ручного снятия.

### Настройки

В лобби откройте «Чёрный список» и нажмите на шестерёнку слева вверху. Можно отдельно отключить предложение пометить ливера, кнопки бана в партии, проверку DLC и сообщения о входе ливеров.

### Установка

Если Net Mod Loader уже установлен, запустите Civilization V. В главном меню игры выберите «Сетевые модификации». Обновите список, нажмите «Установить» рядом с Host Guard и выберите «Активировать моды».

#### Через мастерскую Steam

**Эта инструкция подходит только в том случае, если Net Mod Loader ещё не установлен.**

1. В мастерской Steam сначала подпишитесь на [Net Mod Loader](https://steamcommunity.com/sharedfiles/filedetails/?id=3858250019).
2. Затем подпишитесь на [Host Guard](https://steamcommunity.com/sharedfiles/filedetails/?id=3858250185).
3. Запустите Civilization V и откройте **«Модификации»** в главном меню.
4. Дождитесь, пока игра скачает и установит оба мода, затем закройте игру.
5. Откройте папку `Net Mod Loader (v 1)` в «Документах». Обычно она находится по пути `C:\Users\<имя пользователя>\Documents\My Games\Sid Meier's Civilization 5\MODS\Net Mod Loader (v 1)`.
6. Запустите `NetModLoaderSetup.exe` из этой папки. Установщик обычно находит игру автоматически. При необходимости укажите папку с игрой вручную. Нажмите **«Установить»**, затем **«Завершить»**.
7. Снова запустите игру. В главном меню появится пункт **«Сетевые модификации»**, а в созданном вами интернет-лобби — кнопка **«Чёрный список»**.

После установки Net Mod Loader и повторного запуска игры оба мода исчезнут из раздела **«Модификации»**. Это нормально. Управлять ими теперь можно в разделе **«Сетевые модификации»**.

#### Через GitHub

Если Net Mod Loader ещё не установлен, закройте игру, скачайте и запустите [NetModLoaderSetup.exe](https://github.com/Civ5NetMods/Net-Mod-Loader/releases/latest/download/NetModLoaderSetup.exe). Нажмите **«Установить»**, затем **«Завершить»**. Установите Host Guard через меню игры по инструкции в начале раздела.

**Ручная установка.** Закройте игру и распакуйте [HostGuard.zip](https://github.com/Civ5NetMods/Host-Guard/releases/latest/download/HostGuard.zip) в `Документы\My Games\Sid Meier's Civilization 5\MODS`. Файл `C5ML.module` должен лежать в папке `MODS\Host Guard (v 1)`. Если мод уже установлен через мастерскую Steam, вторая копия не нужна.

[Руководство для хоста](docs/GUIDE.ru.md) · [Лицензия](LICENSE)

## English

Host Guard lets you ban unwanted players by SteamID. They can’t join any lobby you host until you unban them. **Only the host needs the mod.** Other players don’t need to install anything.

Requires Windows, the Brave New World expansion and [Net Mod Loader](https://github.com/Civ5NetMods/Net-Mod-Loader).

### Features

- **In the lobby.** Click Ban next to a player’s name and confirm. Host Guard kicks them immediately.
- **In a game.** Click the no-entry sign on the scoreboard and confirm. The player stays in the game. If they leave or you kick them, Host Guard blocks them from rejoining this game or joining your future lobbies until you unban them.
- **Ban list.** Click “+ Add” to ban someone by SteamID64 or Steam profile link. Click Unban to lift a ban. The list holds 1,024 players. You can kick the mod author but can’t ban them.
- **Recent players.** Everyone who joined your lobbies and games since launch. You can ban players here even after they leave.
- **Leavers.** When the first guest leaves a game, Host Guard asks if you want to mark them as a leaver. They may have lost their connection. Marked players can still join. When they do, everyone sees a warning in chat, even if the player changed names. Click Unmark to remove the label.
- **DLC check.** If a guest lacks DLC you own, everyone sees a warning with their name in lobby chat.
- **Name history.** Click “i” for past names or a SteamID to open the player’s profile in the Steam overlay.

Closing the game clears Recent players. Bans and leaver marks stay until you remove them.

### Settings

In the lobby, open Ban list and click the gear at the top left. You can disable the leaver prompt, in-game ban buttons, DLC checks and leaver warnings separately.

### Installation

If you already have Net Mod Loader installed, start Civilization V. Select **Multiplayer Mods** from the main menu. Refresh the list, click **Install** next to Host Guard, then click **Activate mods**.

#### Steam Workshop

**These instructions apply only if Net Mod Loader isn’t already installed.**

1. First, subscribe to [Net Mod Loader](https://steamcommunity.com/sharedfiles/filedetails/?id=3858250019) on Steam Workshop.
2. Then subscribe to [Host Guard](https://steamcommunity.com/sharedfiles/filedetails/?id=3858250185).
3. Start Civilization V and open **Mods** from the main menu.
4. Wait for the game to download and install both mods, then close the game.
5. Open the `Net Mod Loader (v 1)` folder under Documents. The usual path is `C:\Users\<username>\Documents\My Games\Sid Meier's Civilization 5\MODS\Net Mod Loader (v 1)`.
6. Run `NetModLoaderSetup.exe` from that folder. The installer usually finds the game automatically. If necessary, select the game folder manually. Click **Install**, then **Finish**.
7. Start the game again. You’ll see **Multiplayer Mods** in the main menu and a **Ban list** button in any online lobby you host.

Once you install Net Mod Loader and restart the game, both mods will disappear from **Mods**. This is normal. You can now manage them under **Multiplayer Mods**.

#### GitHub

If you don’t have Net Mod Loader yet, close the game, download and run [NetModLoaderSetup.exe](https://github.com/Civ5NetMods/Net-Mod-Loader/releases/latest/download/NetModLoaderSetup.exe). Click **Install**, then **Finish**. Follow the steps at the top of this section to install Host Guard from the main menu.

**Manual installation.** Close the game and extract [HostGuard.zip](https://github.com/Civ5NetMods/Host-Guard/releases/latest/download/HostGuard.zip) into `Documents\My Games\Sid Meier's Civilization 5\MODS`. The `C5ML.module` file should be in `MODS\Host Guard (v 1)`. If Steam Workshop already installed the mod, you don’t need a second copy.

[Host guide](docs/GUIDE.en.md) · [License](LICENSE)

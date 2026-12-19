# Host Guard — host guide

[Installation](../README.md#installation) · [Русский](GUIDE.ru.md)

Create an online lobby and open **Ban list**. Bans apply to lobbies you host and carry over between games. Host Guard identifies players by SteamID, so changing a nickname doesn’t lift a ban.

## How to ban a player

- **The player is in the lobby.** Click **Ban** next to their name, check the nickname and SteamID, then confirm. Host Guard kicks the player and prevents them from rejoining.
- **The player has left.** Open **Ban list → Recent players**. Click **Ban** next to the player’s name and confirm.
- **The player isn’t listed.** Search by SteamID or Steam profile link. The player doesn’t need to have visited your lobby.

### Search by SteamID or profile link

1. Open **Ban list → + Add**.
2. Enter a 17-digit SteamID64 or a profile link such as `https://steamcommunity.com/profiles/76561197968575517` or `https://steamcommunity.com/id/ChetFaliszek`. To paste from the clipboard, click **Paste** or press **Ctrl+V**.
3. Click **Find**. Check the nickname and SteamID. Click the underlined SteamID to open the profile in the Steam overlay.
4. Click **Ban** to confirm the ban immediately. To return to the list without banning anyone, click **Cancel** or press **Esc**.

Pasting only fills in the field. Host Guard contacts Steam Community when you run a search. Editing the field clears the result. If no player is found, check the ID or link. If Steam doesn’t respond, try again later.

### How to unban a player

Open **Ban list**, find the player and click **Unban**. Once you confirm, the player can join your lobbies again. New bans appear at the top of the first page.

The list holds **1,024 players**. If it’s full, remove a ban first. If Host Guard can’t save a ban, the player stays in the lobby. The mod author is exempt from bans. You can still use the game’s standard kick option.

## Profiles and nickname history

Click the round **i** button between the civilization emblem and **Ban**. The player’s nickname and SteamID appear immediately. Click **Close** or press **Esc** to dismiss the player card.

Host Guard automatically remembers the nicknames of players you see in your lobby. When you open a player card, the mod requests public aliases from Steam Community and combines them with your local history. **Previous names** excludes duplicates and the current nickname. If Steam is unavailable, you can still see locally saved names.

Click the underlined SteamID on a player card, in search results or in either list to open the profile in the Steam overlay. If the profile doesn’t open, check whether **Shift+Tab** brings up the overlay.

## Managing the mod

Leave the lobby, open **Multiplayer Mods** from the main menu and find **Host Guard**.

- **Disable temporarily.** Turn the switch off. The mod’s buttons disappear and bans stop taking effect. When you turn it back on, click **Activate mods** if the button appears.
- **Update.** Click **Refresh list**, then **Update** next to Host Guard. A disabled mod stays disabled.
- **Remove.** Click **Remove** and confirm. If removal is pending, click **Restore** to cancel it.

If the loader queues changes, click **Apply changes and exit the game** or exit through the game menu. Wait for the operation to finish before starting the game again.

## Where your data is stored

Updating or removing the mod preserves your ban list and nickname history. Copies of the game that share the same Documents folder use the same data.

You’ll find both files in `Documents\My Games\Sid Meier's Civilization 5\ModUserData`.

| File | Contents |
| --- | --- |
| `Civ5HostGuard-1.db` | Ban list and display order |
| `Civ5HostGuardNames-1.db` | Nickname history by SteamID |

Clearing your Steam alias history leaves local records intact. To reset only the nickname history, close the game and move `Civ5HostGuardNames-1.db` to another folder. Your ban list will stay intact.

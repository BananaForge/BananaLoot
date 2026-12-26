# BananaLoot Changelog

## v3.82 (vs. v3.81)

- **Fix (Forever client):** Lua error when targeting ("cannot be indexed with secret keys"). The Forever client sometimes hides the name of a target; the boss detection now skips such targets. Nothing changes in the 1.12 client.

## v3.81 (vs. v3.80)

- **One addon for both clients.** The same download now runs in the 1.12 client and in the Forever client; the addon detects which one it is. Nothing changes in the 1.12 client. New files are included: restart WoW completely after updating.

## v3.80 (vs. v3.79)

- **Sync Check now includes the raidlead boss announcements.** At the start of each boss the boss info (field 1 immediately, field 2 after 5 s) is really sent to the Raider client, so its boss info window appears there like with the "Raider boss test" (bosses without an entry in the raid data are skipped). The per-boss check counts these messages too. Requires Raider 1.22.

## v3.79 (vs. v3.78)

- **New test raid "Sync Check" (top of the test list).** Plays Molten Core boss by boss (up to 6 items per boss, with SR, Hard Reserve, Bank Reserve and Raid Roll cases). Unlike the other test raids, the sync messages (roll start/winner/award, SR overviews) are really sent to your raid/party, so a BananaLoot Raider on a second client (needs Raider 1.21+, roll sync on) receives them. After each boss the check compares sent vs. received messages and prints OK/error per boss and a summary at the end. Chat announcements stay local. A "skip boss" button is in the test window. Works in both directions (Forever client as master, 1.12 client as Raider, and reverse).

## v3.78 (vs. v3.77)

- **Fewer useless item requests ("Item cache: 25% ...").** The preload now remembers permanently (90 days instead of 3) which items it already asked the server for, so items the server never answers are no longer requested again every few days. An item is only marked as asked when the request is actually sent (logging out in the middle of a run no longer skips the rest), and items the client already knows are never requested. Tooltips (hover) no longer ask the server again and again for items that stayed unanswered; they use the built-in item database instead. Use `/bl prefetch` to force a new request.

## v3.77 (vs. v3.76)

- **New: warning when loot is awarded but no raid is running.** Without **Start raid** / **End raid** there is no entry in the raid history: no attendees, no SR+ at the end, and the raid does not show up in the raid count of BananaGuild. Now, when you award an item while standing in a raid group and no raid is started, a popup appears ("No raid is running in BananaLoot! ... Start it now?" with **Start raid** / **Later**) plus a line in the chat. It asks at most every 30 minutes. **Start raid** starts the raid that is selected in the main window (or opens the raid list if none is selected). Setting `noRaidWarn = false` in the settings switches it off.

## v3.76 (vs. v3.75)

- **Raid history now also stores the name of the raid** (`raidName` / `raidKey` of the raid that was started). Nothing changes in the game and nothing is shown; the guild manager BananaGuild (2.8.0, new tab "Raids & attendees") reads it to show where a raid took place. Raids recorded with an older version have no name and show as "unknown".

## v3.75 (vs. v3.74)

- **Fix (important):** **Every prepared raid now has its own data.** Before, SR (also from raidres.top imports), SR+, Hard Reserve, Bank Reserve and Raid Roll lists were shared by all raids, so creating a new raid (e.g. Zul'Gurub) and importing raidres data overwrote the lists of the raid before (e.g. Kara10). Now: a **new raid starts completely empty** (no players, no SR/SR+, only the HR/BR/Raid-Roll selection from its setup), you can import and set everything independently, and when you **switch back** to an older raid it comes back with exactly the state you left it in (SR, SR+, HR, BR, Raid Roll, SR+ restore list). Only the selected/running raid is "live"; the others are stored in the raid itself.
- The Discord export/import and the SR+ overview for BananaLoot Raider use the raid's own data as well (also for raids that are not selected). An import into a raid replaces only that raid.

## v3.74 (vs. v3.73)

- **New:** **LFM text with start time and time zone.** The LFM assistant has a new row "Start": enter a time (e.g. `20:00`), pick **one** time zone (CET/CEST, GMT/BST, EET/EEST, EST/EDT, PST/PDT - summer/winter time is calculated automatically for the date) and a day (Today or Mon-Sun). The text always adds the **server time** and the weekday (or "today"): `... - Sat 20:00 (CET), 20:00 (ServerTime) - ...`. Within one hour before the start it only says `starts in 45 min`; the minutes are **recalculated every time the message is posted** (the saved LFM text contains the placeholder `{TIME}`). New **free text** field (added after the settings, before "/w for invite"). Roles, time and the HR note are always kept when the line is too long; HR items are dropped first, the free text is shortened last. The text stays English.

## v3.73 (vs. v3.72)

- **New:** **Discord export/import of a raid** (side menu > "Discord export/import", new file `BananaLootRaidIO.lua`). The export contains the raid ID, a timestamp, the raid name/type/code, every player with their SR and SR+, and the HR, BR and raid-roll lists. It is split into lines that each fit into one Discord message (`BLX/part/total/...`) and carries a checksum, so truncated or altered text is detected. Import runs in the same window: paste the text, click "Import", confirm the safety prompt. The import **only replaces the local raid if the export is newer** (same raid ID); an older export is refused, an unknown raid is created as a new one. The group-wide addon sync of the raid lists itself is not part of this.
- **New:** Every prepared raid now has a stable **raid ID (uid)** and a timestamp. The SR+ overview sent to BananaLoot Raider uses this ID and carries the send time, so Raider recognises the same raid even when a stand-in imported it and sends it from their client (the newer state wins).

## v3.72 (vs. v3.71)

- **Fix:** If several players had reserved the same item and one of them won it, the item disappeared from the SR list of **all** of them and the losers got no SR+ at the end of the raid. Now only the winner's reservation is removed (and the winner's SR+ reset); the other reservers keep their SR and receive +1 SR+ when the raid ends. The reservation is only deleted once nobody is left on it.

## v3.71 (vs. v3.70)

- **Fix:** After a manual "Raider sync" the automatic check no longer re-sends the same state a few seconds later.
- Raider 1.18 is now the latest Raider version (fixes stale "active" SR+ overviews, only accepts the loot master as source, separates guild/raid receive buffers, requests the overview automatically on joining a raid).

## v3.70 (vs. v3.69)

- **New:** **SR+ overview sync to BananaLoot Raider.** New file `BananaLootSRSync.lua`: BananaLoot sends the reservations (with SR+) of the active raid and, on request, of all prepared raids to BananaLoot Raider via addon messages (`OB`/`OI`/`OE`, request `OQ`). When: at raid start (raid/party **and guild**), when the active raid's reservations or SR+ change (raid/party only, at most every 40 s), when a Raider asks ("Ask again"), and with the new side-menu button **"Raider sync"** / `/bl sync` (all raids, raid/party + guild). Option "Send SR+ overview to Raider automatically" (Options > Network, default on).
- **New:** The test run seeds several different SR+ values per item (two items with 4 and 3 reservers) in all twelve test raids and sends the overview of all test raids to Raider, so the list and the tooltips can be tried out.

## v3.69 (vs. v3.68)

- **Changed:** Reference Raider version for the versions window is now 1.16 (3D boss model replaced by a still boss image in Raider).

## v3.68 (vs. v3.67)

- **Changed:** Reference Raider version for the versions window is now 1.15 (typed model values and model animation in Raider).

## v3.67 (vs. v3.66)

- **Changed:** Reference Raider version for the versions window is now 1.14 (Raider icon now also found when the addon folder is called "BananaLoot-Raider").

## v3.66 (vs. v3.65)

- **Changed:** The test run's raid list is tidier: it shows only the raid names (no counts any more) and a shorter hint.
- **Changed:** Reference Raider version for the versions window is now 1.13.

## v3.65 (vs. v3.64)

- **Changed:** Reference Raider version for the versions window is now 1.12 (boss model colouring and zoom fix in Raider).

## v3.64 (vs. v3.63)

- **Changed:** Reference Raider version for the versions window is now 1.11 (65 boss models in the Raider boss window).

## v3.63 (vs. v3.62)

- **Changed:** Reference Raider version for the versions window is now 1.10 (BananaLoot Raider gets a 3D boss model in its boss window, see its changelog).

## v3.62 (vs. v3.61)

- **New:** Boss popup for the raid leader: when you (as raid leader or configured sender) target a boss, a small window appears with the buttons "Text 1 to chat" and "Text 2 to chat" (raid chat, party chat; Say during the test run) - in addition to the Raider info window. Closes on X or when combat starts; per boss once every 5 minutes. Switch in the raid lead window ("Popup with chat buttons ...").
- **New:** "Raider boss test" button next to "Start test run" (Options > Management), usable only while the test run is active: opens BananaLoot Raider's boss overview (all raids, collapsible, click a boss to see its info window; role/class can be simulated).

## v3.61 (vs. v3.60)

- **New:** The test run now offers a test raid for **every raid with loot data** (12 instead of 5): Molten Core, Onyxia, Blackwing Lair, Zul'Gurub, AQ20, AQ40, Naxxramas, Timbermaw Hold, Lower Karazhan, Tower of Karazhan, Emerald Sanctum, UBRS. World bosses have no loot data and are not included. All are prepared raids during the test (usable for the message test run and the raid list, too).

## v3.60 (vs. v3.59)

- **Changed:** Boss texts revised after research (Onyxia, Ebonroc, Baron Geddon, Lord Kazzak, Rend & Gyth, Bloodlord Mandokir, Ragnaros corrected); the filler sentence "no curses to cleanse" is gone from all texts (39 places). Longest text: 248 bytes (limit 255).
- **New:** Button "To chat" next to every text field in the raid lead window: posts exactly that text to raid/party chat (in a test run: Say). Texts over 255 characters are refused.
- **New:** Button "Test run (Say)" per raid in the raid lead window: posts the raid's welcome, trash, every enabled boss text (1 and 2) and the closing message one after another in SAY chat, as a test. "Stop test" cancels it. Nothing counts as "announced".

## v3.59 (vs. v3.58)

- **Fix:** Lua error `attempt to call method 'SetVerticalScroll' (a nil value)` in the raid setup window on newer clients (seen after the OctoWow update, without pfUI). The slider's own handler is now installed before its values are set.

## v3.58 (vs. v3.57)

- **Fix:** The SR list in the main window (and the loot window) can be scrolled with the mouse wheel / scroll bar now; more than 8 items are no longer cut off (up to 120 SR items).
- **New:** White and grey items are raid-rolled automatically in a running raid (new option "Auto raid-roll white/grey items", on by default, Options > Automation). No raid chat announcement for them; reserved, Hard Reserve and bank reserve items are excluded.
- **Fix:** After a raidres.top import the imported Hard Reserve items are ticked in the raid setup step "Hard Reserve", are kept by the selected prepared raid and survive "Start raid".
- **New:** "HR looter" in the raid setup step "Hard Reserve" (choose from the raid members). Hard Reserve items in the loot window get a button "To HR looter": one click, then a confirmation before the item is awarded to that player. Nothing happens automatically.

## v3.56 (vs. v3.55)

- **Fix:** Deleting the selected prepared raid now also clears its soft reserves from the main window (imported and whispered ones as well, not only those received via raid code). A raid that is currently running keeps its reservations.

## v3.55 (vs. v3.54)

- **New:** The raid setup step "2. Soft Reserve" now shows a scrollable overview of all current lists: Hard Reserve items, Soft Reserve items with the players (and their SR+ in brackets), Raid Roll and bank reserve - so you can check an import right there. It updates after an import.
- **Changed:** Shorter SR step text and the subtitle now says raidres.top instead of "raid request link".

## v3.54 (vs. v3.53)

- **Fix:** The editable text field in the LFM assistant showed up as a thin bar and the text was invisible. It now uses the same input box as the LFM window (framed, several lines visible).

## v3.53 (vs. v3.52)

- **New:** "Versions" window (button at the bottom of the main window): lists every raid/party member with their BananaLoot and BananaLoot Raider version - green = current, orange = outdated, grey = no answer (addon missing or too old to answer) - plus a summary and a "Ask again" button. Updates live as answers arrive. `BananaLoot.RAIDER_LATEST` holds the newest known Raider version (maintained with each Raider release). The `/bl version` chat list still works.

## v3.52 (vs. v3.51)

- **New:** raidres.top **CSV export** can be imported (header `ID,Item,Boss,Attendee,Class,Specialization,Comment,Date (GMT)`, one reservation per line, quoted fields supported). Paste the CSV into the import window and click "Import" - non-BananaLoot text is detected automatically and goes the raidres.top way (the old Base64/JSON export still works, the "raidres.top" button too). Item names come from the file. The CSV carries no SR+ values, so SR+ stays as it is locally.
- **Changed:** Wording: the raid setup button says "Import SR (raidres.top)" instead of "raid request link", and the hints explain the steps (open the page in the browser, copy the export, paste it into the import window).

## v3.51 (vs. v3.50)

- **Changed:** Raid lead boss explanations are no longer posted to raid chat. Targeting a boss (or the "send" buttons in the raid lead window) now sends them as an addon message to BananaLoot Raider, which shows each player a small window with only the explanation for their role. Edited texts are sent along and stored by Raider. Welcome/trash/closing messages still go to chat.

## v3.50 (vs. v3.49)

- **Changed:** The "ARF" wording is gone from everything players see: the raid chat announcement now says "Frei-Roll" / "Open Roll", as do the roll popup mode and tooltips. The `/bl arf` command still works.

## v3.49 (vs. v3.48)

- **New:** Button "Assign" on every loot item (except Hard Reserve): choose any raid member from a list, then confirm twice ("Award X to Y?" and "SECOND CONFIRMATION") before the item is awarded manually.
- **New:** `docs/CHAT_TEXTE.md` lists every text BananaLoot posts to raid/party chat, whispers and the world channel, with the event that triggers it.

## v3.48 (vs. v3.47)

- **New:** Check box "BR" next to "Raid Roll" and "Auto" on every loot item: puts the item on the bank character list (bank reserve). On the next auto run or drop it goes to the BR looter automatically (also when auto mode is already running). Hard Reserve items cannot be checked; BR replaces the Raid Roll entry.
- **New:** Small "DE" / "EN" buttons at the top right next to the close cross of the main window and the loot window (the Raider history too): one click switches the language immediately.
- **New:** The LFM assistant text is now editable right in the assistant (add what cannot be selected, choose the line yourself) with a live 255 character counter (links counted as in chat; turns red when too long, applying is refused). A new selection regenerates the text.
- **New:** Award messages also carry a kill number so BananaLoot Raider keeps same-named mobs killed one after another as separate groups.

## v3.47 (vs. v3.46)

- **New:** Award messages now carry the source of the loot (boss/mob: dead target, otherwise the last mob that died). BananaLoot Raider uses it to group its loot history per boss/mob.

## v3.46 (vs. v3.45)

- **New:** Second check box "Auto" on every item of the loot window. Checked (default) = auto mode handles the item. Unchecked = you award it manually; auto mode skips it. Hard Reserve items are always manual. When auto mode finishes it now reports how many items are still open for manual awarding.
- **Fix:** The test window status was confusing ("Items in loot window 3 / 16" although everything was processed). It now reads "Awarded: X of Y | still in loot window: Z" (the remaining ones are Hard Reserve / no-roll items you award by hand).

## v3.45 (vs. v3.44)

- **New:** Check box "Raid Roll" on every item of the loot window. Checked = the item is on the Raid Roll list (set from the start, the box is already checked). If something drops that you do not want to roll, check the box: the item is raffled among the raid without a roll when you start auto mode, or immediately when auto mode reaches it if it is already running. Unchecking takes it off the list again. Hard Reserve items cannot be checked. The tick only changes the running list; at the next raid start the raid setup tidies the list for that raid's items again.

## v3.44 (vs. v3.43)

- **New:** LFM assistant: the generated text is now always **English** (the world channel is English), regardless of the addon language; only the buttons follow your language. The raid's Hard Reserve items are posted as **clickable item links** in the world channel (the text shows `[Item]`, the links are inserted when posting). The length is counted with the links (a link costs about 44 more characters), so fewer items fit; the rest is shown as "+N".
- **Fixed:** A stray line was visible in the LFM text field (left over from the single-line input template); the field now has its own frame.
- **Changed:** The confirmation dialogs of BananaLoot (end raid, raise SR+, delete a raid ...) have a dark background instead of the see-through Blizzard one.
- **Changed:** Loot window redesigned: every item sits in its own frame, the three buttons (Start Roll, Open Roll, Manage) are on the line of the item name, and each text line (reservers, status, winner) has its own position, so nothing overlaps any more. "ARF" is now called "Open Roll" (German: "Frei-Roll", ARF = All Rolls Free: an open roll for everyone, SR suspended) and all buttons have tooltips. The window is wider (600).
- **New:** Test run with BananaLoot Raider: if BananaLoot Raider is installed, every roll of the test shows the Raider's roll popup (roll along with MS/OS/TM), the made-up players' rolls and the winner appear in it, and awards fill the Raider's loot history. Test run only; nothing is sent over the network. Auto mode rolls and awards all test items as before.

## v3.43 (vs. v3.42)

- **New:** The version number is shown in the title of the main window ("BananaLoot - SoftReserve / SR+ v3.43") and in the load message. `/bl version` shows your version and asks the group who has which version of BananaLoot and BananaLoot Raider (older versions are flagged); the Hand over lead list shows the version of each player. Rule: every change raises the version (TOC + `BananaLoot.VERSION` + CHANGELOG heading); `tools/run_tests.sh` fails if the CHANGELOG has no heading for the current version.

- **Changed:** All windows now have a dark, nearly opaque background (easier to read, no text of other windows showing through) and are brought fully to the front when clicked or opened. Layers unified: SR window, loot window, roll-sync popup and test mode are `HIGH`, every other window is `DIALOG` (`BananaLootTheme.lua`).
- **New:** LFM assistant. The LFM window has a new "Build text..." button: pick a prepared raid and what you are looking for (Tanks / Healers / DPS as role buttons, whole classes, or single specs such as Warrior (Protection) or Druid (Bear)) and the world channel text is generated, including the raid's Hard Reserve items, with a live preview and the 255 character limit handled. "Use text and start LFM" posts it right away and then at the set interval.
- **New:** Auto mode now runs the whole chest by itself: after a roll it waits 3 seconds, awards the winner automatically and starts the next roll (Hard Reserve items are never awarded automatically; if an award fails, auto mode pauses). New option Options > Automation > "Auto mode awards automatically" (default: on); switched off, auto mode waits for "Award" after every winner as before.
- **Fixed:** The raid timer at the bottom of the main window was covered by the "Hand over lead" button; the timer now sits at the bottom left. A long raid name no longer bursts the "Select raid" button in the side menu: it is shortened with "..." (the tooltip shows the full name).
- **New:** The test run uses the new raid structure. "Start test run" asks for one of five test raids (Molten Core, Blackwing Lair, AQ40 with 2 SR per player, Naxxramas, UBRS), each prepared with 2 Hard Reserve, 1 Bank Reserve, 2 Raid Roll items and SR of 10 made-up players. The chosen raid is started the real way: lists are set, the SR show up in the main window and the loot drops into the loot window (about 16 slots, including a Bank Reserve and two Raid Roll items that are awarded automatically). All five test raids appear in the raid list during the test. Prepared raids, templates, the running raid, the SR lock and the SR limit are backed up and restored afterwards (also after a /reload or crash).
- **New:** Every item has information. `BananaLootItemInfoExtra.lua` (1,527 items from AtlasLoot, generated by `tools/gen_item_info.py`) adds name, quality and icon for instance, set, PvP, world boss and world event loot that the item database lacked. The loot window no longer shows "Item #22520" or a question mark for such items. If the client has no tooltip for an item, BananaLoot builds one locally from the item database (item level, slot, armor/weapon damage, stats).
- **Changed:** Item preloading remembers its requests for 3 days (no more "Loading 180 unknown items" on every zone change/login), reports at the end how many items the client now knows and how many the server did not answer, and can preload ALL instances in the background after login (`/bl prefetch all`, `/bl prefetch auto on|off`, default: on). With BananaLoot Raider installed only BananaLoot preloads.
- **Fixed:** The main window headline showed the name of an old saved raid ("1234") when no prepared raid was selected; it now shows "Select raid...".
- **New:** Bank Reserve list in the raid preparation (4th list next to Hard Reserve, Raid Roll and the SR hint): tick the items that automatically go to the Bank Reserve looter. Applied at the raid start like the other lists, stored in the prepared raid and the template; raiders see these items locked in the SR window. An item is on exactly one list.
- **New:** Hand over lead now lists only raid/party members who have BananaLoot (detected via a short ping, "Show all players" as fallback). The chosen player becomes raid leader immediately and receives the prepared raid automatically by code, no code entry needed.
- **New:** "Pick from raid" in Set Disenchanter / Set BR Looter: choose a player of the raid or party, or still type a name by hand.
- **New:** Small draggable GL/ML button that is always visible (`/bl mini` shows or hides it); one click switches group loot / master loot.
- **New:** BananaLoot Raider finds the active raid of your group on its own and connects with the raid code automatically (only via raid or party chat, never guild; a code typed by hand is kept).
- **Changed:** Main window tidied: the RL/HR/BR/? buttons moved into the control row, the side menu only holds Select Raid, Start Raid, Options, LFM, Set Disenchanter, Set BR Looter and Auto ML. Export, Import, Save Raid and Load Raid are now under Options > Management; the "Raid Setup" button is gone (use `/bl setup`). Several buttons were widened so the text fits.
- **New:** Raid code. Every prepared raid gets a code (e.g. `MC-7K3Q`). Raiders enter it in BananaLoot Raider, pick their SR items from the raid's loot (icons, tooltips, search, quality filter) and send them. The SR travels as an addon message through the raid chat (without a raid: party, otherwise guild), so it works before the raid and without whispers. The loot master and every stand-in who loaded the raid by code receive it; the raider gets a confirmation (items accepted, skipped Hard Reserve / Raid Roll items, limit, closed). In the raid list: "Post code" (posts the code in raid/party/guild chat), "SR open/closed" (open or close submissions before the start) and "Load code" for a stand-in (`/bl join <code>`), who then gets the full raid: Hard Reserve, Raid Roll, name and all SR so far.
- **New:** SR sent via the raid code show up in the main window right away for the selected raid (before the raid starts). Switching the selected raid swaps the displayed SR.
- **Changed:** "SR open/closed" in the raid list and the "Open/Locked" button in the main window are now the same switch for the selected or running raid: toggling one updates the other (and the raiders see the new state).
- **New:** Starting a prepared raid takes over the SR collected via the raid code and locks the SR list. The lock button in the main window reopens it (e.g. before a certain boss); SR sent via the code then go straight into the reservations. The raider sees open/closed live.
- **New:** "Hand over lead" button in the main window: lists the other raid/party members; the chosen player becomes raid leader (and loot master, if you were the loot master). Requires being the raid/party leader.
- **New:** Prepare raids ahead of time. Options > Management > "New Raid" now opens the raid preparation: pick the raid (MC, Onyxia, BWL, ZG, AQ20, AQ40, Naxxramas, Emerald Sanctum, Lower/Upper Karazhan Halls, Timbermaw Hold, UBRS), then (1) Hard Reserve: tick the items of that raid's loot tables (grouped by boss, icon, quality color, item tooltip on mouse-over, search field, per-boss select all/none), (2) Soft Reserve: reminder to collect SR by whisper or import the raid request link, (3) Raid Roll: tick the items that are raid-rolled from the start. Then name the raid (default "<Raid> <date>") and save it. You can prepare as many raids as you like (e.g. "Molten Core 13.05.28", "BWL 05.10.18").
- **New:** Quality filter in the item pick lists: White / Green / Blue / Epic / Orange (multiple allowed). "All" / "None" only affect the visible items, so "Green" + "All" puts all green items on the Raid Roll list in one click.
- **New:** Prepared raids in the main window: the headline above the SR list shows the selected (or running) raid and opens the list of prepared raids (select, edit, delete). "Start raid" starts the selected raid and sets its Hard Reserve and Raid Roll lists. "Start without preparation" is still available in that list.
- **New:** Per raid type, the last prepared selection is offered as a template when you prepare the next raid of the same type.
- **New:** Raid setup "Drops" tab (running raid): lists the items that dropped. Rolled one normally by mistake? One click makes it a Raid Roll item from now on and also puts it into the prepared raid and the template for the next run. Also reachable via the "Raid Setup" button in the SR side menu and `/bl setup`. Data: `BananaLootRaidLoot.lua` (from AtlasLoot Turtle WoW Edition, used with the developer's permission, generated by `tools/gen_raid_loot.py`).
- **Changed:** "New Raid" in the options no longer clears the reservations; use `/bl reset` for that. "Start raid" no longer asks for a raid but starts the selected prepared one.
- **Changed:** The raid of the started prepared raid is used for the raid lead announcements instead of the zone detection.
- **New:** Item preloading per instance. When you enter a dungeon or raid, BananaLoot asks the server (slowly, 4 items per second, via an invisible tooltip) for every item that can drop there and that your client doesn't know yet. The Blizzard roll window then shows icon and tooltip instead of a question mark. Purely local: no addon messages, the Roll-Sync protocol is unchanged. Data: `BananaLootZoneLoot.lua` (from AtlasLoot Turtle WoW Edition, used with the developer's permission, generated by `tools/gen_zone_loot.py`). Commands: `/bl prefetch` (run now for the current zone), `/bl prefetch on|off`. German zone names are not verified in-game; if a zone isn't recognized, `/bl prefetch` says "No loot data for '<zone>'".

## v3.42 (vs. v3.37)

Note: v3.38 to v3.41 were not published as separate releases, so this entry includes their changes.

- **New:** Raid roll list: a third item list next to Hard Reserve and Bank Reserve. Items on it are rolled automatically the moment the loot window opens (also in auto mode): the winner is picked randomly among raid members who are in the raid AND reachable via master loot, announced in raid/party chat, assigned and logged as "Raid Roll". Multiple copies are rolled one by one; if an assignment fails, the item stays in the loot window. Managed via the new "RL" button in the SR window, `/bl raidroll [Item][Item]...` and `/bl raidroll remove [Item]`. The list is part of the normal export/import string. Priority when an item is on several lists: Bank Reserve > Hard Reserve > Raid roll; adding an item to one list removes it from the other two.
- **New:** Manage window: after "Add" a choice appears. "This drop only" adds the player as a temporary reserver (can roll and be picked as winner, but replaces no SR, has no SR+, is not raised at raid end and is hidden in the SR window and exports). "Add to SR list" keeps the previous behaviour. Temporary entries are removed when the item is awarded or skipped, or when the reservation is deleted.
- **New:** Name mapping manager: lists all saved mappings (import name -> ingame name) with a Remove button per entry. Open it via Options ("Name mappings"), the "Manage mappings" button in the match-names window, or `/bl alias list`.
- **New:** Removing a mapping (manager or `/bl alias del <name>`) now moves the reservations and SR+ values it transferred back to the import name. Mappings created with older versions have no record of this: only the mapping is removed, and a new raidres.top import restores the SR.
- **New:** raidres.top import without a group: all imported names are checked in a window with a text field per name. OK confirms the name, a changed name is saved as a mapping for future imports.
- **New:** Confirmation prompt when a different name is matched to your own character.
- **New:** Shift+left-click on an item icon (SR window, loot window, roll-sync popup) inserts the item link into the open chat edit box.
- **Changed:** Side menu of the SR window reworked: wider panel, uniform button size, more spacing and grouped sections with separators.
- **Changed:** The manual "Raid Roll" button in the Manage window now also only picks from raid members reachable via master loot.
- **Fixed:** Game freeze/crash when opening loot as master looter in a raid. The routine that removes reservations of players who are no longer in the raid (PruneAbsentReservations) could loop forever on inconsistent reservation data. It now collects the absent names first, removes them in a fixed-length loop and cleans up inconsistent entries directly.
- **Technical:** New SavedVariables field `raidRolls`; new export record type `R`. Alias entries now store which reservations and SR+ values they moved (`moved`, `plus`).

## v3.37 (vs. v3.36)

- **Changed:** The roll instructions in chat, the help text, README and manual now say `/roll 99` (Off-Spec) and `/roll 98` (Transmog) instead of `/roll 1 99` and `/roll 1 98`. Detection is unchanged, since both forms produce the same 1-99 / 1-98 roll.

## v3.36 (vs. v3.35)

- **New:** Default raid lead announcements for all 50 bosses that had none: Molten Core (10), Onyxia, Blackwing Lair (8), Zul'Gurub (10), Naxxramas (15) and the six world bosses (Azuregos, Lord Kazzak and the four Emerald Dragons). Each boss gets a short message 1 (tank/DD/healer hints plus curse, poison and disease notes); message 2 stays empty. Everything remains editable in the raid lead window and your own texts always take priority. The mechanics are written from general Vanilla knowledge, so check them against your raid strategy (and against Turtle WoW changes) before relying on them.

## v3.35 (vs. v3.34)

- **New:** Disenchanter: new side-menu button "Set Disenchanter" in the SR window. If nobody rolled on an item, the loot window now shows a "Disenchant" button instead of "Award". Clicking it awards the item directly to the set disenchanter without another roll (also in auto mode). The award goes through the normal award path (loot log and shared history category "Disenchant", roll-sync broadcast, queued if the loot window is closed) and is announced in raid/party chat. If no disenchanter is set, a chat hint is shown.
- **New:** BR looter: new side-menu button "Set BR Looter". Bank Reserve items are now awarded automatically to the set player instead of the loot master. Without a setting the loot master still receives them, as before.
- **New:** The winner is now shown on its own line in every loot window row ("Winner: Name" in class color, for multi-drops the next unawarded winner; "Disenchanter: Name" for disenchant). Rows are taller to make room for it.
- **New:** Side-menu button "Auto ML on boss: On/Off" toggles the automatic switch to Master Loot when targeting a raid boss (default on, same setting as in Options > Automation).
- **New:** Optional test raid Upper Blackrock Spire (UBRS): new option "Enable UBRS as test raid" (Options > Management, below the raid lead switch, default off, independent of the raid lead switch). When on, the UBRS bosses (Pyroguard Emberseer, Solakar Flamewreath, Goraluk Anvilcrack, Jed Runewatcher, Rend Blackhand and Gyth, The Beast, General Drakkisath) trigger the raid lead announcements and the auto Master Loot, and a trash note about the Blackhand Dreadweavers' curses is sent after the welcome message on Start Raid. When off, UBRS is ignored everywhere. Raids can now carry default welcome/trash texts in the boss data.
- **Fixed:** Stratholme is excluded from boss detection. Bosses there that share a name with Naxxramas bosses (e.g. Baron Rivendare) no longer force Master Loot or trigger Naxxramas announcements.
- **Changed:** Test mode now sets a fake disenchanter and BR looter during the run (your real settings are backed up and restored) and drops one Bank Reserve item.

## v3.34 (vs. v3.32)

Note: v3.33 was never published, so this entry includes its changes.

- **New:** Item database replaced: the AtlasLoot-derived data is gone. BananaLootItemDB.lua now contains 14,230 items (name, quality, icon and further attributes) from Bananaforge Luminar. THIRD_PARTY_NOTICES.md and the README were updated accordingly.
- **Fixed:** Item icons were missing in the SR window, the loot window and the roll-sync popup. They now come from the new item database first, so they appear immediately, even for items the client has never seen. Items without an icon in the data keep the question mark.
- **New:** raidres.top import now reconciles per player instead of wiping: an item the raider already has on SR stays untouched and keeps its SR+; an old item that is missing from the import is removed and its SR+ is reset; a new item is reserved (SR+ only if raidres.top supplies one). Players who are not part of the import are never touched, and a player whose import items are all hard-reserved keeps the old SR. Duplicate entries for the same item are ignored.
- **New:** Whispers after a raidres.top import: affected raiders are told when their SR was overwritten ("Your SR reservation [A] was overwritten by an external Raidres.top import. Now on SR: [B] with SR+ X.") or removed. Whispers are throttled to one per second, fall back to plain item names if the text would exceed 255 characters, and players who are not in the raid/group are listed in your chat instead.
- **New:** Option "Raidres.top SR+ takes priority" (Options > General, default off). Off: your local SR+ is kept for items that are already reserved. On: an SR+ value greater than 0 from raidres.top overwrites the local SR+.
- **New:** Name mapping for raiders whose Discord/raidres.top name differs from their in-game name: a "Match names" window opens automatically after an import when reserved names are not in the raid/group (also via /bl alias). Each name offers a suggestion (case, umlaut/accent and small typo matching, never applied automatically) or a pick from the current raid list. A mapping transfers existing reservations and SR+ immediately and is applied automatically to every future import. Commands: /bl alias, /bl alias list, /bl alias del `<name>`.
- **New:** Raid start/stop: a Start Raid / End Raid button records everyone in the raid as an attendee (players invited later are added automatically) and runs a raid timer (HH:MM:SS, with attendee count) at the bottom of the SR window. The raid keeps running across /reload and relog.
- **New:** Ending a raid asks twice: "Do you really want to end the raid?" and then "Raise SR+ for all raiders?". On yes, every SR of an attendee that was not won gets +1 SR+, whether or not the item dropped; players who were not present get nothing. Duration, attendees and the result of the last 50 raids are saved.
- **Changed:** SR+ is no longer raised automatically after a lost roll (single rolls and multi-winner rolls). SR+ is now a reward for raid attendance only (see End Raid).
- **New:** Collapsible side menu on the right of the SR window (toggle arrow at the window edge, state is remembered). Export, Import, Save Raid, Load Raid, Options and LFM moved into the menu together with the Start/End Raid button; Lock, ML/GL and Loot Window stay in the main window, and the list moved up one row.
- **New:** Statistics tab in the options window: overview (raids, total and average duration, average attendees, items by MS/OS/TM/Raid Roll/Manual), raid list, loot ranking (top 10), attendance with bars, highest SR+ (top 10) and a per-raider detail view (raids attended x of y, items received split into MS/OS/TM plus Raid Roll/Manual, and which raids the player took part in). Duration and attendance are only available for raids recorded with Start Raid; loot log entries now carry an exact timestamp.
- **New:** Optional Round Robin for Main Spec (Options > Automation, default off, active only while a raid is running). Every item won through an MS roll (without SR) raises the winner's RR level for this raid. In MS rolls the lower RR always wins; the roll only decides between equal RR levels. Off-spec and transmog still rank below every MS roll. SR items, manual awards and Raid Rolls are unaffected. The raid is the round: ending the raid resets everything. Not-counted rolls are listed transparently (short line in raid/group chat with names and RR, full detail with rolls in your local chat, and "[RR n | x not counted]" in the loot window). Commands: /bl rr, /bl rr reset.
- **New:** Roll-sync popup shows Round Robin: the loot master sends the RR level with each MS roll (optional extra field in the RU message, ignored by older versions). The list is sorted by RR, shows "RR n" behind the roll and greys out not-counted rolls with a red X plus a legend.
- **Fixed:** Overlapping text in the Network tab of the options window: the Roll Sync hint wrapped over several lines and ran into the checkboxes below it. The controls are now anchored below each other and the tab is taller. The options tab bar now fits three buttons per row (Display & Sound, Management, Statistics) and the General and Automation tabs got more height.
- **New:** Test mode ("Start test run" in Options > Management): simulates a complete loot drop on the REAL engine with 10 made-up Naxxramas loot slots and 10 made-up raiders who roll, chat and emote. Everything is announced locally only (marked [TEST]) and your real data is backed up and restored automatically. (Carried over from the unreleased v3.33.)
- **Improved:** LFM text box is now multi-line with automatic wrapping and smaller font, and the window is larger. A line break pasted by accident is smoothed to a space when saving, so the posted text stays a single line. (Carried over from the unreleased v3.33.)
- **New:** Raid lead window (Options > Management > Raid lead window, or /bl rl): one tab per raid (General fallback, MC, Onyxia, BWL, ZG, AQ20, AQ40, Naxx, Timbermaw Hold, Lower Karazhan Halls, Tower of Karazhan, Emerald Sanctum, World Bosses). Per raid you can edit a welcome message, trash notes and a closing message, and per boss two announcement texts (255 characters each, with counter) plus an on/off checkbox. Default texts are included for all raids with custom content (Molten Core, Onyxia, BWL, Timbermaw Hold, Lower Karazhan Halls, Tower of Karazhan, Emerald Sanctum, the custom world bosses) as well as AQ20 and AQ40; vanilla bosses without custom mechanics start empty. Every boss also has "Send 1" and "Send 2" buttons for manual posting.
- **New:** Automatic announcements: on Start Raid the welcome message and trash notes are posted to raid/party chat (the raid is detected from the instance name, with the General tab as fallback); on End Raid the closing message is posted. When a boss is targeted for the first time, its message 1 is posted; message 2 goes out via the "Send 2" button or automatically after a configurable delay. The whole feature has a master switch (Options > Management, default off); when off, the window is locked and nothing is announced. Posting is throttled to one line per 1.2 seconds.
- **New:** Double-post protection for announcements: only the raid leader sends, or - if a name is entered in the sender field - only the player with exactly that name (e.g. an assistant). Each boss is announced only once per raid, other BananaLoot clients are informed via an addon message so they do not post it again, and a leader without a sender entry has priority over a configured sender. /bl rl reset clears the markers.
- **Changed:** Boss names are now a single source: BananaLootBossData.lua feeds both the raid lead announcements and the Auto Master Loot detection. The Anubisath Defender only counts as a boss inside Ruins of Ahn'Qiraj (it also appears as trash in AQ40).
- **Fixed:** Auto Master Loot did not recognise several bosses: Gehennas (Molten Core), the Edge of Madness bosses (Gri'lek, Hazza'rah, Renataki, Wushoolay), Captain Tuubid, Captain Drenn, Anubisath Defender, Master Blacksmith Rolfen, Emperor Vek'lor/Vek'nilash, and the world bosses (Azuregos, Lord Kazzak, the four Emerald Dragons, Dark Reaver of Karazhan, Concavius, Ostarius, Nerubian Overseer, Cla'ckora, Father Lycan), plus the revised names of Timbermaw Hold (Ormanos the Cracked, Loktanag the Vile, Selenaxx Foulheart, Ursol; Kodiak and Rotgrowl are one encounter) and Tower of Karazhan (Keeper Gnarlmoon, Ley-Watcher Incantigos, Echo of Medivh). Zone and boss names of the custom raids and the new world bosses are not verified in game.
- **Technical:** New files: BananaLootAlias.lua, BananaLootRaid.lua, BananaLootStats.lua, BananaLootRaidlead.lua and BananaLootBossData.lua (all listed in the .toc). BananaLootItemDB.lua is regenerated from the new data source. New SavedVariables fields: aliases, raidSession, raidHistory and a few settings; existing data is preserved.

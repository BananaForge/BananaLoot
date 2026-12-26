-- BananaLoot.lua
-- Kernlogik: SavedVariables (SR+ DB, Settings), Whisper-Parsing,
-- automatische Roll-Erfassung mit Hauptspec/Off-Spec/Transmog-Pools,
-- Gleichstand-Behandlung, Loot-Fenster-Erkennung, Vergabe, Export/Import.
-- Vanilla 1.12 kompatibel (Lua 5.0 -> KEIN "#" Operator, KEIN string.gmatch!)

BananaLoot = {}
BananaLoot.VERSION = "3.82"
BananaLoot.DB_VERSION = 1 -- bei künftigen Strukturänderungen an BananaLoot_DB erhöhen und Migration in MigrateDB() ergänzen

-- ============================================================
-- 1) DATENBANK / SAVEDVARIABLES
-- ============================================================
local function EnsureDB()
    if not BananaLoot_DB then BananaLoot_DB = {} end
    if not BananaLoot_DB.players then BananaLoot_DB.players = {} end
    if not BananaLoot_DB.settings then BananaLoot_DB.settings = {} end
    if not BananaLoot_DB.hardReserves then BananaLoot_DB.hardReserves = {} end
    if not BananaLoot_DB.bankReserves then BananaLoot_DB.bankReserves = {} end
    if not BananaLoot_DB.raidRolls then BananaLoot_DB.raidRolls = {} end
    if not BananaLoot_DB.lastOverwritten then BananaLoot_DB.lastOverwritten = {} end
    if not BananaLoot_DB.savedRaids then BananaLoot_DB.savedRaids = {} end
    -- [itemID] = { winner = Spielername } -- wer hat aktuell ein über
    -- BananaLoot vergebenes Item (zuletzt bekannter Stand, wird bei jeder
    -- Vergabe sowie bei jeder erkannten Weitergabe per Handel aktualisiert,
    -- siehe Trade-Tracking, Abschnitt 4c).
    if not BananaLoot_DB.awardedItems then BananaLoot_DB.awardedItems = {} end
    -- [kleingeschriebener Import-Name] = { name = Import-Name, target = Ingame-Name }
    if not BananaLoot_DB.aliases then BananaLoot_DB.aliases = {} end
end
BananaLoot.EnsureDB = EnsureDB

-- ============================================================
-- 1a) SPRACHE / ÜBERSETZUNGEN
-- ============================================================
local LOCALE = {
    de = {
        -- Whisper / Chat
        MSG_ADDON_LOADED = "|cff33ff99BananaLoot|r v%s geladen. /bl öffnet das Fenster, /bl auto startet den automatischen Loot-Durchlauf.",
        WHISPER_SR_NEED_LINK = "BananaLoot: Bitte das Item per Shift-Klick in den Whisper einfügen (z.B. \"sr [Item]\").",
        WHISPER_SR_RESERVED = "BananaLoot: %s wurde für dich reserviert.",
        WHISPER_SR_BONUS_SUFFIX = " (dein SR+ Bonus: +%d)",
        WHISPER_SR_SWAP_SUFFIX = " Achtung: deine vorherige Reservierung wurde ersetzt, der SR+ Bonus dafür ist verloren.",
        WHISPER_SR_HARD_RESERVE = "BananaLoot: %s ist Hard Reserve und wird manuell vergeben. Bitte setze dein SR auf ein anderes Item.",
        WHISPER_SR_LIMIT_REACHED = "BananaLoot: Du hast bereits die maximale Anzahl an Reservierungen (%d) erreicht. Bitte entferne zuerst eine mit 'unsr [Item]'.",
        WHISPER_SR_UNKNOWN_ITEM = "BananaLoot: Konnte Item nicht erkennen, bitte erneut versuchen.",
        WHISPER_UNSR_NEED_LINK = "BananaLoot: Bitte das Item per Shift-Klick einfügen um es zu entfernen.",
        WHISPER_UNSR_REMOVED = "BananaLoot: Reservierung für %s wurde entfernt.",
        WHISPER_UNSR_NOT_RESERVED = "BananaLoot: Du hattest dieses Item nicht reserviert.",
        WHISPER_UNKNOWN_COMMAND = "BananaLoot: Befehl nicht erkannt. Nutze 'sr [Item]', 'unsr [Item]', 'srlist' oder 'hr'.",
        WHISPER_LIST_ENTRY = "BananaLoot: %s",
        WHISPER_LIST_BONUS_SUFFIX = " -- SR+ Bonus: +%d",
        WHISPER_LIST_EMPTY = "BananaLoot: Du hast aktuell keine Reservierungen.",
        WHISPER_LIST_OTHERS_PREFIX = "BananaLoot: Ebenfalls auf SR: %s",
        WHISPER_HR_ENTRY = "BananaLoot: %s ist Hard Reserve.",
        WHISPER_HR_EMPTY = "BananaLoot: Aktuell sind keine Items auf Hard Reserve.",
        WHISPER_SR_LOCKED = "BananaLoot: Die SR-Liste ist für diesen Raid gesperrt. Bitte wende dich direkt an den Loot-Master.",
        SR_LOCK_ON = "|cff33ff99BananaLoot|r: SR-Liste gesperrt -- Whisper-Reservierungen (sr/unsr) sind deaktiviert.",
        SR_LOCK_OFF = "|cff33ff99BananaLoot|r: SR-Liste entsperrt -- Whisper-Reservierungen (sr/unsr) sind wieder möglich.",
        UI_BTN_LOCK_TOOLTIP_LOCKED = "SR-Liste ist gesperrt (Whisper-Reservierungen deaktiviert). Klicken zum Entsperren.",
        UI_BTN_LOCK_TOOLTIP_UNLOCKED = "SR-Liste ist offen (Whisper-Reservierungen aktiv). Klicken zum Sperren.",
        UI_BTN_LOCK_LOCKED = "Gesperrt",
        UI_BTN_LOCK_UNLOCKED = "Offen",
        UI_BTN_LOOTMETHOD_TOOLTIP = "Wechselt zwischen Gruppenloot (GL) und Masterloot (ML, du selbst). Funktioniert nur, wenn du Gruppen-/Raidleiter bist.",
        UI_BTN_AUTO_ON = "Auto: An",
        UI_BTN_AUTO_OFF = "Auto: Aus",
        UI_BTN_AUTO_TOOLTIP = "Startet/pausiert den automatischen Loot-Durchlauf (wie /bl auto). Ein bereits laufender Roll wird beim Ausschalten NICHT abgebrochen -- dafür weiterhin /bl stop nutzen.",
        UI_BTN_STOP = "Stopp",
        UI_BTN_STOP_TOOLTIP = "Bricht den Auto-Modus UND einen gerade laufenden Roll sofort ab (wie /bl stop).",
        WHISPER_SR_BANK_RESERVE = "BananaLoot: %s ist Bankreserve und wird automatisch vergeben. Bitte setze dein SR auf ein anderes Item.",

        -- Roll-Ansagen
        ROLL_HOWTO = "/roll = Hauptspec, /roll 99 = Off-Spec, /roll 98 = Transmog",
        ROLL_TIME_SUFFIX = " -- Zeit: %d Sek.",
        ROLL_ANNOUNCE_SR = "[BananaLoot] SR-Roll für %s -- %s-- %s",
        ROLL_ANNOUNCE_ARF = "[BananaLoot] Frei-Roll für %s -- SR ausgesetzt, offen für alle -- %s",
        ROLL_ANNOUNCE_OPEN = "[BananaLoot] Roll für %s -- offen für alle -- %s",
        ROLL_HARD_RESERVE_BLOCKED = "|cffff5555[BananaLoot]|r Dieses Item ist Hard Reserve und wird nicht verrollt -- bitte manuell im \"Verwalten\"-Fenster vergeben.",
        ROLL_BANK_RESERVE_BLOCKED = "|cffff5555[BananaLoot]|r Dieses Item ist Bankreserve und wird nicht verrollt -- es wird automatisch vergeben.",
        ROLL_NOBODY_ROLLED = "|cffff5555[BananaLoot]|r Niemand hat für %s gerollt.",
        ROLL_NOBODY_ROLLED_REST = "|cffffcc00[BananaLoot]|r Für den/die verbleibenden Platz/Plätze bei %s hat niemand gerollt -- bereits ermittelte Gewinner bleiben bestehen.",
        ROLL_TIE = "[BananaLoot] Gleichstand (%s) bei %d! %s-- bitte erneut rollen (gleiche Kategorie)!",
        ROLL_WINNER_CHAT = "|cff33ff99[BananaLoot]|r Gewinner (%s) für %s: %s (Wurf %d, Wertung %d)",
        ROLL_WINNER_ANNOUNCE = "[BananaLoot] %s gewinnt %s (%s)!",
        ROLL_WINNERS_ANNOUNCE = "[BananaLoot] %s -- %s: %s teilen sich den Sieg!",
        ROLL_SLOTS_SUFFIX = " |cff88ccff(%d Kopien -- Top-Rolls gewinnen)|r",
        POOL_MS = "Hauptspec",
        POOL_OS = "Off-Spec",
        POOL_TMOG = "Transmog",
        POOL_MANUAL = "Manuell",
        POOL_BANK = "Bankreserve",
        POOL_RAIDROLL = "Raid Roll",
        RAID_ROLL_ANNOUNCE = "[BananaLoot] %s -- Vergabe per random raid Roll an: %s",
        MG_RAIDROLL_BTN = "Raid Roll",
        MG_RAIDROLL_POPUP_TEXT = "%s per Zufalls-Roll unter dem kompletten Raid vergeben (kein SR nötig, Spieler müssen nicht selbst würfeln)?",
        UI_BTN_HELP_TOOLTIP = "Befehlsübersicht anzeigen",
        WIN_HELP_TITLE = "Befehlsübersicht",
        WIN_HELP_HINT = "Strg+A, Strg+C zum Kopieren",

        -- Vergabe
        AWARD_ASSIGNED = "|cff33ff99[BananaLoot]|r %s -> %s (automatisch zugewiesen)",
        AWARD_NOT_ASSIGNED = "|cff33ff99[BananaLoot]|r %s -> %s |cffff5555(bitte manuell im Loot-Fenster zuweisen!)|r",
        AWARD_FAIL_NOLOOT = "|cffff5555[BananaLoot]|r %s -> %s: Loot-Fenster ist zu. Kadaver nochmal anklicken, die Vergabe wird dann automatisch nachgeholt.",
        AWARD_FAIL_NOCAND = "|cffff5555[BananaLoot]|r %s -> %s: Spieler steht nicht in der Vergabeliste (zu weit weg, andere Zone, als Geist am Friedhof oder offline). Bitte manuell vergeben.",
        AWARD_PENDING_DONE = "|cff33ff99[BananaLoot]|r %s -> %s nachtraeglich zugewiesen.",
        AWARD_PENDING_DROPPED = "|cffff5555[BananaLoot]|r %s -> %s: Vormerkung verworfen, Item liegt nicht mehr in diesem Loot-Fenster. Bitte manuell vergeben.",
        LOOT_CLOSED_WARN = "|cffffcc00[BananaLoot]|r Loot-Fenster geschlossen. Solange es zu ist, kann nichts vergeben werden.",
        AWARD_NO_WINNER = "|cffff5555[BananaLoot]|r Kein abgeschlossener Roll vorhanden.",
        AWARD_BANK_AUTO = "|cff33ff99[BananaLoot]|r %s automatisch an dich vergeben (Bankreserve).",
        AWARD_BANK_AUTO_FAILED = "|cffff5555[BananaLoot]|r %s ist Bankreserve, konnte aber nicht automatisch zugewiesen werden -- bitte manuell looten.",
        PRUNE_REMOVED = "|cffffcc00[BananaLoot]|r Reservierung(en) entfernt (nicht mehr im Raid): %s",

        -- Loot-Fenster
        LOOT_DETECTED_PREFIX = "|cff33ff99[BananaLoot]|r Loot erkannt: ",
        LOOT_SR_TAG = " |cffffcc00(SR: %d)|r",
        LOOT_HINT = "|cff33ff99[BananaLoot]|r Tippe |cffffff00/bl auto|r für automatischen Durchlauf, oder |cffffff00/bl loot|r für die Loot-Fensteransicht.",
        AUTO_SKIPPED_HR = "|cffffcc00[BananaLoot]|r Hard-Reserve-Items übersprungen (bitte manuell vergeben): %s",
        AUTO_ALL_DONE = "|cff33ff99[BananaLoot]|r Alle Items abgearbeitet.",
        AUTO_DONE_REST = "|cff33ff99[BananaLoot]|r Auto-Modus fertig. Noch %d Item(s) im Loot-Fenster offen (Hard Reserve oder ohne Haken \"Auto\") - bitte manuell vergeben.",
        UI_CHECK_AUTO = "Auto",
        UI_CHECK_AUTO_TIP = "Haken = Item wird vom Auto-Modus abgearbeitet. Ohne Haken vergibst du es selbst (manuell).",
        UI_CHECK_AUTO_HR = "Hard-Reserve-Items werden nie automatisch vergeben.",
        ASSIGN_BTN = "Zuweisen",
        ASSIGN_TIP = "Item manuell an ein Raid-Mitglied vergeben (Auswahl aus dem Raid, dann zwei Bestätigungen). Nicht bei Hard Reserve.",
        ASSIGN_HR = "|cffff5555[BananaLoot]|r Hard-Reserve-Items können nicht manuell zugewiesen werden.",
        ASSIGN_PICK_TITLE = "Item zuweisen an ...",
        ASSIGN_CONFIRM1 = "%s an %s vergeben?",
        ASSIGN_CONFIRM2 = "ZWEITE BESTÄTIGUNG:\n%s wirklich endgültig an %s vergeben?",
        UI_CHECK_BR = "BR",
        UI_CHECK_BR_TIP = "Haken = Item steht auf der Bankchar-Liste (Bankreserve): Es geht beim nächsten Auto-Durchlauf oder Drop automatisch an den BR-Looter.",
        UI_CHECK_BR_HR = "Hard-Reserve-Items können nicht auf die Bankchar-Liste. Ändern über \"Verwalten\".",
        UI_BR_SET = "|cff33ff99[BananaLoot]|r %s steht jetzt auf der Bankchar-Liste und geht automatisch an den BR-Looter.",
        UI_BR_UNSET = "|cff33ff99[BananaLoot]|r %s ist nicht mehr auf der Bankchar-Liste.",
        LFMB_EDIT_HINT = "Der Text ist bearbeitbar - ergänze, was sich nicht auswählen lässt. Eine neue Auswahl erzeugt den Text neu.",
        LFMB_TOO_LONG = "|cffff5555[BananaLoot]|r Der LFM-Text ist zu lang (%d / %d Zeichen). Bitte kürzen.",
        AUTO_PAUSED = "|cffff5555[BananaLoot]|r Auto-Modus pausiert: bitte manuell im Loot-Fenster vergeben, dann /bl auto erneut tippen um fortzufahren.",

        -- Countdown
        COUNTDOWN_10 = "[BananaLoot] Roll endet in 10 Sekunden -- bitte bald abschließen!",
        COUNTDOWN_N = "[BananaLoot] Noch %d %s!",
        SECOND_SINGULAR = "Sekunde",
        SECOND_PLURAL = "Sekunden",

        -- Slash Commands
        CMD_RESET_DONE = "|cff33ff99BananaLoot|r: Alle aktuellen Reservierungen gelöscht (SR+ Werte bleiben erhalten).",
        CMD_WIPE_DONE = "|cff33ff99BananaLoot|r: Alle SR+ Werte komplett zurückgesetzt.",
        CMD_ARF_NEED_LINK = "|cffff5555BananaLoot|r: Bitte Item per Shift-Klick anhängen, z.B. /bl arf [Item].",
        CMD_SR_NEED_LINK = "|cffff5555BananaLoot|r: Bitte Item per Shift-Klick anhängen, z.B. /bl sr [Item].",
        CMD_SR_ADDED = "|cff33ff99BananaLoot|r: %s für dich selbst reserviert.",
        CMD_SR_ADD_FAIL = "|cffff5555BananaLoot|r: Reservierung fehlgeschlagen.",
        CMD_UNSR_REMOVED = "|cff33ff99BananaLoot|r: Deine Reservierung für %s wurde entfernt.",
        CMD_UNSR_NOT_RESERVED = "|cffff5555BananaLoot|r: Du hattest dieses Item nicht reserviert.",
        CMD_HR_REMOVED = "|cff33ff99BananaLoot|r: Hard Reserve entfernt.",
        CMD_HR_REMOVE_FAIL = "|cffff5555BananaLoot|r: Item nicht gefunden oder nicht auf Hard Reserve.",
        CMD_HR_ADDED = "|cff33ff99BananaLoot|r: %s als Hard Reserve hinterlegt.",
        CMD_HR_NEED_LINK = "|cffff5555BananaLoot|r: Bitte Item per Shift-Klick anhängen, z.B. /bl hr [Item].",
        CMD_BR_ADDED = "|cff33ff99BananaLoot|r: %s als Bankreserve hinterlegt.",
        CMD_BR_REMOVED = "|cff33ff99BananaLoot|r: Bankreserve entfernt.",
        CMD_BR_REMOVE_FAIL = "|cffff5555BananaLoot|r: Item nicht gefunden oder nicht auf Bankreserve.",
        CMD_BR_NEED_LINK = "|cffff5555BananaLoot|r: Bitte Item per Shift-Klick anhängen, z.B. /bl br [Item].",
        CMD_STOPPED = "|cff33ff99BananaLoot|r: Auto-Modus / aktiver Roll gestoppt.",
        CMD_LOG_CLEARED = "|cff33ff99BananaLoot|r: Loot-Log geleert.",
        CMD_LEGEND_TEXT = "=== SLASH-BEFEHLE (Loot-Master) ===\n" ..
            "/bl                    Fenster öffnen/schließen\n" ..
            "/bl loot               Loot-Fenster öffnen/schließen\n" ..
            "/bl auto               Automatischen Loot-Durchlauf starten\n" ..
            "/bl award              Letzten Roll-Gewinner vergeben\n" ..
            "/bl arf [Item]         Offener Roll für alle (SR ausgesetzt)\n" ..
            "/bl sr [Item]          Item für dich selbst reservieren (als Loot-Master)\n" ..
            "/bl unsr [Item]        Eigene Reservierung entfernen\n" ..
            "/bl stop               Auto-Modus / laufenden Roll abbrechen\n" ..
            "/bl reset              Alle aktuellen Reservierungen löschen\n" ..
            "/bl wipeplus           Alle SR+ Werte zurücksetzen\n" ..
            "/bl export             SR-Liste exportieren\n" ..
            "/bl import             SR-Liste importieren\n" ..
            "/bl csv                SR-Liste als CSV\n" ..
            "/bl csvlog             Loot-Log als CSV\n" ..
            "/bl clearlog           Loot-Log leeren\n" ..
            "/bl options            Einstellungen öffnen\n" ..
            "/bl hr [Item]          Item als Hard Reserve markieren\n" ..
            "/bl hr remove [Item]   Hard Reserve entfernen\n" ..
            "/bl hr                 Hard-Reserve-Liste anzeigen\n" ..
            "/bl br [Item]          Item als Bankreserve markieren (auto-vergeben)\n" ..
            "/bl br remove [Item]   Bankreserve entfernen\n" ..
            "/bl br                 Bankreserve-Liste anzeigen\n" ..
            "/bl recover            SR+-Wiederherstellungsliste anzeigen\n" ..
            "/bl history            Geteilte Loot-Historie anzeigen (nur Session)\n" ..
            "/bl lfm                LFM-Fenster öffnen (Text im Weltkanal posten)\n" ..
            "/bl mini              Kleinen GL/ML-Button ein-/ausblenden (verschiebbar)\n" ..
            "/bl version           Eigene Version zeigen und abfragen, wer in der Gruppe welche Version hat\n" ..
            "/bl setup             Laufender Raid: Hard Reserve / Bankreserve / Raid-Roll bearbeiten, Drops\n" ..
            "/bl join [Code]       Raid per Raid-Code von einem anderen Loot-Master laden (Stellvertreter)\n" ..
            "/bl prefetch          Items der aktuellen Instanz jetzt vorladen\n" ..
            "/bl prefetch all      Items ALLER Instanzen im Hintergrund vorladen\n" ..
            "/bl prefetch auto on|off  Alles automatisch nach dem Login vorladen (Standard: an)\n" ..
            "/bl prefetch on|off   Automatisches Vorladen beim Betreten von Instanzen\n" ..
            "\n" ..
            "=== WHISPER-BEFEHLE (Spieler) ===\n" ..
            "sr [Item]              Item reservieren\n" ..
            "unsr [Item]            Reservierung entfernen\n" ..
            "srlist                 Eigene Reservierungen anzeigen\n" ..
            "hr / hrlist            Aktuelle Hard-Reserve-Items anzeigen\n" ..
            "\n" ..
            "=== ROLL-KATEGORIEN ===\n" ..
            "/roll                  Hauptspec (1-100)\n" ..
            "/roll 99               Off-Spec\n" ..
            "/roll 98               Transmog",

        CMD_HELP = "|cff33ff99BananaLoot|r Befehle: /bl, /bl loot, /bl auto, /bl award, /bl arf [Item], /bl sr [Item], /bl unsr [Item], /bl stop, /bl reset, /bl wipeplus, /bl export, /bl import, /bl csv, /bl csvlog, /bl clearlog, /bl options, /bl hr [Item], /bl hr remove [Item], /bl br [Item], /bl br remove [Item], /bl lfm, /bl setup, /bl join [Code], /bl mini, /bl version, /bl prefetch [all|on|off|auto on|auto off]",

        -- Optionen (Chat-Feedback)
        OPT_BONUS_SET = "|cff33ff99BananaLoot|r: SR+ Bonus pro Stufe auf +%d gesetzt.",
        OPT_BONUS_INVALID = "|cffff5555BananaLoot|r: Bitte eine gültige Zahl eingeben.",
        OPT_TIMEOUT_SET = "|cff33ff99BananaLoot|r: Roll-Timeout auf %d Sekunden gesetzt.",
        OPT_TIMEOUT_INVALID = "|cffff5555BananaLoot|r: Bitte eine gültige Zahl (mind. 5) eingeben.",
        OPT_COUNTDOWN_ON = "|cff33ff99BananaLoot|r: Chat-Countdown in den letzten Sekunden aktiviert.",
        OPT_COUNTDOWN_OFF = "|cff33ff99BananaLoot|r: Chat-Countdown deaktiviert.",
        HRL_BTN = "An HR-Looter",
        HRL_LABEL = "HR-Looter:",
        HRL_NONE = "(keiner)",
        HRL_PICK = "Auswählen...",
        HRL_PICK_TITLE = "HR-Looter wählen",
        HRL_PICK_HINT = "Hard-Reserve-Items gehen nach einem Klick und Bestätigung an diese Person.",
        HRL_CONFIRM = "%s (Hard Reserve) an %s vergeben?",
        HRL_TIP = "Hard-Reserve-Item an den HR-Looter vergeben (mit Abfrage).",
        HRL_TIP_NONE = "Kein HR-Looter gesetzt: Raid vorbereiten > 1. Hard Reserve > HR-Looter auswählen.",
        HRL_CLEAR_TIP = "HR-Looter entfernen",
        HRL_NOT_IN_GROUP = "|cffff5555[BananaLoot]|r Der HR-Looter %s ist nicht im Raid/der Gruppe.",
        OPT_LOWRR_LABEL = "Weiße/graue Items automatisch raid-rollen",
        OPT_LOWRR_HINT = "Im laufenden Raid werden weiße und graue Items beim Öffnen der Beute ohne Chat-Ansage unter dem Raid verlost (reservierte, HR- und BR-Items ausgenommen).",
        OPT_AUTOAWARD_LABEL = "Auto-Modus vergibt automatisch",
        OPT_AUTOAWARD_HINT = "Im Auto-Modus wird nach dem Gewinner kurz gewartet (3 Sekunden) und das Item dann automatisch vergeben, danach folgt der nächste Roll. Aus: der Auto-Modus wartet nach jedem Gewinner auf \"Vergeben\". Hard-Reserve-Items werden nie automatisch vergeben.",
        OPT_AUTOAWARD_ON = "|cff33ff99BananaLoot|r: Auto-Modus vergibt Gewinner automatisch: an.",
        OPT_AUTOAWARD_OFF = "|cff33ff99BananaLoot|r: Auto-Modus wartet nach jedem Gewinner auf \"Vergeben\".",
        OPT_LOOTPREVIEW_ON = "|cff33ff99BananaLoot|r: Loot-Vorschau im Raid-/Gruppenchat aktiviert.",
        OPT_LOOTPREVIEW_OFF = "|cff33ff99BananaLoot|r: Loot-Vorschau im Raid-/Gruppenchat deaktiviert.",
        OPT_LANGUAGE_SET = "|cff33ff99BananaLoot|r: Sprache umgestellt.",
        SETUP_CANCEL = "Abbrechen",
        SETUP_TITLE_NONE = "Raid-Setup",
        SETUP_CHOOSE_TITLE = "Welcher Raid wird vorbereitet?",
        SETUP_CHOOSE_TITLE_LIVE = "Für welchen Raid gilt das Setup?",
        SETUP_CHOOSE_HINT = "Grün = Raid der aktuellen Zone. Danach wählst du Hard Reserve und Raid-Roll-Items und gibst dem Raid einen Namen.",
        SETUP_TITLE = "Raid-Setup: %s",
        SETUP_TITLE_PREP = "Raid vorbereiten: %s",
        SETUP_NAME_LABEL = "Name:",
        SETUP_BTN_SAVE = "Raid speichern",
        SETUP_SAVED = "|cff33ff99BananaLoot|r: Raid vorbereitet: %s (%s, %d Hard Reserve, %d Bankreserve, %d Raid-Roll). Wähle ihn im Hauptfenster aus und starte ihn mit \"Raid starten\".",
        SETUP_HINT_HR = "Haken = Item kommt auf die Hard-Reserve-Liste (wird nie verrollt, nur manuell vergeben). Maus über ein Item zeigt den Tooltip.",
        SETUP_HINT_RR = "Haken = Item wird beim Looten automatisch per Raid-Roll unter allen Raidmitgliedern verlost. Tipp: Qualitätsfilter \"Grün\" + \"Alle\". Weiße und graue Items werden im laufenden Raid ohnehin automatisch verlost (Optionen > Automatik).",
        SETUP_QUAL_LABEL = "Qualität:",
        SETUP_QUAL_1 = "Weiß",
        SETUP_QUAL_2 = "Grün",
        SETUP_QUAL_3 = "Blau",
        SETUP_QUAL_4 = "Episch",
        SETUP_QUAL_5 = "Orange",
        SETUP_QUAL_TIP = "Filter: nur Items dieser Qualität anzeigen (mehrere möglich, keine Auswahl = alle). \"Alle\"/\"Keine\" wirken nur auf die sichtbaren Items.",
        SETUP_TEMPLATE_ASK = "Letzte Einstellungen für %s übernehmen?\n(%d Hard Reserve, %d Bankreserve, %d Raid-Roll)\n\nDu kannst sie danach noch anpassen.",
        SETUP_TEMPLATE_YES = "Ja, übernehmen",
        SETUP_TEMPLATE_NO = "Nein, leer beginnen",
        SETUP_PICK_TITLE = "Vorbereitete Raids",
        SETUP_PICK_HINT = "Raid anklicken = auswählen. Gestartet wird der ausgewählte Raid mit \"Raid starten\".",
        SETUP_PICK_EMPTY = "Noch kein Raid vorbereitet.\nMit \"Neuer Raid\" legst du einen an (auch unter Optionen > Verwaltung).",
        SETUP_PICK_NEW = "Neuer Raid",
        SETUP_PICK_START = "Raid starten",
        SETUP_PICK_QUICK = "Ohne Vorbereitung starten",
        SETUP_PICK_EDIT = "Bearbeiten",
        SETUP_PICK_DELETE = "Löschen",
        SETUP_PICK_MORE = "Mausrad: weitere Raids anzeigen (%d insgesamt)",
        SETUP_DELETE_ASK = "Vorbereiteten Raid \"%s\" löschen?",
        SETUP_SELECT_NONE = "Raid wählen...",
        SETUP_SELECT_TIP = "Klicken: vorbereitete Raids anzeigen, auswählen, bearbeiten oder löschen",
        SETUP_STARTED = "|cff33ff99BananaLoot|r: Raid %s gestartet (%d Hard Reserve, %d Bankreserve, %d Raid-Roll).",
        SETUP_BTN_OPEN_TOOLTIP = "Laufender Raid: Hard Reserve und Raid-Roll bearbeiten. Sonst: neuen Raid vorbereiten.",
        CODE_POST_TEXT = "BananaLoot Raid-Code fuer %s: %s  (SR einreichen: BananaLoot Raider, /blr sr)",
        CODE_NO_CHANNEL = "|cffff5555BananaLoot|r: Weder Raid/Gruppe noch Gilde: kein Kanal fuer den Raid-Code.",
        CODE_JOIN_SENT = "|cff33ff99BananaLoot|r: Lade Raid %s ... (Antwort kommt vom Loot-Master).",
        CODE_JOIN_DONE = "|cff33ff99BananaLoot|r: Raid %s geladen (SR von %d Spielern).",
        CODE_JOIN_FAILED = "|cffff5555BananaLoot|r: Keine Antwort fuer Code %s. Ist der Loot-Master online (Raid/Gruppe/Gilde)?",
        CODE_JOIN_EXISTS = "|cff33ff99BananaLoot|r: Raid-Code %s ist bereits vorhanden.",
        CODE_START_SR = "|cff33ff99BananaLoot|r: SR von %d Spielern aus dem Raid-Code uebernommen. SR-Liste ist jetzt gesperrt (Sperr-Button im Hauptfenster oeffnet sie wieder).",
        LEAD_EMPTY_ADDON = "Keine Spieler mit BananaLoot gefunden (Antworten kommen nach 1-2 Sekunden). Mit \"Alle anzeigen\" kannst du jeden Spieler wählen.",
        LEAD_SHOW_ALL = "Alle Spieler anzeigen",
        LEAD_SHOW_ADDON = "Nur Spieler mit BananaLoot",
        LEAD_TAG_ADDON = "BananaLoot",
        LEAD_TAG_NOADDON = "kein BananaLoot",
        LEAD_RECEIVED = "|cff33ff99BananaLoot|r: %s hat dir die Raid-Leitung übergeben. Der Raid wird per Code geladen ...",
        LEAD_RECEIVED_NOCODE = "|cff33ff99BananaLoot|r: %s hat dir die Raid-Leitung übergeben.",
        PICK_NOT_IN_GROUP = "|cffff5555BananaLoot|r: Du bist in keiner Gruppe oder keinem Raid.",
        SETPLAYER_PICK = "Aus Raid wählen",
        SETPLAYER_PICK_TITLE = "Spieler wählen",
        SETPLAYER_PICK_HINT = "Spieler aus Raid/Gruppe anklicken, der Name wird eingetragen.",
        MINI_TOOLTIP = "Loot-Methode wechseln (GL = Gruppenloot, ML = Masterloot). Ziehen verschiebt den Button.",
        MINI_ON = "|cff33ff99BananaLoot|r: GL/ML-Button eingeblendet.",
        MINI_OFF = "|cff33ff99BananaLoot|r: GL/ML-Button ausgeblendet (wieder einblenden mit /bl mini).",
        LFMB_TIME_LABEL = "Start:",
        LFMB_TIME_HINT = "Uhrzeit in der gewählten Zeitzone, z.B. 20:00. Server-Zeit wird automatisch ergänzt; ab 1 Stunde vorher steht \"starts in N min\".",
        LFMB_FREE_LABEL = "Freitext:",
        LFMB_OPEN_BTN = "Text erstellen...",
        LFMB_OPEN_TIP = "LFM-Text aus einem vorbereiteten Raid und der Suche (Rolle, Klasse, Spezialisierung) erzeugen",
        LFMB_TITLE = "LFM-Assistent",
        LFMB_RAID_LABEL = "Raid:",
        LFMB_NO_RAID = "(kein Raid)",
        LFMB_HR_CHECK = "Hard-Reserve-Items nennen",
        LFMB_ROLE_LABEL = "Gesucht:",
        LFMB_PREVIEW = "Vorschau (im Weltkanal werden die [Items] zu anklickbaren Links):",
        LFMB_LINK_NOTE = "(mit Links)",
        LFMB_ALL = "Alle",
        LFMB_NONE = "Keine",
        LFMB_APPLY = "Text übernehmen",
        LFMB_APPLY_START = "Übernehmen und LFM starten",
        LFMB_NEED_SELECTION = "Bitte mindestens eine Rolle, Klasse oder Spezialisierung wählen.",
        LFMB_APPLIED = "|cff33ff99BananaLoot|r: LFM-Text übernommen (%d Zeichen). Du kannst ihn im LFM-Fenster noch anpassen.",
        VERSION_OWN = "|cff33ff99BananaLoot|r Version %s",
        VERSION_ASKING = "|cff33ff99BananaLoot|r: Frage die Versionen in der Gruppe ab ...",
        VER_BTN = "Versionen",
        VER_WIN_TITLE = "Versionen im Raid",
        VER_HINT = "Grün = aktuell, orange = veraltet, grau = keine Antwort (Addon fehlt, oder BananaLoot vor 3.43 / Raider vor 1.2).",
        VER_COL_NAME = "Spieler",
        VER_REFRESH = "Neu abfragen",
        VER_NO_GROUP = "|cff888888Nicht in einer Gruppe/einem Raid.|r",
        VER_SUMMARY = "BananaLoot: %d aktuell, %d veraltet, %d ohne Antwort\nRaider: %d aktuell, %d veraltet, %d ohne Antwort",
        VERSION_LINE = "  %s: BananaLoot v%s",
        VERSION_LINE_RAIDER = "  %s: BananaLoot Raider v%s",
        VERSION_NONE = "  (keine anderen Antworten -- Gruppe/Raid nötig, die anderen brauchen die Version ab 3.43 bzw. Raider ab 1.2)",
        VERSION_OLDER = "  |cffff8040%s hat eine ältere Version als du|r",
        LEAD_BTN = "Raid-Lead abgeben",
        LEAD_TOOLTIP = "Raid-Leitung (und Loot-Master) an einen anderen Spieler im Raid uebergeben",
        LEAD_TITLE = "Raid-Lead abgeben",
        LEAD_HINT = "Spieler mit BananaLoot anklicken. Er wird sofort Raid-Leiter (und Loot-Master, falls du es bist) und bekommt den Raid automatisch.",
        LEAD_EMPTY = "Keine Spieler in Raid/Gruppe.",
        LEAD_CONFIRM = "Raid-Leitung an %s uebergeben?",
        LEAD_NOT_LEADER = "|cffff5555BananaLoot|r: Nur der Raid-/Gruppenleiter kann die Leitung abgeben.",
        LEAD_FAILED = "|cffff5555BananaLoot|r: Leitung konnte nicht uebergeben werden.",
        LEAD_DONE = "|cff33ff99BananaLoot|r: Raid-Leitung an %s uebergeben.",
        LEAD_DONE_ML = "|cff33ff99BananaLoot|r: Raid-Leitung und Loot-Master an %s uebergeben.",
        SETUP_PICK_JOIN = "Code laden",
        SETUP_PICK_CODE = "Code posten",
        SETUP_PICK_SR_OPEN = "SR offen",
        SETUP_PICK_SR_CLOSED = "SR zu",
        SETUP_PICK_SR_TIP = "SR-Einreichung ueber den Raid-Code auf-/zusperren",
        SETUP_PICK_CODE_TIP = "Raid-Code im Raid-/Gruppen-/Gildenchat posten",
        SETUP_STATE_OPEN = "offen",
        SETUP_STATE_CLOSED = "zu",
        SETUP_JOIN_ASK = "Raid-Code des Loot-Masters eingeben (z.B. MC-7K3Q):",
        SETUP_TAB_BR = "4. Bankreserve",
        SETUP_HINT_BR = "Haken = Item geht automatisch an den Bankreserve-Looter (\"BR-Looter setzen\"), z.B. für die Gildenbank. Wird nie verrollt oder angekündigt.",
        SETUP_COUNT_BR = "Bankreserve: %d gewählt",
        SETUP_TAG_RR = "Raid-Roll",
        SETUP_TAB_HR = "1. Hard Reserve",
        SETUP_TAB_SR = "2. Soft Reserve",
        SETUP_TAB_RR = "3. Raid-Roll",
        SETUP_TAB_DROPS = "Drops",
        SETUP_HINT_SR = "Soft Reserve: Spieler reservieren per Flüsterbefehl oder du importierst die Liste von raidres.top.",
        SETUP_HINT_DROPS = "Im laufenden Raid gefallene Items. Versehentlich normal gerollt? Per Klick künftig als Raid-Roll-Item setzen.",
        SETUP_ALL_BOSSES = "Alle Bosse",
        SETUP_SEARCH = "Suche:",
        SETUP_COUNT_HR = "Hard Reserve: %d gewählt",
        SETUP_COUNT_RR = "Raid-Roll: %d gewählt",
        SETUP_COUNT_DROPS = "%d Drops",
        SETUP_TAG_HR = "Hard Reserve",
        SETUP_TAG_BR = "Bankreserve",
        SETUP_BTN_ALL = "Alle",
        SETUP_BTN_NONE = "Keine",
        SETUP_BTN_BACK = "Zurück",
        SETUP_BTN_NEXT = "Weiter",
        SETUP_BTN_APPLY = "Anwenden & schließen",
        SETUP_SR_TEXT = "SR wird nicht hier ausgewählt: Spieler schicken dir \"sr [Item]\" per Flüsterbefehl, oder du importierst die Liste von raidres.top (Seite im Browser öffnen, Export kopieren, im Import-Fenster einfügen). Hard-Reserve-Items aus Schritt 1 können nicht reserviert werden.",
        SETUP_SR_COUNT = "Aktuell reservierte Items: %d",
        SETUP_OV_NOTE = "Übersicht der aktuellen Listen (nach einem Import hier prüfen):",
        SETUP_OV_HR = "Hard Reserve (%d)",
        SETUP_OV_SR = "Soft Reserve (%d Items, %d Spieler)",
        SETUP_OV_RR = "Raid-Roll (%d)",
        SETUP_OV_BR = "Bankreserve (%d)",
        SETUP_OV_NONE = "(keine)",
        SETUP_SR_IMPORT = "SR importieren (raidres.top)",
        SETUP_SR_OPEN = "SR-Fenster öffnen",
        SETUP_DROPS_SIDE = "Hier erscheinen alle Items, die in diesem Raid gedroppt sind (neueste zuerst).",
        SETUP_DROPS_EMPTY = "Noch keine Drops in diesem Raid.",
        SETUP_DROPS_BTN = "Künftig Raid-Roll",
        SETUP_DROPS_DONE = "Ist Raid-Roll",
        SETUP_DROPS_MSG = "|cff33ff99BananaLoot|r: %s %s",
        SETUP_DROPS_MSG_TPL = "ab jetzt Raid-Roll und beim nächsten %s-Start vorausgewählt.",
        SETUP_DROPS_MSG_NOTPL = "ab jetzt Raid-Roll (kein Raid gewählt, daher keine Vorlage gespeichert).",
        SETUP_APPLIED = "|cff33ff99BananaLoot|r: Raid-Setup %s übernommen: %d Hard Reserve, %d Bankreserve, %d Raid-Roll.",
        SETUP_TIP_ILVL = "Item-Level %d",
        SETUP_TIP_UNCACHED = "Details noch nicht im Client-Cache. Sie werden beim Betreten der Instanz geladen.",
        SETUP_BTN_OPEN = "Raid-Setup",
        SETUP_PICK_ROW = "%s  |  %d HR, %d BR, %d Raid-Roll  |  SR: %d (%s)",
        PREFETCH_START_ALL = "|cff33ff99BananaLoot|r: Lade %d Items aller Instanzen im Hintergrund vor (ca. %d Min.) ...",
        PREFETCH_PROGRESS = "|cff33ff99BananaLoot|r: Item-Cache: %d%% (%d/%d)",
        PREFETCH_SUMMARY = "|cff33ff99BananaLoot|r: Item-Cache für %s fertig: %d von %d Items sind jetzt im Client.",
        PREFETCH_UNANSWERED = "|cff33ff99BananaLoot|r: %d Items hat der Server nicht beantwortet. Das ist unkritisch: Name, Farbe und Icon kommen aus der mitgelieferten Item-Datenbank. Neuer Versuch in 3 Tagen oder mit /bl prefetch.",
        PREFETCH_SUMMARY_ALL = "|cff33ff99BananaLoot|r: Item-Cache fertig: %d von %d Items sind jetzt im Client, %d hat der Server nicht beantwortet (Anzeige nutzt die mitgelieferte Datenbank).",
        PREFETCH_ALL_RUNNING = "|cff33ff99BananaLoot|r: Das Vorladen aller Items läuft bereits.",
        PREFETCH_ALL_KNOWN_ALL = "|cff33ff99BananaLoot|r: Alle Items sind dem Client bereits bekannt oder wurden kürzlich angefragt. Mit /bl prefetch all erzwingst du einen neuen Durchlauf.",
        PREFETCH_AUTO_ON = "|cff33ff99BananaLoot|r: Alle Items nach dem Login automatisch vorladen: an.",
        PREFETCH_AUTO_OFF = "|cff33ff99BananaLoot|r: Alle Items nach dem Login automatisch vorladen: aus.",
        TIP_ILVL = "Gegenstandsstufe %d",
        TIP_REQLEVEL = "Benötigt Stufe %d",
        TIP_WEAPON_DMG = "%s - %s Schaden",
        TIP_WEAPON_SPEED = "Tempo %s",
        TIP_WEAPON_DPS = "(%s Schaden pro Sekunde)",
        TIP_OFFLINE = "(Daten aus der BananaLoot-Datenbank, der Client kennt das Item noch nicht)",
        PREFETCH_START = "|cff33ff99BananaLoot|r: Lade %d unbekannte Items für %s vor...",
        PREFETCH_DONE = "|cff33ff99BananaLoot|r: Item-Cache für %s fertig (%d Items geladen).",
        PREFETCH_NO_DATA = "|cff33ff99BananaLoot|r: Keine Loot-Daten für '%s' (keine bekannte Instanz).",
        PREFETCH_ALL_KNOWN = "|cff33ff99BananaLoot|r: Alle Items für %s sind dem Client bereits bekannt.",
        PREFETCH_ON = "|cff33ff99BananaLoot|r: Item-Vorladen beim Betreten von Instanzen aktiviert.",
        PREFETCH_OFF = "|cff33ff99BananaLoot|r: Item-Vorladen beim Betreten von Instanzen deaktiviert.",
        IMPORT_SUCCESS = "|cff33ff99BananaLoot|r: %d Item-Reservierung(en) und %d Hard-Reserve-Eintrag/Einträge importiert.",
        IMPORT_DROPPED_WARNING = "|cffffcc00BananaLoot|r: %d Reservierung(en) wegen des aktuellen SR-Limits (max. %d pro Spieler) beim Import verworfen.",
        WIN_IMPORT_RAIDRES_BTN = "raidres.top",
        IMPORT_RAIDRES_EMPTY = "|cffff5555BananaLoot|r: Bitte zuerst den Export-Text von raidres.top einfügen.",
        IMPORT_RAIDRES_BASE64_FAILED = "|cffff5555BananaLoot|r: Konnte den Text nicht als Base64 dekodieren. Bitte den kompletten Export-Text unverändert einfügen.",
        IMPORT_RAIDRES_JSON_FAILED = "|cffff5555BananaLoot|r: Konnte die dekodierten Daten nicht als JSON lesen. Bitte prüfen, ob der Export-Text vollständig kopiert wurde.",
        IMPORT_RAIDRES_NO_ENTRIES = "|cffff5555BananaLoot|r: Im Export wurden keine bekannten Felder gefunden. Das raidres.top-Format wird evtl. noch nicht korrekt erkannt -- bitte Rückmeldung geben, damit das angepasst werden kann.",
        IMPORT_RAIDRES_SUCCESS = "|cff33ff99BananaLoot|r: raidres.top-Import: %d Item-Reservierung(en) und %d Hard-Reserve-Eintrag/Einträge übernommen.",
        IMPORT_RAIDRES_UNMATCHED_WARNING = "|cffffcc00BananaLoot|r: Folgende importierte Namen wurden nicht im aktuellen Raid/der Gruppe gefunden (evtl. Tippfehler): %s",
        IMPORT_RAIDRES_HR_SKIPPED_WARNING = "|cffffcc00BananaLoot|r: %d Reservierung(en) wegen Hard Reserve übersprungen: %s",
        IMPORT_RAIDRES_WHISPERS = "|cff33ff99BananaLoot|r: %d Whisper an betroffene Spieler werden gesendet.",
        IMPORT_RAIDRES_WHISPER_SKIPPED = "|cffffcc00BananaLoot|r: Kein Whisper (nicht im Raid/der Gruppe): %s",
        ALIAS_LIST_LINE = "|cff33ff99BananaLoot|r: %s -> %s",
        ALIAS_LIST_EMPTY = "|cff33ff99BananaLoot|r: Keine Namens-Zuordnungen gespeichert.",
        ALIAS_REMOVED = "|cff33ff99BananaLoot|r: Zuordnung für %s entfernt.",
        ALIAS_REMOVE_FAIL = "|cffffcc00BananaLoot|r: Keine Zuordnung für diesen Namen gefunden (/bl alias list).",
        ALIAS_SET = "|cff33ff99BananaLoot|r: %s wird künftig als %s behandelt, vorhandene Reservierungen wurden übertragen.",
        WIN_ALIAS_TITLE = "Namen zuordnen",
        WIN_ALIAS_HINT = "Diese Namen mit Reservierung sind nicht im Raid/der Gruppe. Ordne sie dem richtigen Raider zu; die Zuordnung wird für künftige Importe gespeichert.",
        ALIAS_BTN_SUGGEST = "Vorschlag",
        ALIAS_BTN_PICK = "Wählen",
        ALIAS_EMPTY = "|cff888888(alle Namen zugeordnet)|r",
        ALIAS_OVERFLOW = "+%d weitere nicht angezeigt",
        ALIAS_PICK_TITLE = "Raider für %s wählen",
        ALIAS_REMOVED_NOTRACK = "|cffffcc00BananaLoot|r: Diese ältere Zuordnung hatte keine Aufzeichnung - bereits übertragene Reservierungen bleiben beim Ziel. Ein erneuter raidres.top-Import stellt sie wieder her.",
        ALIAS_REVERTED = "|cff33ff99BananaLoot|r: %d Reservierung(en) zurück auf %s übertragen.",
        WIN_ALIASMGR_TITLE = "Gespeicherte Zuordnungen",
        WIN_ALIASMGR_HINT = "Importname -> Ingame-Name. Mit Entfernen wird die Zuordnung gelöscht und die übertragenen Reservierungen gehen zurück an den Importnamen.",
        ALIASMGR_BTN_REMOVE = "Entfernen",
        ALIASMGR_BTN_OPEN = "Zuordnungen verwalten",
        ALIASMGR_SELF_WARN = " |cffff8800(du selbst!)|r",
        UI_BTN_ALIAS_MANAGE = "Namens-Zuordnungen",
        WIN_ALIAS_SOLO_HINT = "Du bist in keiner Gruppe. Prüfe die Namen: passt der Name, auf OK klicken; sonst den richtigen Namen eintragen und OK klicken (wird für künftige Importe gespeichert).",
        ALIAS_SOLO_OK = "OK",
        ALIAS_SOLO_DONE = "|cff33ff99OK|r",
        IMPORT_RAIDRES_SOLO_HINT = "|cffffcc00BananaLoot|r: Du bist in keiner Gruppe - bitte die importierten Namen im folgenden Fenster prüfen.",
        ALIAS_SELF_POPUP = "Wirklich %s dir selbst (%s) zuordnen?\nDeine eigenen Reservierungen werden mit denen dieses Namens vermischt.",
        ALIAS_SELF_YES = "Ja, zuordnen",
        RAID_BTN_START = "Raid starten",
        RAID_BTN_STOP = "Raid beenden",
        RAID_BTN_START_TOOLTIP = "Startet den Raid: erfasst alle aktuellen Raid-Mitglieder als Teilnehmer (später Eingeladene kommen automatisch dazu) und startet die Zeitmessung.",
        RAID_BTN_STOP_TOOLTIP = "Beendet den Raid und hebt auf Wunsch SR+ für alle Teilnehmer an.",
        RAID_MENU_TOOLTIP = "Menü ein-/ausklappen",
        OPT_UBRS_LABEL = "UBRS als Test-Raid aktivieren",
        OPT_UBRS_HINT = "Schaltet Upper Blackrock Spire als Raid frei: Boss-Ansagen (wenn Raidlead aktiv) und Auto-Masterloot gelten dann auch für die UBRS-Bosse. Standard: aus.",
        RAID_BTN_AUTOML_ON = "Auto-ML bei Boss: |cff33ff33An|r",
        RAID_BTN_AUTOML_OFF = "Auto-ML bei Boss: |cffff4444Aus|r",
        POOL_DISENCHANT = "Disenchant",
        AWARD_BANK_AUTO_TO = "|cff33ff99[BananaLoot]|r %s automatisch an %s vergeben (Bankreserve).",
        AWARD_BANK_AUTO_TO_FAILED = "|cffff5555[BananaLoot]|r %s ist Bankreserve für %s, konnte aber nicht automatisch zugewiesen werden -- bitte manuell looten.",
        DE_NOT_SET = "|cffff5555[BananaLoot]|r Es ist kein Disenchanter gesetzt (Seitenmenü > Disenchanter setzen).",
        DE_ANNOUNCE = "%s geht an %s (Disenchant).",
        UI_BTN_DISENCHANT = "Disenchant",
        UI_WINNER_LABEL = "Gewinner: %s",
        UI_DE_LABEL = "Disenchanter: %s",
        UI_DE_NOT_SET_LABEL = "|cffff5555Kein Disenchanter gesetzt|r",
        RAID_BTN_SYNC = "Raider-Sync",
        RAID_BTN_SYNC_TIP = "Schickt die SR+-Übersicht aller vorbereiteten Raids an BananaLoot Raider (Raid/Gruppe und Gilde), damit alle sehen, wer was reserviert hat.",
        RAID_BTN_IO = "Discord Export/Import",
        RAID_BTN_IO_TIP = "Exportiert einen Raid (Name, Spieler mit SR und SR+, HR/BR/Raid-Roll-Liste, Zeitstempel) als Text für einen geschützten Discord-Kanal bzw. importiert so einen Text.",
        IO_TITLE = "Raid Export / Import (Discord)",
        IO_REFRESH = "Neu exportieren",
        IO_HINT = "Export: Text kopieren (Strg+A, Strg+C), jede Zeile als eigene Discord-Nachricht. Import: Text(e) hier einfügen und Importieren klicken.",
        IO_IMPORT = "Importieren",
        IO_CLOSE = "Schließen",
        IO_NORAID = "Kein vorbereiteter Raid vorhanden.",
        IO_EXPORTED = "Export erstellt, Stand %s.",
        IO_ERR_EMPTY = "Das Textfeld ist leer - bitte den Export aus Discord einfügen.",
        IO_ERR_INCOMPLETE = "Export unvollständig: %d von %d Teilen gefunden. Bitte alle Zeilen einfügen.",
        IO_ERR_CHECKSUM = "Prüfsumme stimmt nicht - der Text wurde beim Kopieren verändert oder abgeschnitten.",
        IO_ERR_FORMAT = "Das ist kein BananaLoot-Raid-Export.",
        IO_OLDER = "Nicht importiert: der Export (Stand %s) ist nicht neuer als dein lokaler Raid (Stand %s).",
        IO_CONFIRM_NEW = "Raid \"%s\" als NEUEN Raid importieren?\n\n%d Spieler, %d Reservierungen\nStand des Exports: %s",
        IO_CONFIRM_REPLACE = "Raid \"%s\" importieren und deinen lokalen Stand ERSETZEN?\n\n%d Spieler, %d Reservierungen\nExport: %s\nDein Stand: %s",
        IO_DONE_NEW = "Raid \"%s\" importiert (%d Spieler) und neu angelegt.",
        IO_DONE_REPLACED = "Raid \"%s\" importiert (%d Spieler), lokaler Stand ersetzt.",
        SRS_SENT = "|cff33ff99BananaLoot|r: Raider-Sync: %d Raid(s), %d Item(s) gesendet (%d Kanal/Kanäle).",
        SRS_NOGROUP = "|cffffcc00BananaLoot|r: Raider-Sync: weder in einer Gruppe noch in einer Gilde - nichts gesendet.",
        SRS_NORAID = "|cffffcc00BananaLoot|r: Raider-Sync: kein vorbereiteter Raid vorhanden.",
        OPT_SRSYNC_LABEL = "SR+-Übersicht automatisch an Raider senden",
        OPT_SRSYNC_HINT = "Sendet die SR+-Übersicht des aktiven Raids beim Raid-Start (Raid und Gilde) und bei Änderungen (nur Raid/Gruppe, höchstens alle 40 Sekunden) an BananaLoot Raider. Mit dem Knopf \"Raider-Sync\" im Seitenmenü schickst du alle Raids.",
        RAID_BTN_SET_DE = "Disenchanter setzen",
        RAID_BTN_SET_BR = "BR-Looter setzen",
        SETPLAYER_DE_TITLE = "Disenchanter setzen",
        SETPLAYER_BR_TITLE = "BR-Looter setzen",
        SETPLAYER_DE_HINT = "Dieser Spieler erhält Items, für die niemand gerollt hat, sobald du im Loot-Fenster auf \"Disenchant\" klickst.",
        SETPLAYER_BR_HINT = "Dieser Spieler erhält automatisch alle Items der Bankreserve-Liste. Ohne Einstellung bist du es selbst.",
        SETPLAYER_CURRENT = "Aktuell: %s",
        SETPLAYER_DE_NONE = "Aktuell: nicht gesetzt",
        SETPLAYER_BR_NONE = "Aktuell: du selbst (Standard)",
        SETPLAYER_SAVE = "Speichern",
        SETPLAYER_CLEAR_DE = "Entfernen",
        SETPLAYER_CLEAR_BR = "Auf Standard",
        SETPLAYER_NEED_NAME = "|cffff5555[BananaLoot]|r Bitte einen Spielernamen eingeben.",
        SETPLAYER_NOT_IN_GROUP = "|cffffcc00[BananaLoot]|r Achtung: %s ist aktuell nicht im Raid/der Gruppe. Bitte die Schreibweise prüfen.",
        SETPLAYER_DE_DONE = "|cff33ff99[BananaLoot]|r Disenchanter gesetzt: %s",
        SETPLAYER_BR_DONE = "|cff33ff99[BananaLoot]|r BR-Looter gesetzt: %s",
        SETPLAYER_DE_CLEARED = "|cff33ff99[BananaLoot]|r Disenchanter entfernt.",
        SETPLAYER_BR_CLEARED = "|cff33ff99[BananaLoot]|r BR-Looter zurückgesetzt (Standard: du selbst).",
        RAID_STARTED = "|cff33ff99BananaLoot|r: Raid gestartet, %d Teilnehmer erfasst.",
        RAID_ENDED = "|cff33ff99BananaLoot|r: Raid beendet. Dauer %s, %d Teilnehmer. SR+ bei %d Reservierungen erhöht.",
        RAID_ENDED_NO_RAISE = "|cff33ff99BananaLoot|r: Raid beendet. Dauer %s, %d Teilnehmer. SR+ wurde nicht erhöht.",
        RAID_TIMER_TEXT = "Raid läuft: %s  (%d Teilnehmer)",
        RAID_POPUP_END_TEXT = "Möchtest du den Raid wirklich beenden?",
        NORAID_POPUP_TEXT = "|cffff5555Es läuft kein Raid in BananaLoot!|r\n\nOhne \"Raid starten\" werden Teilnehmer, SR+ und die Raid-Zählung (BananaGuild) nicht erfasst. Jetzt starten?",
        NORAID_POPUP_START = "Raid starten",
        NORAID_POPUP_LATER = "Später",
        NORAID_CHAT = "|cff33ff99BananaLoot|r: |cffff5555Es läuft kein Raid!|r Teilnehmer, SR+ und die Raid-Zählung (BananaGuild) werden nicht erfasst. Starten: Raid-Menü > Raid starten.",
        RAID_POPUP_RAISE_TEXT = "SR+ für alle %s Raider anheben?\n\nJede nicht erwürfelte SR der Teilnehmer wird um 1 erhöht.",
        RAID_POPUP_RAISE_YES = "Ja, SR+ anheben",
        RAID_POPUP_RAISE_NO = "Nein, ohne Erhöhung",
        OPT_TAB_STATS = "Statistik",
        STATS_OVERVIEW_RAIDS = "Raids: %d   Gesamtdauer: %s   Ø Dauer: %s   Ø Teilnehmer: %s",
        STATS_OVERVIEW_LOOT = "Items vergeben: %d   (MS %d / OS %d / TM %d / Raid Roll %d / Manuell %d)",
        STATS_NO_DATA = "Noch keine aufgezeichneten Raids. Starte einen mit Raid starten im Menü des SR-Fensters.",
        STATS_SEC_RAIDS = "RAIDS (neueste zuerst)",
        STATS_RAID_LINE = "#%d %s  %s  %d Teiln.  %d Items  %s",
        STATS_RAID_RAISED = "SR+: %d erhöht",
        STATS_RAID_NORAISE = "ohne SR+",
        STATS_RAID_RUNNING = "läuft",
        STATS_SEC_LOOT = "LOOT-RANGLISTE (Top 10)",
        STATS_LOOT_LINE = "%d. %s - %d  (MS %d / OS %d / TM %d)",
        STATS_SEC_ATT = "ANWESENHEIT",
        STATS_ATT_LINE = "%s  %d/%d  %s %d%%",
        STATS_SEC_SRPLUS = "HÖCHSTE SR+ (Top 10)",
        STATS_SRPLUS_LINE = "%d. %s - %s - SR+ %d",
        STATS_PLAYERS_LABEL = "Raider (Klick für Details):",
        STATS_DETAIL_HINT = "Wähle links einen Raider.",
        STATS_DETAIL_ATT = "Raids dabei: %d von %d (%d%%)",
        STATS_DETAIL_ITEMS = "Items erhalten: %d",
        STATS_DETAIL_SPLIT = "MS: %d   OS: %d   TM: %d",
        STATS_DETAIL_OTHER = "Raid Roll: %d   Manuell: %d",
        STATS_DETAIL_RAIDS = "Raids:",
        STATS_DETAIL_NONE = "keinem aufgezeichneten Raid zugeordnet",
        OPT_RR_LABEL = "Round Robin für Main-Spec (bei laufendem Raid)",
        OPT_RR_HINT = "Aktiv, solange ein Raid läuft (Raid starten). Jedes über einen MS-Roll gewonnene Item (ohne SR) erhöht die RR-Stufe des Spielers. Bei MS-Rolls hat automatisch die niedrigste RR Vorrang, erst bei gleicher RR entscheidet der Wurf. Off-Spec zählt weiterhin weniger als jeder MS-Wurf. Mit Raid beenden wird alles zurückgesetzt.",
        RR_ROLL_INFO = "Round Robin: %s (RR %d) gewertet. Nicht gewertet wegen höherer RR: %s",
        RR_WIN_COUNT = "|cff33ff99BananaLoot|r: Round Robin: %s hat jetzt RR %d.",
        RR_STATE_ON = "aktiv",
        RR_STATE_OFF_OPTION = "aus (Option deaktiviert)",
        RR_STATE_NO_RAID = "inaktiv (kein Raid läuft)",
        RR_STATUS_HEADER = "|cff33ff99BananaLoot|r Round Robin: %s",
        RR_STATUS_LINE = "  %s: RR %d",
        RR_STATUS_EMPTY = "  Noch keine MS-Gewinne in diesem Raid.",
        RR_RESET_DONE = "|cff33ff99BananaLoot|r: Round Robin zurückgesetzt.",
        RR_RESET_NO_RAID = "|cffffcc00BananaLoot|r: Kein Raid läuft, nichts zurückzusetzen.",
        RR_RAID_START_ACTIVE = "|cff33ff99BananaLoot|r: Round Robin für Main-Spec ist aktiv.",
        UI_STATUS_RR = " |cffffcc00[RR %d | %d nicht gewertet]|r",
        UI_BTN_RAIDLEAD = "Raidlead-Fenster",
        UI_BTN_RAIDLEAD_TOOLTIP = "Öffnet das Raidlead-Fenster: Ansagen für Raidstart, Bosse und Raidende pro Raid bearbeiten.",
        RL_TITLE = "Raidlead - Ansagen",
        RL_ENABLE = "Automatische Raidlead-Ansagen aktivieren",
        RL_SENDER_LABEL = "Absender (leer = nur Raidleiter):",
        RL_DELAY_LABEL = "Nachricht 2 automatisch nach (Sek., 0 = nur Button):",
        RL_HINT = "Es sendet nur der Raidleiter oder der eingetragene Absender. Jede Boss-Ansage wird pro Raid nur einmal gepostet (auch andere BananaLoot-Clients werden informiert). Die Boss-Texte erscheinen NICHT im Chat, sondern als Info-Fenster bei Spielern mit BananaLoot Raider (jeder sieht nur die Erklärung seiner Rolle). Feld 1 geht beim ersten Anvisieren raus, Feld 2 per Button oder Verzögerung.",
        RL_GENERAL = "Allgemein",
        RL_GENERAL_NOTE = "Fallback für Raids ohne eigenen Text.",
        RL_UNVERIFIED = "Zonen-/Bossnamen dieses Raids sind nicht im Spiel geprüft.",
        RL_WELCOME = "Willkommensnachricht (bei Raid starten)",
        RL_TRASH = "Trash-Hinweise (direkt danach)",
        RL_ENDING = "Abschlussnachricht (bei Raid beenden)",
        RL_BTN_CHAT = "In Chat",
        RL_BTN_CHAT_TIP = "Diesen Text jetzt in den Raid-/Gruppenchat posten (im Testlauf: Say).",
        RL_BTN_TEST = "Testlauf (Say)",
        RL_BTN_TEST_STOP = "Test stoppen",
        RL_BTN_TEST_TIP = "Postet alle Nachrichten dieses Raids nacheinander im SAY-Chat (nur ein Test, nicht im Raidchat).",
        RL_CHAT_NOGROUP = "|cffffcc00BananaLoot|r: Nicht in einer Gruppe/einem Raid - kein Raidchat zum Posten.",
        RL_CHAT_EMPTY = "|cffffcc00BananaLoot|r: Der Text ist leer.",
        RL_CHAT_TOO_LONG = "|cffff5555BananaLoot|r: Der Text ist zu lang (%d / 255 Zeichen) und wird nicht gepostet.",
        RL_TEST_HEADER = "[BananaLoot Testlauf] %s",
        RL_TEST_STARTED = "|cff33ff99BananaLoot|r: Testlauf: %d Zeilen für %s werden im Say-Chat gepostet ...",
        RL_TEST_DONE = "|cff33ff99BananaLoot|r: Testlauf beendet.",
        RL_TEST_STOPPED = "|cffffcc00BananaLoot|r: Testlauf gestoppt.",
        RL_POPUP_SEND1 = "Text 1 in Chat",
        RL_POPUP_SEND2 = "Text 2 in Chat",
        RL_POPUP_SENT = "|cff33ff99gesendet|r",
        RL_POPUP_CHANNEL = "Kanal: %s (zusätzlich zum Raider-Fenster)",
        RL_POPUP_OPT = "Popup mit Chat-Knöpfen beim Anvisieren eines Bosses",
        RL_CH_SAY = "Say (Test)",
        RL_CH_RAID = "Raid",
        RL_CH_PARTY = "Gruppe",
        UI_BTN_RAIDER_TEST = "Raider-Boss-Test",
        UI_BTN_RAIDER_TEST_TIP = "Öffnet in BananaLoot Raider die Boss-Übersicht des Testlaufs: jeden Boss anklicken zeigt sein Info-Fenster, wie es ein Raider sieht. Nur während des BananaLoot-Testlaufs.",
        RAIDER_TEST_NEED_RUN = "|cffffcc00BananaLoot|r: Der Raider-Boss-Test geht nur während des Testlaufs. Starte zuerst \"Testlauf starten\".",
        RAIDER_TEST_NO_RAIDER = "|cffffcc00BananaLoot|r: BananaLoot Raider ist nicht (in einer neuen Version) geladen.",
        RL_BTN_SEND2 = "Senden 2",
        RL_BTN_SEND1 = "Senden 1",
        RL_BTN_RESET = "Auf Standard",
        RL_RESET_CONFIRM = "Alle Texte dieses Raids auf die Standardtexte zurücksetzen?",
        RL_ANNOUNCING = "|cff33ff99BananaLoot|r: Raidlead-Ansage für %s wird gesendet.",
        RL_CANNOT_SEND = "|cffffcc00BananaLoot|r: Senden nicht möglich (nicht in Gruppe oder nicht der eingestellte Absender/Raidleiter).",
        RL_RESET_POSTED = "|cff33ff99BananaLoot|r: Raidlead-Merker zurückgesetzt, Bosse werden erneut angesagt.",
        OPT_RL_ENABLE_LABEL = "Raidlead-Ansagen (Funktion aktivieren)",
        OPT_RL_ENABLE_HINT = "Schaltet das gesamte Raidlead-Feature ein: Fenster, Ansagen bei Raid starten/beenden und beim Anvisieren von Bossen. Standard: aus.",
        RL_DISABLED = "|cffffcc00BananaLoot|r: Raidlead ist deaktiviert (Optionen > Verwaltung > Raidlead-Ansagen aktivieren).",
        WHISPER_RAIDRES_REPLACED = "BananaLoot: Deine SR Reservierung %s wurde durch externen Raidres.top Import überschrieben. Neu auf SR: %s mit SR+ %d. Bitte melden, wenn das nicht passt.",
        WHISPER_RAIDRES_REMOVED = "BananaLoot: %s wurde durch externen Raidres.top Import aus deiner SR entfernt. Bitte melden, wenn das nicht passt.",
        OPT_RAIDRES_SRPLUS_LABEL = "Raidres.top-SR+ hat Vorrang",
        OPT_RAIDRES_SRPLUS_HINT = "Aus (Standard): Beim Raidres.top-Import bleibt dein lokales SR+ erhalten, wenn das Item schon reserviert ist. An: ein von raidres.top gelieferter SR+ Wert (größer 0) überschreibt das lokale SR+.",
        IMPORT_RAIDRES_SHOW_RAW = "Rohdaten anzeigen",
        IMPORT_FAIL = "|cffff5555BananaLoot|r: Import fehlgeschlagen - Text ungültig oder unvollständig kopiert.",
        IMPORT_OLD_WARNING = "|cffffcc00BananaLoot|r: Achtung - diese SR-Liste ist bereits %d Minute(n) alt. Möglicherweise wurden seitdem Items vergeben.",
        MANAGE_ADD_WARNING = "|cffffcc00BananaLoot|r: Hinweis - '%s' wurde hinzugefügt, ist aber aktuell nicht im Raid/der Gruppe. Bitte Schreibweise prüfen.",
        HR_REMOVED_LIST = "|cff33ff99BananaLoot|r: %s von Hard Reserve entfernt.",

        -- Hauptfenster (UI)
        UI_TITLE = "BananaLoot - SoftReserve / SR+",
        UI_TITLE_LOOT = "BananaLoot - Loot",
        UI_HINT = "Spieler reservieren per Whisper: |cffffff00sr [Item]|r  /  |cffffff00unsr [Item]|r",
        UI_BTN_OPEN_LOOT = "Loot-Fenster",
        UI_BTN_OPEN_LOOT_TOOLTIP = "Öffnet das separate Loot-Fenster (öffnet sich auch automatisch, sobald Loot verfügbar ist).",
        UI_BTN_NEW_RAID = "Neuer Raid",
        UI_BTN_WIPE = "SR+ komplett leeren",
        UI_BTN_EXPORT = "Export",
        UI_BTN_IMPORT = "Import",
        UI_BTN_SAVE_RAID = "Raid speichern",
        UI_BTN_LOAD_RAID = "Raid laden",
        UI_BTN_OPTIONS = "Optionen",
        UI_BTN_CSV_SR = "CSV: SR-Liste",
        UI_BTN_CSV_LOG = "CSV: Loot-Log",
        UI_BTN_CLEAR_LOG = "Log leeren",
        UI_POPUP_RESET_TEXT = "Alle aktuellen SR-Reservierungen löschen? (SR+ Werte bleiben erhalten)",
        UI_POPUP_YES = "Ja",
        UI_POPUP_CANCEL = "Abbrechen",
        UI_POPUP_WIPE_TEXT = "ALLE SR+ Werte ALLER Spieler unwiderruflich löschen? Das kann nicht rückgängig gemacht werden!",
        UI_POPUP_WIPE_YES = "Ja, komplett leeren",
        UI_OVERFLOW = "|cffff5555%d weitere Item(s) werden nicht angezeigt (Limit %d)|r",
        UI_BTN_MANAGE = "Verwalten",
        UI_CHECK_RAIDROLL = "Raid-Roll",
        UI_CHECK_RAIDROLL_TIP = "Haken = Item steht auf der Raid-Roll-Liste: Es wird beim Start des Auto-Modus (oder beim nächsten Öffnen der Beute) ohne Roll unter dem Raid verlost.",
        UI_CHECK_RAIDROLL_HR = "Dieses Item ist Hard Reserve und wird nie verlost. Ändern über \"Verwalten\".",
        UI_RAIDROLL_SET = "|cff33ff99BananaLoot|r: %s steht jetzt auf der Raid-Roll-Liste (wird im Auto-Modus automatisch verlost).",
        UI_RAIDROLL_UNSET = "|cff33ff99BananaLoot|r: %s ist nicht mehr auf der Raid-Roll-Liste.",
        UI_BTN_MANAGE_TIP = "Reservierungen dieses Items ansehen und ändern, Gewinner von Hand eintragen",
        UI_BTN_ROLL_TIP = "Roll für dieses Item starten (mit SR: nur die Reservierer dürfen würfeln)",
        UI_BTN_ARF_TIP = "Frei-Roll: offener Roll für ALLE, die SR werden für diesen Roll ausgesetzt",
        UI_BTN_ROLL = "Roll starten",
        UI_BTN_ARF = "Frei-Roll",
        UI_BTN_AWARD = "Vergeben",
        UI_TAG_HR = " |cffff5555[HR]|r",
        UI_TAG_SR = " |cffffcc00[SR]|r",
        UI_TAG_OPEN = " |cff88ff88[Offen]|r",
        UI_QTY = " |cff88ccff(x%d)|r",
        UI_NO_RESERVATIONS = "|cff888888(offen für alle -- noch keine Reservierungen)|r",
        UI_PLAYERS_MORE = " |cff888888(+%d weitere)|r",
        UI_STATUS_HR = "|cffff5555Hard Reserve -- nur manuelle Vergabe über \"Verwalten\"|r",
        UI_STATUS_WAITING = "Warte auf: %s",
        UI_STATUS_EVALUATING = "Werte aus...",
        UI_STATUS_OPEN_TIMEOUT = "Roll offen (kein festes Ende, siehe Timeout)",
        UI_STATUS_WINNER = "Gewinner (%s): %s (Wurf %d, Wertung %d)",
        UI_STATUS_NOBODY_ROLLED = "|cffff5555Niemand hat gerollt.|r",

        -- Optionsfenster
        OPT_BONUS_LABEL = "SR+ Bonus pro Stufe (Standard: 10):",
        OPT_SAVE_BTN = "Speichern",
        OPT_BONUS_HINT = "Beispiel: Wert 10 -> ein Spieler mit SR+2 bekommt +20 auf seinen Wurf.",
        OPT_TIMEOUT_LABEL = "Roll-Timeout in Sekunden (Standard: 60):",
        OPT_COUNTDOWN_LABEL = "Chat-Countdown aktivieren",
        OPT_COUNTDOWN_HINT = "Sagt bei 10, 5, 3, 2, 1 Sekunden im Raid-/Gruppenchat an, wie viel Zeit noch bleibt.",
        OPT_LOOTPREVIEW_LABEL = "Loot-Vorschau im Raid-/Gruppenchat",
        OPT_LOOTPREVIEW_HINT = "Postet beim Öffnen eines neuen Loot-Fensters einmalig eine Übersicht aller Items im Raid-/Gruppenchat, BEVOR gerollt wird (mit SR-Reservierern, Hard Reserve oder \"frei für alle\"). Bankreserve-Items werden dabei nie angezeigt.",
        OPT_LANGUAGE_LABEL = "Sprache der Chat- und UI-Ausgaben:",
        OPT_UNKNOWN_REPLY_LABEL = "Rückantwort bei unbekanntem Whisper-Befehl",
        OPT_UNKNOWN_REPLY_HINT = "Betrifft nur die Standardmeldung bei nicht erkannten Whispers (z.B. außerhalb des Raids). SR/unSR/srlist/hr-Antworten bleiben davon unberührt.",
        OPT_UNKNOWN_REPLY_ON = "|cff33ff99BananaLoot|r: Rückantwort bei unbekanntem Befehl aktiviert.",
        OPT_UNKNOWN_REPLY_OFF = "|cff33ff99BananaLoot|r: Rückantwort bei unbekanntem Befehl deaktiviert.",
        OPT_MANAGE_LABEL = "Verwaltung (selten benötigt)",
        OPT_TAB_GENERAL = "Allgemein",
        OPT_TAB_AUTOMATION = "Automatik",
        OPT_TAB_NETWORK = "Netzwerk",
        OPT_TAB_DISPLAY = "Anzeige & Sound",
        OPT_TAB_MANAGE = "Verwaltung",
        OPT_SCALE_LABEL = "SR-Fenster-Skalierung in % (Standard: 100):",
        OPT_SCALE_HINT = "Verkleinert oder vergrößert das SR-Fenster, z.B. 70-90 auf kleinen Bildschirmen (z.B. 14 Zoll). Bereich: 50-150.",
        OPT_SCALE_SET = "|cff33ff99BananaLoot|r: SR-Fenster-Skalierung auf %d%% gesetzt.",
        OPT_SCALE_INVALID = "|cffff5555BananaLoot|r: Bitte einen Wert zwischen 50 und 150 eingeben.",
        OPT_LOOT_SCALE_LABEL = "Loot-Fenster-Skalierung in % (Standard: 100):",
        OPT_LOOT_SCALE_HINT = "Verkleinert oder vergrößert das separate Loot-Fenster, unabhängig von der SR-Fenster-Skalierung oben. Bereich: 50-150.",
        OPT_LOOT_SCALE_SET = "|cff33ff99BananaLoot|r: Loot-Fenster-Skalierung auf %d%% gesetzt.",
        OPT_LOOT_SCALE_INVALID = "|cffff5555BananaLoot|r: Bitte einen Wert zwischen 50 und 150 eingeben.",
        OPT_MAXSR_LABEL = "Maximale Anzahl SR pro Spieler (Standard: 1, Bereich 1-4):",
        OPT_MAXSR_SET = "|cff33ff99BananaLoot|r: Maximale Anzahl SR pro Spieler auf %d gesetzt.",
        OPT_MAXSR_INVALID = "|cffff5555BananaLoot|r: Bitte einen Wert zwischen 1 und 4 eingeben.",
        OPT_MAXSR_HINT = "Bei 1 verhält sich BananaLoot wie gewohnt (neues SR ersetzt automatisch das alte). Bei 2-4 können Spieler mehrere Items gleichzeitig reservieren; ist das Limit erreicht, muss zuerst 'unsr [Item]' geschickt werden.",
        OPT_AUTOML_LABEL = "Automatisches Masterloot beim Anvisieren eines Bosses",
        OPT_AUTOML_HINT = "Wechselt automatisch auf Masterloot, sobald du einen bekannten Raid-Boss anvisierst (nur als Gruppen-/Raidleiter wirksam). Schaltet NIE automatisch zurück auf Gruppenloot -- das bleibt manuell über den ML/GL-Button.",
        OPT_ROLLSYNC_LABEL = "Roll-Sync mit anderen BananaLoot-Nutzern",
        OPT_ROLLSYNC_HINT = "Sendet den Roll-Fortschritt (Start, eingehende Würfe, Gewinner) per Addon-Nachricht an Raid-/Gruppenmitglieder, die ebenfalls BananaLoot nutzen. Empfänger sehen ein kleines Popup-Fenster mit Stand/Countdown und können direkt darin würfeln; im Chat erscheint zusätzlich eine Debug-Zeile (|cff33ccff[BL-Sync]|r).",
        OPT_ROLLSYNC_SENDER_LABEL = "Popup auch beim Senden (als Loot-Master) anzeigen",
        OPT_MULTIWINNER_LABEL = "Mehrfachdrops: Top N gewinnen",
        OPT_MULTIWINNER_HINT = "Liegen mehrere Kopien desselben Items im Loot-Fenster (N Stück), gewinnen die besten N Werfer je eine Kopie in einem gemeinsamen Roll, statt jede Kopie einzeln nacheinander zu verrollen.",
        OPT_TRADETRACKING_LABEL = "Trade-Tracking (automatisch)",
        OPT_TRADETRACKING_HINT = "Erkennt automatisch, wenn ein über BananaLoot vergebenes Item per Handel weitergegeben wird, und ergänzt den Loot-Log-Eintrag um den neuen Besitzer (siehe /bl csvlog, Spalte \"Weitergegeben an\"). Erkennung erfolgt im eigenen Handelsfenster; ein Trade zwischen zwei anderen Spielern ist nur sichtbar, wenn einer von beiden diese Option ebenfalls aktiviert hat.",
        TRADE_DETECTED = "|cff33ccff[BananaLoot]|r Weitergabe erkannt: %s -- %s an %s.",

        -- Roll-Sync-Popup (Client-Fenster für eingehende Rolls)
        RSWIN_TITLE = "BananaLoot - Roll",
        RSWIN_MODE_SR = "SR",
        RSWIN_MODE_OPEN = "Offen",
        RSWIN_MODE_ARF = "Frei-Roll",
        RSWIN_TIME_LEFT = "Noch %d Sekunden",
        RSWIN_TIE = "|cffffcc00Gleichstand -- bitte erneut rollen!|r",
        RSWIN_WINNER = "Gewinner: %s (Wurf %d, Wertung %d)",
        RSWIN_NO_ROLLS = "|cff888888(noch keine Würfe)|r",
        RSWIN_RR_LEGEND = "|cffff5555X|r = nicht gewertet (höhere RR)",
        RSWIN_MS_BTN = "MS",
        RSWIN_OS_BTN = "OS",
        RSWIN_TM_BTN = "TM",
        RSWIN_OVERFLOW = "|cffff5555%d weitere|r",

        -- Geteilte Loot-Historie (/bl history) -- nur für die aktuelle
        -- Session, wird nicht gespeichert.
        WIN_HISTORY_TITLE = "Loot-Historie",
        WIN_HISTORY_HINT = "Nur für diese Session -- wird nicht gespeichert. Bankreserve-Vergaben erscheinen hier bewusst nicht (bleiben lautlos, siehe Bankreserve).",
        HISTORY_EMPTY = "|cff888888(noch keine Vergaben in dieser Session)|r",
        HISTORY_OVERFLOW = "|cffff5555%d ältere Einträge werden nicht angezeigt|r",
        UI_BTN_RECOVERY = "SR+ Wiederherstellung",
        UI_BTN_RECOVERY_TOOLTIP = "Zuletzt durch eine neue Reservierung verdrängte SR+ Werte einsehen und wiederherstellen.",
        WIN_RECOVERY_TITLE = "SR+ Wiederherstellung",
        WIN_RECOVERY_HINT = "Zeigt je Spieler die zuletzt verdrängte Reservierung (durch neues SR oder Import überschrieben).",
        RECOVERY_EMPTY = "|cff888888(keine überschriebenen Reservierungen vorhanden)|r",
        RECOVERY_RESTORE_BTN = "Wiederherstellen",
        RECOVERY_RESTORED_MSG = "|cff33ff99BananaLoot|r: Reservierung für %s wiederhergestellt (%s, SR+ %d).",
        RECOVERY_RESTORE_FAILED = "|cffff5555BananaLoot|r: Wiederherstellung fehlgeschlagen (Spieler hat evtl. bereits das SR-Limit erreicht).",

        -- Sound-Feedback (optional, standardmäßig an)
        OPT_SOUND_LABEL = "Sound",
        OPT_SOUND_MASTER_LABEL = "Sounds aktivieren (Hauptschalter)",
        OPT_SOUND_LOOT_LABEL = "Loot erkannt",
        OPT_SOUND_ROLL_LABEL = "Roll gestartet",
        OPT_SOUND_WINNER_LABEL = "Gewinner ermittelt",
        OPT_SOUND_AWARD_LABEL = "Item vergeben",
        OPT_SOUND_CLICK_LABEL = "Klick-Sound auf allen Buttons",

        -- Export/Import/CSV-Fenster
        WIN_EXPORT_TITLE = "SR-Liste exportieren",
        WIN_EXPORT_HINT = "Strg+A, Strg+C zum Kopieren - dann deiner Vertretung schicken",
        WIN_IMPORT_TITLE = "SR-Liste importieren",
        WIN_IMPORT_HINT = "Export einfügen (Strg+V): BananaLoot-Export oder raidres.top (CSV/Export), dann Importieren klicken",
        WIN_IMPORT_BTN = "Importieren",
        WIN_CSV_SR_TITLE = "SR-Liste als CSV (für Google Sheets)",
        WIN_CSV_HINT = "Strg+A, Strg+C - dann in eine leere Google-Sheets-Zelle einfügen (Strg+V)",
        WIN_CSV_LOG_TITLE = "Loot-Log als CSV (für Google Sheets)",

        -- Verwalten-Fenster
        WIN_MANAGE_TITLE = "SR-Liste verwalten",
        MG_POPUP_TEXT = "%s als Gewinner setzen und das Item sofort vergeben?",
        MG_NONE = "|cff888888(keine Reservierungen)|r",
        MG_REMOVE_BTN = "Entfernen",
        MG_WIN_BTN = "Gewinner",
        MG_OVERFLOW = "|cffff5555%d weitere Spieler werden nicht angezeigt (Limit %d)|r",
        MG_ADD_LABEL = "Spieler manuell hinzufügen (genaue Schreibweise):",
        MG_ADD_BTN = "Hinzufügen",
        MG_CHOICE_TITLE = "Spieler hinzufügen",
        MG_CHOICE_TEXT = "%s zu diesem Item hinzufügen:",
        MG_CHOICE_TEMP = "Nur für diesen Drop",
        MG_CHOICE_SR = "In SR-Liste übernehmen",
        MG_CHOICE_CANCEL = "Abbrechen",
        MG_TEMP_TAG = " |cff88aaff(nur dieser Drop)|r",
        MG_REMOVE_ITEM_BTN = "Item komplett entfernen",
        MG_REMOVE_RESERVATION_BTN = "Reservierung löschen",
        MG_SKIP_DROP_BTN = "Drop überspringen",
        MG_HR_TAG = " |cffff5555(Hard Reserve)|r",

        -- Hard-Reserve-Fenster
        WIN_HR_TITLE = "Hard Reserve Items",
        WIN_HR_HINT = "Hinzufügen per /bl hr [Item] (Shift-Klick anhängen)",
        HR_REMOVE_BTN = "Entfernen",
        HR_EMPTY = "|cff888888(keine Hard-Reserve-Items)|r",
        HR_OVERFLOW = "|cffff5555%d weitere Item(s) werden nicht angezeigt|r",

        -- Bankreserve-Fenster
        WIN_BR_TITLE = "Bankreserve-Items",
        WIN_BR_HINT = "Hinzufügen per /bl br [Item] (Shift-Klick anhängen). Diese Items werden beim Looten automatisch und lautlos an dich vergeben -- kein Roll, keine Ankündigung.",
        BR_REMOVE_BTN = "Entfernen",
        BR_EMPTY = "|cff888888(keine Bankreserve-Items)|r",
        BR_OVERFLOW = "|cffff5555%d weitere Item(s) werden nicht angezeigt|r",
        UI_BTN_HR_TOOLTIP = "Hard-Reserve-Liste anzeigen",
        UI_BTN_BR_TOOLTIP = "Bankreserve-Liste anzeigen",
        UI_BTN_RAIDLIST_TOOLTIP = "Raidroll-Liste anzeigen (Items werden automatisch unter dem Raid verlost)",
        WIN_RAIDLIST_TITLE = "Raidroll-Items",
        WIN_RAIDLIST_HINT = "Hinzufügen per /bl raidroll [Item][Item]... (Shift-Klick anhängen). Diese Items werden beim Looten automatisch unter allen per Masterloot erreichbaren Raidmitgliedern verlost. Bankreserve und Hard Reserve haben Vorrang.",
        RAIDLIST_REMOVE_BTN = "Entfernen",
        RAIDLIST_EMPTY = "|cff888888(keine Raidroll-Items)|r",
        RAIDLIST_OVERFLOW = "|cffff5555%d weitere Item(s) werden nicht angezeigt|r",
        CMD_RAIDLIST_ADDED = "|cff33ff99BananaLoot|r: %s zur Raidroll-Liste hinzugefügt.",
        CMD_RAIDLIST_REMOVED = "|cff33ff99BananaLoot|r: Von der Raidroll-Liste entfernt.",
        CMD_RAIDLIST_REMOVE_FAIL = "|cffff5555BananaLoot|r: Item nicht gefunden oder nicht auf der Raidroll-Liste.",
        CMD_RAIDLIST_NEED_LINK = "|cffff5555BananaLoot|r: Bitte Item(s) per Shift-Klick anhängen, z.B. /bl raidroll [Item].",
        RAIDLIST_AUTO_FAILED = "|cffff5555BananaLoot|r: Automatischer Raidroll für %s an %s fehlgeschlagen -- Item bleibt im Loot-Fenster.",

        -- LFM-Fenster
        WIN_LFM_TITLE = "LFM - Suche Mitspieler",
        LFM_TEXT_LABEL = "Text (wird im Weltkanal gepostet):",
        LFM_INTERVAL_LABEL = "Abstand in Minuten (min. 1):",
        LFM_BTN_START = "Starten",
        LFM_BTN_STOP = "Stoppen",
        LFM_STARTED = "|cff33ff99BananaLoot|r: LFM gestartet -- postet alle %d Minute(n) im Weltkanal.",
        LFM_STOPPED = "|cff33ff99BananaLoot|r: LFM gestoppt.",
        LFM_NEED_TEXT = "|cffff5555BananaLoot|r: Bitte zuerst einen Text eingeben.",
        LFM_INTERVAL_INVALID = "|cffff5555BananaLoot|r: Bitte einen Wert von mindestens %d Minute(n) eingeben.",
        LFM_CHANNEL_NOT_FOUND = "|cffff5555[BananaLoot]|r LFM: Kein Weltkanal (z.B. /4) gefunden/gejoint -- Post übersprungen.",
        LFM_STATUS_RUNNING = "Aktiv -- nächster Post in %d Sekunden",
        LFM_STATUS_STOPPED = "Gestoppt",
        UI_BTN_LFM_TOOLTIP = "LFM-Fenster öffnen (postet einen Text in regelmäßigen Abständen im Weltkanal)",

        -- Testmodus (echte Engine mit simuliertem Loot/Raid, siehe BananaLootTest.lua)
        UI_BTN_TEST_RUN = "Testlauf starten",
        UI_BTN_TEST_TOOLTIP = "Simuliert einen echten Loot-Drop: 10 erfundene Items landen im normalen Loot-Fenster, 10 erfundene Raider würfeln mit. Du verrollst und vergibst wie im Raid (Roll, ARF, Verwalten, Auto) und kannst selbst mitwürfeln. Nichts wird in echte Chats gepostet, deine echten Daten werden danach wiederhergestellt.",
        WIN_TEST_TITLE = "BananaLoot - TESTMODUS",
        TEST_BANNER = "⚠ TESTMODUS -- simulierter Raid, nichts davon ist real ⚠",
        TEST_ALREADY_RUNNING = "|cffffcc00[TEST]|r Es läuft bereits ein Testlauf.",
        TEST_BLOCKED_REAL = "|cffff5555[TEST]|r Testlauf nicht möglich, solange ein echter Roll läuft oder ein echtes Loot-Fenster offen ist.",
        TEST_COUNTDOWN_STARTING = "|cffffcc00[TEST]|r Testlauf wird in %d Sekunden gestartet. Es wird NICHTS im echten Chat gepostet.",
        TEST_COUNTDOWN_TEXT = "Startet in %d Sekunden...",
        TEST_PICK_TITLE = "Testlauf: Welcher Test-Raid?",
        TEST_PICK_HINT = "Wähle einen Raid. Er wird wie ein echter vorbereitet und gestartet (mit erfundenen Spielern, HR, BR, Raid-Roll und SR), danach fallen ca. 15 Items.",
        TEST_PICK_ROW = "%s  |  %d HR, %d BR, %d Raid-Roll, SR von %d Spielern",
        TEST_PICK_NODATA = "keine Beutedaten",
        TEST_NO_SCENARIO = "|cffff5555BananaLoot|r: Für diesen Test-Raid fehlen die Beutedaten.",
        TEST_RAID_READY = "|cff33ff99BananaLoot|r: Test-Raid \"%s\" gestartet: Listen gesetzt, SR im Hauptfenster, SR-Liste gesperrt (Sperr-Button öffnet sie).",
        TEST_RAIDER_HINT = "|cff33ccff[TEST]|r BananaLoot Raider ist installiert: Für jeden Roll erscheint das Roll-Pop-up des Raiders, du kannst darin mit MS/OS/TM mitwürfeln (nur im Testlauf). Vergaben landen in der Loot-Historie des Raiders.",
        TEST_DROPPED = "|cff33ccff[TEST]|r Testlauf gestartet -- die Items liegen im Loot-Fenster. Verrolle und vergib wie im Raid, du kannst mit /roll selbst mitwürfeln. Beenden über das Testfenster.",
        TEST_HINT_HR = "|cff33ccff[TEST]|r Tipp zum Hard-Reserve-Item: im Verwalten-Fenster einen Spieler eintragen (z.B. Testopher) und per \"Gewinner\" vergeben.",
        TEST_STATUS = "Vergeben: %d von %d  |  noch im Loot-Fenster: %d",
        TEST_ALL_DONE = "|cff33ccff[TEST]|r Alle Items vergeben -- der Testlauf endet in %d Sekunden.",
        TEST_ENDED = "|cff33ccff[TEST]|r Testlauf beendet -- %d Items vergeben, deine echten Daten wurden wiederhergestellt.",
        TEST_RECOVERED = "|cffffcc00[BananaLoot]|r Unterbrochener Testlauf erkannt -- deine echten Daten wurden wiederhergestellt.",
        UI_BTN_TEST_OPEN_LOOT = "Loot-Fenster öffnen",
        UI_BTN_TEST_END = "Test beenden",
        UI_BTN_TEST_CANCEL = "Abbrechen",
        TEST_CHEER_1 = "%s jubelt lautstark über %s!",
        TEST_CHEER_2 = "%s tanzt eine kleine Siegerpose wegen %s!",
        TEST_CHEER_3 = "%s kann sein Glück mit %s kaum fassen!",
        TEST_CHEER_4 = "%s feiert %s, als wäre Weihnachten!",
        TEST_CHEER_5 = "%s grinst breit: endlich %s!",
        TEST_CURSE_1 = "%s flucht leise -- schon wieder nichts.",
        TEST_CURSE_2 = "%s tritt frustriert gegen einen virtuellen Stein.",
        TEST_CURSE_3 = "%s murmelt etwas von einem 'verfluchten Würfel'.",
        TEST_CURSE_4 = "%s seufzt: 'Nächstes Mal vielleicht.'",
        TEST_CURSE_5 = "%s knirscht hörbar mit den Zähnen.",

        -- Raid speichern/laden
        WIN_SAVE_RAID_TITLE = "Raid speichern",
        WIN_SAVE_RAID_HINT = "Speichert die aktuellen Reservierungen, SR+ Werte und die SR+-Wiederherstellungsliste unter diesem Namen (Hard Reserve/Bankreserve bleiben unabhängig davon bestehen). Ein bereits vorhandener Name wird nach Rückfrage überschrieben.",
        SAVE_RAID_NAME_LABEL = "Name:",
        SAVE_RAID_BTN = "Speichern",
        SAVE_RAID_NEED_NAME = "|cffff5555BananaLoot|r: Bitte einen Namen eingeben.",
        SAVE_RAID_DONE = "|cff33ff99BananaLoot|r: Raid '%s' gespeichert.",
        WIN_LOAD_RAID_TITLE = "Raid laden",
        WIN_LOAD_RAID_HINT = "Achtung: Lädt die gespeicherten Reservierungen und SR+ Werte und ersetzt damit den aktuellen Stand.",
        LOAD_RAID_BTN = "Laden",
        LOAD_RAID_DELETE_BTN = "Löschen",
        LOAD_RAID_EMPTY = "|cff888888(keine gespeicherten Raids vorhanden)|r",
        LOAD_RAID_OVERFLOW = "|cffff5555%d weitere Eintrag/Einträge werden nicht angezeigt|r",
        LOAD_RAID_DONE = "|cff33ff99BananaLoot|r: Raid '%s' geladen.",
        DELETE_RAID_DONE = "|cff33ff99BananaLoot|r: Gespeicherter Raid '%s' gelöscht.",
        UI_POPUP_OVERWRITE_RAID_TEXT = "Ein gespeicherter Raid namens '%s' existiert bereits. Überschreiben?",
        UI_POPUP_LOAD_RAID_TEXT = "Raid '%s' laden? Die aktuellen Reservierungen und SR+ Werte werden dabei ersetzt.",
        UI_POPUP_DELETE_RAID_TEXT = "Gespeicherten Raid '%s' endgültig löschen?",

        -- Minimap
        MM_TOOLTIP_LEFT = "Linksklick: Fenster öffnen",
        MM_TOOLTIP_RIGHT = "Rechtsklick: Einstellungen",
        MM_TOOLTIP_DRAG = "Ziehen: Position am Minimap-Rand ändern",
        MM_TOOLTIP_SR_HEADER = "Aktuelle SR-Reservierungen:",
        MM_TOOLTIP_SR_MORE = "... und %d weitere",
    },

    en = {
        MSG_ADDON_LOADED = "|cff33ff99BananaLoot|r v%s loaded. /bl opens the window, /bl auto starts the automatic loot run.",
        WHISPER_SR_NEED_LINK = "BananaLoot: Please shift-click the item into the whisper (e.g. \"sr [Item]\").",
        WHISPER_SR_RESERVED = "BananaLoot: %s has been reserved for you.",
        WHISPER_SR_BONUS_SUFFIX = " (your SR+ bonus: +%d)",
        WHISPER_SR_SWAP_SUFFIX = " Note: your previous reservation was replaced, its SR+ bonus is lost.",
        WHISPER_SR_HARD_RESERVE = "BananaLoot: %s is Hard Reserve and will be awarded manually. Please SR a different item.",
        WHISPER_SR_LIMIT_REACHED = "BananaLoot: You have already reached the maximum number of reservations (%d). Please remove one first with 'unsr [Item]'.",
        WHISPER_SR_UNKNOWN_ITEM = "BananaLoot: Could not recognize the item, please try again.",
        WHISPER_UNSR_NEED_LINK = "BananaLoot: Please shift-click the item to remove it.",
        WHISPER_UNSR_REMOVED = "BananaLoot: Your reservation for %s has been removed.",
        WHISPER_UNSR_NOT_RESERVED = "BananaLoot: You hadn't reserved this item.",
        WHISPER_UNKNOWN_COMMAND = "BananaLoot: Command not recognized. Use 'sr [Item]', 'unsr [Item]', 'srlist', or 'hr'.",
        WHISPER_LIST_ENTRY = "BananaLoot: %s",
        WHISPER_LIST_BONUS_SUFFIX = " -- SR+ bonus: +%d",
        WHISPER_LIST_EMPTY = "BananaLoot: You currently have no reservations.",
        WHISPER_LIST_OTHERS_PREFIX = "BananaLoot: Also SR'd: %s",
        WHISPER_HR_ENTRY = "BananaLoot: %s is Hard Reserve.",
        WHISPER_HR_EMPTY = "BananaLoot: There are currently no items on Hard Reserve.",
        WHISPER_SR_LOCKED = "BananaLoot: The SR list is locked for this raid. Please contact the loot master directly.",
        SR_LOCK_ON = "|cff33ff99BananaLoot|r: SR list locked -- whisper reservations (sr/unsr) are disabled.",
        SR_LOCK_OFF = "|cff33ff99BananaLoot|r: SR list unlocked -- whisper reservations (sr/unsr) are possible again.",
        UI_BTN_LOCK_TOOLTIP_LOCKED = "SR list is locked (whisper reservations disabled). Click to unlock.",
        UI_BTN_LOCK_TOOLTIP_UNLOCKED = "SR list is open (whisper reservations active). Click to lock.",
        UI_BTN_LOCK_LOCKED = "Locked",
        UI_BTN_LOCK_UNLOCKED = "Open",
        UI_BTN_LOOTMETHOD_TOOLTIP = "Switches between Group Loot (GL) and Master Loot (ML, you). Only works if you're the party/raid leader.",
        UI_BTN_AUTO_ON = "Auto: On",
        UI_BTN_AUTO_OFF = "Auto: Off",
        UI_BTN_AUTO_TOOLTIP = "Starts/pauses the automatic loot run (same as /bl auto). Turning it off does NOT cancel an already active roll -- use /bl stop for that.",
        UI_BTN_STOP = "Stop",
        UI_BTN_STOP_TOOLTIP = "Immediately cancels auto mode AND an active roll (same as /bl stop).",
        WHISPER_SR_BANK_RESERVE = "BananaLoot: %s is Bank Reserve and will be awarded automatically. Please SR a different item.",

        ROLL_HOWTO = "/roll = Main Spec, /roll 99 = Off-Spec, /roll 98 = Transmog",
        ROLL_TIME_SUFFIX = " -- Time: %d sec.",
        ROLL_ANNOUNCE_SR = "[BananaLoot] SR roll for %s -- %s-- %s",
        ROLL_ANNOUNCE_ARF = "[BananaLoot] Open Roll for %s -- SR suspended, open to everyone -- %s",
        ROLL_ANNOUNCE_OPEN = "[BananaLoot] Roll for %s -- open to everyone -- %s",
        ROLL_HARD_RESERVE_BLOCKED = "|cffff5555[BananaLoot]|r This item is Hard Reserve and will not be rolled -- please award it manually in the \"Manage\" window.",
        ROLL_BANK_RESERVE_BLOCKED = "|cffff5555[BananaLoot]|r This item is Bank Reserve and will not be rolled -- it will be awarded automatically.",
        ROLL_NOBODY_ROLLED = "|cffff5555[BananaLoot]|r Nobody rolled for %s.",
        ROLL_NOBODY_ROLLED_REST = "|cffffcc00[BananaLoot]|r Nobody rolled for the remaining slot(s) of %s -- winners already determined stay valid.",
        ROLL_TIE = "[BananaLoot] Tie (%s) at %d! %s-- please roll again (same category)!",
        ROLL_WINNER_CHAT = "|cff33ff99[BananaLoot]|r Winner (%s) for %s: %s (roll %d, score %d)",
        ROLL_WINNER_ANNOUNCE = "[BananaLoot] %s wins %s (%s)!",
        ROLL_WINNERS_ANNOUNCE = "[BananaLoot] %s -- %s: %s share the win!",
        ROLL_SLOTS_SUFFIX = " |cff88ccff(%d copies -- top rolls win)|r",
        POOL_MS = "Main Spec",
        POOL_OS = "Off-Spec",
        POOL_TMOG = "Transmog",
        POOL_MANUAL = "Manual",
        POOL_BANK = "Bank Reserve",
        POOL_RAIDROLL = "Raid Roll",
        RAID_ROLL_ANNOUNCE = "[BananaLoot] %s -- Awarded via random raid roll to: %s",
        MG_RAIDROLL_BTN = "Raid Roll",
        MG_RAIDROLL_POPUP_TEXT = "Award %s via random roll among the entire raid (no SR needed, players don't have to roll themselves)?",
        UI_BTN_HELP_TOOLTIP = "Show command legend",
        WIN_HELP_TITLE = "Command Legend",
        WIN_HELP_HINT = "Ctrl+A, Ctrl+C to copy",

        AWARD_ASSIGNED = "|cff33ff99[BananaLoot]|r %s -> %s (auto-assigned)",
        AWARD_NOT_ASSIGNED = "|cff33ff99[BananaLoot]|r %s -> %s |cffff5555(please assign manually in the loot window!)|r",
        AWARD_FAIL_NOLOOT = "|cffff5555[BananaLoot]|r %s -> %s: loot window is closed. Re-open the corpse, the award will be retried automatically.",
        AWARD_FAIL_NOCAND = "|cffff5555[BananaLoot]|r %s -> %s: player is not in the master loot candidate list (out of range, different zone, released spirit or offline). Please assign manually.",
        AWARD_PENDING_DONE = "|cff33ff99[BananaLoot]|r %s -> %s assigned (retry).",
        AWARD_PENDING_DROPPED = "|cffff5555[BananaLoot]|r %s -> %s: pending award dropped, item is no longer in this loot window. Please assign manually.",
        LOOT_CLOSED_WARN = "|cffffcc00[BananaLoot]|r Loot window closed. Nothing can be awarded while it is closed.",
        AWARD_NO_WINNER = "|cffff5555[BananaLoot]|r No completed roll available.",
        AWARD_BANK_AUTO = "|cff33ff99[BananaLoot]|r %s automatically awarded to you (Bank Reserve).",
        AWARD_BANK_AUTO_FAILED = "|cffff5555[BananaLoot]|r %s is Bank Reserve, but could not be auto-assigned -- please loot it manually.",
        PRUNE_REMOVED = "|cffffcc00[BananaLoot]|r Reservation(s) removed (no longer in raid): %s",

        LOOT_DETECTED_PREFIX = "|cff33ff99[BananaLoot]|r Loot detected: ",
        LOOT_SR_TAG = " |cffffcc00(SR: %d)|r",
        LOOT_HINT = "|cff33ff99[BananaLoot]|r Type |cffffff00/bl auto|r for an automatic run, or |cffffff00/bl loot|r for the loot window view.",
        AUTO_SKIPPED_HR = "|cffffcc00[BananaLoot]|r Hard Reserve items skipped (please award manually): %s",
        AUTO_ALL_DONE = "|cff33ff99[BananaLoot]|r All items processed.",
        AUTO_DONE_REST = "|cff33ff99[BananaLoot]|r Auto mode finished. %d item(s) still open in the loot window (Hard Reserve or \"Auto\" unchecked) - please award manually.",
        UI_CHECK_AUTO = "Auto",
        UI_CHECK_AUTO_TIP = "Check = item is handled by auto mode. Unchecked items you award yourself (manually).",
        UI_CHECK_AUTO_HR = "Hard Reserve items are never awarded automatically.",
        ASSIGN_BTN = "Assign",
        ASSIGN_TIP = "Manually award the item to a raid member (pick from the raid, then two confirmations). Not for Hard Reserve.",
        ASSIGN_HR = "|cffff5555[BananaLoot]|r Hard Reserve items cannot be assigned manually.",
        ASSIGN_PICK_TITLE = "Assign item to ...",
        ASSIGN_CONFIRM1 = "Award %s to %s?",
        ASSIGN_CONFIRM2 = "SECOND CONFIRMATION:\nReally award %s to %s for good?",
        UI_CHECK_BR = "BR",
        UI_CHECK_BR_TIP = "Check = item is on the bank character list (bank reserve): on the next auto run or drop it goes to the BR looter automatically.",
        UI_CHECK_BR_HR = "Hard Reserve items cannot go on the bank character list. Change it via \"Manage\".",
        UI_BR_SET = "|cff33ff99[BananaLoot]|r %s is now on the bank character list and goes to the BR looter automatically.",
        UI_BR_UNSET = "|cff33ff99[BananaLoot]|r %s is no longer on the bank character list.",
        LFMB_EDIT_HINT = "The text is editable - add anything that cannot be selected. A new selection regenerates the text.",
        LFMB_TOO_LONG = "|cffff5555[BananaLoot]|r The LFM text is too long (%d / %d characters). Please shorten it.",
        AUTO_PAUSED = "|cffff5555[BananaLoot]|r Auto mode paused: please award manually in the loot window, then type /bl auto again to continue.",

        COUNTDOWN_10 = "[BananaLoot] Roll ends in 10 seconds -- please wrap it up!",
        COUNTDOWN_N = "[BananaLoot] %d %s left!",
        SECOND_SINGULAR = "second",
        SECOND_PLURAL = "seconds",

        CMD_RESET_DONE = "|cff33ff99BananaLoot|r: All current reservations cleared (SR+ values are kept).",
        CMD_WIPE_DONE = "|cff33ff99BananaLoot|r: All SR+ values have been completely reset.",
        CMD_ARF_NEED_LINK = "|cffff5555BananaLoot|r: Please shift-click an item, e.g. /bl arf [Item].",
        CMD_SR_NEED_LINK = "|cffff5555BananaLoot|r: Please shift-click an item, e.g. /bl sr [Item].",
        CMD_SR_ADDED = "|cff33ff99BananaLoot|r: %s reserved for yourself.",
        CMD_SR_ADD_FAIL = "|cffff5555BananaLoot|r: Reservation failed.",
        CMD_UNSR_REMOVED = "|cff33ff99BananaLoot|r: Your reservation for %s has been removed.",
        CMD_UNSR_NOT_RESERVED = "|cffff5555BananaLoot|r: You hadn't reserved this item.",
        CMD_HR_REMOVED = "|cff33ff99BananaLoot|r: Hard Reserve removed.",
        CMD_HR_REMOVE_FAIL = "|cffff5555BananaLoot|r: Item not found or not on Hard Reserve.",
        CMD_HR_ADDED = "|cff33ff99BananaLoot|r: %s marked as Hard Reserve.",
        CMD_HR_NEED_LINK = "|cffff5555BananaLoot|r: Please shift-click an item, e.g. /bl hr [Item].",
        CMD_BR_ADDED = "|cff33ff99BananaLoot|r: %s marked as Bank Reserve.",
        CMD_BR_REMOVED = "|cff33ff99BananaLoot|r: Bank Reserve removed.",
        CMD_BR_REMOVE_FAIL = "|cffff5555BananaLoot|r: Item not found or not on Bank Reserve.",
        CMD_BR_NEED_LINK = "|cffff5555BananaLoot|r: Please shift-click an item, e.g. /bl br [Item].",
        CMD_STOPPED = "|cff33ff99BananaLoot|r: Auto mode / active roll stopped.",
        CMD_LOG_CLEARED = "|cff33ff99BananaLoot|r: Loot log cleared.",
        CMD_LEGEND_TEXT = "=== SLASH COMMANDS (Loot Master) ===\n" ..
            "/bl                    Open/close the window\n" ..
            "/bl loot               Open/close the loot window\n" ..
            "/bl auto               Start the automatic loot run\n" ..
            "/bl award              Award the last roll winner\n" ..
            "/bl arf [Item]         Open roll for everyone (SR suspended)\n" ..
            "/bl sr [Item]          Reserve item for yourself (as loot master)\n" ..
            "/bl unsr [Item]        Remove your own reservation\n" ..
            "/bl stop               Stop auto mode / active roll\n" ..
            "/bl reset              Clear all current reservations\n" ..
            "/bl wipeplus           Reset all SR+ values\n" ..
            "/bl export             Export SR list\n" ..
            "/bl import             Import SR list\n" ..
            "/bl csv                SR list as CSV\n" ..
            "/bl csvlog             Loot log as CSV\n" ..
            "/bl clearlog           Clear loot log\n" ..
            "/bl options            Open settings\n" ..
            "/bl hr [Item]          Mark item as Hard Reserve\n" ..
            "/bl hr remove [Item]   Remove Hard Reserve\n" ..
            "/bl hr                 Show Hard Reserve list\n" ..
            "/bl br [Item]          Mark item as Bank Reserve (auto-awarded)\n" ..
            "/bl br remove [Item]   Remove Bank Reserve\n" ..
            "/bl br                 Show Bank Reserve list\n" ..
            "/bl recover            Show SR+ recovery list\n" ..
            "/bl history            Show shared loot history (session only)\n" ..
            "/bl lfm                Open the LFM window (post a text in the World channel)\n" ..
            "/bl mini              Show/hide the small GL/ML button (draggable)\n" ..
            "/bl version           Show your version and ask which version the group has\n" ..
            "/bl setup             Running raid: edit Hard Reserve / Bank Reserve / Raid Roll, drops\n" ..
            "/bl join [Code]       Load a raid from another loot master by raid code (stand-in)\n" ..
            "/bl prefetch          Preload the items of the current instance now\n" ..
            "/bl prefetch all      Preload the items of ALL instances in the background\n" ..
            "/bl prefetch auto on|off  Preload everything after login automatically (default: on)\n" ..
            "/bl prefetch on|off   Automatic preloading when entering instances\n" ..
            "\n" ..
            "=== WHISPER COMMANDS (Players) ===\n" ..
            "sr [Item]              Reserve item\n" ..
            "unsr [Item]            Remove reservation\n" ..
            "srlist                 Show your own reservations\n" ..
            "hr / hrlist            Show current Hard Reserve items\n" ..
            "\n" ..
            "=== ROLL CATEGORIES ===\n" ..
            "/roll                  Main Spec (1-100)\n" ..
            "/roll 99               Off-Spec\n" ..
            "/roll 98               Transmog",

        CMD_HELP = "|cff33ff99BananaLoot|r Commands: /bl, /bl loot, /bl auto, /bl award, /bl arf [Item], /bl sr [Item], /bl unsr [Item], /bl stop, /bl reset, /bl wipeplus, /bl export, /bl import, /bl csv, /bl csvlog, /bl clearlog, /bl options, /bl hr [Item], /bl hr remove [Item], /bl br [Item], /bl br remove [Item], /bl lfm, /bl setup, /bl join [Code], /bl mini, /bl version, /bl prefetch [all|on|off|auto on|auto off]",

        OPT_BONUS_SET = "|cff33ff99BananaLoot|r: SR+ bonus per stack set to +%d.",
        OPT_BONUS_INVALID = "|cffff5555BananaLoot|r: Please enter a valid number.",
        OPT_TIMEOUT_SET = "|cff33ff99BananaLoot|r: Roll timeout set to %d seconds.",
        OPT_TIMEOUT_INVALID = "|cffff5555BananaLoot|r: Please enter a valid number (min. 5).",
        OPT_COUNTDOWN_ON = "|cff33ff99BananaLoot|r: Chat countdown in the final seconds enabled.",
        OPT_COUNTDOWN_OFF = "|cff33ff99BananaLoot|r: Chat countdown disabled.",
        HRL_BTN = "To HR looter",
        HRL_LABEL = "HR looter:",
        HRL_NONE = "(none)",
        HRL_PICK = "Choose...",
        HRL_PICK_TITLE = "Choose HR looter",
        HRL_PICK_HINT = "Hard Reserve items go to this person after one click and a confirmation.",
        HRL_CONFIRM = "Award %s (Hard Reserve) to %s?",
        HRL_TIP = "Award the Hard Reserve item to the HR looter (with confirmation).",
        HRL_TIP_NONE = "No HR looter set: Prepare raid > 1. Hard Reserve > choose HR looter.",
        HRL_CLEAR_TIP = "Remove HR looter",
        HRL_NOT_IN_GROUP = "|cffff5555[BananaLoot]|r The HR looter %s is not in the raid/group.",
        OPT_LOWRR_LABEL = "Auto raid-roll white/grey items",
        OPT_LOWRR_HINT = "In a running raid, white and grey items are raffled among the raid when the loot opens, without a chat announcement (reserved, HR and BR items excepted).",
        OPT_AUTOAWARD_LABEL = "Auto mode awards automatically",
        OPT_AUTOAWARD_HINT = "In auto mode the addon waits briefly after the winner (3 seconds) and then awards the item automatically, then the next roll follows. Off: auto mode waits for \"Award\" after every winner. Hard Reserve items are never awarded automatically.",
        OPT_AUTOAWARD_ON = "|cff33ff99BananaLoot|r: Auto mode awards winners automatically: on.",
        OPT_AUTOAWARD_OFF = "|cff33ff99BananaLoot|r: Auto mode waits for \"Award\" after every winner.",
        OPT_LOOTPREVIEW_ON = "|cff33ff99BananaLoot|r: Loot preview in raid/party chat enabled.",
        OPT_LOOTPREVIEW_OFF = "|cff33ff99BananaLoot|r: Loot preview in raid/party chat disabled.",
        OPT_LANGUAGE_SET = "|cff33ff99BananaLoot|r: Language switched.",
        SETUP_CANCEL = "Cancel",
        SETUP_TITLE_NONE = "Raid Setup",
        SETUP_CHOOSE_TITLE = "Which raid are you preparing?",
        SETUP_CHOOSE_TITLE_LIVE = "Which raid is this setup for?",
        SETUP_CHOOSE_HINT = "Green = raid of your current zone. Afterwards you pick Hard Reserve and Raid Roll items and name the raid.",
        SETUP_TITLE = "Raid Setup: %s",
        SETUP_TITLE_PREP = "Prepare raid: %s",
        SETUP_NAME_LABEL = "Name:",
        SETUP_BTN_SAVE = "Save raid",
        SETUP_SAVED = "|cff33ff99BananaLoot|r: Raid prepared: %s (%s, %d Hard Reserve, %d Bank Reserve, %d Raid Roll). Select it in the main window and start it with \"Start raid\".",
        SETUP_HINT_HR = "Check = item goes on the Hard Reserve list (never rolled, only awarded manually). Hover an item for its tooltip.",
        SETUP_HINT_RR = "Check = item is automatically raid-rolled among all raid members when looted. Tip: quality filter \"Green\" + \"All\". White and grey items are raid-rolled automatically in a running raid anyway (Options > Automation).",
        SETUP_QUAL_LABEL = "Quality:",
        SETUP_QUAL_1 = "White",
        SETUP_QUAL_2 = "Green",
        SETUP_QUAL_3 = "Blue",
        SETUP_QUAL_4 = "Epic",
        SETUP_QUAL_5 = "Orange",
        SETUP_QUAL_TIP = "Filter: only show items of this quality (multiple allowed, none selected = all). \"All\"/\"None\" only affect the visible items.",
        SETUP_TEMPLATE_ASK = "Reuse your last settings for %s?\n(%d Hard Reserve, %d Bank Reserve, %d Raid Roll)\n\nYou can still adjust them afterwards.",
        SETUP_TEMPLATE_YES = "Yes, reuse",
        SETUP_TEMPLATE_NO = "No, start empty",
        SETUP_PICK_TITLE = "Prepared raids",
        SETUP_PICK_HINT = "Click a raid to select it. The selected raid is started with \"Start raid\".",
        SETUP_PICK_EMPTY = "No raid prepared yet.\nCreate one with \"New Raid\" (also under Options > Management).",
        SETUP_PICK_NEW = "New Raid",
        SETUP_PICK_START = "Start raid",
        SETUP_PICK_QUICK = "Start without preparation",
        SETUP_PICK_EDIT = "Edit",
        SETUP_PICK_DELETE = "Delete",
        SETUP_PICK_MORE = "Mouse wheel: show more raids (%d in total)",
        SETUP_DELETE_ASK = "Delete prepared raid \"%s\"?",
        SETUP_SELECT_NONE = "Select raid...",
        SETUP_SELECT_TIP = "Click: show, select, edit or delete prepared raids",
        SETUP_STARTED = "|cff33ff99BananaLoot|r: Raid %s started (%d Hard Reserve, %d Bank Reserve, %d Raid Roll).",
        SETUP_BTN_OPEN_TOOLTIP = "Running raid: edit Hard Reserve and Raid Roll. Otherwise: prepare a new raid.",
        CODE_POST_TEXT = "BananaLoot raid code for %s: %s  (submit SR: BananaLoot Raider, /blr sr)",
        CODE_NO_CHANNEL = "|cffff5555BananaLoot|r: Neither raid/party nor guild: no channel for the raid code.",
        CODE_JOIN_SENT = "|cff33ff99BananaLoot|r: Loading raid %s ... (the loot master answers).",
        CODE_JOIN_DONE = "|cff33ff99BananaLoot|r: Raid %s loaded (SR of %d players).",
        CODE_JOIN_FAILED = "|cffff5555BananaLoot|r: No answer for code %s. Is the loot master online (raid/party/guild)?",
        CODE_JOIN_EXISTS = "|cff33ff99BananaLoot|r: Raid code %s already exists.",
        CODE_START_SR = "|cff33ff99BananaLoot|r: SR of %d players taken over from the raid code. The SR list is now locked (the lock button in the main window reopens it).",
        LEAD_EMPTY_ADDON = "No players with BananaLoot found (answers arrive after 1-2 seconds). \"Show all\" lets you pick any player.",
        LEAD_SHOW_ALL = "Show all players",
        LEAD_SHOW_ADDON = "Only players with BananaLoot",
        LEAD_TAG_ADDON = "BananaLoot",
        LEAD_TAG_NOADDON = "no BananaLoot",
        LEAD_RECEIVED = "|cff33ff99BananaLoot|r: %s handed the raid lead to you. Loading the raid by code ...",
        LEAD_RECEIVED_NOCODE = "|cff33ff99BananaLoot|r: %s handed the raid lead to you.",
        PICK_NOT_IN_GROUP = "|cffff5555BananaLoot|r: You are not in a party or raid.",
        SETPLAYER_PICK = "Pick from raid",
        SETPLAYER_PICK_TITLE = "Pick a player",
        SETPLAYER_PICK_HINT = "Click a player from raid/party, the name is filled in.",
        MINI_TOOLTIP = "Switch loot method (GL = group loot, ML = master loot). Drag to move the button.",
        MINI_ON = "|cff33ff99BananaLoot|r: GL/ML button shown.",
        MINI_OFF = "|cff33ff99BananaLoot|r: GL/ML button hidden (show it again with /bl mini).",
        LFMB_TIME_LABEL = "Start:",
        LFMB_TIME_HINT = "Time in the chosen time zone, e.g. 20:00. Server time is added automatically; within 1 hour before the start it says \"starts in N min\".",
        LFMB_FREE_LABEL = "Free text:",
        LFMB_OPEN_BTN = "Build text...",
        LFMB_OPEN_TIP = "Build the LFM text from a prepared raid and what you look for (role, class, spec)",
        LFMB_TITLE = "LFM assistant",
        LFMB_RAID_LABEL = "Raid:",
        LFMB_NO_RAID = "(no raid)",
        LFMB_HR_CHECK = "Mention Hard Reserve items",
        LFMB_ROLE_LABEL = "Looking for:",
        LFMB_PREVIEW = "Preview (in the world channel the [items] become clickable links):",
        LFMB_LINK_NOTE = "(with links)",
        LFMB_ALL = "All",
        LFMB_NONE = "None",
        LFMB_APPLY = "Use text",
        LFMB_APPLY_START = "Use text and start LFM",
        LFMB_NEED_SELECTION = "Please pick at least one role, class or spec.",
        LFMB_APPLIED = "|cff33ff99BananaLoot|r: LFM text applied (%d characters). You can still adjust it in the LFM window.",
        VERSION_OWN = "|cff33ff99BananaLoot|r version %s",
        VERSION_ASKING = "|cff33ff99BananaLoot|r: Asking the group for their versions ...",
        VER_BTN = "Versions",
        VER_WIN_TITLE = "Versions in the raid",
        VER_HINT = "Green = current, orange = outdated, grey = no answer (addon missing, or BananaLoot before 3.43 / Raider before 1.2).",
        VER_COL_NAME = "Player",
        VER_REFRESH = "Ask again",
        VER_NO_GROUP = "|cff888888Not in a group/raid.|r",
        VER_SUMMARY = "BananaLoot: %d current, %d outdated, %d no answer\nRaider: %d current, %d outdated, %d no answer",
        VERSION_LINE = "  %s: BananaLoot v%s",
        VERSION_LINE_RAIDER = "  %s: BananaLoot Raider v%s",
        VERSION_NONE = "  (no other answers -- needs a group/raid, the others need version 3.43 or Raider 1.2 or newer)",
        VERSION_OLDER = "  |cffff8040%s has an older version than you|r",
        LEAD_BTN = "Hand over lead",
        LEAD_TOOLTIP = "Hand over raid leadership (and loot master) to another player in the raid",
        LEAD_TITLE = "Hand over raid lead",
        LEAD_HINT = "Click a player who has BananaLoot. They become raid leader at once (and loot master, if that is you) and receive the raid automatically.",
        LEAD_EMPTY = "No players in raid/party.",
        LEAD_CONFIRM = "Hand over raid leadership to %s?",
        LEAD_NOT_LEADER = "|cffff5555BananaLoot|r: Only the raid/party leader can hand over the lead.",
        LEAD_FAILED = "|cffff5555BananaLoot|r: Could not hand over the lead.",
        LEAD_DONE = "|cff33ff99BananaLoot|r: Raid leadership handed over to %s.",
        LEAD_DONE_ML = "|cff33ff99BananaLoot|r: Raid leadership and loot master handed over to %s.",
        SETUP_PICK_JOIN = "Load code",
        SETUP_PICK_CODE = "Post code",
        SETUP_PICK_SR_OPEN = "SR open",
        SETUP_PICK_SR_CLOSED = "SR closed",
        SETUP_PICK_SR_TIP = "Open/close SR submission via the raid code",
        SETUP_PICK_CODE_TIP = "Post the raid code in raid/party/guild chat",
        SETUP_STATE_OPEN = "open",
        SETUP_STATE_CLOSED = "closed",
        SETUP_JOIN_ASK = "Enter the raid code of the loot master (e.g. MC-7K3Q):",
        SETUP_TAB_BR = "4. Bank Reserve",
        SETUP_HINT_BR = "Check = item automatically goes to the Bank Reserve looter (\"Set BR looter\"), e.g. for the guild bank. Never rolled or announced.",
        SETUP_COUNT_BR = "Bank Reserve: %d selected",
        SETUP_TAG_RR = "Raid Roll",
        SETUP_TAB_HR = "1. Hard Reserve",
        SETUP_TAB_SR = "2. Soft Reserve",
        SETUP_TAB_RR = "3. Raid Roll",
        SETUP_TAB_DROPS = "Drops",
        SETUP_HINT_SR = "Soft Reserve: players reserve by whisper command, or you import the list from raidres.top.",
        SETUP_HINT_DROPS = "Items that dropped in the running raid. Rolled normally by mistake? One click makes it a Raid Roll item from now on.",
        SETUP_ALL_BOSSES = "All bosses",
        SETUP_SEARCH = "Search:",
        SETUP_COUNT_HR = "Hard Reserve: %d selected",
        SETUP_COUNT_RR = "Raid Roll: %d selected",
        SETUP_COUNT_DROPS = "%d drops",
        SETUP_TAG_HR = "Hard Reserve",
        SETUP_TAG_BR = "Bank Reserve",
        SETUP_BTN_ALL = "All",
        SETUP_BTN_NONE = "None",
        SETUP_BTN_BACK = "Back",
        SETUP_BTN_NEXT = "Next",
        SETUP_BTN_APPLY = "Apply & close",
        SETUP_SR_TEXT = "SR is not picked here: players whisper you \"sr [Item]\", or you import the list from raidres.top (open the page in your browser, copy the export, paste it into the import window). Hard Reserve items from step 1 cannot be reserved.",
        SETUP_SR_COUNT = "Currently reserved items: %d",
        SETUP_OV_NOTE = "Overview of the current lists (check here after an import):",
        SETUP_OV_HR = "Hard Reserve (%d)",
        SETUP_OV_SR = "Soft Reserve (%d items, %d players)",
        SETUP_OV_RR = "Raid Roll (%d)",
        SETUP_OV_BR = "Bank reserve (%d)",
        SETUP_OV_NONE = "(none)",
        SETUP_SR_IMPORT = "Import SR (raidres.top)",
        SETUP_SR_OPEN = "Open SR window",
        SETUP_DROPS_SIDE = "All items that dropped in this raid appear here (newest first).",
        SETUP_DROPS_EMPTY = "No drops in this raid yet.",
        SETUP_DROPS_BTN = "Raid Roll from now on",
        SETUP_DROPS_DONE = "Is Raid Roll",
        SETUP_DROPS_MSG = "|cff33ff99BananaLoot|r: %s %s",
        SETUP_DROPS_MSG_TPL = "is a Raid Roll item from now on and preselected at the next %s start.",
        SETUP_DROPS_MSG_NOTPL = "is a Raid Roll item from now on (no raid selected, so no template saved).",
        SETUP_APPLIED = "|cff33ff99BananaLoot|r: Raid setup %s applied: %d Hard Reserve, %d Bank Reserve, %d Raid Roll.",
        SETUP_TIP_ILVL = "Item level %d",
        SETUP_TIP_UNCACHED = "Details not in the client cache yet. They are loaded when you enter the instance.",
        SETUP_BTN_OPEN = "Raid Setup",
        SETUP_PICK_ROW = "%s  |  %d HR, %d BR, %d Raid Roll  |  SR: %d (%s)",
        PREFETCH_START_ALL = "|cff33ff99BananaLoot|r: Preloading %d items of all instances in the background (about %d min) ...",
        PREFETCH_PROGRESS = "|cff33ff99BananaLoot|r: Item cache: %d%% (%d/%d)",
        PREFETCH_SUMMARY = "|cff33ff99BananaLoot|r: Item cache for %s ready: %d of %d items are now in the client.",
        PREFETCH_UNANSWERED = "|cff33ff99BananaLoot|r: The server did not answer for %d items. That is harmless: name, color and icon come from the bundled item database. Retry in 3 days or with /bl prefetch.",
        PREFETCH_SUMMARY_ALL = "|cff33ff99BananaLoot|r: Item cache ready: %d of %d items are now in the client, the server did not answer for %d (the display uses the bundled database).",
        PREFETCH_ALL_RUNNING = "|cff33ff99BananaLoot|r: Preloading all items is already running.",
        PREFETCH_ALL_KNOWN_ALL = "|cff33ff99BananaLoot|r: All items are already known to the client or were requested recently. /bl prefetch all forces a new pass.",
        PREFETCH_AUTO_ON = "|cff33ff99BananaLoot|r: Preload all items automatically after login: on.",
        PREFETCH_AUTO_OFF = "|cff33ff99BananaLoot|r: Preload all items automatically after login: off.",
        TIP_ILVL = "Item Level %d",
        TIP_REQLEVEL = "Requires Level %d",
        TIP_WEAPON_DMG = "%s - %s Damage",
        TIP_WEAPON_SPEED = "Speed %s",
        TIP_WEAPON_DPS = "(%s damage per second)",
        TIP_OFFLINE = "(Data from the BananaLoot database, the client does not know this item yet)",
        PREFETCH_START = "|cff33ff99BananaLoot|r: Preloading %d unknown items for %s...",
        PREFETCH_DONE = "|cff33ff99BananaLoot|r: Item cache for %s ready (%d items loaded).",
        PREFETCH_NO_DATA = "|cff33ff99BananaLoot|r: No loot data for '%s' (not a known instance).",
        PREFETCH_ALL_KNOWN = "|cff33ff99BananaLoot|r: All items for %s are already known to the client.",
        PREFETCH_ON = "|cff33ff99BananaLoot|r: Item preloading on entering instances enabled.",
        PREFETCH_OFF = "|cff33ff99BananaLoot|r: Item preloading on entering instances disabled.",
        IMPORT_SUCCESS = "|cff33ff99BananaLoot|r: Imported %d item reservation(s) and %d Hard Reserve entr(y/ies).",
        IMPORT_DROPPED_WARNING = "|cffffcc00BananaLoot|r: %d reservation(s) were dropped during import due to the current SR limit (max. %d per player).",
        WIN_IMPORT_RAIDRES_BTN = "raidres.top",
        IMPORT_RAIDRES_EMPTY = "|cffff5555BananaLoot|r: Please paste the raidres.top export text first.",
        IMPORT_RAIDRES_BASE64_FAILED = "|cffff5555BananaLoot|r: Could not decode the text as Base64. Please paste the full export text unmodified.",
        IMPORT_RAIDRES_JSON_FAILED = "|cffff5555BananaLoot|r: Could not read the decoded data as JSON. Please check that the export text was copied in full.",
        IMPORT_RAIDRES_NO_ENTRIES = "|cffff5555BananaLoot|r: No known fields were found in the export. The raidres.top format may not be fully recognized yet -- please report this so it can be adjusted.",
        IMPORT_RAIDRES_SUCCESS = "|cff33ff99BananaLoot|r: raidres.top import: %d item reservation(s) and %d Hard Reserve entr(y/ies) applied.",
        IMPORT_RAIDRES_UNMATCHED_WARNING = "|cffffcc00BananaLoot|r: The following imported names were not found in the current raid/group (possible typos): %s",
        IMPORT_RAIDRES_HR_SKIPPED_WARNING = "|cffffcc00BananaLoot|r: %d reservation(s) skipped due to Hard Reserve: %s",
        IMPORT_RAIDRES_WHISPERS = "|cff33ff99BananaLoot|r: sending %d whisper(s) to affected players.",
        IMPORT_RAIDRES_WHISPER_SKIPPED = "|cffffcc00BananaLoot|r: no whisper (not in raid/group): %s",
        ALIAS_LIST_LINE = "|cff33ff99BananaLoot|r: %s -> %s",
        ALIAS_LIST_EMPTY = "|cff33ff99BananaLoot|r: No name mappings saved.",
        ALIAS_REMOVED = "|cff33ff99BananaLoot|r: mapping for %s removed.",
        ALIAS_REMOVE_FAIL = "|cffffcc00BananaLoot|r: no mapping found for that name (/bl alias list).",
        ALIAS_SET = "|cff33ff99BananaLoot|r: %s will now be treated as %s, existing reservations were transferred.",
        WIN_ALIAS_TITLE = "Match names",
        WIN_ALIAS_HINT = "These names with reservations are not in the raid/group. Match them to the right raider; the mapping is saved for future imports.",
        ALIAS_BTN_SUGGEST = "Suggestion",
        ALIAS_BTN_PICK = "Choose",
        ALIAS_EMPTY = "|cff888888(all names matched)|r",
        ALIAS_OVERFLOW = "+%d more not shown",
        ALIAS_PICK_TITLE = "Choose raider for %s",
        ALIAS_REMOVED_NOTRACK = "|cffffcc00BananaLoot|r: this older mapping had no record - already transferred reservations stay with the target. Re-importing from raidres.top restores them.",
        ALIAS_REVERTED = "|cff33ff99BananaLoot|r: %d reservation(s) moved back to %s.",
        WIN_ALIASMGR_TITLE = "Saved name mappings",
        WIN_ALIASMGR_HINT = "Import name -> ingame name. Remove deletes the mapping and moves the transferred reservations back to the import name.",
        ALIASMGR_BTN_REMOVE = "Remove",
        ALIASMGR_BTN_OPEN = "Manage mappings",
        ALIASMGR_SELF_WARN = " |cffff8800(yourself!)|r",
        UI_BTN_ALIAS_MANAGE = "Name mappings",
        WIN_ALIAS_SOLO_HINT = "You are not in a group. Check the names: if a name is right click OK; otherwise type the correct name and click OK (saved for future imports).",
        ALIAS_SOLO_OK = "OK",
        ALIAS_SOLO_DONE = "|cff33ff99OK|r",
        IMPORT_RAIDRES_SOLO_HINT = "|cffffcc00BananaLoot|r: you are not in a group - please check the imported names in the following window.",
        ALIAS_SELF_POPUP = "Really match %s to yourself (%s)?\nYour own reservations will be merged with those of this name.",
        ALIAS_SELF_YES = "Yes, match",
        RAID_BTN_START = "Start Raid",
        RAID_BTN_STOP = "End Raid",
        RAID_BTN_START_TOOLTIP = "Starts the raid: records all current raid members as attendees (players invited later are added automatically) and starts the timer.",
        RAID_BTN_STOP_TOOLTIP = "Ends the raid and, if you wish, raises SR+ for all attendees.",
        RAID_MENU_TOOLTIP = "Expand/collapse menu",
        OPT_UBRS_LABEL = "Enable UBRS as test raid",
        OPT_UBRS_HINT = "Unlocks Upper Blackrock Spire as a raid: boss announcements (if raid lead is enabled) and auto master loot then also apply to the UBRS bosses. Default: off.",
        RAID_BTN_AUTOML_ON = "Auto ML on boss: |cff33ff33On|r",
        RAID_BTN_AUTOML_OFF = "Auto ML on boss: |cffff4444Off|r",
        POOL_DISENCHANT = "Disenchant",
        AWARD_BANK_AUTO_TO = "|cff33ff99[BananaLoot]|r %s automatically awarded to %s (Bank Reserve).",
        AWARD_BANK_AUTO_TO_FAILED = "|cffff5555[BananaLoot]|r %s is Bank Reserve for %s, but could not be auto-assigned -- please loot it manually.",
        DE_NOT_SET = "|cffff5555[BananaLoot]|r No disenchanter is set (side menu > Set Disenchanter).",
        DE_ANNOUNCE = "%s goes to %s (Disenchant).",
        UI_BTN_DISENCHANT = "Disenchant",
        UI_WINNER_LABEL = "Winner: %s",
        UI_DE_LABEL = "Disenchanter: %s",
        UI_DE_NOT_SET_LABEL = "|cffff5555No disenchanter set|r",
        RAID_BTN_SYNC = "Raider sync",
        RAID_BTN_SYNC_TIP = "Sends the SR+ overview of all prepared raids to BananaLoot Raider (raid/party and guild) so everyone can see who reserved what.",
        RAID_BTN_IO = "Discord export/import",
        RAID_BTN_IO_TIP = "Exports a raid (name, players with SR and SR+, HR/BR/raid roll lists, timestamp) as text for a protected Discord channel, or imports such a text.",
        IO_TITLE = "Raid export / import (Discord)",
        IO_REFRESH = "Export again",
        IO_HINT = "Export: copy the text (Ctrl+A, Ctrl+C), post every line as its own Discord message. Import: paste the text(s) here and click Import.",
        IO_IMPORT = "Import",
        IO_CLOSE = "Close",
        IO_NORAID = "No prepared raid available.",
        IO_EXPORTED = "Export created, state %s.",
        IO_ERR_EMPTY = "The text box is empty - please paste the export from Discord.",
        IO_ERR_INCOMPLETE = "Export incomplete: found %d of %d parts. Please paste all lines.",
        IO_ERR_CHECKSUM = "Checksum mismatch - the text was changed or cut off while copying.",
        IO_ERR_FORMAT = "This is not a BananaLoot raid export.",
        IO_OLDER = "Not imported: the export (state %s) is not newer than your local raid (state %s).",
        IO_CONFIRM_NEW = "Import raid \"%s\" as a NEW raid?\n\n%d players, %d reservations\nExport state: %s",
        IO_CONFIRM_REPLACE = "Import raid \"%s\" and REPLACE your local state?\n\n%d players, %d reservations\nExport: %s\nYour state: %s",
        IO_DONE_NEW = "Raid \"%s\" imported (%d players) and created.",
        IO_DONE_REPLACED = "Raid \"%s\" imported (%d players), local state replaced.",
        SRS_SENT = "|cff33ff99BananaLoot|r: Raider sync: %d raid(s), %d item(s) sent (%d channel(s)).",
        SRS_NOGROUP = "|cffffcc00BananaLoot|r: Raider sync: neither in a group nor in a guild - nothing sent.",
        SRS_NORAID = "|cffffcc00BananaLoot|r: Raider sync: no prepared raid.",
        OPT_SRSYNC_LABEL = "Send SR+ overview to Raider automatically",
        OPT_SRSYNC_HINT = "Sends the SR+ overview of the active raid to BananaLoot Raider when the raid starts (raid and guild) and when it changes (raid/party only, at most every 40 seconds). Use the \"Raider sync\" button in the side menu to send all raids.",
        RAID_BTN_SET_DE = "Set Disenchanter",
        RAID_BTN_SET_BR = "Set BR Looter",
        SETPLAYER_DE_TITLE = "Set Disenchanter",
        SETPLAYER_BR_TITLE = "Set BR Looter",
        SETPLAYER_DE_HINT = "This player receives items nobody rolled for as soon as you click \"Disenchant\" in the loot window.",
        SETPLAYER_BR_HINT = "This player automatically receives all items of the Bank Reserve list. Without a setting, it is you.",
        SETPLAYER_CURRENT = "Current: %s",
        SETPLAYER_DE_NONE = "Current: not set",
        SETPLAYER_BR_NONE = "Current: you (default)",
        SETPLAYER_SAVE = "Save",
        SETPLAYER_CLEAR_DE = "Remove",
        SETPLAYER_CLEAR_BR = "Reset to default",
        SETPLAYER_NEED_NAME = "|cffff5555[BananaLoot]|r Please enter a player name.",
        SETPLAYER_NOT_IN_GROUP = "|cffffcc00[BananaLoot]|r Warning: %s is currently not in the raid/group. Please check the spelling.",
        SETPLAYER_DE_DONE = "|cff33ff99[BananaLoot]|r Disenchanter set: %s",
        SETPLAYER_BR_DONE = "|cff33ff99[BananaLoot]|r BR looter set: %s",
        SETPLAYER_DE_CLEARED = "|cff33ff99[BananaLoot]|r Disenchanter removed.",
        SETPLAYER_BR_CLEARED = "|cff33ff99[BananaLoot]|r BR looter reset (default: you).",
        RAID_STARTED = "|cff33ff99BananaLoot|r: raid started, %d attendees recorded.",
        RAID_ENDED = "|cff33ff99BananaLoot|r: raid ended. Duration %s, %d attendees. SR+ raised for %d reservations.",
        RAID_ENDED_NO_RAISE = "|cff33ff99BananaLoot|r: raid ended. Duration %s, %d attendees. SR+ was not raised.",
        RAID_TIMER_TEXT = "Raid running: %s  (%d attendees)",
        RAID_POPUP_END_TEXT = "Do you really want to end the raid?",
        NORAID_POPUP_TEXT = "|cffff5555No raid is running in BananaLoot!|r\n\nWithout \"Start raid\" the attendees, SR+ and the raid count (BananaGuild) are not recorded. Start it now?",
        NORAID_POPUP_START = "Start raid",
        NORAID_POPUP_LATER = "Later",
        NORAID_CHAT = "|cff33ff99BananaLoot|r: |cffff5555No raid is running!|r Attendees, SR+ and the raid count (BananaGuild) are not recorded. Start it: raid menu > Start raid.",
        RAID_POPUP_RAISE_TEXT = "Raise SR+ for all %s raiders?\n\nEvery SR of an attendee that was not won is raised by 1.",
        RAID_POPUP_RAISE_YES = "Yes, raise SR+",
        RAID_POPUP_RAISE_NO = "No, without raising",
        OPT_TAB_STATS = "Statistics",
        STATS_OVERVIEW_RAIDS = "Raids: %d   Total time: %s   Avg. duration: %s   Avg. attendees: %s",
        STATS_OVERVIEW_LOOT = "Items awarded: %d   (MS %d / OS %d / TM %d / Raid Roll %d / Manual %d)",
        STATS_NO_DATA = "No recorded raids yet. Start one with Start Raid in the SR window menu.",
        STATS_SEC_RAIDS = "RAIDS (newest first)",
        STATS_RAID_LINE = "#%d %s  %s  %d att.  %d items  %s",
        STATS_RAID_RAISED = "SR+: %d raised",
        STATS_RAID_NORAISE = "no SR+",
        STATS_RAID_RUNNING = "running",
        STATS_SEC_LOOT = "LOOT RANKING (Top 10)",
        STATS_LOOT_LINE = "%d. %s - %d  (MS %d / OS %d / TM %d)",
        STATS_SEC_ATT = "ATTENDANCE",
        STATS_ATT_LINE = "%s  %d/%d  %s %d%%",
        STATS_SEC_SRPLUS = "HIGHEST SR+ (Top 10)",
        STATS_SRPLUS_LINE = "%d. %s - %s - SR+ %d",
        STATS_PLAYERS_LABEL = "Raiders (click for details):",
        STATS_DETAIL_HINT = "Select a raider on the left.",
        STATS_DETAIL_ATT = "Raids attended: %d of %d (%d%%)",
        STATS_DETAIL_ITEMS = "Items received: %d",
        STATS_DETAIL_SPLIT = "MS: %d   OS: %d   TM: %d",
        STATS_DETAIL_OTHER = "Raid Roll: %d   Manual: %d",
        STATS_DETAIL_RAIDS = "Raids:",
        STATS_DETAIL_NONE = "not assigned to any recorded raid",
        OPT_RR_LABEL = "Round Robin for Main Spec (while raid is running)",
        OPT_RR_HINT = "Active while a raid is running (Start Raid). Every item won through an MS roll (without SR) raises the player's RR level. In MS rolls the lowest RR automatically has priority; only equal RR is decided by the roll. Off-spec still counts less than any MS roll. Ending the raid resets everything.",
        RR_ROLL_INFO = "Round Robin: %s (RR %d) counted. Not counted due to higher RR: %s",
        RR_WIN_COUNT = "|cff33ff99BananaLoot|r: Round Robin: %s is now RR %d.",
        RR_STATE_ON = "active",
        RR_STATE_OFF_OPTION = "off (option disabled)",
        RR_STATE_NO_RAID = "inactive (no raid running)",
        RR_STATUS_HEADER = "|cff33ff99BananaLoot|r Round Robin: %s",
        RR_STATUS_LINE = "  %s: RR %d",
        RR_STATUS_EMPTY = "  No MS wins in this raid yet.",
        RR_RESET_DONE = "|cff33ff99BananaLoot|r: Round Robin reset.",
        RR_RESET_NO_RAID = "|cffffcc00BananaLoot|r: no raid running, nothing to reset.",
        RR_RAID_START_ACTIVE = "|cff33ff99BananaLoot|r: Round Robin for Main Spec is active.",
        UI_STATUS_RR = " |cffffcc00[RR %d | %d not counted]|r",
        UI_BTN_RAIDLEAD = "Raid lead window",
        UI_BTN_RAIDLEAD_TOOLTIP = "Opens the raid lead window: edit announcements for raid start, bosses and raid end per raid.",
        RL_TITLE = "Raid Lead - Announcements",
        RL_ENABLE = "Enable automatic raid lead announcements",
        RL_SENDER_LABEL = "Sender (empty = raid leader only):",
        RL_DELAY_LABEL = "Message 2 automatically after (sec., 0 = button only):",
        RL_HINT = "Only the raid leader or the entered sender posts. Each boss announcement is posted only once per raid (other BananaLoot clients are informed, too). The boss texts are NOT posted to chat; they appear as an info window for players with BananaLoot Raider (everyone sees only the explanation for their role). Field 1 goes out when the boss is first targeted, field 2 via button or delay.",
        RL_GENERAL = "General",
        RL_GENERAL_NOTE = "Fallback for raids without their own text.",
        RL_UNVERIFIED = "Zone/boss names of this raid have not been verified in game.",
        RL_WELCOME = "Welcome message (on Start Raid)",
        RL_TRASH = "Trash notes (right after)",
        RL_ENDING = "Closing message (on End Raid)",
        RL_BTN_CHAT = "To chat",
        RL_BTN_CHAT_TIP = "Post this text to raid/party chat now (in a test run: Say).",
        RL_BTN_TEST = "Test run (Say)",
        RL_BTN_TEST_STOP = "Stop test",
        RL_BTN_TEST_TIP = "Posts all messages of this raid one after another in SAY chat (a test only, not raid chat).",
        RL_CHAT_NOGROUP = "|cffffcc00BananaLoot|r: Not in a group/raid - no raid chat to post to.",
        RL_CHAT_EMPTY = "|cffffcc00BananaLoot|r: The text is empty.",
        RL_CHAT_TOO_LONG = "|cffff5555BananaLoot|r: The text is too long (%d / 255 characters) and will not be posted.",
        RL_TEST_HEADER = "[BananaLoot test run] %s",
        RL_TEST_STARTED = "|cff33ff99BananaLoot|r: Test run: %d lines for %s are being posted to Say chat ...",
        RL_TEST_DONE = "|cff33ff99BananaLoot|r: Test run finished.",
        RL_TEST_STOPPED = "|cffffcc00BananaLoot|r: Test run stopped.",
        RL_POPUP_SEND1 = "Text 1 to chat",
        RL_POPUP_SEND2 = "Text 2 to chat",
        RL_POPUP_SENT = "|cff33ff99sent|r",
        RL_POPUP_CHANNEL = "Channel: %s (in addition to the Raider window)",
        RL_POPUP_OPT = "Popup with chat buttons when targeting a boss",
        RL_CH_SAY = "Say (test)",
        RL_CH_RAID = "Raid",
        RL_CH_PARTY = "Party",
        UI_BTN_RAIDER_TEST = "Raider boss test",
        UI_BTN_RAIDER_TEST_TIP = "Opens the boss overview of the test run in BananaLoot Raider: click any boss to see its info window the way a raider sees it. Only during the BananaLoot test run.",
        RAIDER_TEST_NEED_RUN = "|cffffcc00BananaLoot|r: The Raider boss test only works during the test run. Start \"Start test run\" first.",
        RAIDER_TEST_NO_RAIDER = "|cffffcc00BananaLoot|r: BananaLoot Raider is not loaded (or too old).",
        RL_BTN_SEND2 = "Send 2",
        RL_BTN_SEND1 = "Send 1",
        RL_BTN_RESET = "Defaults",
        RL_RESET_CONFIRM = "Reset all texts of this raid to the default texts?",
        RL_ANNOUNCING = "|cff33ff99BananaLoot|r: sending raid lead announcement for %s.",
        RL_CANNOT_SEND = "|cffffcc00BananaLoot|r: cannot send (not in a group or not the configured sender/raid leader).",
        RL_RESET_POSTED = "|cff33ff99BananaLoot|r: raid lead markers reset, bosses will be announced again.",
        OPT_RL_ENABLE_LABEL = "Raid lead announcements (enable feature)",
        OPT_RL_ENABLE_HINT = "Enables the whole raid lead feature: window, announcements on Start/End Raid and when targeting bosses. Default: off.",
        RL_DISABLED = "|cffffcc00BananaLoot|r: raid lead is disabled (Options > Management > enable raid lead announcements).",
        WHISPER_RAIDRES_REPLACED = "BananaLoot: Your SR reservation %s was overwritten by an external Raidres.top import. Now on SR: %s with SR+ %d. Please let me know if that is not correct.",
        WHISPER_RAIDRES_REMOVED = "BananaLoot: %s was removed from your SR by an external Raidres.top import. Please let me know if that is not correct.",
        OPT_RAIDRES_SRPLUS_LABEL = "Raidres.top SR+ takes priority",
        OPT_RAIDRES_SRPLUS_HINT = "Off (default): on a raidres.top import your local SR+ is kept if the item is already reserved. On: an SR+ value (greater than 0) supplied by raidres.top overwrites the local SR+.",
        IMPORT_RAIDRES_SHOW_RAW = "Show raw data",
        IMPORT_FAIL = "|cffff5555BananaLoot|r: Import failed - text invalid or copied incompletely.",
        IMPORT_OLD_WARNING = "|cffffcc00BananaLoot|r: Note - this SR list is already %d minute(s) old. Items may have been awarded since then.",
        MANAGE_ADD_WARNING = "|cffffcc00BananaLoot|r: Note - '%s' was added but is not currently in the raid/group. Please check the spelling.",
        HR_REMOVED_LIST = "|cff33ff99BananaLoot|r: %s removed from Hard Reserve.",

        UI_TITLE = "BananaLoot - SoftReserve / SR+",
        UI_TITLE_LOOT = "BananaLoot - Loot",
        UI_HINT = "Players reserve via whisper: |cffffff00sr [Item]|r  /  |cffffff00unsr [Item]|r",
        UI_BTN_OPEN_LOOT = "Loot Window",
        UI_BTN_OPEN_LOOT_TOOLTIP = "Opens the separate loot window (also opens automatically once loot is available).",
        UI_BTN_NEW_RAID = "New Raid",
        UI_BTN_WIPE = "Clear all SR+",
        UI_BTN_EXPORT = "Export",
        UI_BTN_IMPORT = "Import",
        UI_BTN_SAVE_RAID = "Save Raid",
        UI_BTN_LOAD_RAID = "Load Raid",
        UI_BTN_OPTIONS = "Options",
        UI_BTN_CSV_SR = "CSV: SR List",
        UI_BTN_CSV_LOG = "CSV: Loot Log",
        UI_BTN_CLEAR_LOG = "Clear Log",
        UI_POPUP_RESET_TEXT = "Clear all current SR reservations? (SR+ values are kept)",
        UI_POPUP_YES = "Yes",
        UI_POPUP_CANCEL = "Cancel",
        UI_POPUP_WIPE_TEXT = "Permanently delete ALL SR+ values of ALL players? This cannot be undone!",
        UI_POPUP_WIPE_YES = "Yes, clear everything",
        UI_OVERFLOW = "|cffff5555%d more item(s) not shown (limit %d)|r",
        UI_BTN_MANAGE = "Manage",
        UI_CHECK_RAIDROLL = "Raid Roll",
        UI_CHECK_RAIDROLL_TIP = "Check = item is on the Raid Roll list: it is raffled among the raid without a roll when auto mode starts (or the next time the loot opens).",
        UI_CHECK_RAIDROLL_HR = "This item is Hard Reserve and is never raffled. Change it via \"Manage\".",
        UI_RAIDROLL_SET = "|cff33ff99BananaLoot|r: %s is now on the Raid Roll list (raffled automatically in auto mode).",
        UI_RAIDROLL_UNSET = "|cff33ff99BananaLoot|r: %s is no longer on the Raid Roll list.",
        UI_BTN_MANAGE_TIP = "View and change the reservations of this item, enter a winner by hand",
        UI_BTN_ROLL_TIP = "Start a roll for this item (with SR: only the reservers may roll)",
        UI_BTN_ARF_TIP = "Open Roll: open roll for EVERYONE, SR is suspended for this roll",
        UI_BTN_ROLL = "Start Roll",
        UI_BTN_ARF = "Open Roll",
        UI_BTN_AWARD = "Award",
        UI_TAG_HR = " |cffff5555[HR]|r",
        UI_TAG_SR = " |cffffcc00[SR]|r",
        UI_TAG_OPEN = " |cff88ff88[Open]|r",
        UI_QTY = " |cff88ccff(x%d)|r",
        UI_NO_RESERVATIONS = "|cff888888(open to everyone -- no reservations yet)|r",
        UI_PLAYERS_MORE = " |cff888888(+%d more)|r",
        UI_STATUS_HR = "|cffff5555Hard Reserve -- manual award only via \"Manage\"|r",
        UI_STATUS_WAITING = "Waiting for: %s",
        UI_STATUS_EVALUATING = "Evaluating...",
        UI_STATUS_OPEN_TIMEOUT = "Roll open (no fixed end, see timeout)",
        UI_STATUS_WINNER = "Winner (%s): %s (roll %d, score %d)",
        UI_STATUS_NOBODY_ROLLED = "|cffff5555Nobody rolled.|r",

        OPT_BONUS_LABEL = "SR+ bonus per stack (default: 10):",
        OPT_SAVE_BTN = "Save",
        OPT_BONUS_HINT = "Example: value 10 -> a player with SR+2 gets +20 on their roll.",
        OPT_TIMEOUT_LABEL = "Roll timeout in seconds (default: 60):",
        OPT_COUNTDOWN_LABEL = "Enable chat countdown",
        OPT_COUNTDOWN_HINT = "Announces remaining time at 10, 5, 3, 2, 1 seconds in raid/party chat.",
        OPT_LOOTPREVIEW_LABEL = "Loot preview in raid/party chat",
        OPT_LOOTPREVIEW_HINT = "Posts an overview of all items in raid/party chat once, right when a new loot window is opened, BEFORE any rolling starts (with SR reservers, Hard Reserve, or \"open to everyone\"). Bank Reserve items are never shown here.",
        OPT_LANGUAGE_LABEL = "Chat and UI language:",
        OPT_UNKNOWN_REPLY_LABEL = "Reply on unrecognized whisper command",
        OPT_UNKNOWN_REPLY_HINT = "Only affects the default reply for unrecognized whispers (e.g. outside of a raid). SR/unSR/srlist/hr replies are unaffected.",
        OPT_UNKNOWN_REPLY_ON = "|cff33ff99BananaLoot|r: Reply on unrecognized command enabled.",
        OPT_UNKNOWN_REPLY_OFF = "|cff33ff99BananaLoot|r: Reply on unrecognized command disabled.",
        OPT_MANAGE_LABEL = "Management (rarely needed)",
        OPT_TAB_GENERAL = "General",
        OPT_TAB_AUTOMATION = "Automation",
        OPT_TAB_NETWORK = "Network",
        OPT_TAB_DISPLAY = "Display & Sound",
        OPT_TAB_MANAGE = "Management",
        OPT_SCALE_LABEL = "SR window scale in % (default: 100):",
        OPT_SCALE_HINT = "Shrinks or enlarges the SR window, e.g. 70-90 on small screens (e.g. 14 inch). Range: 50-150.",
        OPT_SCALE_SET = "|cff33ff99BananaLoot|r: SR window scale set to %d%%.",
        OPT_SCALE_INVALID = "|cffff5555BananaLoot|r: Please enter a value between 50 and 150.",
        OPT_LOOT_SCALE_LABEL = "Loot window scale in % (default: 100):",
        OPT_LOOT_SCALE_HINT = "Shrinks or enlarges the separate loot window, independent of the SR window scale above. Range: 50-150.",
        OPT_LOOT_SCALE_SET = "|cff33ff99BananaLoot|r: Loot window scale set to %d%%.",
        OPT_LOOT_SCALE_INVALID = "|cffff5555BananaLoot|r: Please enter a value between 50 and 150.",
        OPT_MAXSR_LABEL = "Max. number of SR per player (default: 1, range 1-4):",
        OPT_MAXSR_SET = "|cff33ff99BananaLoot|r: Max. number of SR per player set to %d.",
        OPT_MAXSR_INVALID = "|cffff5555BananaLoot|r: Please enter a value between 1 and 4.",
        OPT_MAXSR_HINT = "At 1, BananaLoot behaves as usual (a new SR automatically replaces the old one). At 2-4, players can reserve multiple items at once; once the limit is reached, 'unsr [Item]' must be sent first.",
        OPT_AUTOML_LABEL = "Auto Master Loot on boss target",
        OPT_AUTOML_HINT = "Automatically switches to Master Loot when you target a known raid boss (only has an effect while you're the party/raid leader). Never automatically switches back to Group Loot -- that remains manual via the ML/GL button.",
        OPT_ROLLSYNC_LABEL = "Roll sync with other BananaLoot users",
        OPT_ROLLSYNC_HINT = "Broadcasts roll progress (start, incoming rolls, winner) via addon message to raid/party members who also use BananaLoot. Recipients see a small popup window with the current standings/countdown and can roll directly from it; the chat also shows a debug line (|cff33ccff[BL-Sync]|r).",
        OPT_ROLLSYNC_SENDER_LABEL = "Also show popup when sending (as loot master)",
        OPT_MULTIWINNER_LABEL = "Multiple drops: top rolls win",
        OPT_MULTIWINNER_HINT = "When multiple copies of the same item are in the loot window (N copies), the top N rollers each win one copy in a single shared roll, instead of rolling each copy one after another.",
        OPT_TRADETRACKING_LABEL = "Trade tracking (automatic)",
        OPT_TRADETRACKING_HINT = "Automatically detects when an item awarded via BananaLoot is traded onward, and adds the new owner to the loot log entry (see /bl csvlog, \"Traded to\" column). Detection happens in your own trade window; a trade between two other players is only visible if one of them also has this option enabled.",
        TRADE_DETECTED = "|cff33ccff[BananaLoot]|r Handoff detected: %s -- %s to %s.",

        -- Roll sync popup (client window for incoming rolls)
        RSWIN_TITLE = "BananaLoot - Roll",
        RSWIN_MODE_SR = "SR",
        RSWIN_MODE_OPEN = "Open",
        RSWIN_MODE_ARF = "Open Roll",
        RSWIN_TIME_LEFT = "%d seconds left",
        RSWIN_TIE = "|cffffcc00Tie -- please roll again!|r",
        RSWIN_WINNER = "Winner: %s (roll %d, score %d)",
        RSWIN_NO_ROLLS = "|cff888888(no rolls yet)|r",
        RSWIN_RR_LEGEND = "|cffff5555X|r = not counted (higher RR)",
        RSWIN_MS_BTN = "MS",
        RSWIN_OS_BTN = "OS",
        RSWIN_TM_BTN = "TM",
        RSWIN_OVERFLOW = "|cffff5555%d more|r",

        -- Shared loot history (/bl history) -- current session only,
        -- not saved.
        WIN_HISTORY_TITLE = "Loot History",
        WIN_HISTORY_HINT = "Current session only -- not saved. Bank reserve awards deliberately don't appear here (they stay silent, see Bank Reserve).",
        HISTORY_EMPTY = "|cff888888(no awards in this session yet)|r",
        HISTORY_OVERFLOW = "|cffff5555%d older entries not shown|r",
        UI_BTN_RECOVERY = "SR+ Recovery",
        UI_BTN_RECOVERY_TOOLTIP = "View and restore SR+ values that were most recently displaced by a new reservation.",
        WIN_RECOVERY_TITLE = "SR+ Recovery",
        WIN_RECOVERY_HINT = "Shows, per player, the most recently displaced reservation (overwritten by a new SR or an import).",
        RECOVERY_EMPTY = "|cff888888(no overwritten reservations)|r",
        RECOVERY_RESTORE_BTN = "Restore",
        RECOVERY_RESTORED_MSG = "|cff33ff99BananaLoot|r: Reservation for %s restored (%s, SR+ %d).",
        RECOVERY_RESTORE_FAILED = "|cffff5555BananaLoot|r: Restore failed (player may have already reached the SR limit).",

        -- Sound feedback (optional, on by default)
        OPT_SOUND_LABEL = "Sound",
        OPT_SOUND_MASTER_LABEL = "Enable sounds (master switch)",
        OPT_SOUND_LOOT_LABEL = "Loot detected",
        OPT_SOUND_ROLL_LABEL = "Roll started",
        OPT_SOUND_WINNER_LABEL = "Winner determined",
        OPT_SOUND_AWARD_LABEL = "Item awarded",
        OPT_SOUND_CLICK_LABEL = "Click sound on all buttons",

        WIN_EXPORT_TITLE = "Export SR List",
        WIN_EXPORT_HINT = "Ctrl+A, Ctrl+C to copy - then send to your stand-in",
        WIN_IMPORT_TITLE = "Import SR List",
        WIN_IMPORT_HINT = "Paste an export (Ctrl+V): BananaLoot export or raidres.top (CSV/export), then click Import",
        WIN_IMPORT_BTN = "Import",
        WIN_CSV_SR_TITLE = "SR List as CSV (for Google Sheets)",
        WIN_CSV_HINT = "Ctrl+A, Ctrl+C - then paste into an empty Google Sheets cell (Ctrl+V)",
        WIN_CSV_LOG_TITLE = "Loot Log as CSV (for Google Sheets)",

        WIN_MANAGE_TITLE = "Manage SR List",
        MG_POPUP_TEXT = "Set %s as winner and award the item immediately?",
        MG_NONE = "|cff888888(no reservations)|r",
        MG_REMOVE_BTN = "Remove",
        MG_WIN_BTN = "Winner",
        MG_OVERFLOW = "|cffff5555%d more player(s) not shown (limit %d)|r",
        MG_ADD_LABEL = "Manually add a player (exact spelling):",
        MG_ADD_BTN = "Add",
        MG_CHOICE_TITLE = "Add player",
        MG_CHOICE_TEXT = "Add %s to this item:",
        MG_CHOICE_TEMP = "This drop only",
        MG_CHOICE_SR = "Add to SR list",
        MG_CHOICE_CANCEL = "Cancel",
        MG_TEMP_TAG = " |cff88aaff(this drop only)|r",
        MG_REMOVE_ITEM_BTN = "Remove item completely",
        MG_REMOVE_RESERVATION_BTN = "Delete reservation",
        MG_SKIP_DROP_BTN = "Skip drop",
        MG_HR_TAG = " |cffff5555(Hard Reserve)|r",

        WIN_HR_TITLE = "Hard Reserve Items",
        WIN_HR_HINT = "Add via /bl hr [Item] (shift-click to attach)",
        HR_REMOVE_BTN = "Remove",
        HR_EMPTY = "|cff888888(no Hard Reserve items)|r",
        HR_OVERFLOW = "|cffff5555%d more item(s) not shown|r",

        WIN_BR_TITLE = "Bank Reserve Items",
        WIN_BR_HINT = "Add via /bl br [Item] (shift-click to attach). These items are automatically and silently awarded to you on loot -- no roll, no announcement.",
        BR_REMOVE_BTN = "Remove",
        BR_EMPTY = "|cff888888(no Bank Reserve items)|r",
        BR_OVERFLOW = "|cffff5555%d more item(s) not shown|r",
        UI_BTN_HR_TOOLTIP = "Show Hard Reserve list",
        UI_BTN_BR_TOOLTIP = "Show Bank Reserve list",
        UI_BTN_RAIDLIST_TOOLTIP = "Show raid roll list (items are automatically rolled among the raid)",
        WIN_RAIDLIST_TITLE = "Raid Roll Items",
        WIN_RAIDLIST_HINT = "Add via /bl raidroll [Item][Item]... (shift-click to attach). These items are automatically rolled among all raid members reachable via master loot when looted. Bank Reserve and Hard Reserve take priority.",
        RAIDLIST_REMOVE_BTN = "Remove",
        RAIDLIST_EMPTY = "|cff888888(no raid roll items)|r",
        RAIDLIST_OVERFLOW = "|cffff5555%d more item(s) not shown|r",
        CMD_RAIDLIST_ADDED = "|cff33ff99BananaLoot|r: %s added to the raid roll list.",
        CMD_RAIDLIST_REMOVED = "|cff33ff99BananaLoot|r: Removed from the raid roll list.",
        CMD_RAIDLIST_REMOVE_FAIL = "|cffff5555BananaLoot|r: Item not found or not on the raid roll list.",
        CMD_RAIDLIST_NEED_LINK = "|cffff5555BananaLoot|r: Please shift-click item(s), e.g. /bl raidroll [Item].",
        RAIDLIST_AUTO_FAILED = "|cffff5555BananaLoot|r: Automatic raid roll for %s to %s failed -- item stays in the loot window.",

        -- LFM window
        WIN_LFM_TITLE = "LFM - Looking For More",
        LFM_TEXT_LABEL = "Text (posted to the World channel):",
        LFM_INTERVAL_LABEL = "Interval in minutes (min. 1):",
        LFM_BTN_START = "Start",
        LFM_BTN_STOP = "Stop",
        LFM_STARTED = "|cff33ff99BananaLoot|r: LFM started -- posting every %d minute(s) in the World channel.",
        LFM_STOPPED = "|cff33ff99BananaLoot|r: LFM stopped.",
        LFM_NEED_TEXT = "|cffff5555BananaLoot|r: Please enter a text first.",
        LFM_INTERVAL_INVALID = "|cffff5555BananaLoot|r: Please enter a value of at least %d minute(s).",
        LFM_CHANNEL_NOT_FOUND = "|cffff5555[BananaLoot]|r LFM: No World channel (e.g. /4) found/joined -- post skipped.",
        LFM_STATUS_RUNNING = "Active -- next post in %d seconds",
        LFM_STATUS_STOPPED = "Stopped",
        UI_BTN_LFM_TOOLTIP = "Open the LFM window (posts a text at regular intervals in the World channel)",

        -- Test mode (real engine with simulated loot/raid, see BananaLootTest.lua)
        UI_BTN_TEST_RUN = "Start Test Run",
        UI_BTN_TEST_TOOLTIP = "Simulates a real loot drop: 10 made-up items land in the normal loot window and 10 made-up raiders roll along. You roll and award like in a raid (Roll, ARF, Manage, Auto) and can roll yourself. Nothing is posted to real chats, and your real data is restored afterwards.",
        WIN_TEST_TITLE = "BananaLoot - TEST MODE",
        TEST_BANNER = "⚠ TEST MODE -- simulated raid, none of this is real ⚠",
        TEST_ALREADY_RUNNING = "|cffffcc00[TEST]|r A test run is already in progress.",
        TEST_BLOCKED_REAL = "|cffff5555[TEST]|r Test run not possible while a real roll is running or a real loot window is open.",
        TEST_COUNTDOWN_STARTING = "|cffffcc00[TEST]|r Test run starts in %d seconds. NOTHING is posted to real chat.",
        TEST_COUNTDOWN_TEXT = "Starting in %d seconds...",
        TEST_PICK_TITLE = "Test run: which test raid?",
        TEST_PICK_HINT = "Choose a raid. It is prepared and started like a real one (made-up players, HR, BR, Raid Roll and SR), then about 15 items drop.",
        TEST_PICK_ROW = "%s  |  %d HR, %d BR, %d Raid Roll, SR of %d players",
        TEST_PICK_NODATA = "no loot data",
        TEST_NO_SCENARIO = "|cffff5555BananaLoot|r: The loot data for this test raid is missing.",
        TEST_RAID_READY = "|cff33ff99BananaLoot|r: Test raid \"%s\" started: lists set, SR in the main window, SR list locked (the lock button reopens it).",
        TEST_RAIDER_HINT = "|cff33ccff[TEST]|r BananaLoot Raider is installed: every roll shows the Raider's roll popup, you can roll along with MS/OS/TM (test run only). Awards show up in the Raider's loot history.",
        TEST_DROPPED = "|cff33ccff[TEST]|r Test run started -- the items are in the loot window. Roll and award like in a raid, and roll yourself with /roll. End it via the test window.",
        TEST_HINT_HR = "|cff33ccff[TEST]|r Hint for the Hard Reserve item: add a player in the Manage window (e.g. Testopher) and award via \"Winner\".",
        TEST_STATUS = "Awarded: %d of %d  |  still in loot window: %d",
        TEST_ALL_DONE = "|cff33ccff[TEST]|r All items awarded -- the test run ends in %d seconds.",
        TEST_ENDED = "|cff33ccff[TEST]|r Test run finished -- %d items awarded, your real data has been restored.",
        TEST_RECOVERED = "|cffffcc00[BananaLoot]|r Interrupted test run detected -- your real data has been restored.",
        UI_BTN_TEST_OPEN_LOOT = "Open loot window",
        UI_BTN_TEST_END = "End test",
        UI_BTN_TEST_CANCEL = "Cancel",
        TEST_CHEER_1 = "%s cheers loudly over %s!",
        TEST_CHEER_2 = "%s does a little victory dance for %s!",
        TEST_CHEER_3 = "%s can barely believe their luck with %s!",
        TEST_CHEER_4 = "%s celebrates %s like it's Christmas!",
        TEST_CHEER_5 = "%s grins wide: finally, %s!",
        TEST_CURSE_1 = "%s curses quietly -- nothing again.",
        TEST_CURSE_2 = "%s kicks a virtual rock in frustration.",
        TEST_CURSE_3 = "%s mutters something about a 'cursed die'.",
        TEST_CURSE_4 = "%s sighs: 'maybe next time.'",
        TEST_CURSE_5 = "%s audibly grinds their teeth.",

        -- Save/Load Raid
        WIN_SAVE_RAID_TITLE = "Save Raid",
        WIN_SAVE_RAID_HINT = "Saves the current reservations, SR+ values, and the SR+ recovery list under this name (Hard Reserve/Bank Reserve are unaffected). An existing name will be overwritten after confirmation.",
        SAVE_RAID_NAME_LABEL = "Name:",
        SAVE_RAID_BTN = "Save",
        SAVE_RAID_NEED_NAME = "|cffff5555BananaLoot|r: Please enter a name.",
        SAVE_RAID_DONE = "|cff33ff99BananaLoot|r: Raid '%s' saved.",
        WIN_LOAD_RAID_TITLE = "Load Raid",
        WIN_LOAD_RAID_HINT = "Note: loads the saved reservations and SR+ values, replacing the current state.",
        LOAD_RAID_BTN = "Load",
        LOAD_RAID_DELETE_BTN = "Delete",
        LOAD_RAID_EMPTY = "|cff888888(no saved raids available)|r",
        LOAD_RAID_OVERFLOW = "|cffff5555%d more entr(y/ies) not shown|r",
        LOAD_RAID_DONE = "|cff33ff99BananaLoot|r: Raid '%s' loaded.",
        DELETE_RAID_DONE = "|cff33ff99BananaLoot|r: Saved raid '%s' deleted.",
        UI_POPUP_OVERWRITE_RAID_TEXT = "A saved raid named '%s' already exists. Overwrite it?",
        UI_POPUP_LOAD_RAID_TEXT = "Load raid '%s'? This will replace the current reservations and SR+ values.",
        UI_POPUP_DELETE_RAID_TEXT = "Permanently delete the saved raid '%s'?",

        MM_TOOLTIP_LEFT = "Left-click: open window",
        MM_TOOLTIP_RIGHT = "Right-click: settings",
        MM_TOOLTIP_DRAG = "Drag: change position along minimap edge",
        MM_TOOLTIP_SR_HEADER = "Current SR reservations:",
        MM_TOOLTIP_SR_MORE = "... and %d more",
    },
}

-- Aktuelle Sprache (Standard: Deutsch)
function BananaLoot:GetLanguage()
    EnsureDB()
    return BananaLoot_DB.settings.language or "de"
end

function BananaLoot:SetLanguage(lang)
    EnsureDB()
    if lang ~= "de" and lang ~= "en" then return false end
    BananaLoot_DB.settings.language = lang
    return true
end

-- Übersetzten String zum Schlüssel liefern (Fallback: Deutsch, dann der Schlüssel selbst)
function BananaLoot:L(key)
    local lang = self:GetLanguage()
    local tbl = LOCALE[lang] or LOCALE.de
    return tbl[key] or LOCALE.de[key] or key
end

-- Führt bei Bedarf Migrationsschritte für ältere SavedVariables-Strukturen aus.
-- Aktuell gibt es nur Version 1, das Grundgerüst steht aber für künftige
-- Strukturänderungen bereit (einfach if dbVersion < X then ... end ergänzen).
local function MigrateDB()
    EnsureDB()
    local v = BananaLoot_DB.dbVersion or 0
    if v < 1 then
        -- Version 1: erstmalige Einführung des Versionsfeldes, keine Datenänderung nötig.
        v = 1
    end
    BananaLoot_DB.dbVersion = v
end

function BananaLoot:GetStack(playerName, itemID)
    EnsureDB()
    local p = BananaLoot_DB.players[playerName]
    if not p then return 0 end
    return p[itemID] or 0
end

function BananaLoot:IncrementStack(playerName, itemID)
    EnsureDB()
    BananaLoot_DB.players[playerName] = BananaLoot_DB.players[playerName] or {}
    local cur = BananaLoot_DB.players[playerName][itemID] or 0
    BananaLoot_DB.players[playerName][itemID] = cur + 1
end

function BananaLoot:ResetStack(playerName, itemID)
    EnsureDB()
    if BananaLoot_DB.players[playerName] then
        BananaLoot_DB.players[playerName][itemID] = nil
    end
end

function BananaLoot:DecrementStack(playerName, itemID)
    EnsureDB()
    if BananaLoot_DB.players[playerName] then
        local cur = BananaLoot_DB.players[playerName][itemID] or 0
        if cur > 1 then
            BananaLoot_DB.players[playerName][itemID] = cur - 1
        elseif cur == 1 then
            BananaLoot_DB.players[playerName][itemID] = nil
        end
    end
end

-- Konfigurierbarer SR+ Bonus pro Stufe (Standard: 10)
function BananaLoot:GetBonusPerStack()
    EnsureDB()
    return BananaLoot_DB.settings.bonusPerStack or 10
end

function BananaLoot:SetBonusPerStack(value)
    EnsureDB()
    value = tonumber(value)
    if not value or value < 0 then return false end
    BananaLoot_DB.settings.bonusPerStack = value
    return true
end

-- Konfigurierbare Roll-Dauer in Sekunden (Standard: 60)
function BananaLoot:GetRollTimeout()
    EnsureDB()
    return BananaLoot_DB.settings.rollTimeout or 60
end

function BananaLoot:SetRollTimeout(value)
    EnsureDB()
    value = tonumber(value)
    if not value or value < 5 then return false end
    BananaLoot_DB.settings.rollTimeout = value
    return true
end

-- Chat-Countdown in den letzten Sekunden vor Rollende (Standard: an)
-- Weisse und graue Items (Qualitaet 0/1) im laufenden Raid automatisch per Raid-Roll verlosen
-- (ohne Chat-Ansage, damit der Raidchat nicht mit Muell vollaeuft). Standard: an.
function BananaLoot:GetLowQualityRaidRollEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.lowQualityRaidRoll == nil then return true end
    return BananaLoot_DB.settings.lowQualityRaidRoll
end

function BananaLoot:SetLowQualityRaidRollEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.lowQualityRaidRoll = value and true or false
end

function BananaLoot:GetChatCountdownEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.chatCountdown == nil then return true end
    return BananaLoot_DB.settings.chatCountdown
end

function BananaLoot:SetChatCountdownEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.chatCountdown = value and true or false
end

-- Loot-Vorschau im Raid-/Gruppenchat: postet beim Öffnen eines NEUEN
-- Loot-Fensters einmalig eine Item-für-Item-Übersicht (SR-Reservierer/
-- Hard Reserve/frei für alle), noch bevor irgendein Roll gestartet
-- wurde -- damit Spieler vorab wissen, wie jedes Item vergeben wird.
-- Bankreserve-Items tauchen hier bewusst NIE auf (siehe AnnounceLoot-
-- Preview), da sie per Definition lautlos/ohne Ankündigung vergeben
-- werden sollen. Standard: an.
-- Auto-Modus vergibt den Gewinner nach kurzer Pause automatisch (Standard: an). Aus: der
-- Auto-Modus kuendigt weiter jeden Roll an, wartet aber nach dem Gewinner auf "Vergeben".
function BananaLoot:GetAutoAwardEnabled()
    EnsureDB()
    return BananaLoot_DB.settings.autoAward ~= false
end

function BananaLoot:SetAutoAwardEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.autoAward = value and true or false
end

function BananaLoot:GetLootPreviewEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.lootPreviewEnabled == nil then return true end
    return BananaLoot_DB.settings.lootPreviewEnabled
end

function BananaLoot:SetLootPreviewEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.lootPreviewEnabled = value and true or false
end

-- SR-Liste sperren/entsperren: bei aktiver Sperre lehnt HandleWhisper neue
-- sr/unsr-Befehle ab (Standard: entsperrt). Reine Abfragen (srlist/hr/hrlist)
-- bleiben davon unberührt. Der Loot-Master selbst kann über das "Verwalten"-
-- Fenster trotz Sperre jederzeit manuell Änderungen vornehmen.
function BananaLoot:GetSRLocked()
    EnsureDB()
    if BananaLoot_DB.settings.srLocked == nil then return false end
    return BananaLoot_DB.settings.srLocked
end

function BananaLoot:SetSRLocked(value)
    EnsureDB()
    BananaLoot_DB.settings.srLocked = value and true or false
    -- Raid-Code: Raider ueber den neuen SR-Status informieren
    if self.RaidCodeOnLockChanged then self:RaidCodeOnLockChanged() end
end

-- Maximale Anzahl gleichzeitiger SR-Reservierungen pro Spieler (Standard: 1).
-- Bei 1 verhält sich das Addon exakt wie bisher (neue Reservierung ersetzt
-- automatisch die alte, SR+ verfällt). Bei 2-4 kann ein Spieler mehrere
-- Items parallel reservieren; ist das Limit erreicht, wird ein weiteres
-- "sr [Item]" abgelehnt -- der Spieler muss zuerst "unsr [Item]" schicken.
function BananaLoot:GetMaxSRCount()
    EnsureDB()
    return BananaLoot_DB.settings.maxSRCount or 1
end

function BananaLoot:SetMaxSRCount(value)
    EnsureDB()
    value = tonumber(value)
    if not value or value < 1 or value > 4 then return false end
    BananaLoot_DB.settings.maxSRCount = value
    return true
end

-- Automatisches Master Loot beim Anvisieren eines bekannten Raid-Bosses
-- (Standard: an). Greift nur, wenn aktuell NICHT bereits Masterloot aktiv
-- ist -- ist ML schon gesetzt, passiert nichts. Schaltet NIE automatisch
-- zurück auf Gruppenloot, das bleibt bewusst manuell (ML/GL-Button in der
-- UI, siehe BananaLootUI.lua).
function BananaLoot:GetAutoMasterLootEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.autoMasterLoot == nil then return true end
    return BananaLoot_DB.settings.autoMasterLoot
end

function BananaLoot:SetAutoMasterLootEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.autoMasterLoot = value and true or false
end

-- Roll-Sync (AddonMessage-Broadcast des Roll-Fortschritts an alle
-- BananaLoot-Clients im Raid/der Gruppe). Standard: AUS -- neue
-- Netzwerkfunktionalität, bewusst nicht standardmäßig aktiv. Eine
-- gemeinsame Option für Senden (als Loot-Master) UND Empfangen (als
-- normaler Raider) -- je nach aktueller Rolle greift automatisch das
-- Richtige, kein separates Senden/Empfangen-Umschalten nötig.
function BananaLoot:GetRollSyncEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.rollSyncEnabled == nil then return false end
    return BananaLoot_DB.settings.rollSyncEnabled
end

function BananaLoot:SetRollSyncEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.rollSyncEnabled = value and true or false
end

-- Zeigt das Roll-Sync-Popup auch beim Absender (Loot-Master) selbst an.
-- Standard: AUS -- der Master hat sein Loot-Fenster ja schon mit
-- denselben Infos, das Popup wäre für ihn redundant, außer er möchte
-- es trotzdem (z.B. zum Testen).
function BananaLoot:GetRollSyncShowForSender()
    EnsureDB()
    if BananaLoot_DB.settings.rollSyncShowForSender == nil then return false end
    return BananaLoot_DB.settings.rollSyncShowForSender
end

function BananaLoot:SetRollSyncShowForSender(value)
    EnsureDB()
    BananaLoot_DB.settings.rollSyncShowForSender = value and true or false
end

-- "Top N gewinnen" bei Mehrfachdrops: liegen mehrere Kopien desselben Items
-- im Loot-Fenster, gewinnen die besten N Werfer je eine Kopie in EINEM
-- gemeinsamen Roll, statt wie bisher jede Kopie einzeln nacheinander zu
-- verrollen (N = Anzahl der Kopien). Standard: AUS -- ohne aktivierte
-- Option verhält sich jede Auswertung exakt wie zuvor (siehe StartRoll/
-- ResolveActiveRoll).
function BananaLoot:GetMultiWinnerEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.multiWinnerEnabled == nil then return false end
    return BananaLoot_DB.settings.multiWinnerEnabled
end

function BananaLoot:SetMultiWinnerEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.multiWinnerEnabled = value and true or false
end

-- Trade-Tracking: erkennt automatisch, wenn ein über BananaLoot vergebenes
-- Item per Handel an einen anderen Spieler weitergegeben wird (siehe
-- Abschnitt 4c). Standard: AUS -- wie Roll-Sync neue Netzwerkfunktionalität,
-- bewusst nicht standardmäßig aktiv.
function BananaLoot:GetTradeTrackingEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.tradeTrackingEnabled == nil then return false end
    return BananaLoot_DB.settings.tradeTrackingEnabled
end

function BananaLoot:SetTradeTrackingEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.tradeTrackingEnabled = value and true or false
end

-- raidres.top-Import: Soll ein von raidres.top gelieferter SR+ Wert (> 0) das
-- lokale SR+ ueberschreiben, wenn der Spieler das Item bereits auf SR hat?
-- Standard: AUS -- das lokale SR+ hat Vorrang und bleibt erhalten.
function BananaLoot:GetRaidResSRPlusOverride()
    EnsureDB()
    if BananaLoot_DB.settings.raidresSRPlusOverride == nil then return false end
    return BananaLoot_DB.settings.raidresSRPlusOverride
end

function BananaLoot:SetRaidResSRPlusOverride(value)
    EnsureDB()
    BananaLoot_DB.settings.raidresSRPlusOverride = value and true or false
end

-- Setzt den SR+ Stack direkt auf einen bestimmten Wert (statt schrittweise
-- über IncrementStack/DecrementStack). Wird für die Wiederherstellung einer
-- versehentlich überschriebenen Reservierung gebraucht.
function BananaLoot:SetStack(playerName, itemID, value)
    EnsureDB()
    BananaLoot_DB.players[playerName] = BananaLoot_DB.players[playerName] or {}
    if value and value > 0 then
        BananaLoot_DB.players[playerName][itemID] = value
    else
        BananaLoot_DB.players[playerName][itemID] = nil
    end
end

-- Merkt sich die zuletzt durch eine neue Reservierung verdrängte
-- Reservierung eines Spielers (inkl. seines SR+ Stacks), damit der
-- Loot-Master sie im Fehlerfall ("Spieler hat sich vertan") manuell über
-- das SR+-Wiederherstellungsfenster zurückholen kann. Es wird je Spieler
-- immer nur der letzte Verdrängungsvorgang gespeichert.
function BananaLoot:RecordOverwrittenReservation(playerName, itemID)
    EnsureDB()
    local oldRes = self.reservations[itemID]
    local link = (oldRes and oldRes.link) or self.knownLootItems[itemID] or ("item:" .. itemID .. ":0:0:0:0:0:0:0")
    BananaLoot_DB.lastOverwritten[playerName] = {
        itemID = itemID,
        link = link,
        stack = self:GetStack(playerName, itemID),
    }
end

function BananaLoot:GetOverwrittenList()
    EnsureDB()
    return BananaLoot_DB.lastOverwritten
end

-- Stellt die zuletzt verdrängte Reservierung eines Spielers wieder her:
-- setzt die Reservierung erneut (respektiert dabei weiterhin das aktuelle
-- SR-Limit) und schreibt den gemerkten SR+ Stack zurück.
function BananaLoot:RestoreOverwrittenReservation(playerName)
    local entry = self:GetOverwrittenList()[playerName]
    if not entry then return false end

    local ok = self:AddReservation(entry.link, playerName, true)
    if ok then
        self:SetStack(playerName, entry.itemID, entry.stack)
        self:GetOverwrittenList()[playerName] = nil
        return true
    end
    return false
end

-- Ersetzt einen "rohen" Platzhalter-Link (z.B. "item:61260:0:0:0:0:0:0:0"
-- aus dem raidres.top-Import, der keinen echten Namen enthält) durch den
-- echten, farbcodierten Item-Link, SOBALD der Client die Item-Daten kennt
-- (GetItemInfo liefert die Namen/Farbe erst nach einer kurzen, asynchronen
-- Serverabfrage, siehe bereits vorhandene Icon-Retry-Logik in der UI).
-- Gibt true zurück, wenn tatsächlich etwas aktualisiert wurde (für die UI,
-- um zu wissen, ob ein Refresh nötig ist).
function BananaLoot:TryUpgradeSyntheticLink(itemID)
    local res = self.reservations[itemID]
    local needsUpgrade = (res and res.link and not string.find(res.link, "|Hitem:")) and true or false
    if not needsUpgrade and self.knownLootItems[itemID] and not string.find(self.knownLootItems[itemID], "|Hitem:") then
        needsUpgrade = true
    end
    if not needsUpgrade then return false end

    local _, properLink = GetItemInfo("item:" .. itemID .. ":0:0:0:0:0:0:0")
    if not properLink then
        -- GetItemInfo liefert auf diesem Server fuer unbekannte Items nie
        -- etwas -- als Fallback die statische Item-DB probieren, bevor wir
        -- endgueltig aufgeben (siehe BananaLootItemDB.lua).
        local staticInfo = self:GetStaticItemInfo(itemID)
        if staticInfo and staticInfo.name then
            if staticInfo.quality and not self.itemQualityHints[itemID] then
                self.itemQualityHints[itemID] = staticInfo.quality
            end
            properLink = self:BuildItemLink(itemID, staticInfo.name)
        end
    end
    if not properLink then return false end

    if res then res.link = properLink end
    if self.knownLootItems[itemID] then self.knownLootItems[itemID] = properLink end
    self:SaveSession()
    return true
end

-- Automatische Rückantwort bei unbekanntem Whisper-Befehl (Standard: an)
function BananaLoot:GetUnknownCommandReplyEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.unknownCommandReplyEnabled == nil then return true end
    return BananaLoot_DB.settings.unknownCommandReplyEnabled
end

function BananaLoot:SetUnknownCommandReplyEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.unknownCommandReplyEnabled = value and true or false
end

-- Skalierung des Hauptfensters in Prozent (Standard: 100, Bereich 50-150).
-- Als Ganzzahl-Prozent statt Dezimalfaktor gespeichert, damit sich die
-- Eingabe an die bestehenden numerischen EditBoxen (SetNumeric) anpasst.
function BananaLoot:GetUIScalePercent()
    EnsureDB()
    return BananaLoot_DB.settings.uiScalePercent or 100
end

function BananaLoot:SetUIScalePercent(value)
    EnsureDB()
    value = tonumber(value)
    if not value or value < 50 or value > 150 then return false end
    BananaLoot_DB.settings.uiScalePercent = value
    return true
end

function BananaLoot:GetUIScale()
    return self:GetUIScalePercent() / 100
end

-- Separate Skalierung nur für das Loot-Fenster (Standard: 100, Bereich
-- 50-150), unabhängig von der SR-Fenster-Skalierung oben -- beide
-- Fenster werden unterschiedlich oft/groß genutzt, daher ein eigener
-- Wert statt eines gemeinsamen "UI-Skalierung"-Reglers für beide.
function BananaLoot:GetLootUIScalePercent()
    EnsureDB()
    return BananaLoot_DB.settings.lootUiScalePercent or 100
end

function BananaLoot:SetLootUIScalePercent(value)
    EnsureDB()
    value = tonumber(value)
    if not value or value < 50 or value > 150 then return false end
    BananaLoot_DB.settings.lootUiScalePercent = value
    return true
end

function BananaLoot:GetLootUIScale()
    return self:GetLootUIScalePercent() / 100
end

-- ============================================================
-- 1c) SOUND-FEEDBACK (optional, standardmäßig an)
-- Ein übergreifender Hauptschalter (GetSoundEnabled) sowie vier einzelne
-- Schalter für die Event-Sounds (Loot/Roll/Gewinner/Award), damit jedes
-- Event für sich abschaltbar ist, ohne alle Sounds komplett auszuschalten.
-- Der Klick-Sound auf UI-Buttons wird bewusst über EINEN eigenen globalen
-- Schalter gesteuert statt über 25+ Einzelschalter je Button.
-- ============================================================
function BananaLoot:GetSoundEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.soundEnabled == nil then return true end
    return BananaLoot_DB.settings.soundEnabled
end

function BananaLoot:SetSoundEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.soundEnabled = value and true or false
end

function BananaLoot:GetSoundLootDetectedEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.soundLootDetected == nil then return true end
    return BananaLoot_DB.settings.soundLootDetected
end

function BananaLoot:SetSoundLootDetectedEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.soundLootDetected = value and true or false
end

function BananaLoot:GetSoundRollStartedEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.soundRollStarted == nil then return true end
    return BananaLoot_DB.settings.soundRollStarted
end

function BananaLoot:SetSoundRollStartedEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.soundRollStarted = value and true or false
end

function BananaLoot:GetSoundWinnerEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.soundWinner == nil then return true end
    return BananaLoot_DB.settings.soundWinner
end

function BananaLoot:SetSoundWinnerEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.soundWinner = value and true or false
end

function BananaLoot:GetSoundAwardEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.soundAward == nil then return true end
    return BananaLoot_DB.settings.soundAward
end

function BananaLoot:SetSoundAwardEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.soundAward = value and true or false
end

function BananaLoot:GetSoundButtonClicksEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.soundButtonClicks == nil then return true end
    return BananaLoot_DB.settings.soundButtonClicks
end

function BananaLoot:SetSoundButtonClicksEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.soundButtonClicks = value and true or false
end

-- Zentrale, pcall-abgesicherte Wiedergabe für Event-Sounds. specificEnabled
-- wird vom Aufrufer übergeben (z.B. self:GetSoundWinnerEnabled()), damit
-- diese Funktion nicht wissen muss, um welches Event es sich handelt.
function BananaLoot:PlayEventSound(soundName, specificEnabled)
    if not self:GetSoundEnabled() then return end
    if not specificEnabled then return end
    pcall(function() BLPlaySound(soundName) end)
end

-- Einheitlicher Klick-Sound für UI-Buttons (eigener globaler Schalter,
-- respektiert zusätzlich den übergeordneten Master-Schalter -- "Sounds
-- aktivieren" soll wirklich ALLE Addon-Sounds stummschalten können).
function BananaLoot:PlayClickSound()
    if not self:GetSoundEnabled() then return end
    if not self:GetSoundButtonClicksEnabled() then return end
    pcall(function() BLPlaySound("igMainMenuOptionCheckBoxOn") end)
end

-- ============================================================
-- 2) AKTUELLE SESSION (Reservierungen)
-- ============================================================
BananaLoot.reservations = {}       -- [itemID] = { link, name, players={}, order={} }
BananaLoot.playerReservedItems = {} -- [name] = { itemID1, itemID2, ... } (chronologisch, älteste zuerst; Anzahl begrenzt durch GetMaxSRCount)
BananaLoot.knownLootItems = {}     -- [itemID] = link (aktuell im Loot-Fenster sichtbar, auch ohne SR)
BananaLoot.knownLootIcons = {}     -- [itemID] = Icon-Pfad aus BLLootSlotInfo (bleibt auch nach Schließen des Loot-Fensters erhalten, im Gegensatz zu knownLootItems wird hier nichts überschrieben)
BananaLoot.lootCounts = {}         -- [itemID] = Anzahl noch offener Kopien im aktuellen Loot-Fenster (Mehrfachdrops)
BananaLoot.lastWhisperTime = {}    -- [name] = GetTime() der letzten verarbeiteten Whisper-Anfrage (Spam-Schutz)
BananaLoot.itemQualityHints = {}   -- [itemID] = Qualitätsstufe (0-6), z.B. aus raidres.top-Import (liefert nie einen Namen, aber die Qualität) -- für Rarity-Farbe der "Item #ID"-Platzhalteranzeige, solange der echte Name noch nicht bekannt ist
BananaLoot.playerClasses = {}      -- [name] = Klassen-Token (z.B. "WARRIOR"), aus dem Raid-/Gruppen-Roster (siehe GetCurrentRosterSet) -- rein session-lokaler Anzeige-Cache, nicht gespeichert, bleibt aber auch nach Verlassen/Disconnect eines Spielers erhalten (wird nur überschrieben, nie gelöscht)

-- Standard-WoW-Qualitätsfarben (wie ITEM_QUALITY_COLORS), als Hex ohne "|c"-Präfix.
local QUALITY_COLOR_HEX = {
    [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd",
    [4] = "a335ee", [5] = "ff8000", [6] = "e6cc80",
}

-- Liefert den Farbcode (ohne "|c"-Präfix) für eine bekannte Qualitätsstufe,
-- oder weiß als Fallback, falls keine Qualität hinterlegt ist.
function BananaLoot:GetQualityColorHex(itemID)
    local quality = self.itemQualityHints[itemID]
    return (quality and QUALITY_COLOR_HEX[quality]) or "ffffff"
end

-- Standard-WoW-Klassenfarben (wie RAID_CLASS_COLORS), als Hex ohne
-- "|c"-Präfix. Nur die neun Vanilla-Klassen.
local CLASS_COLOR_HEX = {
    WARRIOR = "c79c6e", PALADIN = "f58cba", HUNTER = "abd473",
    ROGUE = "fff569", PRIEST = "ffffff", SHAMAN = "0070de",
    MAGE = "69ccf0", WARLOCK = "9482c9", DRUID = "ff7d0a",
}

-- Liefert den Farbcode (ohne "|c"-Präfix) für einen Spielernamen anhand
-- der zuletzt bekannten Klasse (playerClasses-Cache, siehe
-- GetCurrentRosterSet), oder weiß als Fallback, falls die Klasse (noch)
-- unbekannt ist (z.B. Spieler noch nie im Roster gesehen).
function BananaLoot:GetClassColorHex(name)
    local class = self.playerClasses[name]
    return (class and CLASS_COLOR_HEX[class]) or "ffffff"
end

-- Baut den farbcodierten Anzeigenamen eines Spielers (Klassenfarbe, siehe
-- GetClassColorHex) -- zentrale Hilfsfunktion für die Addon-Fenster
-- (SR-/Loot-Fenster, Verwalten, Historie, Roll-Sync-Popup). Bewusst NICHT
-- für Chat-/Whisper-Ausgaben verwendet (Raid-/Gruppenchat-Ankündigungen,
-- Whisper-Antworten, lokale Chat-Log-Zeilen bleiben unverändert).
function BananaLoot:ColoredName(name)
    if not name then return name end
    return "|cff" .. self:GetClassColorHex(name) .. name .. "|r"
end

-- Liefert Name (+ ggf. Qualitaet) aus der mitgelieferten statischen Item-
-- Datenbank (BananaLootItemDB.lua), falls dort vorhanden, sonst nil.
-- Diese DB dient als VORGELAGERTER Fallback zu GetItemInfo(): auf diesem
-- Server liefert GetItemInfo() fuer dem Client unbekannte Items nie Daten,
-- die statische DB kennt viele Items trotzdem schon vor dem ersten Loot.
function BananaLoot:GetStaticItemInfo(itemID)
    local e = BananaLoot_ItemDB and BananaLoot_ItemDB[itemID]
    if e then return e end
    -- zweite Quelle: BananaLootItemInfoExtra.lua (AtlasLoot, fehlende Items)
    if not self.extraInfoCache then self.extraInfoCache = {} end
    local x = self.extraInfoCache[itemID]
    if x then return x end
    local raw = BananaLoot_ItemInfoExtra and BananaLoot_ItemInfoExtra[itemID]
    if raw then
        x = { name = raw[1], quality = raw[2], icon = raw[3] }
        self.extraInfoCache[itemID] = x
        return x
    end
    return nil
end

-- Baut aus einer Item-ID und einem bekannten Namen einen vollstaendigen,
-- farbcodierten Chat-Link (ohne GetItemInfo/Server-Query). Nutzt die
-- aktuell hinterlegte Qualitaetsvermutung (itemQualityHints, meist von
-- raidres.top) fuer die Farbe, Standard weiss falls nichts bekannt ist.
function BananaLoot:BuildItemLink(itemID, name)
    return "|cff" .. self:GetQualityColorHex(itemID) .. "|Hitem:" .. itemID .. ":0:0:0:0:0:0:0|h[" .. name .. "]|h|r"
end

-- Entfernt führende/nachfolgende Leerzeichen (kein string.gmatch in Lua 5.0)
local function Trim(str)
    if not str then return str end
    local _, _, captured = string.find(str, "^%s*(.-)%s*$")
    return captured or str
end

local function GetItemIDFromLink(link)
    if not link then return nil end
    local _, _, id = string.find(link, "item:(%d+)")
    if id then return tonumber(id) end
    return nil
end

local function GetItemNameFromLink(link)
    if not link then return nil end
    local _, _, name = string.find(link, "%[(.-)%]")
    return name or link
end

-- Entfernt playerName aus dem order-Array einer Reservierung (falls vorhanden).
-- Zentrale Hilfsfunktion, da diese Schleife an mehreren Stellen benötigt wird.
local function RemovePlayerFromOrder(order, playerName)
    for i = 1, table.getn(order) do
        if order[i] == playerName then
            table.remove(order, i)
            return true
        end
    end
    return false
end

-- Entfernt einen Wert (z.B. eine Item-ID) aus einem einfachen Array.
-- Gleiches Prinzip wie RemovePlayerFromOrder, nur generisch für IDs statt
-- Spielernamen -- wird für playerReservedItems gebraucht (Mehrfach-SR).
local function RemoveIDFromArray(array, id)
    for i = 1, table.getn(array) do
        if array[i] == id then
            table.remove(array, i)
            return true
        end
    end
    return false
end

-- ============================================================
-- 1b) HARD RESERVE (HR) -- dauerhaft, bis manuell entfernt.
-- HR-Items werden NICHT über Whisper reservierbar, nicht in der
-- Auto-Roll-Schleife verrollt, sondern ausschließlich manuell
-- (im "Verwalten"-Fenster) an einen Spieler vergeben.
-- ============================================================
function BananaLoot:IsHardReserve(itemID)
    EnsureDB()
    return BananaLoot_DB.hardReserves[itemID] ~= nil
end

function BananaLoot:AddHardReserve(itemLink)
    local id = GetItemIDFromLink(itemLink)
    if not id then return false end
    EnsureDB()
    -- Ein Item steht immer nur in EINER Liste (BR > HR > Raidroll).
    BananaLoot_DB.bankReserves[id] = nil
    BananaLoot_DB.raidRolls[id] = nil
    BananaLoot_DB.hardReserves[id] = { link = itemLink }
    return true, id
end

function BananaLoot:RemoveHardReserve(itemID)
    EnsureDB()
    if BananaLoot_DB.hardReserves[itemID] then
        BananaLoot_DB.hardReserves[itemID] = nil
        return true
    end
    return false
end

function BananaLoot:GetHardReserveList()
    EnsureDB()
    return BananaLoot_DB.hardReserves
end

-- ============================================================
-- 1b-2) BANK RESERVE (BR) -- Items, die nie verrollt und nicht im Chat
-- angekündigt werden, sondern beim Looten automatisch und lautlos an
-- den Lootmaster selbst gehen (z.B. Tradeskill-Mats für die Gildenbank,
-- BoE-Items zum Verkauf/Craften).
-- ============================================================
function BananaLoot:IsBankReserve(itemID)
    EnsureDB()
    return BananaLoot_DB.bankReserves[itemID] ~= nil
end

function BananaLoot:AddBankReserve(itemLink)
    local id = GetItemIDFromLink(itemLink)
    if not id then return false end
    EnsureDB()
    BananaLoot_DB.hardReserves[id] = nil
    BananaLoot_DB.raidRolls[id] = nil
    BananaLoot_DB.bankReserves[id] = { link = itemLink }
    return true, id
end

function BananaLoot:RemoveBankReserve(itemID)
    EnsureDB()
    if BananaLoot_DB.bankReserves[itemID] then
        BananaLoot_DB.bankReserves[itemID] = nil
        return true
    end
    return false
end

function BananaLoot:GetBankReserveList()
    EnsureDB()
    return BananaLoot_DB.bankReserves
end

-- ============================================================
-- 1b-3) RAIDROLL-LISTE -- Items, die beim Looten automatisch per
-- Zufalls-Raidroll (siehe DoRaidRoll/AwardRaidRollItem) unter den im Raid
-- anwesenden und per Masterloot erreichbaren Spielern vergeben werden,
-- ohne dass der Lootmaster jedes Mal manuell eingreifen muss.
-- Prioritaet bei Ueberschneidung: Bankreserve > Hard Reserve > Raidroll.
-- ============================================================
function BananaLoot:IsRaidRollItem(itemID)
    EnsureDB()
    return BananaLoot_DB.raidRolls[itemID] ~= nil
end

function BananaLoot:AddRaidRollItem(itemLink)
    local id = GetItemIDFromLink(itemLink)
    if not id then return false end
    EnsureDB()
    BananaLoot_DB.hardReserves[id] = nil
    BananaLoot_DB.bankReserves[id] = nil
    BananaLoot_DB.raidRolls[id] = { link = itemLink }
    return true, id
end

function BananaLoot:RemoveRaidRollItem(itemID)
    EnsureDB()
    if BananaLoot_DB.raidRolls[itemID] then
        BananaLoot_DB.raidRolls[itemID] = nil
        return true
    end
    return false
end

-- Haken "Raid-Roll" in der Loot-Ansicht: Item auf die Raid-Roll-Liste setzen bzw. wieder
-- entfernen. Gilt nur fuer die laufende Liste (beim naechsten Raid-Start raeumt der Raid-Setup die
-- Liste fuer die Items des Raids ohnehin neu auf). Hard-Reserve-Items bleiben unberuehrt.
function BananaLoot:SetRaidRollFromLoot(itemID, link, on)
    EnsureDB()
    if on then
        if self:IsHardReserve(itemID) then return false end
        local ok = self:AddRaidRollItem(link or ("item:" .. itemID))
        return ok and true or false
    end
    self:RemoveRaidRollItem(itemID)
    return true
end

-- Haken "BR" in der Loot-Ansicht: Item auf die Bankchar-Liste (Bankreserve) setzen bzw. entfernen.
-- Hard-Reserve-Items bleiben unberuehrt. Bankreserve verdraengt die Raid-Roll-Liste.
function BananaLoot:SetBankReserveFromLoot(itemID, link, on)
    EnsureDB()
    if on then
        if self:IsHardReserve(itemID) then return false end
        local ok = self:AddBankReserve(link or ("item:" .. itemID))
        return ok and true or false
    end
    self:RemoveBankReserve(itemID)
    return true
end

function BananaLoot:GetRaidRollList()
    EnsureDB()
    return BananaLoot_DB.raidRolls
end

-- Alle Item-Links aus einem Text (z.B. mehrere per Shift-Klick angehaengte).
function BananaLoot:ExtractAllLinks(msg)
    local links = {}
    local init = 1
    while true do
        local s, e = string.find(msg, "|c%x+|Hitem:.-|h%[.-%]|h|r", init)
        if not s then break end
        table.insert(links, string.sub(msg, s, e))
        init = e + 1
    end
    return links
end

-- ============================================================
-- Disenchanter und BR-Looter (Empfänger für Disenchant-Vergaben bzw.
-- Bankreserve-Items). Gespeichert in BananaLoot_DB.settings. Nicht
-- gesetzt = Disenchanter: keiner, BR-Looter: der Lootmaster selbst.
-- ============================================================
local function NormalizePlayerName(name)
    if not name then return nil end
    local _, _, trimmed = string.find(name, "^%s*(.-)%s*$")
    if not trimmed or trimmed == "" then return nil end
    return string.upper(string.sub(trimmed, 1, 1)) .. string.lower(string.sub(trimmed, 2))
end

function BananaLoot:GetDisenchanter()
    EnsureDB()
    local n = BananaLoot_DB.settings.disenchanter
    if n and n ~= "" then return n end
    return nil
end

function BananaLoot:SetDisenchanter(name)
    EnsureDB()
    BananaLoot_DB.settings.disenchanter = NormalizePlayerName(name)
    return BananaLoot_DB.settings.disenchanter
end

function BananaLoot:GetBRLooter()
    EnsureDB()
    local n = BananaLoot_DB.settings.brLooter
    if n and n ~= "" then return n end
    return nil
end

function BananaLoot:GetHRLooter()
    EnsureDB()
    local n = BananaLoot_DB.settings.hrLooter
    if n and n ~= "" then return n end
    return nil
end

function BananaLoot:SetHRLooter(name)
    EnsureDB()
    BananaLoot_DB.settings.hrLooter = NormalizePlayerName(name)
    return BananaLoot_DB.settings.hrLooter
end

function BananaLoot:SetBRLooter(name)
    EnsureDB()
    BananaLoot_DB.settings.brLooter = NormalizePlayerName(name)
    return BananaLoot_DB.settings.brLooter
end

-- Ist der Name (ohne Beachtung der Gross-/Kleinschreibung) aktuell im
-- Raid bzw. in der Gruppe? Nur für den Tippfehler-Hinweis beim Setzen.
function BananaLoot:IsNameInGroup(name)
    if not name then return false end
    local lname = string.lower(name)
    if string.lower(UnitName("player") or "") == lname then return true end
    for i = 1, GetNumRaidMembers() do
        local n = BLRaidRoster(i)
        if n and string.lower(n) == lname then return true end
    end
    for i = 1, GetNumPartyMembers() do
        local n = BLUnitName("party" .. i)
        if n and string.lower(n) == lname then return true end
    end
    return false
end

-- ============================================================
-- 1b-3) RAID SPEICHERN/LADEN -- benannte lokale Snapshots des
-- aktuellen SR-Stands (Reservierungen, SR+ Werte, SR+-Wiederher-
-- stellungsliste), z.B. um mehrere Raidabende sauber getrennt zu
-- sichern und bei Bedarf wieder herzustellen. Hard-Reserve- und
-- Bankreserve-Listen sind bewusst NICHT Teil eines Snapshots, da sie
-- eher dauerhafte, raid-übergreifende Einstellungen sind.
-- ============================================================

-- Rekursive Tief-Kopie beliebig verschachtelter Tabellen. Wird sowohl
-- beim Speichern als auch beim Laden gebraucht: ohne echte Kopie würde
-- ein gespeicherter Snapshot weiterhin auf dieselben Tabellen wie die
-- aktuelle Session zeigen, sodass spätere Änderungen (neue SR, Award
-- etc.) den bereits gespeicherten Stand nachträglich verfälschen würden.
local function DeepCopy(orig)
    if type(orig) ~= "table" then return orig end
    local copy = {}
    for k, v in pairs(orig) do
        copy[DeepCopy(k)] = DeepCopy(v)
    end
    return copy
end

-- Name des aktuell aktiven (zuletzt gespeicherten oder geladenen)
-- Raids, rein zur Anzeige als Überschrift im SR-Fenster. Rein
-- informativ -- hat keinen Einfluss auf Spielmechanik/Vergabe.
function BananaLoot:GetCurrentRaidName()
    EnsureDB()
    return BananaLoot_DB.currentRaidName
end

function BananaLoot:SetCurrentRaidName(name)
    EnsureDB()
    BananaLoot_DB.currentRaidName = name
end

function BananaLoot:GetSavedRaidList()
    EnsureDB()
    return BananaLoot_DB.savedRaids
end

-- Speichert den aktuellen SR-Stand unter dem angegebenen Namen (Tief-
-- Kopie, siehe DeepCopy). Ein bereits vorhandener Eintrag mit gleichem
-- Namen wird überschrieben -- die Rückfrage dazu erfolgt im UI, nicht
-- hier. Setzt den Namen zusätzlich als aktuellen Raid-Namen (Anzeige
-- im SR-Fenster).
function BananaLoot:SaveRaid(name)
    if not name or Trim(name) == "" then return false end
    name = Trim(name)
    EnsureDB()
    BananaLoot_DB.savedRaids[name] = {
        timestamp = time(),
        reservations = DeepCopy(self.reservations),
        playerReservedItems = DeepCopy(self.playerReservedItems),
        players = DeepCopy(BananaLoot_DB.players),
        lastOverwritten = DeepCopy(BananaLoot_DB.lastOverwritten),
    }
    self:SetCurrentRaidName(name)
    return true
end

-- Lädt einen zuvor gespeicherten Raid-Snapshot: ersetzt die aktuellen
-- Reservierungen, SR+ Werte und die SR+-Wiederherstellungsliste
-- vollständig durch den gespeicherten Stand (wieder als Tief-Kopie,
-- damit spätere Änderungen den gespeicherten Snapshot nicht erneut
-- verfälschen). Hard-Reserve/Bankreserve bleiben unangetastet.
function BananaLoot:LoadRaid(name)
    EnsureDB()
    local entry = BananaLoot_DB.savedRaids[name]
    if not entry then return false end

    self.reservations = DeepCopy(entry.reservations or {})
    self.playerReservedItems = DeepCopy(entry.playerReservedItems or {})
    BananaLoot_DB.players = DeepCopy(entry.players or {})
    BananaLoot_DB.lastOverwritten = DeepCopy(entry.lastOverwritten or {})

    self:SetCurrentRaidName(name)
    self:SaveSession()
    return true
end

function BananaLoot:DeleteSavedRaid(name)
    EnsureDB()
    if BananaLoot_DB.savedRaids[name] then
        BananaLoot_DB.savedRaids[name] = nil
        return true
    end
    return false
end

-- Entfernt eine Item-ID aus der Mehrfach-SR-Liste eines Spielers (falls
-- vorhanden). Zentrale Hilfsfunktion für RemoveReservation und AwardItem.
function BananaLoot:RemoveItemFromPlayerList(playerName, itemID)
    local items = self.playerReservedItems[playerName]
    if items then RemoveIDFromArray(items, itemID) end
end

-- Entfernt ALLE aktuellen Reservierungen eines Spielers auf einmal (z.B.
-- wenn ein SR-Import für diesen Spieler eine komplett neue, autoritative
-- Liste mitbringt). Jede verdrängte Reservierung wird vorher per
-- RecordOverwrittenReservation gesichert, damit sie sich bei Bedarf manuell
-- wiederherstellen lässt.
function BananaLoot:EvictAllPlayerReservations(playerName)
    local items = self.playerReservedItems[playerName]
    if not items then return end
    for i = 1, table.getn(items) do
        local oldId = items[i]
        local oldRes = self.reservations[oldId]
        if oldRes and oldRes.players[playerName] then
            oldRes.players[playerName] = nil
            RemovePlayerFromOrder(oldRes.order, playerName)
        end
        self:RecordOverwrittenReservation(playerName, oldId)
        self:ResetStack(playerName, oldId)
    end
    self.playerReservedItems[playerName] = {}
end

function BananaLoot:AddReservation(itemLink, playerName, forceIgnoreHR)
    local id = GetItemIDFromLink(itemLink)
    if not id then return false, "invalid_link" end
    if not forceIgnoreHR and self:IsHardReserve(id) then return false, "hard_reserve" end
    if not forceIgnoreHR and self:IsBankReserve(id) then return false, "bank_reserve" end

    local items = self.playerReservedItems[playerName] or {}
    local alreadyHasThis = false
    for i = 1, table.getn(items) do
        if items[i] == id then alreadyHasThis = true end
    end

    local oldId = nil

    if not alreadyHasThis then
        local maxCount = self:GetMaxSRCount()
        if table.getn(items) >= maxCount then
            if maxCount <= 1 then
                -- Standardverhalten (Limit 1, wie seit v3.6.0): automatisch
                -- ersetzen, der SR+ Bonus für das alte Item verfällt.
                oldId = items[1]
                local oldRes = self.reservations[oldId]
                if oldRes and oldRes.players[playerName] then
                    oldRes.players[playerName] = nil
                    RemovePlayerFromOrder(oldRes.order, playerName)
                end
                self:RecordOverwrittenReservation(playerName, oldId)
                self:ResetStack(playerName, oldId)
                items = {}
            else
                -- Limit > 1 erreicht: Whisper wird abgelehnt, Spieler muss
                -- zuerst "unsr [Item]" für eines seiner Items schicken.
                return false, "limit_reached"
            end
        end
        table.insert(items, id)
        self.playerReservedItems[playerName] = items
    end

    if not self.reservations[id] then
        self.reservations[id] = { link = itemLink, name = GetItemNameFromLink(itemLink), players = {}, order = {} }
    end

    local res = self.reservations[id]
    if not res.players[playerName] then
        res.players[playerName] = true
        table.insert(res.order, playerName)
    end
    res.link = itemLink

    self:SaveSession()
    return true, id, oldId
end

-- Temporaere Reservierung ("nur fuer diesen Drop"): der Spieler steht nur in
-- res.players/res.order (rollberechtigt, waehlbar), aber NICHT in
-- playerReservedItems -> ersetzt keine SR, hat kein SR+ und wird beim
-- Raid-Ende nicht erhoeht. Im SR-Fenster/Export wird er ausgeblendet.
function BananaLoot:IsTempReservation(itemID, playerName)
    local res = self.reservations[itemID]
    if res and res.temp and res.temp[playerName] then return true end
    return false
end

function BananaLoot:CountRealReservers(res)
    local n = 0
    for i = 1, table.getn(res.order) do
        if not (res.temp and res.temp[res.order[i]]) then n = n + 1 end
    end
    return n
end

function BananaLoot:AddTempReservation(itemLink, playerName)
    local id = GetItemIDFromLink(itemLink)
    if not id then return false, "invalid_link" end
    local res = self.reservations[id]
    if not res then
        res = { link = itemLink, name = GetItemNameFromLink(itemLink), players = {}, order = {}, tempOnly = true }
        self.reservations[id] = res
    end
    if res.players[playerName] then return true, "exists" end
    res.players[playerName] = true
    table.insert(res.order, playerName)
    res.temp = res.temp or {}
    res.temp[playerName] = true
    self:SaveSession()
    return true
end

-- Entfernt alle temporaeren Eintraege eines Items (Drop vergeben/uebersprungen).
function BananaLoot:ClearTempReservations(itemID)
    local res = self.reservations[itemID]
    if not res or not res.temp then return end
    for name, _ in pairs(res.temp) do
        res.players[name] = nil
        RemovePlayerFromOrder(res.order, name)
    end
    res.temp = nil
    if res.tempOnly and table.getn(res.order) == 0 then
        self.reservations[itemID] = nil
    else
        res.tempOnly = nil
    end
    self:SaveSession()
end

function BananaLoot:RemoveReservation(itemLink, playerName)
    local id = GetItemIDFromLink(itemLink)
    if not id then return false end
    local res = self.reservations[id]
    if not res or not res.players[playerName] then return false end

    res.players[playerName] = nil
    RemovePlayerFromOrder(res.order, playerName)
    self:RemoveItemFromPlayerList(playerName, id)
    if res.temp then
        res.temp[playerName] = nil
        if next(res.temp) == nil then res.temp = nil end
    end

    -- War das der letzte Reservierer, bleibt sonst ein leerer Eintrag
    -- stehen, der in der UI dauerhaft als "[Offen]" auftaucht. Nur
    -- entfernen, wenn das Item nicht noch aktiv im Loot-Fenster relevant
    -- ist (sonst würde es kurz aus der Liste verschwinden und beim
    -- nächsten Scan wieder auftauchen).
    if table.getn(res.order) == 0 and not self.knownLootItems[id] then
        self.reservations[id] = nil
    end

    self:SaveSession()
    return true
end

function BananaLoot:ClearAllReservations()
    self.reservations = {}
    self.playerReservedItems = {}
    self:SaveSession()
end

-- Sichert die aktuelle Session (Reservierungen) in den SavedVariables,
-- damit sie /reload und Disconnects überlebt.
function BananaLoot:SaveSession()
    EnsureDB()
    BananaLoot_DB.session = {
        reservations = self.reservations,
        playerReservedItems = self.playerReservedItems,
    }
end

function BananaLoot:RestoreSession()
    EnsureDB()
    if BananaLoot_DB.session then
        self.reservations = BananaLoot_DB.session.reservations or {}
        if BananaLoot_DB.session.playerReservedItems then
            self.playerReservedItems = BananaLoot_DB.session.playerReservedItems
        elseif BananaLoot_DB.session.playerCurrentItem then
            -- Migration von einer älteren BananaLoot-Version (vor v3.9,
            -- Einzel-SR pro Spieler): altes Einzel-Item-Feld in ein Array
            -- umwandeln, damit bestehende Reservierungen erhalten bleiben.
            local migrated = {}
            for name, id in pairs(BananaLoot_DB.session.playerCurrentItem) do
                migrated[name] = { id }
            end
            self.playerReservedItems = migrated
        else
            self.playerReservedItems = {}
        end
    end
end

function BananaLoot:GetReservationForItem(itemID)
    return self.reservations[itemID]
end

-- ============================================================
-- 3) WHISPER-COMMANDS
-- ============================================================
local function SendWhisperReply(target, msg)
    BLSendChat(msg, "WHISPER", nil, target)
end

local function ExtractLinkFromMessage(msg)
    local s, e = string.find(msg, "|c%x+|Hitem:.-|h%[.-%]|h|r")
    if s then return string.sub(msg, s, e) end
    return nil
end

function BananaLoot:HandleWhisper(sender, msg)
    msg = Trim(msg)
    -- Mehrfache Leerzeichen auf eines reduzieren (z.B. bei "sr   [Item]").
    -- Ungefährlich für Itemnamen, die enthalten normalerweise keine
    -- doppelten Leerzeichen.
    msg = string.gsub(msg, "%s+", " ")
    local lower = string.lower(msg)
    -- "sr " deckt den Normalfall ab (Leerzeichen vor dem Item-Link).
    -- "sr|c" deckt den Fall ab, dass der Spieler den Item-Link direkt ohne
    -- Leerzeichen hinter "sr" shift-klickt (Item-Links beginnen mit "|c").
    -- Nacktes "sr"/"!sr" (ohne alles danach) zählt ebenfalls als Versuch,
    -- damit dafür die passende "bitte Item anhängen"-Antwort kommt statt
    -- der allgemeinen "Befehl nicht erkannt"-Meldung.
    local isSR = (string.find(lower, "^sr ") or string.find(lower, "^!sr ")
        or string.find(lower, "^sr|c") or string.find(lower, "^!sr|c")
        or lower == "sr" or lower == "!sr")
    local isUnSR = (string.find(lower, "^unsr ") or string.find(lower, "^!unsr ")
        or string.find(lower, "^unsr|c") or string.find(lower, "^!unsr|c")
        or lower == "unsr" or lower == "!unsr")
    local isList = (lower == "srlist" or lower == "!srlist")
    local isHRQuery = (lower == "hr" or lower == "!hr" or lower == "hrlist" or lower == "!hrlist")

    -- Nur bei einem tatsächlich erkannten Befehlsversuch überhaupt reagieren:
    -- weder der Spam-Schutz-Timer noch eine automatische Antwort sollen bei
    -- ganz normalem Chat ("hi", "thx" etc.) an den Loot-Master greifen.
    local isCommandAttempt = isSR or isUnSR or isList or isHRQuery
    if not isCommandAttempt then
        return
    end

    local now = GetTime()
    local last = self.lastWhisperTime[sender]
    if last and (now - last) < 2 then
        return -- Spam-Schutz: max. 1 Befehl alle 2 Sekunden pro Spieler
    end
    self.lastWhisperTime[sender] = now

    if isList then
        self:ReplyWithPlayerList(sender)
        return
    end

    if isHRQuery then
        self:ReplyWithHRList(sender)
        return
    end

    if isSR then
        if self:GetSRLocked() then
            SendWhisperReply(sender, self:L("WHISPER_SR_LOCKED"))
            return
        end
        local link = ExtractLinkFromMessage(msg)
        if not link then
            SendWhisperReply(sender, self:L("WHISPER_SR_NEED_LINK"))
            return
        end
        local ok, idOrErr, oldId = self:AddReservation(link, sender)
        if ok then
            local stack = self:GetStack(sender, idOrErr)
            local bonusTxt = ""
            if stack > 0 then bonusTxt = string.format(self:L("WHISPER_SR_BONUS_SUFFIX"), stack * self:GetBonusPerStack()) end
            local swapTxt = ""
            if oldId and oldId ~= idOrErr then
                swapTxt = self:L("WHISPER_SR_SWAP_SUFFIX")
            end
            SendWhisperReply(sender, string.format(self:L("WHISPER_SR_RESERVED"), link) .. bonusTxt .. swapTxt)
            if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
        elseif idOrErr == "hard_reserve" then
            SendWhisperReply(sender, string.format(self:L("WHISPER_SR_HARD_RESERVE"), link))
        elseif idOrErr == "bank_reserve" then
            SendWhisperReply(sender, string.format(self:L("WHISPER_SR_BANK_RESERVE"), link))
        elseif idOrErr == "limit_reached" then
            SendWhisperReply(sender, string.format(self:L("WHISPER_SR_LIMIT_REACHED"), self:GetMaxSRCount()))
        else
            SendWhisperReply(sender, self:L("WHISPER_SR_UNKNOWN_ITEM"))
        end
        return
    end

    if isUnSR then
        if self:GetSRLocked() then
            SendWhisperReply(sender, self:L("WHISPER_SR_LOCKED"))
            return
        end
        local link = ExtractLinkFromMessage(msg)
        if not link then
            SendWhisperReply(sender, self:L("WHISPER_UNSR_NEED_LINK"))
            return
        end
        local ok = self:RemoveReservation(link, sender)
        if ok then
            SendWhisperReply(sender, string.format(self:L("WHISPER_UNSR_REMOVED"), link))
            if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
        else
            SendWhisperReply(sender, self:L("WHISPER_UNSR_NOT_RESERVED"))
        end
        return
    end

    -- Unbekannter Befehl: Rückmeldung statt stillem Ignorieren (hilft bei Tippfehlern),
    -- aber optional abschaltbar (z.B. gegen Spam außerhalb des Raids).
    if self:GetUnknownCommandReplyEnabled() then
        SendWhisperReply(sender, self:L("WHISPER_UNKNOWN_COMMAND"))
    end
end

-- Maximale Anzahl namentlich genannter Mit-Reservierer je Item in der
-- srlist-Antwort (siehe ReplyWithPlayerList), danach "+N weitere" --
-- Whisper-Nachrichten haben wie jede Chatzeile ein Zeichenlimit.
local WHISPER_LIST_MAX_OTHERS = 8

function BananaLoot:ReplyWithPlayerList(sender)
    local found = false
    for id, res in pairs(self.reservations) do
        if res.players[sender] and not (res.temp and res.temp[sender]) then
            found = true
            local stack = self:GetStack(sender, id)
            local bonusTxt = ""
            if stack > 0 then bonusTxt = string.format(self:L("WHISPER_LIST_BONUS_SUFFIX"), stack * self:GetBonusPerStack()) end
            SendWhisperReply(sender, string.format(self:L("WHISPER_LIST_ENTRY"), res.link) .. bonusTxt)

            -- Zusätzlich: welche anderen Spieler ebenfalls auf dieses
            -- Item SR't haben, inkl. deren SR+ Bonus. Keine neue
            -- Information gegenüber dem, was ohnehin beim Rollstart im
            -- Raid-/Gruppenchat bzw. in der Loot-Vorschau sichtbar wird
            -- (siehe AnnounceLootPreview/StartRoll) -- hier nur bereits
            -- vorab auf Nachfrage per Whisper.
            local others = ""
            local othersCount = 0
            local shownCount = 0
            for i = 1, table.getn(res.order) do
                local name = res.order[i]
                if name ~= sender then
                    othersCount = othersCount + 1
                    if shownCount < WHISPER_LIST_MAX_OTHERS then
                        if shownCount > 0 then others = others .. ", " end
                        local otherStack = self:GetStack(name, id)
                        others = others .. name
                        if otherStack > 0 then others = others .. "(+" .. (otherStack * self:GetBonusPerStack()) .. ")" end
                        shownCount = shownCount + 1
                    end
                end
            end
            if othersCount > WHISPER_LIST_MAX_OTHERS then
                others = others .. string.format(self:L("UI_PLAYERS_MORE"), othersCount - WHISPER_LIST_MAX_OTHERS)
            end
            if othersCount > 0 then
                SendWhisperReply(sender, string.format(self:L("WHISPER_LIST_OTHERS_PREFIX"), others))
            end
        end
    end
    if not found then
        SendWhisperReply(sender, self:L("WHISPER_LIST_EMPTY"))
    end
end

-- Listet alle aktuell auf Hard Reserve stehenden Items per Whisper auf.
function BananaLoot:ReplyWithHRList(sender)
    EnsureDB()
    local found = false
    for _, hr in pairs(BananaLoot_DB.hardReserves) do
        found = true
        SendWhisperReply(sender, string.format(self:L("WHISPER_HR_ENTRY"), hr.link))
    end
    if not found then
        SendWhisperReply(sender, self:L("WHISPER_HR_EMPTY"))
    end
end

-- ============================================================
-- 4) HILFSFUNKTIONEN: Chat-Kanal, Raid-Roster, berechtigte Roller
-- ============================================================
function BananaLoot:GetAnnounceChannel()
    if GetNumRaidMembers() > 0 then return "RAID" end
    if GetNumPartyMembers() > 0 then return "PARTY" end
    return "SAY"
end

-- Baut nebenbei den Klassen-Farb-Cache (BananaLoot.playerClasses) mit auf
-- -- kein zusätzlicher Event-Hook nötig, da diese Funktion ohnehin an
-- vielen Stellen (Loot-Fenster öffnen, jeder Roll-Start, /bl-Befehle...)
-- regelmäßig aufgerufen wird.
local function GetCurrentRosterSet()
    if BananaLoot.testRoster then
        local tset = {}
        for i = 1, table.getn(BananaLoot.testRoster) do tset[BananaLoot.testRoster[i]] = true end
        tset[UnitName("player")] = true
        return tset
    end
    local set = {}
    local n = GetNumRaidMembers()
    if n > 0 then
        for i = 1, n do
            local name = BLUnitName("raid" .. i)
            if name then
                set[name] = true
                local class = BLUnitClass("raid" .. i)
                if class then BananaLoot.playerClasses[name] = class end
            end
        end
    else
        local myName = UnitName("player")
        set[myName] = true
        local _, myClass = UnitClass("player")
        if myClass then BananaLoot.playerClasses[myName] = myClass end
        local pn = GetNumPartyMembers()
        for i = 1, pn do
            local name = BLUnitName("party" .. i)
            if name then
                set[name] = true
                local class = BLUnitClass("party" .. i)
                if class then BananaLoot.playerClasses[name] = class end
            end
        end
    end
    return set
end

-- Prüft, ob ein Name aktuell im Raid/der Gruppe (bzw. der Spieler selbst) ist.
-- Nützlich als Tippfehler-Warnung beim manuellen Hinzufügen im Verwalten-Fenster.
function BananaLoot:IsPlayerInRoster(name)
    if not name then return false end
    local set = GetCurrentRosterSet()
    return set[name] == true
end

-- Liefert alle aktuell im Raid/der Gruppe anwesenden Spielernamen als Array
-- (statt als Set) -- z.B. für den Raid-Roll im Verwalten-Fenster, wo ein
-- zufälliger Index gezogen werden muss.
function BananaLoot:GetRosterNames()
    local set = GetCurrentRosterSet()
    local names = {}
    for name, _ in pairs(set) do
        table.insert(names, name)
    end
    return names
end

-- gibt es SR-Reservierungen -> nur diese Spieler sind für Hauptspec (MS) berechtigt.
-- gibt es keine -> die komplette anwesende Gruppe/Raid darf MS rollen.
local function GetEligiblePlayers(itemID)
    local res = BananaLoot.reservations[itemID]
    if res and table.getn(res.order) > 0 then
        local set = {}
        for i = 1, table.getn(res.order) do set[res.order[i]] = true end
        return set, true
    end
    return GetCurrentRosterSet(), false
end

-- ============================================================
-- 4b) ROLL-SYNC (AddonMessage-Broadcast an alle BananaLoot-Clients)
-- Sendet den Roll-Fortschritt (Start/Update/Gleichstand/Gewinner/
-- Abbruch) als kompakte AddonMessage an RAID/PARTY, damit andere
-- Spieler mit BananaLoot den Stand mitverfolgen können. Phase 1: nur
-- das reine Sende-/Empfangsprotokoll, zur Kontrolle vorerst als
-- Chat-Debug-Ausgabe sichtbar (siehe HandleRollSyncMessage weiter
-- unten) -- ein eigenes Anzeigefenster ist ein späterer Schritt.
--
-- WICHTIG: Vanilla 1.12 kennt kein RegisterAddonMessagePrefix (das kam
-- erst in späteren Client-Versionen) -- BLSendAddon/CHAT_MSG_ADDON
-- funktionieren hier ohne Registrierung, der Prefix wird beim Empfang
-- manuell verglichen.
--
-- Format (kompakt, "~"-getrennt, wie beim bestehenden MSRv2-Export):
--   RS~itemID~dauerSek~modus            Roll gestartet (modus: 0 offen, 1 SR, 2 ARF)
--   RU~itemID~Spieler~Wert~Typ[~RR]     Einzelner gezählter Wurf (Typ: ms/os/tmog;
--                                       RR = Round-Robin-Stufe, nur bei aktivem RR-MS)
--   RT~itemID~Namen(Komma-getrennt)     Gleichstand, nur diese Spieler rollen erneut
--   RW~itemID~Gewinner~Score~Wurf~Pool  Roll abgeschlossen (Pool: ms/os/tmog)
--   RC~itemID~Grund                     Abgebrochen (Grund: 0 manuell, 1 niemand gerollt)
--
-- Absichtlich NICHT mitgesendet: die Liste der SR-berechtigten
-- Spieler (potenziell lang, unnötig -- der Master filtert bereits
-- serverseitig, welche Rolls überhaupt als RU rausgehen) sowie Item-
-- Name/Icon (wird beim Empfänger lokal aus der itemID aufgelöst,
-- genau wie beim Master selbst -- siehe GetStaticItemInfo/GetItemInfo).
-- ============================================================
local ROLL_SYNC_PREFIX = "BananaLoot"

local function SendRollSyncMessage(text)
    -- Testlauf: die Roll-Sync-Nachrichten gehen NICHT ins Netz, sondern lokal an ein installiertes
    -- BananaLoot Raider (Roll-Pop-up zum Mitwuerfeln, siehe BananaLootTest.lua)
    if BananaLoot.testMode then
        if BananaLoot.TestRouteSync then BananaLoot:TestRouteSync(text) end
        return
    end
    if not BananaLoot:GetRollSyncEnabled() then return end
    -- Nur sinnvoll in Gruppe/Raid -- BLSendAddon kennt "SAY" nicht
    -- als gültigen Kanal, und alleine gibt es ohnehin niemanden, der
    -- mitliest.
    if GetNumRaidMembers() == 0 and GetNumPartyMembers() == 0 then return end
    local channel = GetNumRaidMembers() > 0 and "RAID" or "PARTY"
    pcall(function() BLSendAddon(ROLL_SYNC_PREFIX, text, channel) end)
end

local function BroadcastRollStart(itemID, duration, mode)
    SendRollSyncMessage("RS~" .. itemID .. "~" .. duration .. "~" .. mode)
end

local function BroadcastRollUpdate(itemID, playerName, value, rollType, rrLevel)
    local msg = "RU~" .. itemID .. "~" .. playerName .. "~" .. value .. "~" .. rollType
    -- Optionales 6. Feld: RR-Stufe. Aeltere Clients lesen nur die Felder davor.
    if rrLevel then msg = msg .. "~" .. rrLevel end
    SendRollSyncMessage(msg)
end

local function BroadcastRollTie(itemID, namesCommaSeparated)
    SendRollSyncMessage("RT~" .. itemID .. "~" .. namesCommaSeparated)
end

local function BroadcastRollWinner(itemID, winner, score, roll, poolCode)
    SendRollSyncMessage("RW~" .. itemID .. "~" .. winner .. "~" .. score .. "~" .. roll .. "~" .. poolCode)
end

local function BroadcastRollCancel(itemID, reason)
    SendRollSyncMessage("RC~" .. itemID .. "~" .. reason)
end

-- AW~itemID~Gewinner~PoolCode -- unabhängig vom eigentlichen Roll-
-- Fortschritt (RS/RU/RT/RW), da eine Vergabe auch ganz ohne Roll
-- zustande kommen kann (manuell im Verwalten-Fenster, Bankreserve-
-- Auto-Vergabe, Raid Roll). Wird an genau der Stelle ausgelöst, an der
-- auch das lokale Loot-Log geschrieben wird (siehe LogAward-Aufrufer),
-- deckt also automatisch JEDEN Vergabeweg ab.
--
-- Eigener Sende-Gate (nicht SendRollSyncMessage): AW-Nachrichten werden
-- auch fürs Trade-Tracking gebraucht (siehe Abschnitt 4c) -- Roll-Sync und
-- Trade-Tracking sind zwei unabhängig aktivierbare Optionen, die sich nur
-- denselben Addon-Message-Kanal teilen. Gesendet wird daher, sobald EINE
-- der beiden Optionen aktiv ist.
local function SendAwardOrTradeMessage(text)
    if BananaLoot.testMode then
        if BananaLoot.TestRouteSync then BananaLoot:TestRouteSync(text) end
        return
    end
    if not (BananaLoot:GetRollSyncEnabled() or BananaLoot:GetTradeTrackingEnabled()) then return end
    if GetNumRaidMembers() == 0 and GetNumPartyMembers() == 0 then return end
    local channel = GetNumRaidMembers() > 0 and "RAID" or "PARTY"
    pcall(function() BLSendAddon(ROLL_SYNC_PREFIX, text, channel) end)
end

local function BroadcastAward(itemID, winnerName, poolCode)
    -- 5. Feld: Herkunft des Loots (Boss/Mob), fuer die Gruppierung der Raider-Loot-Historie
    local src = BananaLoot.itemSource and BananaLoot.itemSource[itemID] or ""
    src = string.gsub(src, "~", " ")
    -- 6. Feld: Kill-Nummer dieses Mobs -- gleichnamige Mobs, die nacheinander getoetet und gelootet
    -- werden, bleiben so getrennte Gruppen in der Raider-Historie
    local seq = BananaLoot.itemSeq and BananaLoot.itemSeq[itemID] or 0
    SendAwardOrTradeMessage("AW~" .. itemID .. "~" .. winnerName .. "~" .. poolCode .. "~" .. src .. "~" .. seq)
end

-- ============================================================
-- 4c) TRADE-TRACKING: erkennt automatisch, wenn ein über BananaLoot
-- vergebenes Item per Handel an einen anderen Spieler weitergegeben wird.
-- Nur für Items, die BananaLoot selbst vergeben hat (BananaLoot_DB.
-- awardedItems, siehe AwardItem/AwardBankReserveItem) -- beliebige andere
-- Trades im Raid werden bewusst ignoriert.
--
-- WICHTIG: Die WoW-Trade-API zeigt IMMER nur die eigene Handelsseite. Ein
-- Trade zwischen zwei anderen Spielern ist nur erkennbar, wenn EINER der
-- beiden BananaLoot mit aktiviertem Trade-Tracking ausführt -- dessen
-- Client erkennt den Trade lokal und meldet ihn per Addon-Nachricht (TT)
-- an alle anderen Trade-Tracking-Clients im Raid/der Gruppe weiter,
-- analog zum bestehenden Roll-Sync-Mechanismus. Ohne mindestens einen
-- Trade-Tracking-Teilnehmer im Trade bleibt die Weitergabe unsichtbar --
-- eine harte Grenze der Addon-API, keine Lücke in der Umsetzung.
-- ============================================================
local function BroadcastTrade(itemID, fromName, toName)
    SendAwardOrTradeMessage("TT~" .. itemID .. "~" .. fromName .. "~" .. toName)
end

-- Liefert best-effort einen reinen Item-Namen (ohne Farbe/Link) zu einer
-- Item-ID, fuer den Log-Abgleich in RecordTradeHandoff -- dieselbe
-- Fallback-Kette (statische DB zuerst, dann GetItemInfo) wie an anderen
-- Stellen im Addon (siehe z.B. ResolveHistoryItemDisplay in
-- BananaLootExtra.lua), hier aber ohne Farbcodierung/Link, da nur der
-- reine Name mit dem im Loot-Log gespeicherten Namen verglichen wird.
local function ResolveItemNameForItemID(itemID)
    local staticInfo = BananaLoot:GetStaticItemInfo(itemID)
    if staticInfo and staticInfo.name then return staticInfo.name end
    return GetItemInfo("item:" .. itemID .. ":0:0:0:0:0:0:0")
end

-- Zentrale Stelle für einen erkannten Besitzerwechsel eines über
-- BananaLoot vergebenen Items -- egal ob lokal im eigenen Handelsfenster
-- erkannt (broadcast=true, siehe HandleTradeMatch weiter unten) oder per
-- TT-Netzwerknachricht von einem anderen Trade-Tracking-Client empfangen
-- (broadcast=false, siehe HandleRollSyncMessage). Aktualisiert den
-- lokalen "wer hat's gerade"-Stand (awardedItems, damit auch mehrfach
-- weitergereichte Items über mehrere Hops verfolgbar bleiben) sowie --
-- falls vorhanden -- den eigenen Loot-Log-Eintrag um "Weitergegeben an"
-- (siehe ExportLogCSV).
function BananaLoot:RecordTradeHandoff(itemID, fromName, toName, broadcast)
    EnsureDB()
    BananaLoot_DB.awardedItems[itemID] = { winner = toName }

    local itemName = ResolveItemNameForItemID(itemID)
    if BananaLoot_DB.log and itemName then
        for i = table.getn(BananaLoot_DB.log), 1, -1 do
            local e = BananaLoot_DB.log[i]
            if e.winner == fromName and e.item == itemName and not e.tradedTo then
                e.tradedTo = toName
                break
            end
        end
    end

    DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("TRADE_DETECTED"), itemName or ("Item " .. itemID), fromName, toName))

    if broadcast then
        BroadcastTrade(itemID, fromName, toName)
    end
end

-- Prüft ein per Handelsfenster beobachtetes Item (siehe SnapshotTradeItems
-- unten): nur wenn "fromName" laut awardedItems der zuletzt bekannte
-- Besitzer dieses über BananaLoot vergebenen Items ist, wird es als
-- Weitergabe gewertet.
function BananaLoot:HandleTradeMatch(itemID, fromName, toName)
    if not self:GetTradeTrackingEnabled() then return end
    EnsureDB()
    local entry = BananaLoot_DB.awardedItems[itemID]
    if not entry or entry.winner ~= fromName then return end
    self:RecordTradeHandoff(itemID, fromName, toName, true)
end

-- Liest die eigene, gerade beidseitig akzeptierte Handelssitzung aus
-- (GetTradePlayerItemLink/GetTradeTargetItemLink liefern nur in diesem
-- kurzen Zeitfenster gültige Daten, siehe TRADE_ACCEPT_UPDATE-Handler in
-- Abschnitt 10) und prüft jeden der bis zu 6 Item-Slots je Seite.
-- UnitName("NPC") ist trotz des irreführenden Namens der korrekte
-- Unit-Token für den Handelspartner (Blizzard-FrameXML-Konvention).
local function SnapshotTradeItems()
    if not BananaLoot:GetTradeTrackingEnabled() then return end
    local partnerName = BLUnitName("NPC")
    if not partnerName then return end
    local myName = UnitName("player")

    for i = 1, 6 do
        local givenLink = GetTradePlayerItemLink(i)
        if givenLink then
            local id = GetItemIDFromLink(givenLink)
            if id then BananaLoot:HandleTradeMatch(id, myName, partnerName) end
        end
        local receivedLink = GetTradeTargetItemLink(i)
        if receivedLink then
            local id = GetItemIDFromLink(receivedLink)
            if id then BananaLoot:HandleTradeMatch(id, partnerName, myName) end
        end
    end
end

-- ============================================================
-- 5) ROLL-ERFASSUNG (MS / Off-Spec / Transmog, automatische Auswertung)
-- ============================================================
-- activeRoll = {
--   itemID, link, rolls = { [name] = { value=, type="ms"/"os"/"tmog" } },
--   srEligible (Set oder nil), restricted (bool),
--   waitFor (Set oder nil, zum Auto-Abschluss), restrictTo (Set oder nil, Tie-Break),
--   running, startTime, maxDuration, winner, winnerScore, winnerRoll, winnerPool
--   (winner/winnerScore/winnerRoll/winnerPool/winnerPoolCode sind immer nur
--   ein Spiegel des ERSTEN Eintrags von confirmedWinners, siehe unten --
--   fuer Alt-Code/Sync, der weiterhin nur EINEN Gewinner kennt),
--   slots (Anzahl gleichzeitig zu vergebender Kopien, Standard 1),
--   confirmedWinners (Array { name, score, roll, pool, poolCode, awarded },
--   fuer "Top N gewinnen" bei Mehrfachdrops, siehe GetMultiWinnerEnabled),
--   awardedCount (wie viele confirmedWinners bereits per AwardItem
--   vergeben wurden -- steuert, wann /bl auto zum naechsten Item weiterzieht),
--   lossBonusApplied (Merker, damit der SR+-Verlustbonus bei mehreren
--   Gewinnern nur EINMAL fuer den ganzen Roll vergeben wird)
-- }

BananaLoot.activeRoll = nil
BananaLoot.autoRunning = false
BananaLoot.lootQueue = {}
BananaLoot.lastLootSignature = nil -- Signatur (sortierte Item-IDs) des zuletzt angekündigten Loot-Fensters, siehe OnLootOpened
-- Ist gerade eine Loot-Session offen? GetNumLootItems/GetLootSlotLink/
-- GiveMasterLoot funktionieren in Vanilla NUR, solange das Kadaver-Fenster
-- wirklich offen ist -- siehe AssignLoot/FlushPendingAwards (Abschnitt 8).
BananaLoot.lootWindowOpen = false
-- Verhindert, dass LOOT_CLOSED_WARN mehrfach hintereinander im Chat
-- ausgegeben wird -- das LOOT_CLOSED-Event kann pro tatsächlichem
-- Schließvorgang mehrfach feuern. Wird bei LOOT_OPENED wieder freigegeben,
-- siehe Abschnitt 10 (Event Handling).
BananaLoot.lootClosedWarned = false

-- Testmodus (siehe BananaLootTest.lua): speist Fake-Loot/Fake-Roster in die
-- ECHTE Engine ein. Alle Felder sind im Normalbetrieb inaktiv (nil/false)
-- und aendern dann nichts am Verhalten.
BananaLoot.testMode = false
BananaLoot.testRoster = nil      -- Array erfundener Spielernamen (+ du selbst)
BananaLoot.testLootItems = {}    -- simulierte Loot-Fenster-Slots { itemID, link, icon }
BananaLoot.testHooks = nil       -- Callbacks der Simulation (OnRollStart, OnTie, ...)
function BananaLoot:TestHook(name, a, b)
    if self.testMode and self.testHooks and self.testHooks[name] then
        self.testHooks[name](a, b)
    end
end

-- Vergaben, die mangels offenem Loot-Fenster nicht zugewiesen werden konnten
-- und beim nächsten Öffnen desselben Kadavers automatisch nachgeholt werden.
BananaLoot.pendingAwards = {}
-- [itemID] = true: für dieses Item hat beim letzten Roll niemand gerollt
-- -> im Loot-Fenster erscheint "Disenchant" statt "Vergeben".
BananaLoot.noRollItems = {}

function BananaLoot:StartRoll(itemID, maxDuration, forceOpen, providedLink)
    if self:IsHardReserve(itemID) then
        DEFAULT_CHAT_FRAME:AddMessage(self:L("ROLL_HARD_RESERVE_BLOCKED"))
        return false
    end
    if self:IsBankReserve(itemID) then
        DEFAULT_CHAT_FRAME:AddMessage(self:L("ROLL_BANK_RESERVE_BLOCKED"))
        return false
    end
    self.noRollItems[itemID] = nil
    local res = self.reservations[itemID]
    -- providedLink: expliziter Item-Link, z.B. von /bl arf mit einem Item,
    -- das nicht aus dem aktuell offenen Loot-Fenster stammt (z.B. Test aus
    -- dem eigenen Inventar). Wird zusätzlich in knownLootItems hinterlegt,
    -- damit das Item im Hauptfenster sichtbar bleibt und z.B. nach
    -- "Niemand hat gerollt" ganz normal per Klick erneut verrollt oder
    -- manuell vergeben werden kann.
    if providedLink and not self.knownLootItems[itemID] and not (res and res.link) then
        self.knownLootItems[itemID] = providedLink
    end
    -- Fallback-Reihenfolge: reservierter Link -> zuletzt im Loot-Fenster
    -- gescannter Link -> übergebener Link -> erst zuletzt der reine
    -- "item:ID..."-String ohne Namen (nur falls wirklich keine der drei
    -- anderen Quellen etwas liefert). Vorher wurde dieser rohe String zu
    -- früh verwendet, wodurch im Chat nur die Item-ID statt "[Itemname]"
    -- zu sehen war.
    local link = (res and res.link) or self.knownLootItems[itemID] or providedLink or ("item:" .. itemID .. ":0:0:0:0:0:0:0")
    local eligible, restricted = GetEligiblePlayers(itemID)
    if forceOpen then
        eligible, restricted = GetCurrentRosterSet(), false
    end

    -- "Top N gewinnen" (siehe GetMultiWinnerEnabled): liegen mehrere
    -- Kopien desselben Items im Loot-Fenster, wird EIN gemeinsamer Roll
    -- gestartet, bei dem die besten N Werfer je eine Kopie gewinnen,
    -- statt wie bisher jede Kopie einzeln nacheinander zu verrollen.
    -- Ohne aktivierte Option (Standard) bleibt slots immer 1 -- dann
    -- verhaelt sich die komplette Auswertung weiter exakt wie zuvor.
    local slots = 1
    if self:GetMultiWinnerEnabled() and self.lootCounts[itemID] and self.lootCounts[itemID] > 1 then
        slots = self.lootCounts[itemID]
    end

    self.activeRoll = {
        itemID = itemID,
        link = link,
        rolls = {},
        srEligible = restricted and eligible or nil,
        waitFor = restricted and eligible or nil,
        restrictTo = nil,
        restricted = restricted,
        running = true,
        startTime = GetTime(),
        maxDuration = maxDuration or self:GetRollTimeout(),
        lastCountdownSecond = nil,
        slots = slots,
        confirmedWinners = {},
        awardedCount = 0,
        lossBonusApplied = false,
    }

    local syncMode = 0
    if restricted then syncMode = 1 elseif forceOpen then syncMode = 2 end
    BroadcastRollStart(itemID, self.activeRoll.maxDuration, syncMode)

    local channel = self:GetAnnounceChannel()
    -- Gesamtzeit des Rolls direkt im Startspruch, damit alle von Anfang an
    -- wissen, wie lange sie wuerfeln koennen (je nach Timeout-Einstellung).
    local howTo = self:L("ROLL_HOWTO") ..
        string.format(self:L("ROLL_TIME_SUFFIX"), math.floor(self.activeRoll.maxDuration + 0.5))
    -- Zusaetzlicher Hinweis im Ankuendigungstext, wenn mehrere Kopien in
    -- diesem einen Roll vergeben werden -- der reine Item-Link (ar.link)
    -- bleibt dabei unveraendert, damit Tooltip/Sync/spaetere Vergabe
    -- weiterhin den echten Item-Link nutzen.
    local announceLink = link
    if slots > 1 then
        announceLink = link .. string.format(self:L("ROLL_SLOTS_SUFFIX"), slots)
    end

    if restricted then
        local names = ""
        for i = 1, table.getn(res.order) do
            local n = res.order[i]
            local stack = self:GetStack(n, itemID)
            names = names .. n .. (stack > 0 and ("(+" .. (stack * self:GetBonusPerStack()) .. ")") or "") .. " "
        end
        BLSendChat(string.format(self:L("ROLL_ANNOUNCE_SR"), announceLink, names, howTo), channel)
    elseif forceOpen then
        BLSendChat(string.format(self:L("ROLL_ANNOUNCE_ARF"), announceLink, howTo), channel)
    else
        BLSendChat(string.format(self:L("ROLL_ANNOUNCE_OPEN"), announceLink, howTo), channel)
    end

    self:PlayEventSound("RaidWarning", self:GetSoundRollStartedEnabled())
    self:TestHook("OnRollStart", self.activeRoll)

    if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
    return true
end

function BananaLoot:StopRoll()
    if self.activeRoll then
        BroadcastRollCancel(self.activeRoll.itemID, 0)
    end
    self.activeRoll = nil
end

-- Wird bei jedem erkannten "X rolls Y (1-100/99/98)" System-Chat aufgerufen.
function BananaLoot:OnRoll(name, value, rollType)
    local ar = self.activeRoll
    if not ar or not ar.running then return end
    if ar.rolls[name] then return end -- Mehrfachroll ignorieren

    if ar.restrictTo and not ar.restrictTo[name] then return end -- Tie-Break: nur betroffene Spieler
    -- Item SR't -> Hauptspec-Rolls nur für Reservierer. Ausnahme: läuft
    -- bereits ein Tie-Break (ar.restrictTo gesetzt), ist die Teilnehmerliste
    -- ohnehin fixiert -- dann darf ein Gleichstands-Teilnehmer auch mit einem
    -- normalen /roll erneut würfeln, statt dass sein Wurf stumm verworfen
    -- wird und der Tie-Break in den Timeout und "Niemand hat gerollt" läuft.
    if rollType == "ms" and ar.srEligible and not ar.restrictTo and not ar.srEligible[name] then return end

    ar.rolls[name] = { value = value, type = rollType }
    local rrLevel = nil
    if rollType == "ms" and not ar.srEligible and self:IsRoundRobinActive() then
        rrLevel = self:GetRRCount(name)
    end
    BroadcastRollUpdate(ar.itemID, name, value, rollType, rrLevel)

    if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end

    local waitSet = ar.restrictTo or ar.waitFor
    if waitSet then
        local allRolled = true
        for n, _ in pairs(waitSet) do
            if not ar.rolls[n] then allRolled = false break end
        end
        if allRolled then self:ResolveActiveRoll() end
    end
end

-- Liefert ALLE Wuerfe eines Pools absteigend nach Wertung (Wurf + ggf. SR+
-- Bonus) sortiert zurueck -- statt wie bisher nur den/die Bestplatzierten.
-- Wird fuer "Top N gewinnen" gebraucht: ResolveActiveRoll liest sich davon
-- gruppenweise (je Wertung) so viele Plaetze, wie noch frei sind.
-- useRR (Round Robin, nur MS ohne SR): Spieler mit niedrigerer RR-Stufe (=
-- weniger bereits erwuerfelte MS-Items in diesem Raid) stehen IMMER vor
-- Spielern mit hoeherer RR; erst bei gleicher RR entscheidet die Wertung.
local function EvaluatePool(pool, useBonus, itemID, useRR)
    local scored = {}
    for i = 1, table.getn(pool) do
        local entry = pool[i]
        local bonus = 0
        if useBonus then bonus = BananaLoot:GetStack(entry.name, itemID) * BananaLoot:GetBonusPerStack() end
        local rr = 0
        if useRR then rr = BananaLoot:GetRRCount(entry.name) end
        table.insert(scored, { name = entry.name, roll = entry.value, score = entry.value + bonus, rr = rr })
    end
    table.sort(scored, function(a, b)
        if a.rr ~= b.rr then return a.rr < b.rr end
        return a.score > b.score
    end)
    return scored
end

-- Wertet den aktuellen Roll aus. Priorität: Hauptspec > Off-Spec > Transmog.
-- Bei Gleichstand: nur die betroffenen Spieler müssen erneut rollen.
--
-- "Top N gewinnen" (ar.slots > 1, siehe GetMultiWinnerEnabled/StartRoll):
-- statt nur des Bestplatzierten werden die besten ar.slots Werfer als
-- Gewinner uebernommen (ar.confirmedWinners). Liegt die Wertungsgrenze
-- mitten in einer Gleichstand-Gruppe (mehr Gleichstaendige als noch freie
-- Plaetze), muessen nur diese betroffenen Spieler um die restlichen
-- Plaetze erneut wuerfeln -- bereits sicher platzierte Gewinner aus
-- frueheren Runden bleiben dabei unangetastet. Bei ar.slots == 1 (Standard,
-- Option aus) reduziert sich das exakt auf die bisherige Einzel-Gewinner-
-- Logik inkl. identischer Chat-/Sync-Nachrichten.
function BananaLoot:ResolveActiveRoll()
    local ar = self.activeRoll
    if not ar then return end

    local pools = { ms = {}, os = {}, tmog = {} }
    for name, data in pairs(ar.rolls) do
        -- Bei einem laufenden Tie-Break (restrictTo gesetzt) dürfen NUR die
        -- Rolls der aktuell betroffenen Spieler zählen. Alte Rolls von
        -- Spielern, die bereits vor dem Gleichstand ausgeschieden sind,
        -- bleiben zwar in ar.rolls stehen (für die Anzeige), dürfen aber
        -- nicht erneut in die Auswertung einfließen.
        if not ar.restrictTo or ar.restrictTo[name] then
            table.insert(pools[data.type], { name = name, value = data.value })
        end
    end

    local scored, poolLabel, poolCode
    -- Round Robin gilt nur fuer MS-Rolls auf Items OHNE SR.
    local rrOn = self:IsRoundRobinActive() and not ar.srEligible

    if table.getn(pools.ms) > 0 then
        scored = EvaluatePool(pools.ms, true, ar.itemID, rrOn)
        poolLabel = self:L("POOL_MS")
        poolCode = "ms"
    elseif table.getn(pools.os) > 0 then
        scored = EvaluatePool(pools.os, false, ar.itemID)
        poolLabel = self:L("POOL_OS")
        poolCode = "os"
    elseif table.getn(pools.tmog) > 0 then
        scored = EvaluatePool(pools.tmog, false, ar.itemID)
        poolLabel = self:L("POOL_TMOG")
        poolCode = "tmog"
    elseif table.getn(ar.confirmedWinners) == 0 then
        ar.running = false
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("ROLL_NOBODY_ROLLED"), ar.link))
        self.noRollItems[ar.itemID] = true
        BroadcastRollCancel(ar.itemID, 1)
        if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
        if self.autoRunning then
            self.activeRoll = nil
            self:AutoAdvance()
        end
        return
    else
        -- Mehrfachdrop ("Top N gewinnen"): für den/die verbleibenden Platz/
        -- Plätze hat niemand (erneut) gerollt. Bereits in früheren Runden
        -- bestätigte Gewinner bleiben gültig und werden ganz normal
        -- angekündigt und vergeben, statt den kompletten Roll zu verwerfen.
        -- Leeres "scored" -> die Platzvergabe-Schleife unten läuft nullmal,
        -- es entsteht kein neuer Gleichstand, der Roll wird abgeschlossen.
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("ROLL_NOBODY_ROLLED_REST"), ar.link))
        scored = {}
        poolLabel = ar.confirmedWinners[1].pool
        poolCode = ar.confirmedWinners[1].poolCode
        ar.restrictTo = nil
    end

    local remainingSlots = (ar.slots or 1) - table.getn(ar.confirmedWinners)
    if remainingSlots < 1 then remainingSlots = 1 end

    -- Wertungs-Gruppen (gleicher Score) nacheinander uebernehmen, solange
    -- die komplette Gruppe noch in die verbleibenden Plaetze passt. Passt
    -- eine Gruppe nicht mehr komplett hinein, ist das der Gleichstand, der
    -- erneut verwuerfelt werden muss (bei ar.slots == 1 identisch zur
    -- bisherigen "table.getn(winners) > 1"-Pruefung).
    local idx, total = 1, table.getn(scored)
    local tieGroup, tieScore = nil, nil
    while idx <= total and remainingSlots > 0 do
        local currentScore = scored[idx].score
        local currentRR = scored[idx].rr or 0
        local group = {}
        local j = idx
        while j <= total and scored[j].score == currentScore and (scored[j].rr or 0) == currentRR do
            table.insert(group, scored[j])
            j = j + 1
        end
        if table.getn(group) <= remainingSlots then
            for g = 1, table.getn(group) do
                table.insert(ar.confirmedWinners, {
                    name = group[g].name, score = group[g].score, roll = group[g].roll,
                    rr = group[g].rr or 0,
                    pool = poolLabel, poolCode = poolCode, awarded = false,
                })
            end
            remainingSlots = remainingSlots - table.getn(group)
            idx = j
        else
            tieGroup, tieScore = group, currentScore
            break
        end
    end

    if tieGroup then
        local names = ""
        local namesSync = ""
        local newEligible = {}
        for i = 1, table.getn(tieGroup) do
            names = names .. tieGroup[i].name .. " "
            if i > 1 then namesSync = namesSync .. "," end
            namesSync = namesSync .. tieGroup[i].name
            newEligible[tieGroup[i].name] = true
            ar.rolls[tieGroup[i].name] = nil
        end
        ar.restrictTo = newEligible
        ar.startTime = GetTime()
        BLSendChat(string.format(self:L("ROLL_TIE"), poolLabel, tieScore, names), self:GetAnnounceChannel())
        BroadcastRollTie(ar.itemID, namesSync)
        self:TestHook("OnTie", ar)
        if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
        return
    end

    ar.running = false

    -- winner/winnerScore/.../winnerPoolCode bleiben als Spiegel des ERSTEN
    -- Gewinners erhalten -- fuer Alt-Code (z.B. AwardItem's Pool-Fallback,
    -- /bl award bei genau einem Gewinner), der weiterhin nur ein einzelnes
    -- Gewinner-Feld kennt. Bei ar.slots == 1 ist das ohnehin der einzige
    -- Gewinner.
    if table.getn(ar.confirmedWinners) > 0 then
        local first = ar.confirmedWinners[1]
        ar.winner = first.name
        ar.winnerScore = first.score
        ar.winnerRoll = first.roll
        ar.winnerPool = first.pool
        ar.winnerPoolCode = first.poolCode
    end

    -- Round Robin: Wuerfe von Spielern mit hoeherer RR-Stufe als der/die
    -- Gewinner sind "nicht gewertet" -- transparent im Chat und im Loot-Fenster.
    ar.rrActive = false
    ar.rrExcluded = nil
    if rrOn and poolCode == "ms" and table.getn(ar.confirmedWinners) > 0 then
        ar.rrActive = true
        local bestRR = 0
        local winnerSet = {}
        local winnerNames = ""
        for i = 1, table.getn(ar.confirmedWinners) do
            local w = ar.confirmedWinners[i]
            winnerSet[w.name] = true
            if i > 1 then winnerNames = winnerNames .. ", " end
            winnerNames = winnerNames .. w.name
            if (w.rr or 0) > bestRR then bestRR = w.rr end
        end
        ar.rrWinnerRR = ar.confirmedWinners[1].rr or 0
        local excluded = {}
        for name, data in pairs(ar.rolls) do
            if data.type == "ms" and not winnerSet[name] then
                local c = self:GetRRCount(name)
                if c > bestRR then
                    table.insert(excluded, { name = name, roll = data.value, rr = c })
                end
            end
        end
        table.sort(excluded, function(a, b)
            if a.rr ~= b.rr then return a.rr < b.rr end
            return a.roll > b.roll
        end)
        ar.rrExcluded = excluded
        if table.getn(excluded) > 0 then
            local parts = ""
            local partsShort = ""
            for i = 1, table.getn(excluded) do
                local x = excluded[i]
                if i > 1 then parts = parts .. ", "; partsShort = partsShort .. ", " end
                parts = parts .. x.name .. " RR" .. x.rr .. " (" .. x.roll .. ")"
                partsShort = partsShort .. x.name .. " RR" .. x.rr
            end
            -- Lokal mit Wuerfen, im Raid-/Gruppenchat bewusst kurz (nur Name + RR).
            local rrMsg = string.format(self:L("RR_ROLL_INFO"), winnerNames, ar.rrWinnerRR, parts)
            if string.len(rrMsg) > 255 then rrMsg = string.sub(rrMsg, 1, 252) .. "..." end
            DEFAULT_CHAT_FRAME:AddMessage(rrMsg)
            local rrShort = string.format(self:L("RR_ROLL_INFO"), winnerNames, ar.rrWinnerRR, partsShort)
            if string.len(rrShort) > 255 then rrShort = string.sub(rrShort, 1, 252) .. "..." end
            BLSendChat(rrShort, self:GetAnnounceChannel())
        end
    end

    self:PlayEventSound("LEVELUP", self:GetSoundWinnerEnabled())

    if table.getn(ar.confirmedWinners) <= 1 then
        -- Einzelgewinner: unveraendert identisch zur bisherigen Logik/Texten.
        local w = ar.confirmedWinners[1]
        if w then
            DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("ROLL_WINNER_CHAT"), poolLabel, ar.link, w.name, w.roll, w.score))
            BLSendChat(string.format(self:L("ROLL_WINNER_ANNOUNCE"), w.name, ar.link, poolLabel), self:GetAnnounceChannel())
            BroadcastRollWinner(ar.itemID, w.name, w.score, w.roll, poolCode)
        end
    else
        -- Mehrere Gewinner ("Top N gewinnen"): jeder bekommt seine eigene
        -- Chat-Zeile wie gewohnt, zusaetzlich eine gemeinsame Sammel-
        -- Ankuendigung im Raid-/Gruppenchat. Der Roll-Sync-Broadcast (RW)
        -- kennt weiterhin nur EIN Score/Wurf-Feldpaar (Wire-Format bleibt
        -- kompatibel) -- hier bewusst die Werte des Bestplatzierten, die
        -- Namen aller Gewinner werden komma-getrennt mitgesendet.
        local namesList = ""
        local namesSync = ""
        for i = 1, table.getn(ar.confirmedWinners) do
            local w = ar.confirmedWinners[i]
            if i > 1 then namesList = namesList .. ", "; namesSync = namesSync .. "," end
            namesList = namesList .. w.name .. " (" .. w.roll .. "/" .. w.score .. ")"
            namesSync = namesSync .. w.name
            DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("ROLL_WINNER_CHAT"), w.pool, ar.link, w.name, w.roll, w.score))
        end
        -- Chat-Zeilen sind auf 255 Zeichen begrenzt; der Client schneidet
        -- längere Nachrichten kommentarlos ab. Bei sehr vielen Gewinnern
        -- deshalb kürzen statt die Zeile verstümmeln zu lassen.
        local winnersMsg = string.format(self:L("ROLL_WINNERS_ANNOUNCE"), ar.link, poolLabel, namesList)
        if string.len(winnersMsg) > 255 then
            winnersMsg = string.sub(winnersMsg, 1, 252) .. "..."
        end
        BLSendChat(winnersMsg, self:GetAnnounceChannel())
        local top = ar.confirmedWinners[1]
        BroadcastRollWinner(ar.itemID, namesSync, top.score, top.roll, poolCode)
    end
    self:TestHook("OnWinner", ar)

    -- Auto-Modus: nach einer kurzen Pause (Ansage lesen/Einspruch) automatisch vergeben und
    -- zum naechsten Item weiterziehen (siehe TickAutoAward)
    if self.autoRunning and self:GetAutoAwardEnabled() and table.getn(ar.confirmedWinners) > 0 then
        self.autoAwardRoll = ar
        self.autoAwardAt = GetTime() + 3
    end

    if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
end

-- Wird aus dem OnUpdate aufgerufen: vergibt den Gewinner des gerade beendeten Rolls, wenn der
-- Auto-Modus noch laeuft und niemand dazwischen vergeben/gestoppt hat.
function BananaLoot:TickAutoAward()
    if not self.autoAwardAt or GetTime() < self.autoAwardAt then return end
    local ar = self.autoAwardRoll
    self.autoAwardAt, self.autoAwardRoll = nil, nil
    if self.autoRunning and ar and self.activeRoll == ar and not ar.running
        and ar.confirmedWinners and table.getn(ar.confirmedWinners) > 0 then
        self:AwardActiveWinner()   -- AwardItem ruft bei laufendem Auto-Modus AutoAdvance auf
    end
end

-- ============================================================
-- 6) VERGABE (Award) -> löst SR+ Buchung aus, versucht automatisch zuzuweisen
-- ============================================================
-- Hinweis: Ein verlorener Roll erhöht SR+ NICHT mehr automatisch. SR+ wird
-- nur noch beim Beenden eines Raids vergeben (siehe EndRaid). skipLossBonus
-- ist nur noch aus Kompatibilitätsgründen als (wirkungsloser) Parameter da.
function BananaLoot:AwardItem(itemID, winnerName, poolOverride, poolCodeOverride, skipLossBonus)
    local res = self.reservations[itemID]
    local link = (res and res.link) or self.knownLootItems[itemID] or ("Item " .. itemID)

    local assigned, failReason = self:AssignLoot(itemID, winnerName)

    -- Kategorie für das Log ermitteln (Hauptspec/Off-Spec/Transmog/Manuell/
    -- Raid Roll). poolOverride hat Vorrang (z.B. explizit "Raid Roll"),
    -- sonst wird wie bisher versucht, sie vom letzten aktiven Roll zu
    -- übernehmen. poolCode ist das sprachunabhängige Pendant dazu, nur
    -- für den Roll-Sync-Broadcast/die geteilte Historie gebraucht (siehe
    -- BroadcastAward) -- die lokale Anzeige/CSV nutzt weiterhin poolLabel.
    local poolLabel = poolOverride or self:L("POOL_MANUAL")
    local poolCode = poolCodeOverride or "manual"
    if not poolOverride and self.activeRoll and self.activeRoll.itemID == itemID and self.activeRoll.winnerPool then
        poolLabel = self.activeRoll.winnerPool
        poolCode = self.activeRoll.winnerPoolCode or poolCode
    end
    self:LogAward(link, winnerName, poolLabel)
    -- Round Robin: ein ueber einen MS-Roll (ohne SR) gewonnenes Item erhoeht
    -- die RR-Stufe des Gewinners. Manuelle Vergaben/Raid Roll/SR zaehlen nicht.
    local arr = self.activeRoll
    if poolCode == "ms" and arr and arr.itemID == itemID and not arr.srEligible and self:IsRoundRobinActive() then
        local rd = arr.rolls[winnerName]
        if rd and rd.type == "ms" then
            local newCount = self:AddRRWin(winnerName)
            DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("RR_WIN_COUNT"), winnerName, newCount))
        end
    end
    EnsureDB()
    BananaLoot_DB.awardedItems[itemID] = { winner = winnerName }
    self.noRollItems[itemID] = nil
    BroadcastAward(itemID, winnerName, poolCode)
    if BananaLoot_UI and BananaLoot_UI.AddHistoryEntry then
        BananaLoot_UI:AddHistoryEntry(itemID, winnerName, poolCode)
    end

    self:ResetStack(winnerName, itemID)
    if res then
        -- Gewinner aus der Reservierung entfernen (nicht die ganze Reservierung
        -- löschen!): fällt dasselbe Item ein zweites Mal, darf derselbe Spieler
        -- nicht nochmal gewinnen, aber übrige Reservierer bleiben für den
        -- nächsten Roll dieses Items berechtigt.
        if res.players[winnerName] then
            res.players[winnerName] = nil
            RemovePlayerFromOrder(res.order, winnerName)
        end
        if res.temp then res.temp[winnerName] = nil end
        self:RemoveItemFromPlayerList(winnerName, itemID)
    end

    self:PlayEventSound("igMainMenuOptionCheckBoxOn", self:GetSoundAwardEnabled())
    if assigned then self:TestHook("OnAward", itemID, winnerName) end

    if assigned then
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_ASSIGNED"), link, winnerName))
    elseif failReason == "noloot" then
        -- Häufigster Fall: das Kadaver-Fenster ist zwischenzeitlich zugegangen
        -- (Bewegung, ESC, zu weit weg). Vergabe vormerken -- sie wird beim
        -- erneuten Anklicken des Kadavers automatisch nachgeholt.
        self:QueuePendingAward(itemID, winnerName, link)
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_FAIL_NOLOOT"), link, winnerName))
    elseif failReason == "nocand" then
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_FAIL_NOCAND"), link, winnerName))
    else
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_NOT_ASSIGNED"), link, winnerName))
    end

    -- Mehrfachdrops: nur wenn keine weitere bekannte Kopie dieses Items mehr
    -- offen ist, Reservierung/Sichtbarkeit im Loot-Fenster komplett entfernen.
    -- Ist die Anzahl unbekannt (z.B. rein manuelle Vergabe ohne Scan), wird
    -- wie bisher sofort vollständig entfernt.
    local remaining = self.lootCounts[itemID]
    if remaining then
        remaining = remaining - 1
        self.lootCounts[itemID] = remaining
    end
    if not remaining or remaining <= 0 then
        -- Die Reservierung nur loeschen, wenn niemand mehr darauf steht. Haben
        -- weitere Spieler dasselbe Item reserviert (Verlierer des Rolls), bleibt
        -- ihre SR bestehen: sie behalten die Reservierung und bekommen beim
        -- Raid-Ende ihr +1 SR+ (EndRaid erhoeht nur noch bestehende SR).
        if res then
            local others = false
            for _ in pairs(res.players) do others = true break end
            if not others then self.reservations[itemID] = nil end
        end
        self.knownLootItems[itemID] = nil
        self.lootCounts[itemID] = nil
    end

    self:SaveSession()

    -- rollDone: bei "Top N gewinnen" (ar.slots > 1) läuft AwardItem einmal
    -- PRO Gewinner -- der Roll selbst ist aber erst fertig, wenn ALLE
    -- Plätze vergeben sind (ar.awardedCount erreicht ar.slots). Erst dann
    -- wird der Roll geschlossen und /bl auto darf zum nächsten Item in der
    -- Warteschlange weiterziehen. Bei ar.slots == 1 (Standard) ist das nach
    -- diesem einen Aufruf sofort der Fall -- unverändert zum bisherigen
    -- Verhalten.
    local rollDone = true
    if self.activeRoll and self.activeRoll.itemID == itemID then
        self.activeRoll.awardedCount = (self.activeRoll.awardedCount or 0) + 1
        rollDone = self.activeRoll.awardedCount >= (self.activeRoll.slots or 1)
        if rollDone then self.activeRoll = nil end
    end

    if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end

    if self.autoRunning then
        if assigned then
            if rollDone then self:AutoAdvance() end
        else
            self.autoRunning = false
            DEFAULT_CHAT_FRAME:AddMessage(self:L("AUTO_PAUSED"))
            pcall(function() BLPlaySound("RaidWarning") end)
        end
    end
end

-- Vergibt EINEN Gewinner eines Mehrfachdrop-Rolls ("Top N gewinnen",
-- ar.confirmedWinners mit mehr als einem Eintrag).
function BananaLoot:AwardMultiRollWinner(itemID, winnerName)
    local ar = self.activeRoll

    local poolOverride, poolCodeOverride = nil, nil
    if ar and ar.confirmedWinners then
        for i = 1, table.getn(ar.confirmedWinners) do
            local w = ar.confirmedWinners[i]
            if w.name == winnerName and not w.awarded then
                poolOverride, poolCodeOverride = w.pool, w.poolCode
                w.awarded = true
            end
        end
    end

    self:AwardItem(itemID, winnerName, poolOverride, poolCodeOverride, true)
end

-- Vergibt ein Bank-Reserve-Item automatisch und lautlos an den Lootmaster
-- selbst: kein Roll, keine Ankündigung im Raid-/Gruppenchat. Die einzige
-- Rückmeldung ist eine lokale Chatzeile (nur für dich sichtbar), damit du
-- nachvollziehen kannst, was automatisch vergeben wurde.
function BananaLoot:AwardBankReserveItem(itemID, link)
    local myName = UnitName("player")
    -- Empfänger: der eingestellte BR-Looter, sonst der Lootmaster selbst.
    local target = self:GetBRLooter() or myName
    local toSelf = (string.lower(target) == string.lower(myName))
    local assigned = self:AssignLoot(itemID, target)

    self:LogAward(link, target, self:L("POOL_BANK"))
    EnsureDB()
    BananaLoot_DB.awardedItems[itemID] = { winner = target }

    if toSelf then
        if assigned then
            DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_BANK_AUTO"), link))
        else
            DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_BANK_AUTO_FAILED"), link))
        end
    else
        if assigned then
            DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_BANK_AUTO_TO"), link, target))
        else
            DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_BANK_AUTO_TO_FAILED"), link, target))
        end
    end

    self.knownLootItems[itemID] = nil
    self.lootCounts[itemID] = nil
end

-- Filtert Bank-Reserve-Items aus einer Item-Liste heraus und vergibt sie
-- dabei sofort automatisch. Gibt die verbleibende Liste (ohne BR-Items)
-- zurück -- gemeinsame Hilfsfunktion für OnLootOpened und /bl auto, damit
-- BR-Items in beiden Fällen konsistent behandelt werden.
function BananaLoot:ProcessBankReserveItems(items)
    local remaining = {}
    for i = 1, table.getn(items) do
        local it = items[i]
        if self:IsBankReserve(it.itemID) then
            self:AwardBankReserveItem(it.itemID, it.link)
        else
            table.insert(remaining, it)
        end
    end
    return remaining
end

-- Vergibt ein Item, für das niemand gerollt hat, direkt an den gesetzten
-- Disenchanter. Läuft über die normale Vergabe (Loot-Log, Historie,
-- Roll-Sync-Broadcast, Vormerken bei geschlossenem Loot-Fenster) und
-- wird zusätzlich im Raid-/Gruppenchat angesagt.
function BananaLoot:AwardDisenchant(itemID)
    local de = self:GetDisenchanter()
    if not de then
        DEFAULT_CHAT_FRAME:AddMessage(self:L("DE_NOT_SET"))
        return
    end
    local res = self.reservations[itemID]
    local link = (res and res.link) or self.knownLootItems[itemID] or ("Item " .. itemID)
    self:AwardItem(itemID, de, self:L("POOL_DISENCHANT"), "disenchant")
    pcall(function()
        BLSendChat(string.format(self:L("DE_ANNOUNCE"), link, de), self:GetAnnounceChannel())
    end)
end

function BananaLoot:AwardActiveWinner()
    local ar = self.activeRoll
    if not ar or ar.running or not ar.confirmedWinners or table.getn(ar.confirmedWinners) == 0 then
        DEFAULT_CHAT_FRAME:AddMessage(self:L("AWARD_NO_WINNER"))
        return
    end
    if table.getn(ar.confirmedWinners) == 1 then
        self:AwardItem(ar.itemID, ar.winner)
    else
        -- Mehrfachdrop ("Top N gewinnen"): /bl award vergibt alle noch
        -- offenen Gewinner dieses Rolls nacheinander in einem Rutsch.
        local itemID = ar.itemID
        local winners = ar.confirmedWinners
        for i = 1, table.getn(winners) do
            if not winners[i].awarded then
                self:AwardMultiRollWinner(itemID, winners[i].name)
            end
        end
    end
end

-- Vergibt ein Item per Zufallsauswahl unter ALLEN aktuell im Raid/der Gruppe
-- anwesenden Spielern (unabhängig von SR-Reservierungen). Es findet kein
-- echter /roll der Spieler statt -- die Auswahl passiert vollständig lokal,
-- nur das Ergebnis wird im Raid-/Gruppenchat angesagt.
-- Kandidaten fuer einen Raidroll: Spieler, die im Raid/der Gruppe sind UND
-- per Masterloot Items erhalten koennen (BLMasterCandidate). So bleibt
-- kein Item bei einem unerreichbaren Gewinner liegen. Kann die Kandidatenliste
-- nicht gelesen werden, wird auf den Raid-Roster zurueckgefallen.
function BananaLoot:GetRaidRollCandidates()
    local roster = self:GetRosterNames()
    if self.testMode then return roster end

    local cand = {}
    local seen = {}
    local function collect(useSlotArg)
        for i = 1, 40 do
            local ok, name
            if useSlotArg then
                ok, name = pcall(BLMasterCandidate, 1, i)
            else
                ok, name = pcall(BLMasterCandidate, i)
            end
            if ok and name and not seen[name] then
                seen[name] = true
                table.insert(cand, name)
            end
        end
    end
    collect(false)
    if table.getn(cand) < 2 then collect(true) end

    if table.getn(cand) == 0 then return roster end

    local inRoster = {}
    for i = 1, table.getn(roster) do inRoster[roster[i]] = true end
    local filtered = {}
    for i = 1, table.getn(cand) do
        if inRoster[cand[i]] then table.insert(filtered, cand[i]) end
    end
    if table.getn(filtered) == 0 then return cand end
    return filtered
end

function BananaLoot:DoRaidRoll(itemID)
    local names = self:GetRaidRollCandidates()
    if table.getn(names) == 0 then return false end

    local res = self.reservations[itemID]
    local link = (res and res.link) or self.knownLootItems[itemID] or ("Item " .. itemID)

    local winner = names[math.random(1, table.getn(names))]

    BLSendChat(string.format(self:L("RAID_ROLL_ANNOUNCE"), link, winner), self:GetAnnounceChannel())

    self:AwardItem(itemID, winner, self:L("POOL_RAIDROLL"), "raidroll")
    return true, winner
end

-- Vergibt EIN Item der Raidroll-Liste direkt beim Oeffnen des Loot-Fensters.
-- Gewinner wird erst angesagt/geloggt, wenn die Zuteilung geklappt hat; sonst
-- bleibt das Item im Loot-Fenster fuer die normale Verarbeitung.
-- Soll dieses Item automatisch per Raid-Roll verlost werden (Liste ODER weiss/grau im laufenden Raid)?
-- Rueckgabe: ja/nein, leise (= ohne Raidchat-Ansage).
function BananaLoot:IsAutoRaidRollLoot(it)
    if not it then return false end
    if self:IsHardReserve(it.itemID) or self:IsBankReserve(it.itemID) then return false end
    if self:IsRaidRollItem(it.itemID) then return true, false end
    if self:GetLowQualityRaidRollEnabled() and it.quality and it.quality <= 1 then
        local res = self.reservations[it.itemID]
        if res and self:CountRealReservers(res) > 0 then return false end   -- reserviertes Item nie automatisch
        local session = self:GetRaidSession()
        if self.testMode or (session and session.running) then return true, true end
    end
    return false
end

function BananaLoot:AwardRaidRollItem(itemID, link, usedSlots, quiet)
    local names = self:GetRaidRollCandidates()
    if table.getn(names) == 0 then return false end
    local winner = names[math.random(1, table.getn(names))]

    local assigned = self:AssignLoot(itemID, winner, usedSlots)
    if not assigned then
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("RAIDLIST_AUTO_FAILED"), link, winner))
        return false
    end

    if not quiet then
        pcall(function()
            BLSendChat(string.format(self:L("RAID_ROLL_ANNOUNCE"), link, winner), self:GetAnnounceChannel())
        end)
    end
    self:LogAward(link, winner, self:L("POOL_RAIDROLL"))
    EnsureDB()
    BananaLoot_DB.awardedItems[itemID] = { winner = winner }
    BroadcastAward(itemID, winner, "raidroll")
    if BananaLoot_UI and BananaLoot_UI.AddHistoryEntry then
        BananaLoot_UI:AddHistoryEntry(itemID, winner, "raidroll")
    end
    DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_ASSIGNED"), link, winner))
    return true
end

-- Filtert Items der Raidroll-Liste aus einer Item-Liste heraus und vergibt
-- sie sofort per Raidroll. Gibt die verbleibende Liste zurueck. Items, die
-- zugleich Bankreserve oder Hard Reserve sind, werden hier nie angefasst.
function BananaLoot:ProcessRaidRollItems(items)
    local remaining = {}
    local usedSlots = {}
    for i = 1, table.getn(items) do
        local it = items[i]
        local isRR, quiet = self:IsAutoRaidRollLoot(it)
        if isRR then
            if not self:AwardRaidRollItem(it.itemID, it.link, usedSlots, quiet) then
                table.insert(remaining, it)
            end
        else
            table.insert(remaining, it)
        end
    end
    return remaining
end

-- ============================================================
-- 7) LOOT-FENSTER: Erkennung + automatische Reihenfolge
-- ============================================================
function BananaLoot:ScanLootWindow()
    local items = {}
    if self.testMode then
        for i = 1, table.getn(self.testLootItems) do
            local t = self.testLootItems[i]
            table.insert(items, { itemID = t.itemID, link = t.link, icon = t.icon })
        end
        return items
    end
    local n = GetNumLootItems()
    for slot = 1, n do
        local link = GetLootSlotLink(slot)
        if link then
            local id = GetItemIDFromLink(link)
            if id then
                -- BLLootSlotInfo liefert den Icon-Pfad direkt aus dem
                -- Loot-Fenster-Datenpaket -- eine andere Quelle als
                -- GetItemInfo/GetItemIcon, die auf manchen Servern nur
                -- eine für den Client nutzlose numerische ID liefern.
                local lootIcon, _, _, lootQuality = BLLootSlotInfo(slot)
                table.insert(items, { itemID = id, link = link, icon = lootIcon, quality = lootQuality })
            end
        end
    end
    return items
end

local function IsPlayerMasterLooter()
    if BananaLoot.testMode then return true end
    local ok, method, mlPartyID, mlRaidID = pcall(BLGetLootMethod)
    if not ok or method ~= "master" then return false end
    if GetNumRaidMembers() > 0 then
        if mlRaidID and BLUnitName("raid" .. mlRaidID) == UnitName("player") then return true end
        return false
    else
        if mlPartyID == 0 then return true end
        if mlPartyID and BLUnitName("party" .. mlPartyID) == UnitName("player") then return true end
        return false
    end
end

-- Zählt, wie oft jede itemID im aktuellen Loot-Fenster vorkommt
-- (Mehrfachdrops desselben Items in unterschiedlichen Slots).
local function BuildLootCounts(items)
    local counts = {}
    for i = 1, table.getn(items) do
        local id = items[i].itemID
        counts[id] = (counts[id] or 0) + 1
    end
    return counts
end

-- Baut eine einfache Signatur (sortierte, kommagetrennte Item-IDs) aus
-- der aktuell im Loot-Fenster sichtbaren Item-Menge. Dient in
-- OnLootOpened als Erkennung, ob dasselbe Loot-Fenster (z.B. derselbe
-- Boss-Kadaver) lediglich erneut geöffnet wurde, ohne dass sich der
-- Inhalt seit der letzten Ankündigung geändert hat -- Vanilla liefert
-- keine eindeutige Loot-Quelle-ID, daher dieser Kompromiss über den
-- reinen Item-Inhalt. Einschränkung: zwei verschiedene Kadaver mit
-- zufällig identischer Item-Menge würden fälschlich als "gleich"
-- erkannt; in der Praxis (unterschiedliche Bosse/Trash) sehr selten.
local function BuildLootSignature(items)
    local ids = {}
    for i = 1, table.getn(items) do
        table.insert(ids, items[i].itemID)
    end
    table.sort(ids)
    return table.concat(ids, ",")
end

-- Aktualisiert BananaLoot.knownLootItems mit den aktuell im Loot-Fenster
-- sichtbaren Items (auch ohne SR), rein zur Anzeige im UI, unabhängig
-- von der Auto-Modus-Queue.
function BananaLoot:RefreshKnownLootItems()
    local items = self:ScanLootWindow()
    local map = {}
    for i = 1, table.getn(items) do
        local it = items[i]
        if not self:IsBankReserve(it.itemID) then
            map[it.itemID] = it.link
            -- Additiv befüllen (nicht überschreiben mit nil): einmal gelernte
            -- Icons bleiben auch nach Schließen des Loot-Fensters erhalten,
            -- damit die Zeile im Hauptfenster weiterhin ein Icon zeigen kann.
            if it.icon and it.icon ~= "" then
                self.knownLootIcons[it.itemID] = it.icon
            end
            -- Hat dieses Item aktuell nur einen rohen Platzhalter-Link (z.B.
            -- aus einem raidres.top-Import, ohne echten Namen), aber wird jetzt
            -- TATSÄCHLICH gelootet, liefert GetLootSlotLink hier einen echten,
            -- vollständigen Link -- den nutzen wir, um die Reservierung sofort
            -- auf den echten Namen/Icon aufzuwerten.
            local res = self.reservations[it.itemID]
            if res and res.link and not string.find(res.link, "|Hitem:") then
                res.link = it.link
            end
        end
    end
    self.knownLootItems = map
end

-- Entfernt Reservierungen von Spielern, die aktuell nicht mehr im
-- Raid/der Gruppe sind (z.B. Disconnect/Verlassen). SR+ Werte bleiben
-- unangetastet, nur die aktive Reservierung fällt weg.
function BananaLoot:PruneAbsentReservations()
    local roster = GetCurrentRosterSet()
    local removedNames = {}
    for id, res in pairs(self.reservations) do
        -- Erst die abwesenden Namen einsammeln, dann entfernen. Rückwärts
        -- bzw. mit fester Schleifenlänge, damit eine inkonsistente
        -- Reservierung (Name doppelt in order oder nur in order, nicht in
        -- players) nie zur Endlosschleife werden kann.
        local absent = {}
        for i = 1, table.getn(res.order) do
            local name = res.order[i]
            if not roster[name] then table.insert(absent, name) end
        end
        for a = 1, table.getn(absent) do
            local name = absent[a]
            if not self:RemoveReservation(res.link, name) then
                -- Fallback bei Dateninkonsistenz: direkt bereinigen.
                res.players[name] = nil
                RemovePlayerFromOrder(res.order, name)
                self:RemoveItemFromPlayerList(name, id)
            end
            table.insert(removedNames, name .. " (" .. (GetItemNameFromLink(res.link) or res.link) .. ")")
        end
    end
    if table.getn(removedNames) > 0 then
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("PRUNE_REMOVED"), table.concat(removedNames, ", ")))
    end
end

-- Maximale Anzahl namentlich genannter Reservierer je Item in der
-- Loot-Vorschau (siehe AnnounceLootPreview), danach "+N weitere" -- der
-- Raid-/Gruppenchat hat wie jede Chatzeile ein Zeichenlimit, bei sehr
-- vielen Reservierern auf ein Item soll die Zeile nicht abgeschnitten
-- werden.
local LOOT_PREVIEW_MAX_PLAYERS = 8

-- Postet einmalig (siehe Aufrufer OnLootOpened) eine Item-für-Item-
-- Übersicht im Raid-/Gruppenchat, BEVOR irgendein Roll gestartet wurde,
-- damit alle Spieler vorab sehen, wie jedes Item vergeben wird:
--   [Item] [SR]: Name(+Bonus), Name2, ... -- SR-reserviert
--   [Item] [HR]                            -- Hard Reserve, manuell
--   [Item] [Offen]/[Open]                  -- frei für alle, jeder darf rollen
-- Bankreserve-Items sind hier bewusst NIE dabei (per Definition lautlos,
-- siehe ProcessBankReserveItems -- die werden schon vor dem Aufruf
-- dieser Funktion aus der Item-Liste entfernt und vergeben).
function BananaLoot:AnnounceLootPreview(items)
    if not self:GetLootPreviewEnabled() then return end
    local channel = self:GetAnnounceChannel()

    for i = 1, table.getn(items) do
        local it = items[i]
        local res = self.reservations[it.itemID]
        local qty = self.lootCounts[it.itemID]
        local qtyTxt = (qty and qty > 1) and string.format(self:L("UI_QTY"), qty) or ""
        local line

        if self:IsHardReserve(it.itemID) then
            line = it.link .. qtyTxt .. self:L("UI_TAG_HR")
        elseif res and table.getn(res.order) > 0 then
            local names = ""
            local total = table.getn(res.order)
            local shownCount = total
            if shownCount > LOOT_PREVIEW_MAX_PLAYERS then shownCount = LOOT_PREVIEW_MAX_PLAYERS end
            for p = 1, shownCount do
                local n = res.order[p]
                local stack = self:GetStack(n, it.itemID)
                names = names .. n
                if stack > 0 then names = names .. "(+" .. (stack * self:GetBonusPerStack()) .. ")" end
                if p < shownCount then names = names .. ", " end
            end
            if total > LOOT_PREVIEW_MAX_PLAYERS then
                names = names .. string.format(self:L("UI_PLAYERS_MORE"), total - LOOT_PREVIEW_MAX_PLAYERS)
            end
            line = it.link .. qtyTxt .. self:L("UI_TAG_SR") .. ": " .. names
        else
            line = it.link .. qtyTxt .. self:L("UI_TAG_OPEN")
        end

        BLSendChat(line, channel)
    end
end

function BananaLoot:OnLootOpened()
    if not IsPlayerMasterLooter() then return end

    self:PruneAbsentReservations()

    local items = self:ScanLootWindow()
    if table.getn(items) == 0 then return end

    -- Herkunft (Boss/Mob) merken: toter Target, sonst zuletzt gestorbener Mob
    do
        local src = self.testSource
        if not src and BLUnitFlag("UnitExists", "target") and BLUnitFlag("UnitIsDead", "target") and not BLUnitFlag("UnitIsPlayer", "target") then
            src = BLUnitName("target")
        end
        src = src or self.lastKill or ""
        self.itemSource = self.itemSource or {}
        self.itemSeq = self.itemSeq or {}
        local seq = (self.killCount and self.killCount[src]) or 0
        for i = 1, table.getn(items) do
            if items[i].itemID then
                self.itemSource[items[i].itemID] = src
                self.itemSeq[items[i].itemID] = seq
            end
        end
    end

    -- Fuer den Drops-Tab im Raid-Setup (siehe BananaLootRaidSetup.lua)
    if self.SetupRecordDrops then self:SetupRecordDrops(items) end

    items = self:ProcessBankReserveItems(items)
    items = self:ProcessRaidRollItems(items)
    if table.getn(items) == 0 then return end

    -- Signatur-Abgleich: wurde exakt dasselbe Loot-Fenster (gleicher
    -- Item-Inhalt) bereits angekündigt, z.B. weil derselbe Boss-Kadaver
    -- ein zweites Mal geöffnet wurde, ohne dass sich der Inhalt seither
    -- geändert hat? Dann Sound/Chat-Zusammenfassung/Loot-Vorschau NICHT
    -- erneut auslösen (Spam-Schutz) -- die Item-Daten (Queue, Icons,
    -- Reservierungs-Sichtbarkeit) werden aber trotzdem ganz normal
    -- aktualisiert, damit Roll/Vergabe im Loot-Fenster weiter funktioniert.
    local signature = BuildLootSignature(items)
    local isRepeatOpen = (signature == self.lastLootSignature)

    self.lootQueue = items
    self.lootCounts = BuildLootCounts(items)
    self:RefreshKnownLootItems()

    if not isRepeatOpen then
        self.lastLootSignature = signature
        self.noRollItems = {}
        self.manualItems = {}

        self:PlayEventSound("AuctionWindowOpen", self:GetSoundLootDetectedEnabled())

        local summary = self:L("LOOT_DETECTED_PREFIX")
        for i = 1, table.getn(items) do
            local it = items[i]
            local res = self.reservations[it.itemID]
            local tag = ""
            if res and table.getn(res.order) > 0 then
                tag = string.format(self:L("LOOT_SR_TAG"), table.getn(res.order))
            end
            summary = summary .. it.link .. tag .. "  "
        end
        DEFAULT_CHAT_FRAME:AddMessage(summary)
        DEFAULT_CHAT_FRAME:AddMessage(self:L("LOOT_HINT"))

        self:AnnounceLootPreview(items)
    end

    -- Separates Loot-Fenster automatisch anzeigen (nicht nur toggeln, damit
    -- ein bereits geöffnetes SR-Fenster davon unberührt bleibt und das
    -- Loot-Fenster nicht versehentlich geschlossen wird, falls es aus
    -- irgendeinem Grund schon offen war).
    if BananaLoot_UI and BananaLoot_UI.ShowLoot then BananaLoot_UI:ShowLoot() end
end

local function SortQueueNonSRFirst(queue)
    local nonSR, withSR = {}, {}
    for i = 1, table.getn(queue) do
        local it = queue[i]
        local res = BananaLoot.reservations[it.itemID]
        if res and table.getn(res.order) > 0 then
            table.insert(withSR, it)
        else
            table.insert(nonSR, it)
        end
    end
    local out = {}
    for i = 1, table.getn(nonSR) do table.insert(out, nonSR[i]) end
    for i = 1, table.getn(withSR) do table.insert(out, withSR[i]) end
    return out
end

-- Startet den automatischen Loot-Durchlauf: scannt das aktuell offene
-- Loot-Fenster neu, entfernt/vergibt Bankreserve-Items sofort (siehe
-- ProcessBankReserveItems) und arbeitet den Rest der Warteschlange ab.
-- Zentrale Funktion für sowohl /bl auto als auch den Auto-Toggle-Button
-- im Loot-Fenster (BananaLootUI.lua), damit beide exakt dasselbe
-- Verhalten haben und nicht getrennt gepflegt werden müssen.
function BananaLoot:StartAutoMode()
    local items = self:ScanLootWindow()
    items = self:ProcessBankReserveItems(items)
    items = self:ProcessRaidRollItems(items)
    self.lootQueue = items
    self.lootCounts = BuildLootCounts(items)
    self:AutoAdvance()
end

-- Bricht den Auto-Modus UND einen gerade laufenden Roll sofort ab
-- (im Gegensatz zum Auto-Toggle-Button im Loot-Fenster, der beim
-- Ausschalten einen laufenden Roll bewusst NICHT abbricht -- siehe
-- dort). Zentrale Funktion für sowohl /bl stop als auch den neuen
-- Stop-Button im Loot-Fenster.
function BananaLoot:StopAutoMode()
    self.autoRunning = false
    self.autoAwardAt, self.autoAwardRoll = nil, nil
    self:StopRoll()
end

function BananaLoot:AutoAdvance()
    self.lootQueue = SortQueueNonSRFirst(self.lootQueue)

    -- Hard-Reserve-Items werden nie automatisch verrollt, nur manuell vergeben.
    local filtered = {}
    local skippedHR = {}
    local manualLeft = 0
    self.manualItems = self.manualItems or {}
    for i = 1, table.getn(self.lootQueue) do
        local it = self.lootQueue[i]
        if self:IsHardReserve(it.itemID) then
            table.insert(skippedHR, it.link)
        elseif self.manualItems[it.itemID] then
            -- Haken "Auto" entfernt: dieses Item vergibt der Beutemeister selbst
            manualLeft = manualLeft + 1
        else
            table.insert(filtered, it)
        end
    end
    self.lootQueue = filtered
    if table.getn(skippedHR) > 0 then
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AUTO_SKIPPED_HR"), table.concat(skippedHR, ", ")))
    end

    if table.getn(self.lootQueue) == 0 then
        self.autoRunning = false
        local rest = table.getn(skippedHR) + manualLeft
        if rest > 0 then
            DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AUTO_DONE_REST"), rest))
        else
            DEFAULT_CHAT_FRAME:AddMessage(self:L("AUTO_ALL_DONE"))
        end
        return
    end

    self.autoRunning = true
    local nextItem = table.remove(self.lootQueue, 1)

    -- Steht das Item (inzwischen) auf der Bankchar-Liste (Haken "BR"), geht es sofort an den BR-Looter.
    if self:IsBankReserve(nextItem.itemID) and not self:IsHardReserve(nextItem.itemID)
        and (self.lootCounts[nextItem.itemID] or 0) > 0 then
        self:AwardBankReserveItem(nextItem.itemID, nextItem.link)
        self:RefreshKnownLootItems()
        if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
        self:AutoAdvance()
        return
    end

    -- Steht das Item (inzwischen) auf der Raid-Roll-Liste, wird es sofort unter dem Raid verlost
    -- statt gerollt, z.B. wenn der Haken "Raid-Roll" erst nach dem Start des Auto-Modus gesetzt wurde.
    local isRR, rrQuiet = self:IsAutoRaidRollLoot(nextItem)
    if isRR and (self.lootCounts[nextItem.itemID] or 0) > 0 then
        if self:AwardRaidRollItem(nextItem.itemID, nextItem.link, {}, rrQuiet) then
            local c = (self.lootCounts[nextItem.itemID] or 1) - 1
            if c <= 0 then self.lootCounts[nextItem.itemID] = nil else self.lootCounts[nextItem.itemID] = c end
            self:RefreshKnownLootItems()
            if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
            self:AutoAdvance()
            return
        end
    end

    -- lootCounts wird bei vollständiger Vergabe (auch manuell über "Verwalten")
    -- auf nil gesetzt. Ist das hier schon der Fall, wurde das Item bereits
    -- fertig bearbeitet -> überspringen statt erneut zu verrollen.
    if self.lootCounts[nextItem.itemID] == nil then
        self:AutoAdvance()
        return
    end

    self:StartRoll(nextItem.itemID)
end

-- ============================================================
-- 8) LOOT-VERGABE-API (best effort, Server-API kann leicht abweichen!)
-- ============================================================
-- Das echte Vanilla-1.12-API dokumentiert BLMasterCandidate(index)
-- mit nur EINEM Argument (der Slot spielt dabei serverseitig keine Rolle,
-- die Kandidatenliste gilt für die gesamte Lootrunde). Manche private
-- Server implementieren stattdessen die spätere BLMasterCandidate(slot,
-- index)-Variante mit zwei Argumenten. Eine "falsche" Signatur liefert nicht
-- zwangsläufig nil zurück -- überzählige Argumente werden von Lua an native
-- Funktionen einfach ignoriert, wodurch z.B. bei der Ein-Argument-Form
-- versehentlich immer derselbe (falsche) Name zurückkommen kann. Deshalb
-- hier ein kompletter Suchdurchlauf je Signatur-Variante statt gemischter
-- Versuche pro Index -- erst wenn die erste Variante gar keinen Treffer
-- liefert, wird die zweite komplett durchprobiert.
-- ignoreCase: Fallback für manuell eingetippte Namen (z.B. über "Gewinner"
-- im Verwalten-Fenster). Rolls aus dem System-Chat liefern die Schreibweise
-- immer exakt, manuelle Eingaben nicht zwangsläufig.
local function FindMasterLootCandidateIndex(lootSlot, winnerName, useSlotArg, ignoreCase)
    local target = winnerName
    if ignoreCase then target = string.lower(winnerName) end
    for i = 1, 40 do
        local ok, name
        if useSlotArg then
            ok, name = pcall(BLMasterCandidate, lootSlot, i)
        else
            ok, name = pcall(BLMasterCandidate, i)
        end
        if ok and name then
            local cmp = name
            if ignoreCase then cmp = string.lower(name) end
            if cmp == target then return i, name end
        end
    end
    return nil
end

-- Reihenfolge wichtig: BEIDE Ein-Argument-Durchläufe zuerst, erst danach die
-- Zwei-Argument-Variante. Auf einem Ein-Argument-Server (echtes Vanilla-API)
-- liefert der Aufruf mit zwei Argumenten sonst für jeden Index denselben
-- Kandidaten zurück -- und damit potenziell einen falschen Index.
function BananaLoot:TryGiveMasterLoot(lootSlot, winnerName)
    local didAssign = false
    local ok = pcall(function()
        local index = FindMasterLootCandidateIndex(lootSlot, winnerName, false, false)
        if not index then index = FindMasterLootCandidateIndex(lootSlot, winnerName, false, true) end
        if not index then index = FindMasterLootCandidateIndex(lootSlot, winnerName, true, false) end
        if not index then index = FindMasterLootCandidateIndex(lootSlot, winnerName, true, true) end
        if index then
            GiveMasterLoot(lootSlot, index)
            didAssign = true
        end
    end)
    return ok and didAssign
end

-- Sucht das Item im aktuell offenen Loot-Fenster und weist es zu.
-- Rückgabe: true  -> zugewiesen
--           false, "noloot" -> Loot-Fenster ist zu (GetNumLootItems liefert 0)
--           false, "noslot" -> Item liegt nicht (mehr) in diesem Fenster
--           false, "nocand" -> Spieler steht nicht in der Kandidatenliste
--                              (ausser Reichweite, andere Zone, Geist, offline)
-- Zentrale Stelle für ALLE Vergabewege (Roll, /bl award, Verwalten-Fenster,
-- Raid Roll, Bankreserve, Mehrfachgewinner).
function BananaLoot:AssignLoot(itemID, winnerName, usedSlots)
    if self.testMode then
        -- Simulierte Vergabe: nimmt eine Kopie aus dem Fake-Loot-Fenster,
        -- ruehrt aber nie die echte Loot-API (GiveMasterLoot) an.
        for i = 1, table.getn(self.testLootItems) do
            if self.testLootItems[i].itemID == itemID then
                table.remove(self.testLootItems, i)
                return true
            end
        end
        return false, "noslot"
    end
    local n = 0
    local okCount = pcall(function() n = GetNumLootItems() or 0 end)
    if not okCount or n == 0 then return false, "noloot" end

    local foundSlot = nil
    for slot = 1, n do
        local slotLink = GetLootSlotLink(slot)
        if slotLink then
            local _, _, slotItemID = string.find(slotLink, "item:(%d+)")
            if slotItemID and tonumber(slotItemID) == itemID and not (usedSlots and usedSlots[slot]) then
                foundSlot = slot
                break
            end
        end
    end
    if not foundSlot then return false, "noslot" end
    -- usedSlots: Slots, die in diesem Durchlauf schon vergeben wurden (das
    -- Loot-Fenster aktualisiert sich erst verzoegert) -- verhindert, dass
    -- bei Mehrfachdrops zweimal derselbe Slot angesprochen wird.
    if usedSlots then usedSlots[foundSlot] = true end

    if self:TryGiveMasterLoot(foundSlot, winnerName) then return true end
    return false, "nocand"
end

-- Merkt eine Vergabe vor, die nur am geschlossenen Loot-Fenster gescheitert
-- ist. Die Signatur des Kadavers wird mitgespeichert, damit beim Öffnen eines
-- ANDEREN Kadavers nicht versehentlich eine gleichnamige zweite Kopie
-- vergeben wird.
function BananaLoot:QueuePendingAward(itemID, winnerName, link)
    table.insert(self.pendingAwards, {
        itemID = itemID,
        winner = winnerName,
        link = link,
        sig = self.lastLootSignature,
    })
end

-- Wird nach jedem LOOT_OPENED aufgerufen: holt vorgemerkte Vergaben nach.
function BananaLoot:FlushPendingAwards()
    if table.getn(self.pendingAwards) == 0 then return end
    local rest = {}
    for i = 1, table.getn(self.pendingAwards) do
        local p = self.pendingAwards[i]
        if p.sig ~= self.lastLootSignature then
            DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_PENDING_DROPPED"), p.link, p.winner))
        else
            local ok, reason = self:AssignLoot(p.itemID, p.winner)
            if ok then
                DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_PENDING_DONE"), p.link, p.winner))
            elseif reason == "noslot" then
                DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("AWARD_PENDING_DROPPED"), p.link, p.winner))
            else
                -- "nocand": Spieler gerade nicht erreichbar -> vorgemerkt lassen,
                -- beim nächsten Öffnen wird es erneut versucht.
                table.insert(rest, p)
            end
        end
    end
    self.pendingAwards = rest
end

-- ============================================================
-- 9) EXPORT / IMPORT DER SR-LISTE (für deine Vertretung)
-- ============================================================
-- Format: "MSRv2~itemID^itemLink^Spieler1:Stack1`Spieler2:Stack2~itemID2^...~H^hrItemID^hrItemLink~..."
-- (Datensätze mit "H" als erstem Feld sind Hard-Reserve-Einträge)

local function Split(str, sep)
    local result = {}
    local start = 1
    while true do
        local s, e = string.find(str, sep, start, true)
        if not s then
            table.insert(result, string.sub(str, start))
            break
        end
        table.insert(result, string.sub(str, start, s - 1))
        start = e + 1
    end
    return result
end

-- ============================================================
-- 9a) RAIDRES.TOP IMPORT (externe SR-Website, Base64-kodiertes JSON)
-- raidres.top liefert seine Exportdaten als reines Base64(JSON) OHNE
-- zusätzliche Kompression (anders als z.B. softres.it/Gargul, die
-- zusätzlich zlib nutzen -- eine reine Lua-5.0-Implementierung eines
-- Zlib-Inflate wäre praktisch nicht sinnvoll umsetzbar). Base64-Decoder
-- und JSON-Parser sind daher als reine Lua-5.0-Funktionen selbst
-- geschrieben (kein string.gmatch, siehe Datei-Kopfkommentar).
-- ============================================================
local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_LOOKUP = {}
for i = 1, string.len(B64_CHARS) do
    B64_LOOKUP[string.sub(B64_CHARS, i, i)] = i - 1
end

local function Base64Decode(data)
    if not data then return nil end
    data = string.gsub(data, "[^A-Za-z0-9%+/=]", "")
    local resultParts = {}
    local buffer = 0
    local bits = 0
    for i = 1, string.len(data) do
        local c = string.sub(data, i, i)
        if c == "=" then break end
        local val = B64_LOOKUP[c]
        if val then
            buffer = buffer * 64 + val
            bits = bits + 6
            if bits >= 8 then
                bits = bits - 8
                local divisor = math.pow(2, bits)
                local byte = math.floor(buffer / divisor)
                buffer = math.mod(buffer, divisor)
                table.insert(resultParts, string.char(byte))
            end
        end
    end
    return table.concat(resultParts)
end

-- Minimaler, nachsichtiger JSON-Parser (nur für unsere Zwecke: flache bis
-- mäßig verschachtelte Objekte/Arrays mit Strings, Zahlen, Bools, Arrays).
-- Läuft komplett per pcall abgesichert (siehe Aufrufer) -- bei unerwarteten
-- Eingaben lieber sauber abbrechen als eine Endlosschleife riskieren.
local function JSONDecode(str)
    local pos = 1
    local len = string.len(str)
    local parseValue

    local function skipWhitespace()
        while pos <= len do
            local c = string.sub(str, pos, pos)
            if c == " " or c == "\t" or c == "\n" or c == "\r" then
                pos = pos + 1
            else
                break
            end
        end
    end

    local function parseString()
        pos = pos + 1 -- öffnendes "
        local startPos = pos
        local parts = {}
        while pos <= len do
            local c = string.sub(str, pos, pos)
            if c == "\"" then
                table.insert(parts, string.sub(str, startPos, pos - 1))
                pos = pos + 1
                return table.concat(parts)
            elseif c == "\\" then
                table.insert(parts, string.sub(str, startPos, pos - 1))
                local nextC = string.sub(str, pos + 1, pos + 1)
                if nextC == "n" then table.insert(parts, "\n")
                elseif nextC == "t" then table.insert(parts, "\t")
                elseif nextC == "r" then table.insert(parts, "\r")
                elseif nextC == "u" then
                    -- Für Spielernamen/Item-IDs reicht Standard-ASCII;
                    -- alles darüber hinaus wird als "?" übernommen.
                    local hex = string.sub(str, pos + 2, pos + 5)
                    local code = tonumber(hex, 16) or 63
                    table.insert(parts, code < 128 and string.char(code) or "?")
                    pos = pos + 4
                else
                    table.insert(parts, nextC)
                end
                pos = pos + 2
                startPos = pos
            else
                pos = pos + 1
            end
        end
        return table.concat(parts)
    end

    local function parseNumber()
        local startPos = pos
        while pos <= len do
            local c = string.sub(str, pos, pos)
            if string.find(c, "[%d%.%-%+eE]") then
                pos = pos + 1
            else
                break
            end
        end
        return tonumber(string.sub(str, startPos, pos - 1))
    end

    local function parseArray()
        pos = pos + 1
        local arr = {}
        skipWhitespace()
        if string.sub(str, pos, pos) == "]" then
            pos = pos + 1
            return arr
        end
        while true do
            skipWhitespace()
            table.insert(arr, parseValue())
            skipWhitespace()
            local c = string.sub(str, pos, pos)
            if c == "," then
                pos = pos + 1
            else
                if c == "]" then pos = pos + 1 end
                break
            end
        end
        return arr
    end

    local function parseObject()
        pos = pos + 1
        local obj = {}
        skipWhitespace()
        if string.sub(str, pos, pos) == "}" then
            pos = pos + 1
            return obj
        end
        while true do
            skipWhitespace()
            if string.sub(str, pos, pos) ~= "\"" then break end
            local key = parseString()
            skipWhitespace()
            if string.sub(str, pos, pos) == ":" then pos = pos + 1 end
            skipWhitespace()
            obj[key] = parseValue()
            skipWhitespace()
            local c = string.sub(str, pos, pos)
            if c == "," then
                pos = pos + 1
            else
                if c == "}" then pos = pos + 1 end
                break
            end
        end
        return obj
    end

    parseValue = function()
        skipWhitespace()
        local c = string.sub(str, pos, pos)
        if c == "\"" then return parseString()
        elseif c == "{" then return parseObject()
        elseif c == "[" then return parseArray()
        elseif c == "t" then pos = pos + 4 return true
        elseif c == "f" then pos = pos + 5 return false
        elseif c == "n" then pos = pos + 4 return nil
        else return parseNumber()
        end
    end

    local ok, result = pcall(parseValue)
    if ok then return result end
    return nil
end

-- Sucht in einer Tabelle die erste vorhandene Tabelle unter mehreren
-- möglichen Feldnamen -- da das genaue raidres.top-JSON-Schema nicht
-- öffentlich dokumentiert ist, deckt das mehrere plausible Varianten ab.
local function FindFirstTable(obj, keys)
    for i = 1, table.getn(keys) do
        local v = obj[keys[i]]
        if type(v) == "table" then return v end
    end
    return nil
end

local function FindFirstValue(obj, keys)
    for i = 1, table.getn(keys) do
        local v = obj[keys[i]]
        if v ~= nil then return v end
    end
    return nil
end

-- Importiert eine raidres.top-Exportzeichenkette (Base64-kodiertes JSON).
-- Rückgabe: ok, err, resultTable
-- resultTable = { itemCount, hrCount, droppedCount, unmatchedNames={}, hrSkipped={} }
-- Bei ok=false, err="no_entries_found" wird zusätzlich rawJson mitgeliefert,
-- damit die Rohdaten im Zweifel zur Fehlersuche angezeigt werden können.
-- Reine Debug-Hilfsfunktion: dekodiert einen raidres.top-Export bis zum
-- rohen JSON-Text, unabhängig davon, ob der Import selbst erfolgreich wäre.
-- Damit lässt sich das tatsächliche Datenformat einsehen, um die
-- Feldnamen-Zuordnung in ImportRaidResData bei Bedarf zu verfeinern.
function BananaLoot:DecodeRaidResRaw(rawText)
    if not rawText or Trim(rawText) == "" then
        return nil, "empty"
    end
    local cleaned = string.gsub(rawText, "%s+", "")
    local decoded = Base64Decode(cleaned)
    if not decoded or decoded == "" then
        return nil, "base64_failed"
    end
    return decoded
end

-- ============================================================
-- Namens-Zuordnung (Alias): raidres.top-/Discord-Namen -> Ingame-Namen.
-- Die Zuordnung wird gespeichert und bei jedem Import automatisch
-- angewendet (siehe ImportRaidResData).
-- ============================================================
function BananaLoot:ResolveAlias(name)
    if type(name) ~= "string" or name == "" then return name end
    EnsureDB()
    local entry = BananaLoot_DB.aliases[string.lower(name)]
    if entry and entry.target and entry.target ~= "" then return entry.target end
    return name
end

-- Verschiebt alle Reservierungen und SR+ Werte von oldName auf newName.
-- Hat newName dasselbe Item bereits, bleibt nur dessen Reservierung.
function BananaLoot:RenamePlayer(oldName, newName)
    if not oldName or not newName or oldName == newName then return false end
    EnsureDB()
    local oldItems = self.playerReservedItems[oldName]
    if oldItems then
        self.playerReservedItems[newName] = self.playerReservedItems[newName] or {}
        local newItems = self.playerReservedItems[newName]
        for i = 1, table.getn(oldItems) do
            local id = oldItems[i]
            local res = self.reservations[id]
            if res and res.players[oldName] then
                res.players[oldName] = nil
                if res.players[newName] then
                    RemovePlayerFromOrder(res.order, oldName)
                else
                    res.players[newName] = true
                    for k = 1, table.getn(res.order) do
                        if res.order[k] == oldName then
                            res.order[k] = newName
                            break
                        end
                    end
                    local present = false
                    for k = 1, table.getn(newItems) do
                        if newItems[k] == id then present = true end
                    end
                    if not present then table.insert(newItems, id) end
                end
            end
        end
        self.playerReservedItems[oldName] = nil
    end
    local oldStacks = BananaLoot_DB.players[oldName]
    if oldStacks then
        BananaLoot_DB.players[newName] = BananaLoot_DB.players[newName] or {}
        for id, value in pairs(oldStacks) do
            if not BananaLoot_DB.players[newName][id] then
                BananaLoot_DB.players[newName][id] = value
            end
        end
        BananaLoot_DB.players[oldName] = nil
    end
    self:SaveSession()
    return true
end

-- Speichert die Zuordnung und uebertraegt bereits vorhandene Reservierungen.
-- Merkt sich dabei, welche Items/SR+ Werte tatsaechlich uebertragen wurden
-- (entry.moved / entry.plus), damit RemoveAlias sie sauber zurueckgeben kann.
function BananaLoot:SetAlias(importName, targetName)
    if not importName or importName == "" or not targetName or targetName == "" then return false end
    if importName == targetName then return false end
    EnsureDB()
    local key = string.lower(importName)
    if BananaLoot_DB.aliases[key] then
        self:RemoveAlias(importName, true)
    end
    local moved = {}
    local movedPlus = {}
    local oldItems = self.playerReservedItems[importName]
    local targetItems = self.playerReservedItems[targetName]
    if oldItems then
        for i = 1, table.getn(oldItems) do
            local id = oldItems[i]
            local has = false
            if targetItems then
                for k = 1, table.getn(targetItems) do
                    if targetItems[k] == id then has = true end
                end
            end
            if not has then table.insert(moved, id) end
        end
    end
    local oldStacks = BananaLoot_DB.players[importName]
    if oldStacks then
        local tStacks = BananaLoot_DB.players[targetName]
        for id, value in pairs(oldStacks) do
            if not (tStacks and tStacks[id]) then movedPlus[id] = value end
        end
    end
    BananaLoot_DB.aliases[key] = { name = importName, target = targetName, moved = moved, plus = movedPlus }
    self:RenamePlayer(importName, targetName)
    return true
end

-- Gibt Reservierungen/SR+ Werte, die durch SetAlias uebertragen wurden,
-- an den Import-Namen zurueck. Rueckgabe: Anzahl zurueckgegebener Items.
local function RevertAliasData(self, entry)
    local importName = entry.name
    local target = entry.target
    local count = 0
    if not entry.moved then return 0 end
    for i = 1, table.getn(entry.moved) do
        local id = entry.moved[i]
        local res = self.reservations[id]
        if res and res.players[target] then
            res.players[target] = nil
            for k = 1, table.getn(res.order) do
                if res.order[k] == target then
                    res.order[k] = importName
                    break
                end
            end
            res.players[importName] = true
            local tItems = self.playerReservedItems[target]
            if tItems then
                for k = table.getn(tItems), 1, -1 do
                    if tItems[k] == id then table.remove(tItems, k) end
                end
                if table.getn(tItems) == 0 then self.playerReservedItems[target] = nil end
            end
            self.playerReservedItems[importName] = self.playerReservedItems[importName] or {}
            table.insert(self.playerReservedItems[importName], id)
            count = count + 1
        end
    end
    if entry.plus then
        local tStacks = BananaLoot_DB.players[target]
        for id, value in pairs(entry.plus) do
            if tStacks and tStacks[id] == value then
                BananaLoot_DB.players[importName] = BananaLoot_DB.players[importName] or {}
                BananaLoot_DB.players[importName][id] = value
                tStacks[id] = nil
            end
        end
    end
    return count
end

-- Entfernt die Zuordnung. Mit revert=true werden zusaetzlich die durch sie
-- uebertragenen Reservierungen/SR+ Werte zurueck auf den Import-Namen gegeben.
-- Rueckgabe: ok, zurueckgegebene Items, hadTracking (false bei alten Eintraegen
-- ohne Aufzeichnung: dort bleibt nur der Alias weg, Reservierungen liegen
-- weiter beim Ziel; ein erneuter Import stellt sie dann wieder her).
function BananaLoot:RemoveAlias(importName, revert)
    if not importName or importName == "" then return false end
    EnsureDB()
    local key = string.lower(importName)
    local entry = BananaLoot_DB.aliases[key]
    if not entry then return false end
    local count = 0
    local hadTracking = entry.moved ~= nil
    if revert and hadTracking then
        count = RevertAliasData(self, entry)
        self:SaveSession()
    end
    BananaLoot_DB.aliases[key] = nil
    return true, count, hadTracking
end

-- Alle gespeicherten Zuordnungen als sortiertes Array von { name, target }.
function BananaLoot:GetAliasList()
    EnsureDB()
    local list = {}
    for _, entry in pairs(BananaLoot_DB.aliases) do
        table.insert(list, { name = entry.name, target = entry.target })
    end
    table.sort(list, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
    return list
end

function BananaLoot:PrintAliasList()
    EnsureDB()
    local count = 0
    for _, entry in pairs(BananaLoot_DB.aliases) do
        count = count + 1
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("ALIAS_LIST_LINE"), entry.name, entry.target))
    end
    if count == 0 then
        DEFAULT_CHAT_FRAME:AddMessage(self:L("ALIAS_LIST_EMPTY"))
    end
end

-- Steht der Spieler in keiner Gruppe/keinem Raid? Dann ist der Roster-Abgleich
-- sinnlos (nur man selbst), der Import wird stattdessen per Namenspruefung
-- (Textfelder) vorbereitet.
function BananaLoot:IsSolo()
    if BananaLoot.testRoster then return false end
    return GetNumRaidMembers() == 0 and GetNumPartyMembers() == 0
end

-- Namen mit Reservierung, die aktuell nicht im Raid/der Gruppe sind.
function BananaLoot:GetUnmatchedPlayers()
    local result = {}
    for name, items in pairs(self.playerReservedItems) do
        if table.getn(items) > 0 and not self:IsPlayerInRoster(name) then
            table.insert(result, name)
        end
    end
    table.sort(result)
    return result
end

-- Alle Namen mit Reservierung (fuer die Namenspruefung ohne Gruppe).
function BananaLoot:GetReservedPlayerNames()
    local result = {}
    for name, items in pairs(self.playerReservedItems) do
        if table.getn(items) > 0 then
            table.insert(result, name)
        end
    end
    table.sort(result)
    return result
end

-- Vereinfacht Namen fuer den Vergleich: Kleinbuchstaben, Akzente/Umlaute
-- auf den Grundbuchstaben (UTF-8-Bytefolgen, Vanilla-Lua kennt kein UTF-8).
BananaLoot.ACCENT_MAP = {
    { "\195\164", "a" }, { "\195\132", "a" }, { "\195\161", "a" }, { "\195\160", "a" }, { "\195\162", "a" }, { "\195\129", "a" }, { "\195\128", "a" }, { "\195\130", "a" },
    { "\195\182", "o" }, { "\195\150", "o" }, { "\195\179", "o" }, { "\195\178", "o" }, { "\195\180", "o" }, { "\195\147", "o" }, { "\195\146", "o" }, { "\195\148", "o" },
    { "\195\188", "u" }, { "\195\156", "u" }, { "\195\186", "u" }, { "\195\185", "u" }, { "\195\187", "u" }, { "\195\154", "u" }, { "\195\153", "u" }, { "\195\155", "u" },
    { "\195\169", "e" }, { "\195\168", "e" }, { "\195\170", "e" }, { "\195\171", "e" }, { "\195\137", "e" }, { "\195\136", "e" }, { "\195\138", "e" }, { "\195\139", "e" },
    { "\195\173", "i" }, { "\195\172", "i" }, { "\195\174", "i" }, { "\195\175", "i" }, { "\195\141", "i" }, { "\195\140", "i" }, { "\195\142", "i" }, { "\195\143", "i" },
    { "\195\177", "n" }, { "\195\145", "n" }, { "\195\167", "c" }, { "\195\135", "c" }, { "\195\159", "ss" },
}

function BananaLoot:NormalizeName(name)
    local n = string.lower(name or "")
    local map = BananaLoot.ACCENT_MAP
    for i = 1, table.getn(map) do
        n = string.gsub(n, map[i][1], map[i][2])
    end
    return n
end

function BananaLoot:Levenshtein(a, b)
    local la = string.len(a)
    local lb = string.len(b)
    if la == 0 then return lb end
    if lb == 0 then return la end
    local prev = {}
    local cur = {}
    for j = 0, lb do prev[j] = j end
    for i = 1, la do
        cur[0] = i
        local ca = string.byte(a, i)
        for j = 1, lb do
            local cost = 1
            if ca == string.byte(b, j) then cost = 0 end
            local v = prev[j] + 1
            local w = cur[j - 1] + 1
            local x = prev[j - 1] + cost
            if w < v then v = w end
            if x < v then v = x end
            cur[j] = v
        end
        prev, cur = cur, prev
    end
    return prev[lb]
end

-- Aehnlichster Raid-/Gruppenname zu einem Import-Namen (nur ein Vorschlag,
-- wird nie automatisch uebernommen). Raider, die schon eigene Reservierungen
-- haben, werden nicht vorgeschlagen. Rueckgabe: Name oder nil.
function BananaLoot:SuggestRosterName(importName)
    local ni = self:NormalizeName(importName)
    local li = string.len(ni)
    if li == 0 then return nil end
    local roster = self:GetRosterNames()
    local best = nil
    local bestDist = 999
    local maxDist = 1
    if li > 8 then maxDist = 3 elseif li > 4 then maxDist = 2 end
    for i = 1, table.getn(roster) do
        local r = roster[i]
        local items = self.playerReservedItems[r]
        if r ~= importName and not (items and table.getn(items) > 0) then
            local nr = self:NormalizeName(r)
            local d = self:Levenshtein(ni, nr)
            if d > 1 and string.len(ni) >= 3 and string.len(nr) >= 3
                and (string.find(nr, ni, 1, true) or string.find(ni, nr, 1, true)) then
                d = 1
            end
            if d <= maxDist and d < bestDist then
                best = r
                bestDist = d
            end
        end
    end
    return best
end

-- ============================================================
-- Raid-Sitzung: Start/Stop, Teilnehmer, Dauer, SR+ als Teilnahme-Belohnung.
-- Gespeichert in BananaLoot_DB.raidSession (laeuft ueber /reload weiter).
-- Beim Beenden bekommt jeder Teilnehmer fuer jede noch bestehende (nicht
-- erwuerfelte) SR +1 SR+, siehe EndRaid.
-- ============================================================
function BananaLoot:GetRaidSession()
    EnsureDB()
    return BananaLoot_DB.raidSession
end

function BananaLoot:IsRaidRunning()
    local session = self:GetRaidSession()
    return session ~= nil and session.running == true
end

function BananaLoot:GetRaidElapsed()
    local session = self:GetRaidSession()
    if not session then return 0 end
    local elapsed = time() - session.startTime
    if elapsed < 0 then elapsed = 0 end
    return elapsed
end

function BananaLoot:CountRaidAttendees()
    local session = self:GetRaidSession()
    local count = 0
    if session then
        for _ in pairs(session.attendees) do count = count + 1 end
    end
    return count
end

function BananaLoot:FormatDuration(seconds)
    seconds = math.floor(seconds or 0)
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds - h * 3600) / 60)
    local sec = seconds - h * 3600 - m * 60
    return string.format("%02d:%02d:%02d", h, m, sec)
end

-- Nimmt alle aktuell anwesenden Spieler in die Teilnehmerliste auf.
function BananaLoot:ScanRaidAttendees()
    local session = self:GetRaidSession()
    if not session or not session.running then return 0 end
    local added = 0
    local names = self:GetRosterNames()
    for i = 1, table.getn(names) do
        if not session.attendees[names[i]] then
            session.attendees[names[i]] = true
            added = added + 1
        end
    end
    return added
end

function BananaLoot:StartRaid(raidKey, raidName, preparedId)
    if self:IsRaidRunning() then return false end
    EnsureDB()
    -- raidKey: im Raid-Setup gewaehlter Raid (MC, BWL, ...), sonst nil; raidName/
    -- preparedId: vorbereiteter Raid, der gestartet wurde (siehe BananaLootRaidSetup.lua)
    BananaLoot_DB.raidSession = { running = true, startTime = time(), attendees = {}, rr = {}, raidKey = raidKey, raidName = raidName, preparedId = preparedId }
    self:ScanRaidAttendees()
    self.raidNextScan = GetTime() + 3
    return true, self:CountRaidAttendees()
end

-- Wird regelmaessig aus dem OnUpdate aufgerufen: nimmt neu eingeladene
-- Spieler waehrend des laufenden Raids in die Teilnehmerliste auf.
function BananaLoot:TickRaid()
    if not self:IsRaidRunning() then return end
    local now = GetTime()
    if now < (self.raidNextScan or 0) then return end
    self.raidNextScan = now + 3
    self:ScanRaidAttendees()
end

-- Beendet den Raid. raise = true: jede noch bestehende SR jedes Teilnehmers
-- bekommt +1 SR+. Rueckgabe: ok, Anzahl erhoehter SR, Dauer in Sekunden,
-- Teilnehmerzahl.
function BananaLoot:EndRaid(raise)
    local session = self:GetRaidSession()
    if not session or not session.running then return false end
    local duration = self:GetRaidElapsed()
    local count = self:CountRaidAttendees()
    local raised = 0
    local names = {}
    for name, _ in pairs(session.attendees) do
        table.insert(names, name)
        if raise then
            local items = self.playerReservedItems[name]
            if items then
                for i = 1, table.getn(items) do
                    local id = items[i]
                    local res = self.reservations[id]
                    if res and res.players[name] then
                        self:IncrementStack(name, id)
                        raised = raised + 1
                    end
                end
            end
        end
    end
    table.sort(names)
    EnsureDB()
    local rrSnapshot = {}
    if session.rr then
        for rrName, rrCount in pairs(session.rr) do rrSnapshot[rrName] = rrCount end
    end
    if not BananaLoot_DB.raidHistory then BananaLoot_DB.raidHistory = {} end
    -- Name des Raids (fuer die Auswertung im Gildenmanager BananaGuild); aeltere Eintraege haben ihn nicht
    local histName = session.raidName
    if (not histName or histName == "") and session.raidKey and self.GetSetupRaidName then
        histName = self:GetSetupRaidName(session.raidKey)
    end
    table.insert(BananaLoot_DB.raidHistory, {
        raidKey = session.raidKey,
        raidName = histName,
        rr = rrSnapshot,
        startTime = session.startTime,
        endTime = time(),
        duration = duration,
        attendees = names,
        srPlusRaised = raise and true or false,
        raisedCount = raised,
    })
    while table.getn(BananaLoot_DB.raidHistory) > 50 do
        table.remove(BananaLoot_DB.raidHistory, 1)
    end
    BananaLoot_DB.raidSession = nil
    self:SaveSession()
    return true, raised, duration, count
end

-- ============================================================
-- Round Robin (nur Main-Spec ohne SR, nur bei laufendem Raid)
-- RR-Stufe = Anzahl der in diesem Raid ueber MS-Rolls gewonnenen Items.
-- Bei MS-Rolls hat niedrigere RR immer Vorrang (siehe EvaluatePool). Der
-- Raid ist die "Runde": mit Raid beenden/starten ist alles zurueckgesetzt.
-- ============================================================
function BananaLoot:GetRoundRobinEnabled()
    EnsureDB()
    if BananaLoot_DB.settings.roundRobinMS == nil then return false end
    return BananaLoot_DB.settings.roundRobinMS
end

function BananaLoot:SetRoundRobinEnabled(value)
    EnsureDB()
    BananaLoot_DB.settings.roundRobinMS = value and true or false
end

function BananaLoot:IsRoundRobinActive()
    return self:GetRoundRobinEnabled() and self:IsRaidRunning()
end

function BananaLoot:GetRRCount(name)
    local session = self:GetRaidSession()
    if not session or not session.rr then return 0 end
    return session.rr[name] or 0
end

function BananaLoot:AddRRWin(name)
    local session = self:GetRaidSession()
    if not session then return 0 end
    if not session.rr then session.rr = {} end
    session.rr[name] = (session.rr[name] or 0) + 1
    return session.rr[name]
end

function BananaLoot:ResetRoundRobin()
    local session = self:GetRaidSession()
    if not session or not session.running then return false end
    session.rr = {}
    return true
end

function BananaLoot:PrintRoundRobin()
    local stateKey = "RR_STATE_ON"
    if not self:GetRoundRobinEnabled() then
        stateKey = "RR_STATE_OFF_OPTION"
    elseif not self:IsRaidRunning() then
        stateKey = "RR_STATE_NO_RAID"
    end
    DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("RR_STATUS_HEADER"), self:L(stateKey)))
    local session = self:GetRaidSession()
    local names = {}
    if session and session.rr then
        for name, count in pairs(session.rr) do
            if count > 0 then table.insert(names, name) end
        end
    end
    if table.getn(names) == 0 then
        DEFAULT_CHAT_FRAME:AddMessage(self:L("RR_STATUS_EMPTY"))
        return
    end
    local rr = session.rr
    table.sort(names, function(a, b)
        if rr[a] ~= rr[b] then return rr[a] > rr[b] end
        return a < b
    end)
    for i = 1, table.getn(names) do
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("RR_STATUS_LINE"), names[i], rr[names[i]]))
    end
end

-- Baut den Item-Link fuer einen raidres.top-Eintrag: Name von raidres.top,
-- sonst statische Item-DB (BananaLootItemDB.lua), sonst ein bereits im Client
-- bekannter Link, sonst roher Platzhalter-Link "item:ID:...".
function BananaLoot:BuildImportItemLink(id, providedName)
    if providedName then
        return self:BuildItemLink(id, providedName)
    end
    local staticInfo = self:GetStaticItemInfo(id)
    if staticInfo and staticInfo.name then
        if staticInfo.quality and not self.itemQualityHints[id] then
            self.itemQualityHints[id] = staticInfo.quality
        end
        return self:BuildItemLink(id, staticInfo.name)
    end
    local _, cachedLink = GetItemInfo("item:" .. id .. ":0:0:0:0:0:0:0")
    if cachedLink then return cachedLink end
    return "item:" .. id .. ":0:0:0:0:0:0:0"
end

-- Item-Darstellung fuer Whispers. Rohe Platzhalter-Links ("item:ID:...")
-- sind in Chatnachrichten ungueltig, daher dann Name aus der statischen DB
-- bzw. "Item #ID". plain = true erzwingt "[Name]" statt Link (kuerzer, fuer
-- das 255-Zeichen-Limit).
function BananaLoot:WhisperItemText(id, link, plain)
    local hasLink = link and string.find(link, "|Hitem:")
    if hasLink and not plain then return link end
    local name = nil
    if hasLink then
        name = GetItemNameFromLink(link)
    else
        local staticInfo = self:GetStaticItemInfo(id)
        if staticInfo then name = staticInfo.name end
    end
    if not name then return "Item #" .. id end
    return "[" .. name .. "]"
end

-- Whisper-Warteschleife: gestaffelt (1 pro Sekunde), damit ein Import mit
-- vielen betroffenen Spielern keine Chat-Sperre/Spam-Schutz ausloest.
BananaLoot.whisperQueue = {}
BananaLoot.whisperNextTime = 0

function BananaLoot:QueueWhisper(target, msg)
    table.insert(self.whisperQueue, { target = target, msg = msg })
end

function BananaLoot:TickWhisperQueue()
    if table.getn(self.whisperQueue) == 0 then return end
    local now = GetTime()
    if now < self.whisperNextTime then return end
    local item = table.remove(self.whisperQueue, 1)
    SendWhisperReply(item.target, item.msg)
    self.whisperNextTime = now + 1
end

-- CSV-Export von raidres.top: Kopfzeile "ID,Item,Boss,Attendee,Class,Specialization,Comment,Date (GMT)",
-- je Zeile eine Reservierung (Attendee reserviert Item ID). Felder koennen in "..." stehen.
-- Rueckgabe: Liste { name=, itemId=, itemName= } oder nil, wenn der Text kein solches CSV ist.
function BananaLoot:ParseRaidResCSV(text)
    if not text then return nil end
    text = string.gsub(text, "^\239\187\191", "")
    text = string.gsub(text, "\r", "")
    local rows, row, field = {}, {}, ""
    local inQuotes = false
    local i, n = 1, string.len(text)
    while i <= n do
        local c = string.sub(text, i, i)
        if inQuotes then
            if c == '"' then
                if string.sub(text, i + 1, i + 1) == '"' then
                    field = field .. '"'
                    i = i + 1
                else
                    inQuotes = false
                end
            else
                field = field .. c
            end
        elseif c == '"' then
            inQuotes = true
        elseif c == "," then
            table.insert(row, field)
            field = ""
        elseif c == "\n" then
            table.insert(row, field)
            field = ""
            if table.getn(row) > 1 or row[1] ~= "" then table.insert(rows, row) end
            row = {}
        else
            field = field .. c
        end
        i = i + 1
    end
    if field ~= "" or table.getn(row) > 0 then
        table.insert(row, field)
        table.insert(rows, row)
    end
    if table.getn(rows) < 1 then return nil end

    local header = rows[1]
    local colId, colItem, colName
    for c = 1, table.getn(header) do
        local h = string.lower(Trim(header[c]) or "")
        if h == "id" then colId = c
        elseif h == "item" then colItem = c
        elseif h == "attendee" then colName = c end
    end
    if not colId or not colName then return nil end

    local list = {}
    for r = 2, table.getn(rows) do
        local rw = rows[r]
        local id = tonumber(Trim(rw[colId] or ""))
        local who = Trim(rw[colName] or "")
        if id and who and who ~= "" then
            table.insert(list, { name = who, itemId = id, itemName = colItem and Trim(rw[colItem] or "") or nil })
        end
    end
    return list
end

function BananaLoot:ImportRaidResData(rawText)
    if not rawText or Trim(rawText) == "" then
        return false, "empty"
    end

    local data
    local csvList = self:ParseRaidResCSV(rawText)
    if csvList then
        -- CSV-Export (ID,Item,Boss,Attendee,...)
        data = { softReserves = csvList }
    else
        -- Zeilenumbrüche/Leerzeichen entfernen, die beim Copy&Paste aus dem
        -- Browser leicht mit reinrutschen und die Base64-Dekodierung stören.
        local cleaned = string.gsub(rawText, "%s+", "")

        local decoded = Base64Decode(cleaned)
        if not decoded or decoded == "" then
            return false, "base64_failed"
        end

        data = JSONDecode(decoded)
        if type(data) ~= "table" then
            return false, "json_failed"
        end
    end

    local softList = FindFirstTable(data, { "softReserves", "softreserves", "softRes", "reserves", "items", "SoftReserves" })
    if not softList and data[1] ~= nil then
        -- Kein Wrapper-Feld gefunden, aber die Wurzel selbst sieht wie ein Array aus.
        softList = data
    end
    local hardList = FindFirstTable(data, { "hardReserves", "hardreserves", "hardRes", "HardReserves" })

    if not softList and not hardList then
        return false, "no_entries_found", { rawJson = decoded or rawText }
    end

    local maxCount = self:GetMaxSRCount()
    local importCountPerPlayer = {}
    local itemCount = 0
    local hrCount = 0
    local importedHR = nil   -- IDs der importierten Hard-Reserve-Items
    local droppedCount = 0
    local unmatchedNames = {}
    local unmatchedSeen = {}
    local hrSkipped = {}

    -- Hard Reserves zuerst verarbeiten, damit die nachfolgende Soft-Reserve-
    -- Zuordnung bereits weiß, welche Items lokal (oder aus diesem Import)
    -- als Hard Reserve gelten.
    if hardList then
        for i = 1, table.getn(hardList) do
            local entry = hardList[i]
            if type(entry) == "table" then
                local id = tonumber(FindFirstValue(entry, { "itemId", "itemID", "id" }))
                if id then
                    -- Qualität ZUERST auswerten (wird für BuildItemLink als
                    -- Farbe gebraucht, falls wir gleich einen Namen finden).
                    -- raidres.top liefert (Stand aktueller Beobachtung) keinen
                    -- Namen, aber die Qualitätsstufe.
                    local quality = tonumber(FindFirstValue(entry, { "quality" }))
                    if quality then self.itemQualityHints[id] = quality end

                    local hrItemName = FindFirstValue(entry, { "itemName", "name", "item_name" })
                    if not (type(hrItemName) == "string" and hrItemName ~= "") then
                        -- Kein Name von raidres.top -- statische Item-DB als
                        -- Fallback probieren (siehe BananaLootItemDB.lua),
                        -- damit der echte Name sofort angezeigt wird statt
                        -- erst beim tatsächlichen Loot.
                        local staticInfo = self:GetStaticItemInfo(id)
                        if staticInfo and staticInfo.name then
                            hrItemName = staticInfo.name
                            if staticInfo.quality and not quality then
                                self.itemQualityHints[id] = staticInfo.quality
                            end
                        end
                    end

                    local link
                    if type(hrItemName) == "string" and hrItemName ~= "" then
                        link = self:BuildItemLink(id, hrItemName)
                    else
                        link = "item:" .. id .. ":0:0:0:0:0:0:0"
                    end
                    self:AddHardReserve(link)
                    hrCount = hrCount + 1
                    importedHR = importedHR or {}
                    table.insert(importedHR, id)
                end
            end
        end
    end

    local whisperCount = 0
    local whisperSkipped = {}

    if softList then
        -- Phase 1: Import einlesen. Pro Spieler entsteht eine geordnete Liste
        -- der Items, die er laut raidres.top reserviert haben soll (ohne
        -- Hard-Reserve-Items, ohne Doppelte, begrenzt durch das SR-Limit).
        local playerOrder = {}
        local playerNew = {}    -- [name] = { { id, plus, link }, ... }
        local playerSeen = {}   -- [name] = { [itemID] = true }

        for i = 1, table.getn(softList) do
            local entry = softList[i]
            if type(entry) == "table" then
                local pname = FindFirstValue(entry, { "name", "player", "playerName", "character" })
                pname = self:ResolveAlias(pname)
                local plusOnes = tonumber(FindFirstValue(entry, { "plusOnes", "plusOne", "srPlus", "sr_plus" })) or 0

                -- Ein Eintrag kann entweder ein Array von Item-IDs mitbringen
                -- (mehrere SR desselben Spielers in einem Datensatz) oder
                -- selbst genau ein Item repräsentieren. Liefert raidres.top
                -- einen Namen je Item mit, wird der übernommen.
                local itemIds = {}
                local itemNames = {} -- [itemID] = Name (falls von raidres.top mitgeliefert)
                local itemsField = FindFirstValue(entry, { "Items", "items" })
                if type(itemsField) == "table" then
                    for k = 1, table.getn(itemsField) do
                        local v = itemsField[k]
                        local id = tonumber(type(v) == "table" and FindFirstValue(v, { "itemId", "itemID", "id" }) or v)
                        if id then
                            table.insert(itemIds, id)
                            if type(v) == "table" then
                                local itemName = FindFirstValue(v, { "itemName", "name", "item_name" })
                                if type(itemName) == "string" and itemName ~= "" then
                                    itemNames[id] = itemName
                                end
                                -- Qualitätsstufe für die Rarity-Farbe der
                                -- "Item #ID"-Anzeige.
                                local quality = tonumber(FindFirstValue(v, { "quality" }))
                                if quality then self.itemQualityHints[id] = quality end
                            end
                        end
                    end
                else
                    local singleId = tonumber(FindFirstValue(entry, { "itemId", "itemID", "id" }))
                    if singleId then table.insert(itemIds, singleId) end
                end

                if pname and pname ~= "" and table.getn(itemIds) > 0 then
                    if not playerNew[pname] then
                        playerNew[pname] = {}
                        playerSeen[pname] = {}
                        table.insert(playerOrder, pname)
                    end
                    if not unmatchedSeen[pname] and not self:IsPlayerInRoster(pname) then
                        unmatchedSeen[pname] = true
                        table.insert(unmatchedNames, pname)
                    end

                    for k = 1, table.getn(itemIds) do
                        local id = itemIds[k]
                        if playerSeen[pname][id] then
                            -- Doppelter Eintrag desselben Items: ignorieren
                        elseif self:IsHardReserve(id) then
                            table.insert(hrSkipped, pname .. " (Item " .. id .. ")")
                        elseif table.getn(playerNew[pname]) >= maxCount then
                            droppedCount = droppedCount + 1
                        else
                            playerSeen[pname][id] = true
                            table.insert(playerNew[pname], {
                                id = id,
                                plus = plusOnes,
                                link = self:BuildImportItemLink(id, itemNames[id]),
                            })
                        end
                    end
                end
            end
        end

        -- Phase 2: je Spieler Alt (lokal) gegen Neu (raidres.top) abgleichen.
        --  - Item in beiden: bleibt unangetastet, SR+ bleibt (siehe Option
        --    GetRaidResSRPlusOverride).
        --  - Altes Item nicht im Import: SR entfernt, dessen SR+ gelöscht.
        --  - Neues Item nicht lokal vorhanden: neu reserviert, SR+ nur wenn
        --    raidres.top eins liefert.
        -- Spieler ohne verwertbares Item im Import (z.B. alles Hard Reserve)
        -- bleiben unverändert, damit sie nicht ersatzlos ohne SR dastehen.
        -- Spieler, die nicht im Import vorkommen, werden nie angefasst.
        local override = self:GetRaidResSRPlusOverride()

        for pi = 1, table.getn(playerOrder) do
            local pname = playerOrder[pi]
            local newList = playerNew[pname]

            if table.getn(newList) > 0 then
                local oldList = {}
                local oldSet = {}
                local current = self.playerReservedItems[pname]
                if current then
                    for k = 1, table.getn(current) do
                        table.insert(oldList, current[k])
                        oldSet[current[k]] = true
                    end
                end
                local newSet = {}
                for k = 1, table.getn(newList) do
                    newSet[newList[k].id] = true
                end

                -- Entfernte Items (lokal vorhanden, nicht im Import)
                local removed = {} -- { id, link }
                for k = 1, table.getn(oldList) do
                    local oldId = oldList[k]
                    if not newSet[oldId] then
                        local oldRes = self.reservations[oldId]
                        local oldLink = (oldRes and oldRes.link) or ("item:" .. oldId .. ":0:0:0:0:0:0:0")
                        self:RecordOverwrittenReservation(pname, oldId)
                        if oldRes and oldRes.players[pname] then
                            oldRes.players[pname] = nil
                            RemovePlayerFromOrder(oldRes.order, pname)
                            if table.getn(oldRes.order) == 0 and not self.knownLootItems[oldId] then
                                self.reservations[oldId] = nil
                            end
                        end
                        self:ResetStack(pname, oldId)
                        self:RemoveItemFromPlayerList(pname, oldId)
                        table.insert(removed, { id = oldId, link = oldLink })
                    end
                end

                -- Neue und beibehaltene Items
                local added = {} -- { id, link }
                for k = 1, table.getn(newList) do
                    local ne = newList[k]
                    local id = ne.id
                    if oldSet[id] then
                        -- Bereits auf SR: unangetastet. Nur wenn die Option
                        -- aktiv ist, ueberschreibt ein raidres.top-SR+ > 0.
                        if override and ne.plus > 0 then
                            self:SetStack(pname, id, ne.plus)
                        end
                    else
                        if not self.reservations[id] then
                            self.reservations[id] = { link = ne.link, name = GetItemNameFromLink(ne.link), players = {}, order = {} }
                        end
                        local res = self.reservations[id]
                        if not res.players[pname] then
                            res.players[pname] = true
                            table.insert(res.order, pname)
                        end
                        self.playerReservedItems[pname] = self.playerReservedItems[pname] or {}
                        table.insert(self.playerReservedItems[pname], id)
                        if ne.plus > 0 then
                            self:SetStack(pname, id, ne.plus)
                        end
                        table.insert(added, { id = id, link = res.link })
                    end
                    itemCount = itemCount + 1
                end

                -- Whispers: entfernte Items mit neuen Items paaren
                -- ("ueberschrieben durch"), uebrige entfernte Items melden
                -- "aus SR entfernt". Rein neue Reservierungen ohne
                -- Vorgaenger loesen keinen Whisper aus.
                if table.getn(removed) > 0 then
                    if self:IsPlayerInRoster(pname) then
                        for k = 1, table.getn(removed) do
                            local rem = removed[k]
                            local add = added[k]
                            local msg
                            if add then
                                local stack = self:GetStack(pname, add.id)
                                msg = string.format(self:L("WHISPER_RAIDRES_REPLACED"),
                                    self:WhisperItemText(rem.id, rem.link, false),
                                    self:WhisperItemText(add.id, add.link, false), stack)
                                if string.len(msg) > 255 then
                                    msg = string.format(self:L("WHISPER_RAIDRES_REPLACED"),
                                        self:WhisperItemText(rem.id, rem.link, true),
                                        self:WhisperItemText(add.id, add.link, true), stack)
                                end
                            else
                                msg = string.format(self:L("WHISPER_RAIDRES_REMOVED"),
                                    self:WhisperItemText(rem.id, rem.link, false))
                                if string.len(msg) > 255 then
                                    msg = string.format(self:L("WHISPER_RAIDRES_REMOVED"),
                                        self:WhisperItemText(rem.id, rem.link, true))
                                end
                            end
                            self:QueueWhisper(pname, msg)
                            whisperCount = whisperCount + 1
                        end
                    else
                        table.insert(whisperSkipped, pname)
                    end
                end
            end
        end
    end

    self:SaveSession()

    -- Importierte HR-Items auch in die Auswahl des Raid-Setups bzw. des gewaehlten vorbereiteten Raids
    -- uebernehmen (sonst entfernt "Raid starten" sie wieder und der Schritt "Hard Reserve" zeigt sie nicht).
    if importedHR and self.OnImportedHardReserves then self:OnImportedHardReserves(importedHR) end

    return true, nil, {
        itemCount = itemCount,
        hrCount = hrCount,
        droppedCount = droppedCount,
        unmatchedNames = unmatchedNames,
        hrSkipped = hrSkipped,
        whisperCount = whisperCount,
        whisperSkipped = whisperSkipped,
    }
end

function BananaLoot:ExportSRList()
    local records = {}
    -- Zeitstempel als erster Datensatz, damit die Vertretung beim Import
    -- erkennen kann, wie alt die exportierte Liste ist.
    table.insert(records, "T^" .. tostring(time()))
    for id, res in pairs(self.reservations) do
        if self:CountRealReservers(res) > 0 then
            local playerParts = {}
            for i = 1, table.getn(res.order) do
                local name = res.order[i]
                if not (res.temp and res.temp[name]) then
                    local stack = self:GetStack(name, id)
                    table.insert(playerParts, name .. ":" .. stack)
                end
            end
            table.insert(records, id .. "^" .. res.link .. "^" .. table.concat(playerParts, "`"))
        end
    end
    EnsureDB()
    for id, hr in pairs(BananaLoot_DB.hardReserves) do
        table.insert(records, "H^" .. id .. "^" .. hr.link)
    end
    for id, rr in pairs(BananaLoot_DB.raidRolls) do
        table.insert(records, "R^" .. id .. "^" .. rr.link)
    end

    return "MSRv2~" .. table.concat(records, "~")
end

-- Importiert eine Export-Zeichenkette. Bestehende Reservierungen für die
-- enthaltenen Items werden ersetzt, alles andere bleibt unangetastet.
-- Die SR+ Werte der gelisteten Spieler/Items werden mit übernommen,
-- damit die Vertretung sofort korrekt rechnet.
-- Rückgabe: ok, err, itemCount, hrCount, ageMinutes
-- ageMinutes ist nil, wenn der Export keinen Zeitstempel enthält (z.B.
-- sehr alter Export), sonst die Anzahl Minuten seit dem Export.
function BananaLoot:ImportSRList(str)
    if not str or string.sub(str, 1, 6) ~= "MSRv2~" then
        return false, "invalid_format", 0
    end

    local body = string.sub(str, 7)
    if body == "" then return true, nil, 0 end

    local records = Split(body, "~")
    local itemCount = 0
    local hrCount = 0
    local droppedCount = 0
    local exportTime = nil
    -- Zählt pro Spieler, wie viele Items in DIESEM Import bereits vergeben
    -- wurden, um das aktuelle SR-Limit durchzusetzen. Beim ersten Auftreten
    -- eines Spielers werden zudem alle seine bisherigen lokalen
    -- Reservierungen verdrängt (siehe EvictAllPlayerReservations) -- der
    -- Import gilt als autoritativ für jeden darin genannten Spieler.
    local importCountPerPlayer = {}
    local maxCount = self:GetMaxSRCount()

    for i = 1, table.getn(records) do
        local rec = records[i]
        if rec ~= "" then
            local fields = Split(rec, "^")
            if fields[1] == "T" then
                exportTime = tonumber(fields[2])
            elseif fields[1] == "R" then
                if table.getn(fields) >= 3 then
                    local rrId = tonumber(fields[2])
                    if rrId then
                        EnsureDB()
                        BananaLoot_DB.raidRolls[rrId] = { link = fields[3] }
                    end
                end
            elseif fields[1] == "H" then
                if table.getn(fields) >= 3 then
                    local hrId = tonumber(fields[2])
                    local hrLink = fields[3]
                    if hrId then
                        EnsureDB()
                        BananaLoot_DB.hardReserves[hrId] = { link = hrLink }
                        hrCount = hrCount + 1
                    end
                end
            elseif table.getn(fields) >= 3 then
                local id = tonumber(fields[1])
                local link = fields[2]
                local playersStr = fields[3]
                if id then
                    self.reservations[id] = { link = link, name = GetItemNameFromLink(link), players = {}, order = {} }
                    local res = self.reservations[id]
                    itemCount = itemCount + 1

                    local playerParts = Split(playersStr, "`")
                    for p = 1, table.getn(playerParts) do
                        local pf = Split(playerParts[p], ":")
                        local pname = pf[1]
                        local pstack = tonumber(pf[2]) or 0
                        if pname and pname ~= "" then
                            if not importCountPerPlayer[pname] then
                                importCountPerPlayer[pname] = 0
                                self:EvictAllPlayerReservations(pname)
                            end

                            if importCountPerPlayer[pname] >= maxCount then
                                droppedCount = droppedCount + 1
                            else
                                importCountPerPlayer[pname] = importCountPerPlayer[pname] + 1
                                res.players[pname] = true
                                table.insert(res.order, pname)
                                self.playerReservedItems[pname] = self.playerReservedItems[pname] or {}
                                table.insert(self.playerReservedItems[pname], id)
                                EnsureDB()
                                BananaLoot_DB.players[pname] = BananaLoot_DB.players[pname] or {}
                                BananaLoot_DB.players[pname][id] = pstack
                            end
                        end
                    end
                end
            end
        end
    end

    self:SaveSession()

    local ageMinutes = nil
    if exportTime then
        local ageSeconds = time() - exportTime
        if ageSeconds > 0 then
            ageMinutes = math.floor(ageSeconds / 60)
        end
    end

    return true, nil, itemCount, hrCount, ageMinutes, droppedCount
end

-- ============================================================
-- 9b) LOOT-LOG + CSV-EXPORT (Google Sheets: Tab-getrennter Text,
--     einfach mit Strg+V in eine leere Zelle einfügen)
-- ============================================================
function BananaLoot:LogAward(link, winnerName, poolLabel)
    EnsureDB()
    if not BananaLoot_DB.log then BananaLoot_DB.log = {} end
    table.insert(BananaLoot_DB.log, {
        time = date("%d.%m.%Y %H:%M"),
        ts = time(),
        item = GetItemNameFromLink(link) or link,
        winner = winnerName,
        pool = poolLabel or "SR",
    })
    -- loot is awarded but no raid was started: warn (popup + chat), see BananaLootRaid.lua
    if self.WarnNoRaid then self:WarnNoRaid() end
end

function BananaLoot:ClearLog()
    EnsureDB()
    BananaLoot_DB.log = {}
end

-- Tab-getrennte Tabelle: Datum | Item | Spieler | Kategorie
function BananaLoot:ExportLogCSV()
    EnsureDB()
    local lines = { "Datum\tItem\tSpieler\tKategorie\tWeitergegeben an" }
    local log = BananaLoot_DB.log or {}
    for i = 1, table.getn(log) do
        local e = log[i]
        table.insert(lines, e.time .. "\t" .. e.item .. "\t" .. e.winner .. "\t" .. e.pool .. "\t" .. (e.tradedTo or ""))
    end
    return table.concat(lines, "\n")
end

-- Tab-getrennte Tabelle der AKTUELL offenen Reservierungen: Item | Spieler | SR+ Bonus
function BananaLoot:ExportReservationsCSV()
    local lines = { "Item\tSpieler\tSR+ Bonus" }
    local ids = {}
    for id, _ in pairs(self.reservations) do table.insert(ids, id) end
    table.sort(ids)
    for i = 1, table.getn(ids) do
        local id = ids[i]
        local res = self.reservations[id]
        local itemName = GetItemNameFromLink(res.link) or res.link
        for p = 1, table.getn(res.order) do
            local name = res.order[p]
            if not (res.temp and res.temp[name]) then
                local stack = self:GetStack(name, id)
                table.insert(lines, itemName .. "\t" .. name .. "\t" .. (stack * self:GetBonusPerStack()))
            end
        end
    end
    return table.concat(lines, "\n")
end

-- ============================================================
-- 9c) AUTOMATISCHES MASTER LOOT BEIM BOSS-ANVISIEREN
-- Bekannte Raid-Boss-Namen kommen aus BananaLootBossData.lua (gemeinsame
-- Quelle mit den Raidlead-Ansagen, siehe BananaLoot:FindBossByUnit). Beim
-- Anvisieren eines dieser Namen wird automatisch auf Masterloot gewechselt
-- (Option, Standard: an), sofern aktuell NICHT schon Masterloot aktiv ist.
-- Kein automatisches Zurückschalten -- das bleibt manuell.
-- ============================================================

-- Prüft beim Anvisieren, ob das Ziel ein bekannter Raid-Boss ist, und
-- wechselt ggf. automatisch auf Masterloot.
local function TryAutoMasterLoot()
    if not BananaLoot:GetAutoMasterLootEnabled() then return end
    local name = BLUnitName("target")
    if not name then return end
    local raid, boss = BananaLoot:FindBossByUnit(name)
    if not boss then return end

    local ok, method = pcall(BLGetLootMethod)
    if ok and method == "master" then return end -- schon ML, nichts zu tun

    pcall(function() BLSetLootMethod("master", UnitName("player")) end)
end

-- ============================================================
-- 9c-2) RAIDLEAD-ANSAGEN
-- Beim ersten Anvisieren eines Bosses geht dessen Nachricht 1 in den
-- Raid-/Gruppenchat, beim Raidstart eine Willkommensnachricht (+Trash-Info),
-- beim Raidende optional eine Abschlussnachricht. Texte sind pro Raid/Boss im
-- Raidlead-Fenster editierbar (Standardtexte: BananaLootBossData.lua).
-- Mehrfach-Posten wird vermieden durch: festen Absender (Raidleiter oder ein
-- eingetragener Name), "schon gepostet"-Merker pro Boss, Addon-Nachricht RL an
-- andere BananaLoot-Clients und eine kurze Prioritaets-Verzoegerung.
-- ============================================================
function BananaLoot:RLEnsure()
    EnsureDB()
    local rl = BananaLoot_DB.raidlead
    if not rl then
        rl = {}
        BananaLoot_DB.raidlead = rl
    end
    if not rl.texts then rl.texts = {} end
    if not rl.posted then rl.posted = {} end
    if rl.enabled == nil then rl.enabled = false end
    if not rl.sender then rl.sender = "" end
    if not rl.msg2delay then rl.msg2delay = 0 end
    return rl
end

-- Hauptschalter fuer das gesamte Raidlead-Feature (Standard: aus).
function BananaLoot:GetRaidleadEnabled()
    return self:RLEnsure().enabled == true
end

function BananaLoot:SetRaidleadEnabled(value)
    self:RLEnsure().enabled = value and true or false
end

-- Optionale Raids (raid.optional, z.B. UBRS) sind nur aktiv, wenn die Option
-- gesetzt ist. Alle anderen Raids sind immer aktiv.
function BananaLoot:GetOptionalRaidEnabled(key)
    EnsureDB()
    local o = BananaLoot_DB.settings.optionalRaids
    return (o and o[key] == true) and true or false
end

function BananaLoot:SetOptionalRaidEnabled(key, value)
    EnsureDB()
    if not BananaLoot_DB.settings.optionalRaids then BananaLoot_DB.settings.optionalRaids = {} end
    BananaLoot_DB.settings.optionalRaids[key] = value and true or false
end

function BananaLoot:IsRaidEnabled(raid)
    if not raid then return false end
    if not raid.optional then return true end
    return self:GetOptionalRaidEnabled(raid.key)
end

function BananaLoot:RLGetRaid(key)
    if not BananaLoot_RaidData then return nil end
    for i = 1, table.getn(BananaLoot_RaidData) do
        if BananaLoot_RaidData[i].key == key then return BananaLoot_RaidData[i] end
    end
    return nil
end

function BananaLoot:RLDetectRaidKey()
    if not BananaLoot_RaidData then return nil end
    local zone = nil
    if GetRealZoneText then zone = GetRealZoneText() end
    if not zone or zone == "" then zone = GetZoneText() end
    if not zone or zone == "" then return nil end
    zone = string.lower(zone)
    for i = 1, table.getn(BananaLoot_RaidData) do
        local raid = BananaLoot_RaidData[i]
        if self:IsRaidEnabled(raid) then
            for z = 1, table.getn(raid.zones) do
                if string.lower(raid.zones[z]) == zone then return raid.key end
            end
        end
    end
    return nil
end

-- Sucht zu einem Einheitennamen (UnitName) den Raid und Boss. Bevorzugt den
-- Raid der aktuellen Zone; "zoneOnly"-Einheiten gelten nur in ihrer Zone.
function BananaLoot:FindBossByUnit(name)
    if not name or not BananaLoot_RaidData then return nil end
    -- Stratholme ausklammern: dort heissen Bosse (z.B. Baron Rivendare)
    -- wie Naxxramas-Bosse. Gilt fuer Auto-Masterloot und Raidlead-Ansagen.
    local zone = nil
    if GetRealZoneText then zone = GetRealZoneText() end
    if not zone or zone == "" then zone = GetZoneText() end
    if zone and string.find(string.lower(zone), "stratholm") then return nil end
    if not self.rlIndex then
        local index = {}
        for i = 1, table.getn(BananaLoot_RaidData) do
            local raid = BananaLoot_RaidData[i]
            for b = 1, table.getn(raid.bosses) do
                local boss = raid.bosses[b]
                for u = 1, table.getn(boss.units) do
                    local unit = boss.units[u]
                    if not index[unit] then index[unit] = {} end
                    table.insert(index[unit], { raid = raid, boss = boss })
                end
            end
        end
        self.rlIndex = index
    end
    local list = self.rlIndex[name]
    if not list then return nil end
    local zoneKey = self:RLDetectRaidKey()
    for i = 1, table.getn(list) do
        if list[i].raid.key == zoneKey then return list[i].raid, list[i].boss end
    end
    for i = 1, table.getn(list) do
        if not list[i].boss.zoneOnly and self:IsRaidEnabled(list[i].raid) then return list[i].raid, list[i].boss end
    end
    return nil
end

-- Texte: Benutzer-Override (auch leer = bewusst geloescht) vor Standardtext.
function BananaLoot:RLGetRaidText(raidKey, field)
    local rl = self:RLEnsure()
    local t = rl.texts[raidKey]
    if t and t[field] ~= nil then return t[field] end
    -- Standardtext aus den Raiddaten (z.B. Trash-Hinweis bei UBRS)
    if field == "welcome" or field == "trash" then
        local raid = self:RLGetRaid(raidKey)
        if raid and type(raid[field]) == "string" then return raid[field] end
    end
    return ""
end

function BananaLoot:RLSetRaidText(raidKey, field, value)
    local rl = self:RLEnsure()
    if not rl.texts[raidKey] then rl.texts[raidKey] = {} end
    rl.texts[raidKey][field] = value
end

function BananaLoot:RLGetBossText(raidKey, boss, field)
    local rl = self:RLEnsure()
    local t = rl.texts[raidKey]
    if t and t.bosses and t.bosses[boss.key] and t.bosses[boss.key][field] ~= nil then
        return t.bosses[boss.key][field]
    end
    return boss[field] or ""
end

function BananaLoot:RLSetBossText(raidKey, bossKey, field, value)
    local rl = self:RLEnsure()
    if not rl.texts[raidKey] then rl.texts[raidKey] = {} end
    if not rl.texts[raidKey].bosses then rl.texts[raidKey].bosses = {} end
    if not rl.texts[raidKey].bosses[bossKey] then rl.texts[raidKey].bosses[bossKey] = {} end
    rl.texts[raidKey].bosses[bossKey][field] = value
end

function BananaLoot:RLIsBossEnabled(raidKey, bossKey)
    local rl = self:RLEnsure()
    local t = rl.texts[raidKey]
    if t and t.bosses and t.bosses[bossKey] and t.bosses[bossKey].enabled == false then return false end
    return true
end

function BananaLoot:RLResetRaid(raidKey)
    local rl = self:RLEnsure()
    rl.texts[raidKey] = nil
end

-- Wer darf senden? Absender-Feld leer: nur der Raid-/Gruppenleiter. Sonst
-- nur der Spieler mit genau diesem Namen (z.B. ein Assistent).
function BananaLoot:RLCanSend()
    local rl = self:RLEnsure()
    local sender = rl.sender or ""
    if sender ~= "" then
        return string.lower(sender) == string.lower(UnitName("player"))
    end
    if GetNumRaidMembers() > 0 then return IsRaidLeader() and true or false end
    if GetNumPartyMembers() > 0 then return IsPartyLeader() and true or false end
    return false
end

function BananaLoot:RLChannel()
    if GetNumRaidMembers() > 0 then return "RAID" end
    if GetNumPartyMembers() > 0 then return "PARTY" end
    return nil
end

function BananaLoot:RLIsPosted(key, window)
    local rl = self:RLEnsure()
    local t = rl.posted[key]
    if not t then return false end
    return (time() - t) < (window or 14400)
end

function BananaLoot:RLMarkPosted(key, broadcast)
    local rl = self:RLEnsure()
    rl.posted[key] = time()
    if broadcast then
        local channel = self:RLChannel()
        if channel then
            pcall(function() BLSendAddon(ROLL_SYNC_PREFIX, "RL~" .. key, channel) end)
        end
    end
end

-- Merker der Boss-Ansagen zuruecksetzen (bei Raidstart/-ende, /bl rl reset).
function BananaLoot:RLClearBossPosted()
    local rl = self:RLEnsure()
    for k, _ in pairs(rl.posted) do
        if string.find(k, ":", 1, true) then rl.posted[k] = nil end
    end
    self.rlPending = {}
end

-- Gestaffelte Sende-Warteschlange (max. 1 Nachricht pro 1,2 s).
BananaLoot.chatQueue = {}
BananaLoot.chatNextTime = 0
BananaLoot.rlPending = {}

function BananaLoot:ScheduleChat(delay, channel, msg, check, onSent)
    if string.len(msg) > 255 then msg = string.sub(msg, 1, 255) end
    table.insert(self.chatQueue, { due = GetTime() + delay, channel = channel, msg = msg, check = check, onSent = onSent })
end

function BananaLoot:TickChatQueue()
    local q = self.chatQueue
    if table.getn(q) == 0 then return end
    local now = GetTime()
    if now < self.chatNextTime then return end
    for i = 1, table.getn(q) do
        local e = q[i]
        if now >= e.due then
            table.remove(q, i)
            if not e.check or e.check() then
                pcall(function() BLSendChat(e.msg, e.channel) end)
                self.chatNextTime = now + 1.2
                if e.onSent then e.onSent() end
            end
            return
        end
    end
end

-- Prioritaet: Raidleiter ohne Absender-Eintrag zuerst, ein eingetragener
-- Absender etwas spaeter -- so gewinnt bei Doppelkonfiguration nur einer.
function BananaLoot:RLDelay()
    local rl = self:RLEnsure()
    if (rl.sender or "") == "" then return 0.3 end
    return 1.5
end

-- Sendet eine Nachrichtenfolge. key (z.B. "WELCOME" oder "AQ40:ouro") wird
-- nach dem ersten Senden als gepostet markiert und per Addon-Nachricht an
-- andere Clients gemeldet; window = Sperrzeit in Sekunden.
function BananaLoot:RLSendLines(key, lines, window, extraAfter)
    local channel = self:RLChannel()
    if not channel then return false end
    if table.getn(lines) == 0 then return false end
    local me = self
    local function notPosted() return not me:RLIsPosted(key, window) end
    self:ScheduleChat(self:RLDelay(), channel, lines[1], notPosted, function()
        me:RLMarkPosted(key, true)
        me.rlPending[key] = nil
        for i = 2, table.getn(lines) do
            me:ScheduleChat(0.1, channel, lines[i])
        end
        if extraAfter then extraAfter() end
    end)
    return true
end

function BananaLoot:RaidleadOnTarget()
    local rl = self:RLEnsure()
    if not rl.enabled then return end
    if not BLUnitFlag("UnitExists", "target") or BLUnitFlag("UnitIsPlayer", "target") or BLUnitFlag("UnitIsDead", "target") then return end
    if not BLUnitFlag("UnitCanAttack", "player", "target") then return end
    local name = BLUnitName("target")
    local raid, boss = self:FindBossByUnit(name)
    if not boss then return end
    if not self:RLIsBossEnabled(raid.key, boss.key) then return end
    local key = raid.key .. ":" .. boss.key
    if self.rlPending[key] or self:RLIsPosted(key) then return end
    if not self:RLCanSend() then return end
    local m1 = self:RLGetBossText(raid.key, boss, "m1")
    if m1 == "" then return end
    -- Boss-Erklaerungen gehen NICHT mehr in den Chat, sondern als Addon-Nachricht an BananaLoot Raider
    -- (kleines Info-Fenster pro Spieler, Rolle des Spielers hervorgehoben).
    self.rlPending[key] = true
    local m2 = self:RLGetBossText(raid.key, boss, "m2")
    local delay2 = rl.msg2delay or 0
    if self:RLAnnounceBoss(raid, boss, "m1") then
        self:RLMarkPosted(key, true)
        self.rlPending[key] = nil
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("RL_ANNOUNCING"), boss.label))
        if m2 ~= "" and delay2 > 0 then
            self.rlTimers = self.rlTimers or {}
            table.insert(self.rlTimers, { due = GetTime() + delay2, raid = raid, boss = boss, field = "m2" })
        end
    else
        self.rlPending[key] = nil
    end
end

-- Sendet eine Addon-Nachricht an Raid/Gruppe (im Testlauf lokal an Raider).
function BananaLoot:RLSendAddon(text)
    if self.testMode then
        if self.TestRouteSync then self:TestRouteSync(text) end
        return true
    end
    local channel = self:RLChannel()
    if not channel then return false end
    pcall(function() BLSendAddon(ROLL_SYNC_PREFIX, text, channel) end)
    return true
end

-- Boss-Info an BananaLoot Raider: vom Standard abweichende (bearbeitete) Texte als BT-Stuecke, danach
-- BA (Feld 1) bzw. BB (Feld 2) als Ausloeser.
--   BT~raid~boss~feld~nr~gesamt~stueck   BA~raid~boss   BB~raid~boss
function BananaLoot:RLAnnounceBoss(raid, boss, field)
    if not self.testMode and not self:RLChannel() then return false end
    local fields = { "m1", "m2" }
    for f = 1, 2 do
        local fld = fields[f]
        local cur = self:RLGetBossText(raid.key, boss, fld)
        if cur ~= (boss[fld] or "") then
            cur = string.gsub(cur, "~", "-")
            local total = math.max(1, math.ceil(string.len(cur) / 150))
            for i = 1, total do
                local piece = string.sub(cur, (i - 1) * 150 + 1, i * 150)
                self:RLSendAddon("BT~" .. raid.key .. "~" .. boss.key .. "~" .. fld .. "~" .. i .. "~" .. total .. "~" .. piece)
            end
        end
    end
    self:RLSendAddon((field == "m2" and "BB~" or "BA~") .. raid.key .. "~" .. boss.key)
    return true
end

function BananaLoot:TickRLTimers()
    local t = self.rlTimers
    if not t or table.getn(t) == 0 then return end
    local now = GetTime()
    for i = table.getn(t), 1, -1 do
        local e = t[i]
        if now >= e.due then
            table.remove(t, i)
            self:RLAnnounceBoss(e.raid, e.boss, e.field)
        end
    end
end

-- Kanal fuer Chat-Posts der Raidlead-Texte: im Testlauf (Nachrichten-Test oder Loot-Testmodus) SAY,
-- sonst Raid, sonst Gruppe (nil ausserhalb einer Gruppe).
function BananaLoot:RLChatChannel()
    if self.rlTestRun or self.testMode then return "SAY" end
    return self:RLChannel()
end

-- Postet einen Text (Knopf "In Chat"). Rueckgabe: true, wenn eingereiht.
function BananaLoot:RLPostChat(text)
    text = text and string.gsub(text, "^%s+", "") or ""
    text = string.gsub(text, "%s+$", "")
    if text == "" then
        DEFAULT_CHAT_FRAME:AddMessage(self:L("RL_CHAT_EMPTY"))
        return false
    end
    if string.len(text) > 255 then
        DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("RL_CHAT_TOO_LONG"), string.len(text)))
        return false
    end
    local channel = self:RLChatChannel()
    if not channel then
        DEFAULT_CHAT_FRAME:AddMessage(self:L("RL_CHAT_NOGROUP"))
        return false
    end
    self:ScheduleChat(0.1, channel, text)
    return true
end

-- Testlauf der Nachrichten eines Raids im SAY-Chat: Willkommen, Trash, je aktiviertem Boss Nachricht 1/2,
-- Abschluss - nacheinander (Chat-Warteschlange, ca. 1,2 s Abstand). Nichts davon zaehlt als "angesagt".
function BananaLoot:RLStartMessageTest(raidKey)
    if self.rlTestRun then return false end
    local raid = self:RLGetRaid(raidKey)
    local name = raid and raid.name or self:L("RL_GENERAL")
    local lines = {}
    local function add(t) if t and t ~= "" then table.insert(lines, t) end end
    add(string.format(self:L("RL_TEST_HEADER"), name))
    local function raidText(field)
        local t = self:RLGetRaidText(raidKey or "GENERAL", field)
        if t == "" then t = self:RLGetRaidText("GENERAL", field) end
        return t
    end
    add(raidText("welcome"))
    add(raidText("trash"))
    if raid then
        for b = 1, table.getn(raid.bosses) do
            local boss = raid.bosses[b]
            if self:RLIsBossEnabled(raid.key, boss.key) then
                local m1 = self:RLGetBossText(raid.key, boss, "m1")
                local m2 = self:RLGetBossText(raid.key, boss, "m2")
                if m1 ~= "" or m2 ~= "" then
                    add("[Test] " .. boss.label)
                    add(m1)
                    add(m2)
                end
            end
        end
    end
    add(raidText("ending"))
    if table.getn(lines) == 0 then return false end
    self.rlTestRun = true
    self.rlTestSeq = (self.rlTestSeq or 0) + 1
    local runId = self.rlTestSeq
    local me = self
    local n = table.getn(lines)
    for i = 1, n do
        local isLast = (i == n)
        self:ScheduleChat(0.1, "SAY", lines[i], function() return me.rlTestRun and me.rlTestSeq == runId end, isLast and function()
            me.rlTestRun = false
            DEFAULT_CHAT_FRAME:AddMessage(me:L("RL_TEST_DONE"))
            if BananaLoot_UI and BananaLoot_UI.RefreshRaidleadTestBtn then BananaLoot_UI:RefreshRaidleadTestBtn() end
        end or nil)
    end
    DEFAULT_CHAT_FRAME:AddMessage(string.format(self:L("RL_TEST_STARTED"), n, name))
    return true
end

function BananaLoot:RLStopMessageTest()
    if not self.rlTestRun then return end
    self.rlTestRun = false
    DEFAULT_CHAT_FRAME:AddMessage(self:L("RL_TEST_STOPPED"))
end

-- Manuell: Nachricht 2 eines Bosses senden (Button im Raidlead-Fenster).
function BananaLoot:RLSendBossMessage(raidKey, boss, field)
    local channel = self:RLChannel()
    if not channel or not self:RLCanSend() then
        DEFAULT_CHAT_FRAME:AddMessage(self:L("RL_CANNOT_SEND"))
        return
    end
    local msg = self:RLGetBossText(raidKey, boss, field)
    if msg == "" then return end
    -- Manuell gesendetes Feld 1 zaehlt als Ansage: Boss gilt als gepostet,
    -- damit das automatische Senden beim Anvisieren nicht doppelt ausloest.
    if field == "m1" then self:RLMarkPosted(raidKey .. ":" .. boss.key, true) end
    local raid = self:RLGetRaid(raidKey)
    if raid then self:RLAnnounceBoss(raid, boss, field) end
end

function BananaLoot:RaidleadOnRaidStart()
    local rl = self:RLEnsure()
    local session = self:GetRaidSession()
    -- Im Raid-Setup gewaehlter Raid hat Vorrang vor der Zonenerkennung.
    local raidKey = (session and session.raidKey) or self:RLDetectRaidKey()
    if session then session.raidKey = raidKey end
    self:RLClearBossPosted()
    if not rl.enabled or not self:RLCanSend() then return end
    local lines = {}
    local welcome = self:RLGetRaidText(raidKey or "GENERAL", "welcome")
    if welcome == "" then welcome = self:RLGetRaidText("GENERAL", "welcome") end
    local trash = self:RLGetRaidText(raidKey or "GENERAL", "trash")
    if trash == "" then trash = self:RLGetRaidText("GENERAL", "trash") end
    if welcome ~= "" then table.insert(lines, welcome) end
    if trash ~= "" then table.insert(lines, trash) end
    if table.getn(lines) > 0 then self:RLSendLines("WELCOME", lines, 120) end
end

function BananaLoot:RaidleadOnRaidEnd(raidKey)
    local rl = self:RLEnsure()
    self:RLClearBossPosted()
    if not rl.enabled or not self:RLCanSend() then return end
    local ending = self:RLGetRaidText(raidKey or "GENERAL", "ending")
    if ending == "" then ending = self:RLGetRaidText("GENERAL", "ending") end
    if ending ~= "" then self:RLSendLines("END", { ending }, 120) end
end

-- ============================================================
-- 9d) ROLL-SYNC EMPFANG: verarbeitet eingehende AddonMessages von
-- anderen BananaLoot-Clients. Roll-Fortschritt (RS/RU/RT/RW/RC) geht
-- ans Popup-Fenster (BananaLoot_UI:HandleRollSync), Vergaben (AW) an
-- die geteilte Loot-Historie (BananaLoot_UI:AddHistoryEntry) -- beide
-- in BananaLootUI.lua bzw. BananaLootExtra.lua definiert. Split() ist
-- an dieser Stelle im Chunk bereits als lokale Funktion definiert
-- (siehe Abschnitt 9, Export/Import) und kann hier mitgenutzt werden.
-- ============================================================
function BananaLoot:HandleRollSyncMessage(text, sender)
    local isSelf = (sender == UnitName("player"))

    local fields = Split(text, "~")
    local msgType = fields[1]

    -- Sync Check (Testmodus): Quittung eines BananaLoot Raider auf den Boss-Abschluss (ZB)
    if msgType == "ZK" then
        if not isSelf and BananaLoot.SyncCheckOnAck then BananaLoot:SyncCheckOnAck(fields, sender) end
        return
    end

    -- AW (Vergabe) und TT (Handels-Weitergabe, siehe Abschnitt 4c) werden
    -- UNABHÄNGIG vom Roll-Sync-Popup-Schalter verarbeitet -- Roll-Sync und
    -- Trade-Tracking sind zwei getrennt aktivierbare Optionen, die sich
    -- nur denselben Addon-Message-Kanal teilen (siehe SendAwardOrTradeMessage).
    --
    -- AW wird zusätzlich unabhängig von "Popup auch beim Senden" behandelt:
    -- die eigene Vergabe landet bereits direkt am Auslösepunkt (siehe
    -- AwardItem) in der geteilten Historie, ganz ohne Netzwerk-Umweg --
    -- der eigene Broadcast wird beim Empfang daher einfach ignoriert,
    -- sonst gäbe es den Eintrag doppelt.
    if msgType == "AW" then
        if not isSelf and BananaLoot_UI and BananaLoot_UI.AddHistoryEntry then
            BananaLoot_UI:AddHistoryEntry(tonumber(fields[2]), fields[3], fields[4])
        end
        -- Für Trade-Tracking: merkt sich auf JEDEM Client mit aktivierter
        -- Option (nicht nur beim Loot-Master) den aktuellen Besitzer eines
        -- über BananaLoot vergebenen Items, damit ein späterer Trade
        -- dieses Items -- auf welchem Client auch immer er stattfindet --
        -- erkannt werden kann (siehe HandleTradeMatch).
        if self:GetTradeTrackingEnabled() then
            local itemID = tonumber(fields[2])
            if itemID and fields[3] then
                EnsureDB()
                BananaLoot_DB.awardedItems[itemID] = { winner = fields[3] }
            end
        end
        return
    end

    -- RL: ein anderer BananaLoot-Client hat eine Raidlead-Ansage gepostet
    -- (Schluessel z.B. "AQ40:ouro" oder "WELCOME") -- nicht doppelt posten.
    if msgType == "RL" then
        if not isSelf and fields[2] and self:GetRaidleadEnabled() then
            local rl = self:RLEnsure()
            rl.posted[fields[2]] = time()
        end
        return
    end

    if msgType == "TT" then
        if self:GetTradeTrackingEnabled() and not isSelf then
            local itemID = tonumber(fields[2])
            if itemID and fields[3] and fields[4] then
                self:RecordTradeHandoff(itemID, fields[3], fields[4], false)
            end
        end
        return
    end

    if not self:GetRollSyncEnabled() then return end

    -- Eigene Broadcasts nur verarbeiten, wenn explizit gewünscht (Option
    -- "Popup auch beim Senden anzeigen") -- sonst wäre das Popup für den
    -- Loot-Master redundant zu seinem ohnehin vorhandenen Loot-Fenster.
    if isSelf and not self:GetRollSyncShowForSender() then return end

    -- Chat-Debug-Ausgabe bewusst nur für Nachrichten von ANDEREN --
    -- die eigenen kennt man ja schon aus dem normalen Loot-Fenster/
    -- Chat, das würde nur zusätzlich Chat-Spam beim Master erzeugen.
    if not isSelf then
        if msgType == "RS" then
            DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff33ccff[BL-Sync]|r RS von %s: Item %s, %ss, Modus %s", sender, fields[2], fields[3], fields[4]))
        elseif msgType == "RU" then
            DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff33ccff[BL-Sync]|r RU von %s: %s hat %s (%s) auf Item %s gewuerfelt", sender, fields[3], fields[4], fields[5], fields[2]))
        elseif msgType == "RT" then
            DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff33ccff[BL-Sync]|r RT von %s: Gleichstand auf Item %s -- %s", sender, fields[2], fields[3] or ""))
        elseif msgType == "RW" then
            DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff33ccff[BL-Sync]|r RW von %s: %s gewinnt Item %s (%s, Wurf %s, Wertung %s)", sender, fields[3], fields[2], fields[6], fields[5], fields[4]))
        elseif msgType == "RC" then
            DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff33ccff[BL-Sync]|r RC von %s: Roll auf Item %s abgebrochen (Grund %s)", sender, fields[2], fields[3]))
        end
    end

    if BananaLoot_UI and BananaLoot_UI.HandleRollSync then
        BananaLoot_UI:HandleRollSync(msgType, fields, sender)
    end
end

-- ============================================================
-- 9e) LFM ("Looking For More") -- postet einen frei waehlbaren Text in
-- regelmaessigen Abstaenden im Weltkanal (ueblicherweise /4, siehe
-- FindWorldChannelIndex weiter unten fuer den Grund, warum der Index
-- nicht fest verdrahtet wird). Gedacht z.B. fuer PUG-Raids oder um
-- Nachschub fuer einen abgesprungenen Spieler zu finden.
--
-- Text UND Intervall werden in den SavedVariables gespeichert und
-- bleiben bis zur naechsten manuellen Aenderung bestehen (ueberleben
-- also Relog/Reload) -- das eigentliche Posten startet dabei aber NIE
-- von selbst wieder, auch nicht nach einem Reload: lfmRunning ist
-- bewusst rein session-lokal und wird nur ueber den Start/Stop-Button
-- bzw. BananaLoot:StartLFM()/StopLFM() gesteuert (siehe BananaLootUI/
-- BananaLootExtra.lua fuer das Fenster).
-- ============================================================
BananaLoot.lfmRunning = false      -- rein session-lokal, nie gespeichert
BananaLoot.lfmLastPostTime = nil   -- GetTime() des letzten tatsaechlichen Posts

-- Mindestabstand in Minuten: ein zu kurzes Intervall riskiert eine
-- serverseitige Chat-Sperre wegen Spam. Wird in SetLFMIntervalMinutes()
-- hart erzwungen.
local LFM_MIN_INTERVAL_MINUTES = 1

function BananaLoot:GetLFMText()
    EnsureDB()
    return BananaLoot_DB.settings.lfmText or ""
end

function BananaLoot:SetLFMText(text)
    EnsureDB()
    text = text or ""
    -- Die Eingabebox ist mehrzeilig dargestellt (automatischer Zeilen-
    -- umbruch fuer die Lesbarkeit, siehe BananaLootExtra.lua), aber der
    -- eigentliche Text muss fuer BLSendChat eine einzelne Zeile
    -- bleiben -- ein versehentlich per Enter eingefuegter Zeilenumbruch
    -- wird daher zu einem Leerzeichen geglaettet.
    text = string.gsub(text, "[\n\r]+", " ")
    BananaLoot_DB.settings.lfmText = text
end

function BananaLoot:GetLFMIntervalMinutes()
    EnsureDB()
    return BananaLoot_DB.settings.lfmIntervalMinutes or 5
end

function BananaLoot:SetLFMIntervalMinutes(value)
    EnsureDB()
    value = tonumber(value)
    if not value or value < LFM_MIN_INTERVAL_MINUTES then return false end
    BananaLoot_DB.settings.lfmIntervalMinutes = value
    return true
end

-- Sucht den aktuell gejointen Chat-Kanal, dessen Name "world" enthaelt
-- (Gross-/Kleinschreibung egal), und liefert dessen AKTUELLEN Kanal-
-- Index. Bewusst NICHT fest auf 4 verdrahtet: welchen Index "World" hat,
-- haengt davon ab, welche Kanaele der Charakter gerade gejoint hat und
-- in welcher Reihenfolge (kann sich durch Zonenwechsel oder Relog
-- verschieben) -- der Index wird daher bei JEDEM Post frisch ermittelt.
local function FindWorldChannelIndex()
    for i = 1, 20 do
        local ok, id, name = pcall(GetChannelName, i)
        if ok and id and id > 0 and name and string.find(string.lower(name), "world") then
            return id
        end
    end
    return nil
end

-- Postet den aktuellen LFM-Text einmalig in den Weltkanal. Zentrale
-- Stelle fuer sowohl den Sofort-Post bei StartLFM() als auch die
-- wiederkehrenden Posts aus TickLFM().
local function PostLFMMessage()
    local text = BananaLoot:GetLFMText()
    if not text or Trim(text) == "" then
        -- Text wurde zwischenzeitlich geleert -- sauber abbrechen statt
        -- eine leere Nachricht zu senden oder endlos weiterzulaufen.
        BananaLoot.lfmRunning = false
        if BananaLoot_UI and BananaLoot_UI.RefreshLFM then BananaLoot_UI:RefreshLFM() end
        return
    end

    local channelIndex = FindWorldChannelIndex()
    if not channelIndex then
        DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("LFM_CHANNEL_NOT_FOUND"))
        -- Naechster Versuch erst nach einem vollen Intervall (kein
        -- Dauerspam im eigenen Chat, falls der Kanal laengere Zeit nicht
        -- verfuegbar ist, z.B. in einer Instanz).
        BananaLoot.lfmLastPostTime = GetTime()
        return
    end

    -- [Item-Name] des LFM-Assistenten -> anklickbarer Item-Link
    -- {TIME} -> aktuelle Startzeit bzw. "starts in N min" (bei jedem Posten neu berechnet)
    if BananaLoot.LFMExpandTime then text = BananaLoot:LFMExpandTime(text) end
    if BananaLoot.LFMSubstituteLinks then text = BananaLoot:LFMSubstituteLinks(text) end
    BLSendChat(text, "CHANNEL", nil, channelIndex)
    BananaLoot.lfmLastPostTime = GetTime()
end

-- Startet den LFM-Lauf: postet sofort einmal und danach im eingestellten
-- Intervall (siehe TickLFM, aufgerufen aus dem bestehenden OnUpdate-
-- Ticker in Abschnitt 10). Rueckgabe false, "no_text" wenn kein Text
-- hinterlegt ist.
function BananaLoot:StartLFM()
    local text = self:GetLFMText()
    if not text or Trim(text) == "" then return false, "no_text" end
    self.lfmRunning = true
    BL_LFMClick = true
    PostLFMMessage()
    BL_LFMClick = nil
    return true
end

function BananaLoot:StopLFM()
    self.lfmRunning = false
end

-- Wird aus dem bestehenden OnUpdate-Ticker (Abschnitt 10) einmal pro
-- Frame aufgerufen; macht selbst nichts, solange lfmRunning falsch ist.
function BananaLoot:TickLFM()
    if not self.lfmRunning then return end
    local intervalSeconds = self:GetLFMIntervalMinutes() * 60
    if not self.lfmLastPostTime then self.lfmLastPostTime = GetTime() end
    if GetTime() - self.lfmLastPostTime >= intervalSeconds then
        PostLFMMessage()
    end
end

-- ============================================================
-- 10) EVENT HANDLING (klassischer Vanilla-Stil: globale arg1..argN)
-- ============================================================
-- Die Systemmeldung für /roll kommt in der Sprache des CLIENTS. Fest
-- verdrahtete Muster decken nur enUS/deDE ab -- auf einem frFR/ruRU/esES-
-- Client würde kein einziger Roll erkannt, ohne sichtbaren Fehler. Deshalb
-- wird das Muster zusätzlich aus der globalen Variable RANDOM_ROLL_RESULT
-- ("%s rolls %d (%d-%d)") abgeleitet, die der Client selbst lokalisiert
-- mitliefert. Die beiden festen Muster bleiben als Fallback bestehen, falls
-- ein Server-Client die Variable nicht setzt.
local ROLL_PATTERN = nil
local function BuildRollPattern()
    local src = RANDOM_ROLL_RESULT
    if not src or src == "" then return nil end
    -- 1) alle Lua-Pattern-Magic-Chars escapen (inkl. "%" selbst)
    local p = string.gsub(src, "([%%%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
    -- 2) aus den escapeten Platzhaltern "%%s"/"%%d" wieder Captures machen
    p = string.gsub(p, "%%%%s", "(.+)")
    p = string.gsub(p, "%%%%d", "(%%d+)")
    return "^" .. p .. "$"
end

local eventFrame = BBCreateFrame("Frame", "BananaLootEventFrame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("CHAT_MSG_WHISPER")
eventFrame:RegisterEvent("CHAT_MSG_SYSTEM")
eventFrame:RegisterEvent("LOOT_OPENED")
eventFrame:RegisterEvent("LOOT_CLOSED")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH")
eventFrame:RegisterEvent("CHAT_MSG_ADDON")
eventFrame:RegisterEvent("TRADE_ACCEPT_UPDATE")

eventFrame:SetScript("OnEvent", function()
    if event == "ADDON_LOADED" and arg1 == "BananaLoot" then
        EnsureDB()
        MigrateDB()
        BananaLoot:RestoreSession()
        DEFAULT_CHAT_FRAME:AddMessage(string.format(BananaLoot:L("MSG_ADDON_LOADED"), BananaLoot.VERSION))
        if BananaLoot_UI and BananaLoot_UI.ApplyLocaleAll then BananaLoot_UI:ApplyLocaleAll() end

    elseif event == "CHAT_MSG_WHISPER" then
        BananaLoot:HandleWhisper(BLNorm(arg2), arg1)

    elseif event == "CHAT_MSG_SYSTEM" then
        if BananaLoot.activeRoll and BananaLoot.activeRoll.running then
            -- Die Systemnachricht für /roll wird vom WoW-Client lokalisiert
            -- ausgegeben (abhängig von der Client-Sprache des Loot-Masters,
            -- NICHT von der BananaLoot-Sprachoption!). Auf einem deutschen
            -- Client lautet die Meldung "X würfelt Y (1-Z)" statt "X rolls
            -- Y (1-Z)" -- deshalb hier beide Varianten prüfen.
            local _, _, roller, value, maxRange = string.find(arg1, "^(.+) rolls (%d+) %(1%-(%d+)%)$")
            if not roller then
                _, _, roller, value, maxRange = string.find(arg1, "^(.+) würfelt (%d+) %(1%-(%d+)%)$")
            end
            if not roller then
                -- Client-lokalisiertes Muster (siehe BuildRollPattern oben):
                -- liefert vier Captures -- Name, Wurf, Minimum, Maximum.
                if ROLL_PATTERN == nil then ROLL_PATTERN = BuildRollPattern() or false end
                if ROLL_PATTERN then
                    local r, v, minRange, maxR = nil, nil, nil, nil
                    _, _, r, v, minRange, maxR = string.find(arg1, ROLL_PATTERN)
                    if r and minRange == "1" then
                        roller, value, maxRange = r, v, maxR
                    end
                end
            end
            if roller and value and maxRange then
                local rollType = nil
                if maxRange == "100" then rollType = "ms"
                elseif maxRange == "99" then rollType = "os"
                elseif maxRange == "98" then rollType = "tmog" end
                if rollType then
                    BananaLoot:OnRoll(roller, tonumber(value), rollType)
                end
            end
        end

    elseif event == "CHAT_MSG_COMBAT_HOSTILE_DEATH" then
        local _, _, mob = string.find(arg1 or "", "^(.+) dies%.$")
        if mob then
            BananaLoot.lastKill = mob
            BananaLoot.killCount = BananaLoot.killCount or {}
            BananaLoot.killCount[mob] = (BananaLoot.killCount[mob] or 0) + 1
        end

    elseif event == "PLAYER_TARGET_CHANGED" then
        TryAutoMasterLoot()
        BananaLoot:RaidleadOnTarget()
        if BananaLoot.RLBossPopupOnTarget then BananaLoot:RLBossPopupOnTarget() end

    elseif event == "TRADE_ACCEPT_UPDATE" then
        -- arg1/arg2 = playerAccepted/targetAccepted (0 oder 1). Erst wenn
        -- BEIDE Seiten akzeptiert haben, liefern GetTradePlayerItemLink/
        -- GetTradeTargetItemLink noch kurz vor dem eigentlichen Abschluss
        -- gültige Daten -- siehe SnapshotTradeItems (Abschnitt 4c).
        if arg1 == 1 and arg2 == 1 then
            SnapshotTradeItems()
        end

    elseif event == "CHAT_MSG_ADDON" then
        if arg1 == ROLL_SYNC_PREFIX then
            -- Raid-Code-Nachrichten (SR von BananaLoot Raider, siehe BananaLootRaidCode.lua)
            if not (BananaLoot.HandleCodeMessage and BananaLoot:HandleCodeMessage(arg2, BLNorm(arg4), arg3)) then
                BananaLoot:HandleRollSyncMessage(arg2, BLNorm(arg4))
            end
        end

    elseif event == "LOOT_OPENED" then
        BananaLoot.lootWindowOpen = true
        BananaLoot.lootClosedWarned = false
        BananaLoot:OnLootOpened()
        -- Nach OnLootOpened, damit lastLootSignature für den Signatur-Abgleich
        -- in FlushPendingAwards bereits aktuell ist.
        BananaLoot:FlushPendingAwards()

    elseif event == "LOOT_CLOSED" then
        BananaLoot.lootWindowOpen = false
        -- Früh warnen statt erst bei der Vergabe: läuft gerade ein Roll oder
        -- wartet ein Gewinner auf die Vergabe, würde GiveMasterLoot bei
        -- geschlossenem Fenster stillschweigend nichts tun. Nur EINMAL pro
        -- tatsächlichem Schließvorgang warnen -- LOOT_CLOSED kann auf manchen
        -- Servern mehrfach hintereinander feuern, ohne dass zwischendurch
        -- neu geloottet wurde, was sonst den Chat zuspammt.
        if BananaLoot.activeRoll and not BananaLoot.lootClosedWarned then
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("LOOT_CLOSED_WARN"))
            BananaLoot.lootClosedWarned = true
        end

        -- Signatur-Sperre nur zurücksetzen, wenn wirklich ALLE Items aus
        -- diesem Loot-Fenster bereits vergeben wurden (lootCounts leer).
        -- Wurde das Fenster nur zwischenzeitlich geschlossen, ohne dass
        -- alles vergeben ist (z.B. wartet noch auf eine Vergabe), bleibt
        -- die Sperre bestehen, damit ein erneutes Öffnen desselben
        -- Kadavers weiterhin nicht nochmal Sound/Chat/Vorschau auslöst.
        if not next(BananaLoot.lootCounts) then
            BananaLoot.lastLootSignature = nil
        end
    end
end)

local COUNTDOWN_SECONDS = { [10] = true, [5] = true, [3] = true, [2] = true, [1] = true }

eventFrame:SetScript("OnUpdate", function()
    BananaLoot:TickLFM()
    BananaLoot:TickWhisperQueue()
    BananaLoot:TickRaid()
    BananaLoot:TickChatQueue()
    BananaLoot:TickRLTimers()
    BananaLoot:TickAutoAward()

    local ar = BananaLoot.activeRoll
    if ar and ar.running then
        local elapsed = GetTime() - ar.startTime
        if elapsed > ar.maxDuration then
            BananaLoot:ResolveActiveRoll()
        elseif BananaLoot:GetChatCountdownEnabled() then
            local remaining = math.ceil(ar.maxDuration - elapsed)
            if remaining >= 1 and remaining <= 10 and COUNTDOWN_SECONDS[remaining] and ar.lastCountdownSecond ~= remaining then
                ar.lastCountdownSecond = remaining
                local msg
                if remaining == 10 then
                    msg = BananaLoot:L("COUNTDOWN_10")
                else
                    local unit = (remaining == 1) and BananaLoot:L("SECOND_SINGULAR") or BananaLoot:L("SECOND_PLURAL")
                    msg = string.format(BananaLoot:L("COUNTDOWN_N"), remaining, unit)
                end
                BLSendChat(msg, BananaLoot:GetAnnounceChannel())
            end
        end
    end
end)

-- ============================================================
-- 11) SLASH COMMANDS
-- ============================================================
SLASH_BANANALOOT1 = "/bl"
SLASH_BANANALOOT2 = "/bananaloot"
SlashCmdList["BANANALOOT"] = function(msg)
    msg = Trim(msg or "")
    local cmd = string.lower(msg)

    if cmd == "reset" then
        BananaLoot:ClearAllReservations()
        DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_RESET_DONE"))
        if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end

    elseif cmd == "wipeplus" then
        if BLPopupShow then
            BLPopupShow("BANANALOOT_CONFIRM_WIPE")
        else
            EnsureDB()
            BananaLoot_DB.players = {}
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_WIPE_DONE"))
        end

    elseif cmd == "auto" then
        BananaLoot:StartAutoMode()

    elseif cmd == "award" then
        BananaLoot:AwardActiveWinner()

    elseif string.find(cmd, "^arf") then
        local link = ExtractLinkFromMessage(msg)
        local id = link and GetItemIDFromLink(link)
        if id then
            BananaLoot:StartRoll(id, nil, true, link)
        else
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_ARF_NEED_LINK"))
        end

    elseif string.find(cmd, "^unsr") then
        local link = ExtractLinkFromMessage(msg)
        if link then
            local ok = BananaLoot:RemoveReservation(link, UnitName("player"))
            if ok then
                DEFAULT_CHAT_FRAME:AddMessage(string.format(BananaLoot:L("CMD_UNSR_REMOVED"), link))
            else
                DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_UNSR_NOT_RESERVED"))
            end
            if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
        else
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_SR_NEED_LINK"))
        end

    elseif string.find(cmd, "^sr") then
        local link = ExtractLinkFromMessage(msg)
        if link then
            -- forceIgnoreHR = true: der Loot-Master darf sich damit auch
            -- selbst auf ein Hard-Reserve-Item setzen (z.B. um es danach
            -- über "Gewinner" manuell an sich zu vergeben) -- exakt
            -- dieselbe Ausnahme wie beim manuellen Hinzufügen im
            -- "Verwalten"-Fenster.
            local ok, idOrErr = BananaLoot:AddReservation(link, UnitName("player"), true)
            if ok then
                DEFAULT_CHAT_FRAME:AddMessage(string.format(BananaLoot:L("CMD_SR_ADDED"), link))
            elseif idOrErr == "limit_reached" then
                DEFAULT_CHAT_FRAME:AddMessage(string.format(BananaLoot:L("WHISPER_SR_LIMIT_REACHED"), BananaLoot:GetMaxSRCount()))
            else
                DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_SR_ADD_FAIL"))
            end
            if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
        else
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_SR_NEED_LINK"))
        end

    elseif cmd == "rl" then
        if BananaLoot_UI and BananaLoot_UI.ShowRaidlead then BananaLoot_UI:ShowRaidlead() end

    elseif cmd == "rl reset" then
        BananaLoot:RLClearBossPosted()
        DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("RL_RESET_POSTED"))

    elseif cmd == "rr" then
        BananaLoot:PrintRoundRobin()

    elseif cmd == "rr reset" then
        if BananaLoot:ResetRoundRobin() then
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("RR_RESET_DONE"))
        else
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("RR_RESET_NO_RAID"))
        end

    elseif cmd == "alias" then
        if BananaLoot_UI and BananaLoot_UI.ShowAliasWindow then BananaLoot_UI:ShowAliasWindow() end

    elseif cmd == "alias list" then
        if BananaLoot_UI and BananaLoot_UI.ShowAliasManager then
            BananaLoot_UI:ShowAliasManager()
        else
            BananaLoot:PrintAliasList()
        end

    elseif string.find(cmd, "^alias del ") then
        local aliasName = Trim(string.sub(msg, 11))
        local ok, count, hadTracking = BananaLoot:RemoveAlias(aliasName, true)
        if ok then
            DEFAULT_CHAT_FRAME:AddMessage(string.format(BananaLoot:L("ALIAS_REMOVED"), aliasName))
            if not hadTracking then
                DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("ALIAS_REMOVED_NOTRACK"))
            elseif count > 0 then
                DEFAULT_CHAT_FRAME:AddMessage(string.format(BananaLoot:L("ALIAS_REVERTED"), count, aliasName))
            end
            if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
        else
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("ALIAS_REMOVE_FAIL"))
        end

    elseif string.find(cmd, "^hr remove") then
        local link = ExtractLinkFromMessage(msg)
        local id = link and GetItemIDFromLink(link)
        if id and BananaLoot:RemoveHardReserve(id) then
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_HR_REMOVED"))
        else
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_HR_REMOVE_FAIL"))
        end
        if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end

    elseif cmd == "hr" then
        if BananaLoot_UI and BananaLoot_UI.ShowHRList then BananaLoot_UI:ShowHRList() end

    elseif string.find(cmd, "^hr") then
        local link = ExtractLinkFromMessage(msg)
        local id = link and GetItemIDFromLink(link)
        if id then
            BananaLoot:AddHardReserve(link)
            DEFAULT_CHAT_FRAME:AddMessage(string.format(BananaLoot:L("CMD_HR_ADDED"), link))
            if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
        else
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_HR_NEED_LINK"))
        end

    elseif string.find(cmd, "^br remove") then
        local link = ExtractLinkFromMessage(msg)
        local id = link and GetItemIDFromLink(link)
        if id and BananaLoot:RemoveBankReserve(id) then
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_BR_REMOVED"))
        else
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_BR_REMOVE_FAIL"))
        end
        if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end

    elseif cmd == "br" then
        if BananaLoot_UI and BananaLoot_UI.ShowBRList then BananaLoot_UI:ShowBRList() end

    elseif string.find(cmd, "^br") then
        local link = ExtractLinkFromMessage(msg)
        local id = link and GetItemIDFromLink(link)
        if id then
            BananaLoot:AddBankReserve(link)
            DEFAULT_CHAT_FRAME:AddMessage(string.format(BananaLoot:L("CMD_BR_ADDED"), link))
            if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
        else
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_BR_NEED_LINK"))
        end

    elseif cmd == "raidroll" then
        if BananaLoot_UI and BananaLoot_UI.ShowRaidRollList then BananaLoot_UI:ShowRaidRollList() end

    elseif string.find(cmd, "^raidroll remove") then
        local links = BananaLoot:ExtractAllLinks(msg)
        local removed = 0
        for i = 1, table.getn(links) do
            local id = GetItemIDFromLink(links[i])
            if id and BananaLoot:RemoveRaidRollItem(id) then removed = removed + 1 end
        end
        if removed > 0 then
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_RAIDLIST_REMOVED"))
        else
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_RAIDLIST_REMOVE_FAIL"))
        end
        if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end

    elseif string.find(cmd, "^raidroll") then
        local links = BananaLoot:ExtractAllLinks(msg)
        if table.getn(links) == 0 then
            DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_RAIDLIST_NEED_LINK"))
        else
            for i = 1, table.getn(links) do
                if BananaLoot:AddRaidRollItem(links[i]) then
                    DEFAULT_CHAT_FRAME:AddMessage(string.format(BananaLoot:L("CMD_RAIDLIST_ADDED"), links[i]))
                end
            end
            if BananaLoot_UI and BananaLoot_UI.Refresh then BananaLoot_UI:Refresh() end
        end

    elseif cmd == "stop" then
        BananaLoot:StopAutoMode()
        DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_STOPPED"))

    elseif cmd == "export" then
        if BananaLoot_UI and BananaLoot_UI.ShowExport then BananaLoot_UI:ShowExport() end

    elseif cmd == "import" then
        if BananaLoot_UI and BananaLoot_UI.ShowImport then BananaLoot_UI:ShowImport() end

    elseif cmd == "csv" then
        if BananaLoot_UI and BananaLoot_UI.ShowCSVReservations then BananaLoot_UI:ShowCSVReservations() end

    elseif cmd == "csvlog" then
        if BananaLoot_UI and BananaLoot_UI.ShowCSVLog then BananaLoot_UI:ShowCSVLog() end

    elseif cmd == "clearlog" then
        BananaLoot:ClearLog()
        DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_LOG_CLEARED"))

    elseif cmd == "recover" then
        if BananaLoot_UI and BananaLoot_UI.ShowRecoveryList then BananaLoot_UI:ShowRecoveryList() end

    elseif cmd == "history" then
        if BananaLoot_UI and BananaLoot_UI.ShowHistory then BananaLoot_UI:ShowHistory() end

    elseif string.find(cmd, "^join ") then
        local code = Trim(string.sub(msg, 6))
        if BananaLoot.JoinRaidCode then BananaLoot:JoinRaidCode(code) end

    elseif cmd == "sync" then
        if BananaLoot.SyncOverviewManual then BananaLoot:SyncOverviewManual() end

    elseif cmd == "version" or cmd == "ver" then
        if BananaLoot.ShowGroupVersions then BananaLoot:ShowGroupVersions() end

    elseif cmd == "mini" then
        if BananaLoot_UI and BananaLoot_UI.ToggleMiniGL then BananaLoot_UI:ToggleMiniGL() end

    elseif cmd == "setup" then
        if BananaLoot_UI and BananaLoot_UI.ShowRaidSetup then BananaLoot_UI:ShowRaidSetup() end

    elseif cmd == "prefetch" then
        if BananaLoot.PrefetchZoneItems then BananaLoot:PrefetchZoneItems(nil, true, true) end

    elseif cmd == "prefetch all" then
        if BananaLoot.PrefetchAllItems then BananaLoot:PrefetchAllItems(true, true) end

    elseif cmd == "prefetch auto on" or cmd == "prefetch auto off" then
        local on = (cmd == "prefetch auto on")
        BananaLoot:SetPrefetchAutoAll(on)
        DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L(on and "PREFETCH_AUTO_ON" or "PREFETCH_AUTO_OFF"))

    elseif cmd == "prefetch on" or cmd == "prefetch off" then
        local on = (cmd == "prefetch on")
        BananaLoot:SetPrefetchEnabled(on)
        DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L(on and "PREFETCH_ON" or "PREFETCH_OFF"))

    elseif cmd == "lfm" then
        if BananaLoot_UI and BananaLoot_UI.ShowLFM then BananaLoot_UI:ShowLFM() end

    elseif cmd == "options" or cmd == "config" then
        if BananaLoot_UI and BananaLoot_UI.ToggleOptions then BananaLoot_UI:ToggleOptions() end

    elseif cmd == "loot" then
        if BananaLoot_UI and BananaLoot_UI.ToggleLoot then BananaLoot_UI:ToggleLoot() end

    elseif cmd == "open" or cmd == "" then
        if BananaLoot_UI and BananaLoot_UI.Toggle then BananaLoot_UI:Toggle() end

    else
        DEFAULT_CHAT_FRAME:AddMessage(BananaLoot:L("CMD_HELP"))
    end
end

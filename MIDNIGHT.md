<!-- //Midnight Adjustment - installation, maintenance and source information. -->
# MidnightAuras for Retail 12.1.7 and Forever 1.60.1

[Download the latest complete MidnightAuras ZIP](https://github.com/faeyren/MidnightAuras/releases/latest/download/MidnightAuras.zip)

Close both clients and back up your settings. Extract the same ZIP into each installation you use.

- Retail uses `World of Warcraft/_retail_/Interface/AddOns/`.
- Forever uses `World of Warcraft/_forever_/Interface/AddOns/`.

<!-- //Midnight Adjustment - first installation of the Fae folder names. -->
## First upgrade to Fae_MidnightAuras

The ZIP contains Fae_MidnightAuras, Fae_MidnightAurasArchive, Fae_MidnightAurasModelPaths, Fae_MidnightAurasOptions and Fae_MidnightAurasTemplates. Keep those names. Disable the old ForeverAuras folders and other WeakAuras builds before enabling this one. They share global APIs and slash commands. Open /fa outside combat.

Settings are separate for each client. WoW will start with fresh settings under the new names unless you transfer them. To transfer individual displays, export them from the old addon before switching and import them into the new one. For a complete transfer use the following steps before the first launch.

1. Exit the game completely. Back up the client's WTF folder. Open `WTF/Account/<account>/SavedVariables` in that client.
2. Copy each existing file in the first column to the new filename. Keep the originals. If a destination already exists, stop and use export/import to avoid overwriting newer settings.
3. In each **copy**, change only the top-level variable name on the assignment line. Keep the equals sign and all data after it. Preserve UTF-8 encoding.

| Original file | New copy | Original variable | New variable |
|---|---|---|---|
| ForeverAuras.lua | Fae_MidnightAuras.lua | ForeverAurasSaved | Fae_MidnightAurasSaved |
| ForeverAurasOptions.lua | Fae_MidnightAurasOptions.lua | ForeverAurasOptionsSaved | Fae_MidnightAurasOptionsSaved |
| ForeverAurasArchive.lua | Fae_MidnightAurasArchive.lua | ForeverAurasArchive | Fae_MidnightAurasArchive |

If a saved texture or sound points to the old addon folder, reselect that asset in /fa. The Lua API name ForeverAuras stays available for custom code. Do not replace that name throughout your saved files. Future updates reuse the new settings automatically.

This is an unofficial Retail adaptation of [neroxrw/foreverauras](https://github.com/neroxrw/foreverauras), first based on 1.4.78 on 2026-12-24. The original GPL license and credits apply. Search for `//Midnight Adjustment` beside each Retail edit. Lua uses `-- //Midnight Adjustment` and TOCs use `# //Midnight Adjustment`.

## Updating this fork

1. Switch to [main](https://github.com/faeyren/MidnightAuras/tree/main) and select **Sync fork** then **Update branch**. Only sync main. Wait for the matching stable release ZIP on neroxrw/foreverauras.
2. [Review incoming fixes](https://github.com/faeyren/MidnightAuras/compare/Midnight...main) and [review the Retail changes](https://github.com/faeyren/MidnightAuras/compare/main...Midnight). Check new combat code even if Git reports no conflicts.
3. Open a pull request within faeyren/MidnightAuras with base **Midnight** and compare **main**. Choose **Create a merge commit** to keep upstream history. Never merge Midnight into main. For conflicts, create a temporary branch from Midnight, merge main into that branch locally, resolve marked sections, and open a PR from the temporary branch into Midnight.
4. Wait for [Dual-client package](https://github.com/faeyren/MidnightAuras/actions/workflows/midnight.yml) to succeed on Midnight. Check the release version and commit before installing. If it fails, the previous release stays available. After a missing upstream release appears, rerun the failed build.
5. Download **MidnightAuras.zip** above. GitHub source archives omit required libraries.

## How the common package works

The build takes the matching Forever release and the marked Retail edits. The manifest runs one version of each changed file according to the client interface number. The original Forever talent and spell databases run only on Forever. Files without client-specific changes are shared. Keep both implementations in each installation and use the release ZIP instead of a source download.

## Retail limits and testing

Protected fields can be displayed by supported native widgets but cannot drive arbitrary Lua decisions. Combat-log subscriptions are unavailable. Review imported talent IDs, spell IDs and custom code. On Retail, the Forever-only knowall list and classic rank lookup are disabled. The editor indexes your Retail spellbook. Test the options panel, imports, spec changes, cooldown swipes and cross-realm groups in game, including entering and leaving combat. Automated checks cannot reproduce Blizzard's live restrictions.

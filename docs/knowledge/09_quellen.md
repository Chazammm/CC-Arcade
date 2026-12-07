# 09 · Quellen

Abgerufen am 2026-12-07, sofern nicht anders angegeben.

## Pack und Versionen

- CurseForge, ATM10 Datei 8.6 (14.11.2026, MC 1.21.1, NeoForge 21.1.266):
  <https://www.curseforge.com/minecraft/modpacks/all-the-mods-10/files/9620701>
- CurseForge, ATM10 Datei 6.1 (zeigt 8.3 als damals neueste):
  <https://www.curseforge.com/minecraft/modpacks/all-the-mods-10/files/7722629>
- CurseForge, ATM8 1.1.0 (MC 1.19.2, letzte ATM8-Version):
  <https://www.curseforge.com/minecraft/modpacks/all-the-mods-8/files/4962718>
- BacoNetworks, Update-Notiz ATM10 8.6:
  <https://baconetworks.com/news/updates/all-the-mods-10-8-6-update-2026-11>
- ForgeBase, CC: Tweaked in ATM10 (Version 1.120.2, Config-Werte, Versionsverlauf):
  <https://forgebase.johnhalls.com/atm10/mods/cc-tweaked>
- ForgeBase, Advanced Peripherals in ATM10 (0.8.2a, Blöcke, Upgrades):
  <https://forgebase.johnhalls.com/atm10/mods/advanced-peripherals>
- ATM10-Modliste (Advanced Peripherals, Create, Mekanism, Powah, Integrated
  Dynamics, Refined Storage, MineColonies vorhanden):
  <https://www.minecraft-guides.com/wiki/all-the-mods-10/atm-10-mod-list/>

## CC: Tweaked (Quellcode und Doku, Branch `mc-1.21.x`)

- Doku-Startseite (Liste aller APIs, Module, Events, Guides): <https://tweaked.cc/>
- Lua-5.2/5.3-Features: <https://tweaked.cc/reference/feature_compat.html>
  (Quelle: `doc/reference/feature_compat.md`)
- Breaking Changes: `doc/reference/breaking_changes.md`
- Changelog: `projects/core/src/main/resources/data/computercraft/lua/rom/help/changelog.md`
- Timeout 7 s / 1,5 s: `projects/core/.../core/computer/TimeoutState.java`
- Event-Queue 256: `projects/core/.../core/computer/ComputerExecutor.java`
- Timer-Rundung, `os.epoch`/`os.time`-Locales: `projects/core/.../core/apis/OSAPI.java`
- Speaker-Grenzen: `projects/common/.../shared/peripheral/speaker/SpeakerPeripheral.java`, `DfpwmState.java`
- Monitor-Skalierung: `projects/common/.../shared/peripheral/monitor/MonitorPeripheral.java`
- Monitor-Maximalgröße 8 × 6: `projects/common/.../shared/config/Config.java`
- Inventar-Methoden `mainThread = true`: `projects/common/.../peripheral/generic/methods/AbstractInventoryMethods.java`
- Repo: <https://github.com/cc-tweaked/CC-Tweaked>

## Advanced Peripherals

- Doku 0.8: <https://docs.advanced-peripherals.de/0.8/>
- Changelog 0.8 (Breaking Changes): <https://docs.advanced-peripherals.de/0.8/changelogs/0.8/>
- Doku 0.7 (alte API, viele Integrationen): <https://docs.advanced-peripherals.de/0.7/>
- Storage-Bridge-Doku (Preview-Build, Methodenliste):
  <https://deploy-preview-105--advancedperipherals.netlify.app/peripherals/base_storage_bridge/>

## Andere Mods

- Create-Wiki (CC-Peripherals: Display Link, Speedometer, Stressometer,
  Rotation Speed Controller, Sequenced Gearshift, Train Station, Train
  Schedule): <https://git.grimmauld.de/mirrors/Create/wiki>
- Mekanism, CC-Kompatibilität:
  <https://www.minecraft-guides.com/mod/mekanism/wiki/config-and-compatibility/>

## Open Source (README und LICENSE gelesen)

- Basalt 2: <https://github.com/Pyroxenium/Basalt2>, Basalt 1: <https://github.com/Pyroxenium/Basalt>
- PrimeUI: <https://github.com/MCJack123/PrimeUI>
- Pixelbox Lite: <https://github.com/9551-Dev/pixelbox_lite>
- Pine3D: <https://github.com/Xella37/Pine3D>
- AUKit: <https://github.com/MCJack123/AUKit>
- sanjuuni: <https://github.com/MCJack123/sanjuuni>
- CraftOS-PC: <https://github.com/MCJack123/craftos2>
- CCEmuX: <https://github.com/CCEmuX/CCEmuX>
- lua-ls-cc-tweaked: <https://github.com/nvim-computercraft/lua-ls-cc-tweaked>
- MBS: <https://github.com/SquidDev-CC/mbs>

## Repo-intern

- Größe Manifest: berechnet aus `install.lua` auf `pocket-vs-bot` am 2026-12-07 (865.480 Bytes, 60 Dateien).
- `OS_VERSION|CraftOS 1.9` aus `reports/` (11 Treffer).

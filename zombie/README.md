# DEAD RAIN

Zombie-Wellen-Shooter für Roblox: Lobby mit Squads, eigener Server pro Runde, verregnete Arena.

- 100 Wellen als Ziel, danach endlos; Boss jede 10. Welle
- 8 Zombie-Arten, ab Welle 12 Mutationen, Power-ups
- 8 Waffen mit Upgrades, Auto-Nachladen, Münzen zum Aufsammeln, Turm, Sprengfalle, Perks, Wiederbeleben
- Battle Pass (30 Stufen), Shop mit Hundemarken, Robux-Pakete (Premium-Pass 199 R$)

`src/shared/Config.luau` enthält alle Werte.

## Bauen und testen

    rojo build -o DeadRain.rbxl
    lune run tests/rules DeadRain.rbxl
    lune run tests/playthrough DeadRain.rbxl

Teleport in die Runden-Server geht nur im veröffentlichten Spiel; in Studio läuft die Runde auf demselben Server.

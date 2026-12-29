# 🐉 Don't Wake The Dragon!

Ein Roblox-Spiel: Schleich in die Vulkanschlucht, klau Eier von einem riesigen schlafenden
Drachen und bring sie heim. Jedes geklaute Ei macht Lärm, und die Weck-Leiste gilt für **alle**
auf dem Server. Wacht der Drache auf, rollt eine Feuerwand durch die Schlucht. Dann hilft nur
eine der grünen Nischen.

**Loop:** Ei klauen → heimtragen → in der Base ablegen → ausbrüten → Tier verdient Geld → Upgrades → tiefere Zone → Rebirth

- 9 Zonen, 45 Tiere aus Eiern, 4 Mutationen (Golden bis Rainbow)
- Breite Basen: Eier legt man selbst ab (Boden antippen oder „PLACE EGG“), Tiere kann man umsetzen (Taste F)
- 9 Upgrades
- Titel mit Boni auf Geld, Glück und Tempo, sichtbar über dem Kopf. Owner-, Admin-, Mod- und Tester-Titel
  bekommt nur der Besitzer angeboten (`src/server/StaffTitles.luau`)
- Zwei Ranglisten: Geld pro Sekunde und Spender, dazu ein Spendenstand
- Der schlafende Drache greift an: Meteore, Krallenschläge und Augenstrahlen, immer mit roter Vorwarnung
- Lange Wege: nur in der ersten Zone gibt es viele Nischen, danach eine pro Zone
- Shop: Feuerschild, Sprint-Trank, Schleichsocken, Eierwärmer, Heim-Feder und Trails für Spielgeld
- Drachen aus anderen Basen klauen, dagegen helfen Schild und Bonk-Hammer
- Blood Moon alle 10 Minuten: 5x Mutations-Chance
- Goldenes Ei alle 4 Minuten: eine Lichtsäule zeigt allen, wo es liegt
- Fusion: drei gleiche Drachen werden zu einem stärkeren
- Tägliche Geschenke, drei Quests am Tag, Bonus für volle Index-Reihen und für Freunde auf dem Server
- Pfeil für Neulinge und zur nächsten Nische, dein bester Drache läuft mit
- Mit jedem Rebirth wird deine Base sichtbar schicker (bis Neon-Lila ab Rebirth 8)
- Speichern, Offline-Verdienst, Drachen-Index, Handy-Unterstützung
- Eier per Antippen aufknacken, Drachen streicheln, große Schlüpf-Show für seltene Drachen
- Helles „Bubble“-UI im Stil von Windows 11, dazu Knack- und Plopp-Sounds, Vogelgezwitscher und ruhige Musik
- Map und Tiere entstehen komplett aus Code. Die flachen Icons sind hochgeladene Bilder
  ([Fluent Emoji](https://github.com/microsoft/fluentui-emoji) von Microsoft, MIT-Lizenz).
  Sounds und Musik kommen aus Roblox' lizenzierter Bibliothek (Pro Sound Effects und APM)

Die Texte im Spiel sind auf Englisch, weil das die meisten Roblox-Spieler erreicht.

## Veröffentlichen

1. `DontWakeTheDragon.rbxl` herunterladen und mit [Roblox Studio](https://create.roblox.com) öffnen.
2. Mit **F5** testen. In Studio wird ohne Schritt 4 nichts gespeichert, das ist normal.
3. **File → Publish to Roblox** und ein neues Spiel anlegen.
4. Zum Testen des Speicherns in Studio: **Game Settings → Security → Enable Studio Access to API
   Services**. Im veröffentlichten Spiel funktioniert das Speichern auch ohne diesen Haken.
5. Im [Creator Dashboard](https://create.roblox.com/dashboard/creations) die Servergröße auf
   **8 Spieler** stellen. Es gibt automatisch genau so viele Basen wie Plätze.
6. Fragebogen zur Altersfreigabe ausfüllen und das Spiel auf **Public** stellen.

## Mit Robux Geld verdienen (optional)

Alle Angebote sind angelegt und in `src/shared/Monetization.luau` eingetragen:

| Game Pass | Robux | | Paket (beliebig oft kaufbar) | Robux |
| --- | --- | --- | --- | --- |
| VIP | 299 | | Pile of Gold | 29 |
| 2x Cash | 199 | | Dragon's Vault | 99 |
| Phoenix Heart | 199 | | King's Treasure | 299 |
| Auto Collect | 149 | | 5 Fire Shields | 49 |
| Swift Feet | 129 | | 5 Dash Potions | 29 |
| +2 Backpack | 99 | | 5 Home Feathers | 59 |
| Silent Steps | 99 | | Explorer Pack | 129 |

**Spenden** (Developer Products für die Spendenwand): 10, 50, 100, 500, 1000 und 5000 Robux.

Preise ändert man im [Creator Dashboard](https://create.roblox.com/dashboard/creations); der Shop
zeigt den Preis, den Roblox meldet. Glück und Zufalls-Items gibt es absichtlich nicht für Robux:
Roblox verlangt dafür angezeigte Gewinnchancen, und in manchen Ländern ist es gesperrt.

## Etwas ändern

| Was | Wo |
| --- | --- |
| Preise, Drachen, Chancen, Zeiten | `src/shared/Config.luau` |
| Map-Maße | `src/shared/Layout.luau` |
| Sounds und Musik | `src/client/Sounds.luau` |
| Farben, Knöpfe und Schrift im UI | `src/client/Ui.luau` |
| Fenster-Inhalte | `src/client/Panels.luau`, `ShopPanel.luau`, `DailyPanel.luau`, `FusionPanel.luau`, `TitlePanel.luau`, `DonatePanel.luau` |
| Titel und Boni | `src/shared/Titles.luau`, `src/server/StaffTitles.luau` |
| Shop-Items und Trails | `src/shared/Items.luau` |
| Geschenk-Codes | `src/server/Services/Codes.luau` |
| Bäume, Stände und Deko der Zonen | `src/server/Decor.luau` |
| Aussehen der Drachen und Eier | `src/shared/Models.luau` |

Gebaut wird mit [Rojo](https://rojo.space), getestet mit [Lune](https://lune-org.github.io/docs):

```bash
mkdir -p build
rojo build -o build/DontWakeTheDragon.rbxl
lune run tests/rules build/DontWakeTheDragon.rbxl        # Spielregeln
lune run tests/playthrough build/DontWakeTheDragon.rbxl  # Server + Client mit Test-Spielern
lune run tests/soak build/DontWakeTheDragon.rbxl         # 8 Spieler machen Zufälliges
lune run tests/balance build/DontWakeTheDragon.rbxl      # Wie schnell kommt man voran?
```

Die Tests simulieren Roblox nur. Physik, Grafik, Sound und echtes Netzwerk prüfst du in Studio.

## Autor

Von LeonTabasco ([@LeonTab-3](https://github.com/LeonTab-3))

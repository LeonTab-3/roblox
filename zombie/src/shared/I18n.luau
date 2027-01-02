-- The game is written in German. Everyone whose Roblox is not set to German reads English:
-- whole texts are looked up first, then the fixed pieces inside composed ones.
local I18n = {}

local EXACT: { [string]: string } = {
	-- weapons and their shop
	["M9 Pistole"] = "M9 Pistol", ["Vektor MP"] = "Vektor SMG", ["Pumpgun"] = "Pump Shotgun", ["AR-4 Sturmgewehr"] = "AR-4 Rifle",
	["M249 MG"] = "M249 LMG", ["Kaliber .50"] = ".50 Sniper", ["Auto-Schrotflinte"] = "Auto Shotgun",
	["ARSENAL"] = "ARSENAL", ["WAFFEN"] = "WEAPONS", ["VORRÄTE"] = "SUPPLIES", ["GEKAUFT"] = "OWNED", ["GESPERRT"] = "LOCKED",
	["SCHADEN"] = "DAMAGE", ["TEMPO"] = "SPEED", ["MAGAZIN"] = "MAGAZINE", ["Schaden"] = "Damage", ["Magazin"] = "Magazine",
	["Nachladen"] = "Reload", ["Feuerrate"] = "Fire rate", ["Erst alle vier voll ausbauen"] = "Max out all four first",
	["Munition auffüllen"] = "Refill ammo", ["Medikit (volle HP)"] = "Medkit (full HP)", ["Schutzweste (+100 Rüstung)"] = "Body armor (+100)",
	["Geschützturm (60 s)"] = "Turret (60 s)", ["Sprengfalle"] = "Land mine",
	-- in the match
	["MACH DICH BEREIT"] = "GET READY", ["ÜBERRANNT"] = "OVERRUN", ["SIEG!"] = "VICTORY!", ["BOSSWELLE"] = "BOSS WAVE",
	["BLUTMOND"] = "BLOOD MOON", ["STROMAUSFALL"] = "BLACKOUT", ["DER BOSS IST DA!"] = "THE BOSS IS HERE!",
	["AUTO: AN"] = "AUTO: ON", ["AUTO: AUS"] = "AUTO: OFF", ["SICHT"] = "VIEW", ["FEUER"] = "FIRE", ["ZIELEN"] = "AIM",
	["LADEN"] = "RELOAD", ["WAFFE"] = "SWAP", ["LICHT"] = "LIGHT", ["LÄDT NACH …"] = "RELOADING …",
	["DU BIST AM BODEN"] = "YOU ARE DOWN", ["Halte AUFGEBEN, um zu beenden"] = "Hold GIVE UP to end", ["AUFGEBEN"] = "GIVE UP",
	["DU BIST TOT\nNächste Pause bist du wieder dabei"] = "YOU DIED\nYou are back at the next break",
	["SOFORT AUFSTEHEN"] = "GET UP NOW", ["ZUR LOBBY"] = "TO LOBBY", ["WÄHLE EINEN BONUS"] = "PICK A BONUS",
	["BEREITE DEN EINSATZ VOR …"] = "PREPARING THE MISSION …", ["DER KOLOSS"] = "THE COLOSSUS",
	["MAX. MUNITION!"] = "MAX AMMO!", ["ATOMBOMBE!"] = "NUKE!", ["SOFORT-KILL!"] = "INSTA KILL!",
	["DOPPELTER SCHADEN!"] = "DOUBLE DAMAGE!", ["DOPPELTES GELD!"] = "DOUBLE MONEY!",
	["Sofort-Kill"] = "Insta kill", ["Doppelter Schaden"] = "Double damage", ["Doppeltes Geld"] = "Double money",
	["Max. Munition"] = "Max ammo", ["Atombombe"] = "Nuke",
	-- lobby, pass, shop, daily
	["TÄGLICH"] = "DAILY", ["EINLADEN"] = "INVITE", ["TÄGLICHE BELOHNUNG"] = "DAILY REWARD", ["ABHOLEN"] = "CLAIM",
	["STUFE"] = "TIER", ["PREMIUM\nHOLEN"] = "GET\nPREMIUM", ["PREMIUM AKTIV"] = "PREMIUM ACTIVE", ["AKTIV"] = "ACTIVE", ["ANLEGEN"] = "EQUIP",
	["+150 $ Startgeld"] = "+$150 at start", ["+10 Leben"] = "+10 health", ["+4% Schaden"] = "+4% damage",
	["Schneller helfen"] = "Faster revives", ["Start mit MP"] = "Start with SMG",
	["JETZT STARTEN"] = "START NOW", ["Server wird erstellt …"] = "Creating server …",
	["Normal"] = "Normal", ["Schwer"] = "Hard", ["Albtraum"] = "Nightmare",
	["Wüstensand"] = "Desert", ["Waldtarn"] = "Forest camo", ["Blutrot"] = "Blood red", ["Toxisch"] = "Toxic",
	-- perks
	["Hohlmantel"] = "Hollow point", ["Schnelle Hände"] = "Fast hands", ["Adrenalin"] = "Adrenaline", ["Zäh"] = "Tough",
	["Plünderer"] = "Looter", ["Blutdurst"] = "Bloodthirst", ["Scharfschütze"] = "Marksman", ["Trommelmagazin"] = "Drum mag",
	-- messages
	["Nicht genug Geld."] = "Not enough money.", ["Nicht genug Hundemarken."] = "Not enough dog tags.",
	["Noch nicht im Verkauf."] = "Not on sale yet.", ["Teleport fehlgeschlagen, versuch es nochmal."] = "Teleport failed, try again.",
	["Du liegst am Boden! Ein Teammitglied muss zu dir kommen."] = "You are down! A teammate has to reach you.",
	["Versorgungshubschrauber: Munition und Weste aufgefüllt!"] = "Supply drop: ammo and armor refilled!",
	["Wiederbelebt!"] = "Revived!",
	["Draufstellen"] = "Step on it",
	["BONUS WÄHLEN"] = "PICK BONUS",
	["Kopfschüsse machen viel mehr Schaden!"] = "Headshots do far more damage!",
	["Jetzt im SHOP stärkere Waffen kaufen!"] = "Buy stronger guns in the SHOP now!",
	["SKIP startet die nächste Welle sofort."] = "SKIP starts the next wave at once.",
	["Bleib beim Team: Am Boden hilft dir ein Freund auf."] = "Stay together: a friend can pick you up.",
	["2er"] = "2P", ["4er"] = "4P", ["6er"] = "6P",
	-- perk descriptions
	["+25% schneller nachladen"] = "+25% faster reload", ["+3 HP pro Kill"] = "+3 HP per kill", ["+30 maximale HP"] = "+30 max HP",
	["+12% Lauftempo"] = "+12% move speed", ["+25% Geld"] = "+25% money", ["+30% Magazin"] = "+30% magazine",
	["+40% Kopfschuss-Schaden"] = "+40% headshot damage",
}

-- Pieces of composed texts. Longer ones first where one contains another.
local PARTS: { { string } } = {
	{ "Wellen überlebt. Ab jetzt endlos.", "waves survived. Endless from here." },
	{ "ETWAS KOMMT IN ", "SOMETHING COMES IN " }, { " WELLEN …", " WAVES …" },
	{ "Nächste Welle in ", "Next wave in " }, { "Neustart in ", "Restart in " },
	{ "GESCHAFFT! ", "YOU DID IT! " }, { " GESCHAFFT", " CLEARED" },
	{ "Rekord: Welle ", "Best: wave " }, { " — Welle ", " — wave " }, { "WELLE ", "WAVE " }, { "Wellen: ", "Waves: " },
	{ "BESTE ÜBERLEBENDE", "TOP SURVIVORS" }, { "ÜBERRANNT", "OVERRUN" }, { "SIEG!", "VICTORY!" },
	{ "BOSSWELLE", "BOSS WAVE" }, { "BLUTMOND", "BLOOD MOON" }, { "STROMAUSFALL", "BLACKOUT" },
	{ "Hundemarken", "dog tags" }, { " Marken", " tags" }, { "ÜBERLADEN", "OVERCHARGE" }, { "ABHOLEN ", "CLAIM " },
	{ "TAG ", "DAY " }, { "STUFE ", "TIER " }, { "Saison 1: Schwarzer Regen", "Season 1: Black Rain" },
	{ "% Schaden", "% damage" }, { " Schaden", " damage" }, { " Schuss", " rounds" },
	-- upgrade rows, squad line, pass rewards
	{ "Schaden  ", "Damage  " }, { "Magazin  ", "Magazine  " }, { "Nachladen  ", "Reload  " }, { "Feuerrate  ", "Fire rate  " },
	{ "· Schwer ·", "· Hard ·" }, { "· Albtraum ·", "· Nightmare ·" }, { "Schwer  ·", "Hard  ·" }, { "Albtraum  ·", "Nightmare  ·" }, { "Toxisch", "Toxic" }, { "Blutrot", "Blood red" }, { "Waldtarn", "Forest camo" }, { "Wüstensand", "Desert" },
}

local function plain(text: string): string
	return (string.gsub(text, "%p", "%%%0"))
end

function I18n.translate(text: string): string
	local whole = EXACT[text]
	if whole then
		return whole
	end
	-- a title over its description: each line on its own
	if string.find(text, "\n", 1, true) then
		local lines = string.split(text, "\n")
		for i, line in lines do
			lines[i] = I18n.translate(line)
		end
		return table.concat(lines, "\n")
	end
	local out = text
	for _, part in PARTS do
		if string.find(out, part[1], 1, true) then
			out = string.gsub(out, plain(part[1]), (string.gsub(part[2], "%%", "%%%%")))
		end
	end
	return out
end

local function watch(o: Instance)
	if not (o:IsA("TextLabel") or o:IsA("TextButton")) then
		return
	end
	local label = o :: TextLabel
	local function apply()
		local out = I18n.translate(label.Text)
		if out ~= label.Text then
			label.Text = out
		end
	end
	apply()
	label:GetPropertyChangedSignal("Text"):Connect(apply)
end

-- Translates everything under these places, now and later.
function I18n.start(locale: string?, places: { Instance })
	if not locale or locale == "" or string.sub(locale, 1, 2) == "de" then
		return
	end
	for _, place in places do
		place.DescendantAdded:Connect(watch)
		for _, o in place:GetDescendants() do
			watch(o)
		end
	end
end

return I18n

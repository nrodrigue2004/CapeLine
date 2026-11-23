--!strict
-- Plots: the weekly villain plot (Everything Left 487, spec Update 2: "weekly villain plot"; Lane B 2026-11-22).
-- Every Monday week (the world seed's and the episodes' week, Shared.PassRules.week) the Syndicate runs one plot
-- on every server. It is a tug of war on the server: what villains do pushes it on, what heroes do pushes it back.
-- * Points: each counted action (the same keys the weekly episode counts, Server.PassService.count) is worth
--   `points[key]` to the side of the hero who did it; the plot's own incidents (`villain` / `hero` lists) are
--   worth `focus` times as much. The meter runs from -goal (foiled) to +goal (pulled off).
-- * A round ends at either end: pulled off, the plot's `event` hits the city (Config.Events) and the villains
--   who pushed it this round are paid; foiled, the heroes who pushed it back are paid (`pay`: Renown and Fame or
--   Infamy, as a mission's). Only heroes who added points this round are paid (no reward for standing about).
-- * Then `rest` seconds and the meter starts again from 0, the same plot, until the week turns.
-- The plot's state rides Workspace attributes (Plot, PlotMeter, PlotRest, PlotRounds) for every device: the
-- Episode tab's plot row (Ui.PassHud) and the toasts at a quarter, half and three quarters (Ui.Toasts "plot").
-- Every word is fixed text (no free text); robots and machines only, no real person or brand.
return {
	on = true,
	goal = 100, -- points to either end
	rest = 240, -- seconds between rounds
	focus = 3, -- the plot's own incidents count this many times
	marks = { 0.25, 0.5, 0.75 }, -- the meter's toasts (a share of the goal, either way)
	points = {
		incident = 4,
		contract = 8,
		rescue = 1,
		mission = 12,
		taskForce = 16,
		boss = 6,
	},
	pay = { renown = 1500, fame = "mission" }, -- Config.Pvp.fame's mission row, Fame for heroes, Infamy for villains
	-- the plots, one a week in turn (week % #plots + 1); villain / hero: the incident templates that count `focus`
	-- times for that side (Config.Incidents.templates); event: what hits the city when the plot is pulled off
	plots = {
		{
			id = "lightsOut",
			name = "LIGHTS OUT",
			villainText = "Tap the city's power grid and sell the dark",
			heroText = "Stop the Syndicate tapping the power grid",
			villain = { "SignalJam", "CommSabotage" },
			hero = { "TowerFire", "FallingSign" },
			event = "Blackout",
		},
		{
			id = "bigHaul",
			name = "THE BIG HAUL",
			villainText = "Empty the vaults while the city looks the other way",
			heroText = "Keep the Syndicate out of the city's vaults",
			villain = { "VaultBreach", "DepotRaid" },
			hero = { "RobotHeist", "ShieldWall" },
			event = "VaultBreach",
		},
		{
			id = "cargoGrab",
			name = "CARGO GRAB",
			villainText = "Snatch the week's shipments off the trams and docks",
			heroText = "Guard the shipments on the trams and docks",
			villain = { "CargoSnatch", "TramGrab" },
			hero = { "RunawayTram", "CraneLoad" },
			event = "TrainHijack",
		},
		{
			id = "turfWar",
			name = "TURF WAR",
			villainText = "Take the streets block by block",
			heroText = "Hold the streets against the Syndicate's crews",
			villain = { "TurfWar", "BountyHunters" },
			hero = { "CaptainWarband", "SniperNest" },
			event = "RobotRampage",
		},
		{
			id = "getaway",
			name = "THE GETAWAY",
			villainText = "Run the city's couriers ragged and get the goods out",
			heroText = "Catch the Syndicate's couriers before they get away",
			villain = { "CourierChase", "GetawayTow" },
			hero = { "RooftopChase", "GrapplerTow" },
			event = "BridgeSiege",
		},
		{
			id = "fakeFaces",
			name = "FAKE FACES",
			villainText = "Spread the copycats until nobody trusts a hero",
			heroText = "Unmask the copycats and win the city's trust back",
			villain = { "Copycat", "ShardCrate" },
			hero = { "MimicCrowd", "MedicConvoy" },
			event = "ParadeGoneWrong",
		},
		{
			id = "harbourSqueeze",
			name = "HARBOUR SQUEEZE",
			villainText = "Squeeze the harbour until it pays",
			heroText = "Keep the harbour open and its people safe",
			villain = { "CargoSnatch", "ShardCrate" },
			hero = { "WaterMain", "CatOnCrane" },
			event = "HarbourFog",
		},
		{
			id = "airRaid",
			name = "AIR RAID",
			villainText = "Hire the flying robots and own the skyline",
			heroText = "Knock the Syndicate's flying robots out of the sky",
			villain = { "RaidPrep", "CommSabotage" },
			hero = { "DroneSwarm", "BomberBarrage", "SkyAmbush" },
			event = "AirshipDrop",
		},
	},
}

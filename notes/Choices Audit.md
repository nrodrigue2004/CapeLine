# Choices Audit (2026-11-23)

nate's playtest: "the choices dont even matter either". Every story choice in missions 1-18, both sides, as it was
before this pass (what changed, would a player notice) and what it changes now. All new text is DRAFT (Claude's,
nate to approve). Data: Config.Story.choices (`result`, `later`), the scenes' `when` lines, the branches;
StoryPlan.validate refuses a `later` payoff the data does not play. Test: tests/choices_test.luau (ONLY=Choices).

Every option now also gets, right after the pick, the consequence card (YOU CHOSE, the pick, its `result`, what it
paid, "... will remember this.") and a row in the Journal's YOUR CHOICES list (the result, then each payoff once
its mission is cleared). "Notice?" is the old state.

| # | Mission | Side | Options | Before: what changed | Notice? | Now: later payoff |
|---|---|---|---|---|---|---|
| 4 | 1 Ceremony | Vigil | Pull the Kid Clear / Catch the News Crew | Crane's shout, a title or 100 Credits, rep | Barely (one shout) | Safehouse's tunnel beat: Lodestar on the kid you saved / Patch on the crew's footage |
| 4 | 1 Ceremony | Syndicate | Grab the Medal / Grab the Keycard | Crane's shout, title or 150 Credits, rep | Barely | Safehouse's tunnel beat: the medal on the news / Patch copied the keycard |
| 5 | 2 Safehouse | Vigil | Tell Your Real Name / Keep It Secret | Lodestar's reply, title or Credits | Yes, once | Framed's bridge beat: Patch on the name kept off every file / no file at all |
| 5 | 2 Safehouse | Syndicate | Take the Deal / Demand a Bigger Cut | The Chairman's reply, title or Credits | Yes, once | Framed's bridge beat: the Chairman on your hidden face / earning the cut |
| 1 | 3 Framed | Vigil | Save the Bridge / Chase the Fake | Branch: stop the train / chase Radiant; 2 SP | Yes (the next step) | The Copy: no ambush / Radiant's drones followed you (a fight); the scan beat says why |
| 1 | 3 Framed | Syndicate | Grab the Data Core / Grab the Cash | Branch: chase for the core / crack the van; 2 SP | Yes | The Copy: core scrambles scanners / the van's tracker brings guards (a fight) |
| 3 | 4 The Copy | Vigil | Spare the Core / Destroy It | Rep; Destroy lights Live's arena (cosmetic); 2 SP | Hardly (no line; the crackle is subtle) | The Signal's on-air beat: the core showed Patch the signal path / no more copies |
| 3 | 4 The Copy | Syndicate | Reprogram It / Sell It | Reprogram: the Echo Drone (cosmetic); 2 SP | Reprogram yes, Sell no | The Signal's on-air beat: the drone cracked the door codes / the buyer keeps your face |
| 2 | 5 The Signal | Vigil | Trust Her / Test Her | Branch: none / an ambush; 2 SP | Test yes, Trust no | Live's opening: the insider sent the producer / stopped answering |
| 2 | 5 The Signal | Syndicate | Share the Feed / Hold It for Ransom | Rep only (branch none/none) | No | Live: no guards / Crane's guards hunt the ransom crew (a fight); Live's opening line |
| 6 | 6 Live | Vigil | Show Your Face / Keep the Mask On | Patch's line, title or Credits | Yes, once | The act1 news: Crane on your face / your mask; Most Wanted's opening |
| 6 | 6 Live | Syndicate | Threaten Crane / Sell the Footage | Patch's line, title or Credits | Yes, once | The act1 news: Crane answers the threat / the seller; Most Wanted's opening |
| 7 | 7 Most Wanted | Vigil | Through the Tunnels / Across the Roofs | Branch: tunnel fight / turret roofs; Patch's line | Yes | The Line's opening: a tunnel family's map / the guards doubled |
| 7 | 7 Most Wanted | Syndicate | Recruit Them / Let Them Go, Owing You | The Chairman's line only (no branch) | Barely | The Line's opening: recruits on watch / a Spark who owes you opened the door |
| 8 | 8 The Line | Vigil | Blow Up the Line / Leave It Running | Branch: plant charges / none; Patch's line | Yes | The Archive's opening: scrap bots only / trackers show the fakes |
| 8 | 8 The Line | Syndicate | Hand It to the Chairman / Sell It Yourself | The Chairman's line (branch none/none) | Barely | The Archive's opening: the Chairman's faces next week / he remembers you sold it |
| 9 | 9 The Archive | Vigil | Tell Lodestar / Wait Until You're Sure | Patch's line | Barely | The Old Grounds' opening: Lodestar hasn't slept / still doesn't know |
| 9 | 9 The Archive | Syndicate | Give It to the Chairman / Keep a Copy | The Chairman's line | Barely | The Old Grounds' opening: the file on his desk / he knows about your copy |
| 10 | 10 The Old Grounds | Vigil | Save June's Record / Shut It Down | Branch: guard the projector / smash it | Yes | Confession's opening: Lodestar watched the record / thanks you for shutting it down |
| 10 | 10 The Old Grounds | Syndicate | Take the Spark Tech / Wreck It | Branch: load it / wreck it | Yes | Confession's opening: Lodestar's warning / his thanks |
| 11 | 11 Confession | Vigil | Stand by Him / Step Away for a While | Lodestar's reply | Barely | Stolen Light's opening: Lodestar behind you / came alone |
| 11 | 11 Confession | Syndicate | Keep the Secret / Leak It to the News | Patch's line | Barely | Stolen Light's opening: leverage gone / your leak forced Crane's hand |
| 12 | 12 Stolen Light | Vigil | Chase Crane / Shield the Crowd | Branch: chase the drone / hold the rings | Yes | The act2 news (Crane on your pick); Taken's opening: the flight log / sightings from the crowd |
| 12 | 12 Stolen Light | Syndicate | Raid His Office / Free Our Member | Branch: search the office / break the cage | Yes | The act2 news; Taken's opening: the lab plans / the freed member's map |
| 13 | 13 Taken | Vigil | Free the Prisoners First / Destroy the Cells First | Branch: hold the door / smash the racks | Yes | Uneasy Truce: freed prisoners keep watch / collector drones (a fight); the opening says why |
| 13 | 13 Taken | Syndicate | Steal the Spark Cells / Free Your Own People | Branch: load the van / break the pen | Yes | Uneasy Truce: collectors want the cells (a fight) / your people guard the stairs |
| 14 | 14 Uneasy Truce | Vigil | Share Patch's Intel / Hold Some Back | Patch's line only | Barely | Guardian Protocol's opening: Syndicate crews help / the held maps pay off |
| 14 | 14 Uneasy Truce | Syndicate | Honour the Truce / Plan a Betrayal | Vanta's line only | Barely | Guardian Protocol's opening: Vanta keeps the truce / marks the Vigil's safehouses |
| 15 | 15 Guardian Protocol | Vigil | Defend the Hospital / Defend the School | Branch: two holds | Yes (the place) | Hero Hall's opening: the nurses cheer / the kids' banner |
| 15 | 15 Guardian Protocol | Syndicate | Defend Your Hideout / Loot While They're Busy | Branch: hold / loot | Yes | Hero Hall's opening: every crew behind you / new toys from the tills |
| 16 | 16 Hero Hall | Vigil | Spare Their Cores / Destroy Their Cores | Branch: two finds | Yes | The Core's opening: Lodestar on the spared / smashed cores |
| 16 | 16 Hero Hall | Syndicate | Reprogram One / Melt Them for Parts | Branch: reprogram / melt | Yes | The Core's opening: Skylance circles for you / nothing left but the core |
| 17 | 17 The Core | Vigil | Take His Star Emblem / Leave It With Him | Branch: two finds | Yes, once | Become One's opening: the star glows in your pocket / shines where he stood |
| 17 | 17 The Core | Syndicate | Snatch a Stolen Spark / Let It Go | Branch: two finds | Yes, once | Become One's opening: Vanta on the humming Spark / sentimental |
| 18 | 18 Become One | Vigil | Show Him June's Message / Just Finish the Fight | The ending scene's first line | Yes | The act3 news: Silas asks for a radio / never heard the message |
| 18 | 18 Become One | Syndicate | Keep the Crane Name / Put Your Own Name Up | The ending scene's line | Yes | The act3s news: the name isn't his / learn your name |

Gaps left for nate (not built here): a world change in the open city (a bridge open or damaged, a crowd that cheers
or flees) and offers only one pick unlocks (contracts, side quests) need new systems or art; the payoffs above reuse
what already works (camera-beat `when` lines, branch steps, the ending broadcast, the result card, the Journal).

# Pre-release audit (2026-12-22, gaps156)

nate 2026-12-22: "before i release both games lets just do an animation audit, "feel" audit, sfx, vfx. UI audit", "maybe audit other stuff too". Capeline's half; what was checked headlessly and what changed.

| Area | Checked | Result |
|---|---|---|
| Sound | all 792 sound rows resolve to our own recordings (no stock Roblox sound); every power move's cast and hit (226 moves), every weapon look's swing and hit (40 looks, 80 rows), every juice action (70) | complete; hits made more ferocious (louder, layered, Combat group low boost and grit) |
| Impacts on things | hits on walls that break nothing, big hits on walls and ground, ground marks, street things knocked loose | were silent or faint; now each has an impact sound (misses into the air stay silent, nate) |
| Animation | 673 uploaded animation ids, none missing; every power move's cast clip exists and samples | complete |
| Effects | every power path has its effect plan; the prologue's knocks threw robot scrap | prologue debris is now the surface's own pieces (gaps155) |
| Prologue | nate's notes: choice not shown, jumps into a building, untextured debris, camera in a train car, Crane zoom | fixed in gaps153 to gaps155 |
| UI | HUD, gear, shop and settings at phone (844 x 390) and PC sizes; phone UiSim checks (7,610) | shop pack cards listed up to 6 piece names on PC: now 3 everywhere |
| Campaign | tests/audit_run.luau (missions, side quests, prologue routes, names, sites) | 0 findings |

Only Studio can prove: how the new hit layers sound at full mix, and the impact sounds' levels in a busy fight (Tasks 4449, 4450).

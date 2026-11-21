# Weapon Fx Audit

The effects-distinctness pass (2026-11-21, nate's Everything Left 749 and pillar 750: "weapons across the same category
have very similar looking attacks/effects"). Made by `lune run tests/weapon_fx_audit.luau <out.md>`: for every weapon
move it lists the look (colour, piece, mark, words, sound), the CombatFx shape, the WeaponSigFx signature and its
recipe, the particles on the cast and on each hit, the screen moment (cine = impact frames on the V's first hit) and the
cast clip, then groups the moves that read the same. tests/weapon_fx_test.luau keeps the groups empty.

## Before (a8238d72)

Weapons 1-36 had no signatures: a move drew only its shape (arc, dash, line, nova...) in its family's look, so every
sword-family weapon (Sword, Katana, Hand Axe, Dagger, Twin Blades, Claws, Sai, Nunchucks, Sword and Shield) swung the
same pale-blue "edge" arcs, every gun the same cyan "shot" tracers, every exotic the same pink "tether".
Samey groups: 36 inside a weapon, 38 inside a category, 32 across all (same drawing + particles + clip).

#### Inside one weapon: same look + shape + sig recipe + particles
- `Bare Fists | fists arc - -`: Bare Fists M1, Bare Fists Z, Bare Fists X
- `Martial Arts | fists arc - -`: Martial Arts M1, Martial Arts X
- `Power Gauntlets | fists arc - -`: Power Gauntlets M1, Power Gauntlets X
- `Strikers | fists arc - -`: Strikers M1, Strikers Z, Strikers X
- `Sword | edge arc/blade - -`: Sword M1, Sword X
- `Hand Axe | edge arc/blade - -`: Hand Axe M1, Hand Axe C
- `Mace | blunt arc - -`: Mace M1, Mace Z, Mace X
- `Baton | blunt arc - -`: Baton M1, Baton Z, Baton X
- `Dagger | edge arc/blade - -`: Dagger M1, Dagger X
- `Dagger | edge dash/blade - -`: Dagger Z, Dagger V
- `Greatsword | heavy arc/blade - -`: Greatsword M1, Greatsword Z
- `Greatsword | heavy line/blade - -`: Greatsword X, Greatsword V
- `Great Axe | heavy line/blade - -`: Great Axe X, Great Axe V
- `Warhammer | blunt arc - -`: Warhammer M1, Warhammer Z
- `Warhammer | blunt nova - -`: Warhammer C, Warhammer V
- `Spear | pole arc - -`: Spear M1, Spear C
- `Spear | pole dash - -`: Spear Z, Spear V
- `Scythe | heavy arc/blade - -`: Scythe M1, Scythe Z
- `Bo Staff | pole arc - -`: Bo Staff M1, Bo Staff C
- `Twin Blades | edge dash/blade - -`: Twin Blades Z, Twin Blades V
- `Claws | edge dash/blade - -`: Claws Z, Claws V
- `Sai | edge arc/blade - -`: Sai M1, Sai X
- `Tonfa | blunt arc - -`: Tonfa M1, Tonfa V
- `Nunchucks | edge arc - -`: Nunchucks M1, Nunchucks Z
- `Nunchucks | edge arc/channel - -`: Nunchucks X, Nunchucks V
- `Tower Shield | shield buff - -`: Tower Shield Z, Tower Shield X
- `Blaster Pistol | shot bolt - -`: Blaster Pistol M1, Blaster Pistol C
- `Blaster Pistol | shot line - -`: Blaster Pistol Z, Blaster Pistol V
- `Blaster Rifle | shot bolt - -`: Blaster Rifle M1, Blaster Rifle C
- `Blaster Rifle | shot line - -`: Blaster Rifle Z, Blaster Rifle V
- `Bow | arrow bolt - -`: Bow M1, Bow C
- `Crossbow | arrow bolt - -`: Crossbow M1, Crossbow X, Crossbow C
- `Crossbow | arrow line - -`: Crossbow Z, Crossbow V
- `Arm Cannon | shot bolt - -`: Arm Cannon M1, Arm Cannon X
- `Throwing Stars | thrown chain - -`: Throwing Stars X, Throwing Stars V
- `Yo-yo | tether arc - -`: Yo-yo M1, Yo-yo X

#### Inside one category: same look + shape + sig recipe + particles
- `fists | fists arc - -`: Bare Fists M1, Bare Fists Z, Bare Fists X, Martial Arts M1, Martial Arts X, Power Gauntlets M1, Power Gauntlets X, Strikers M1, Strikers Z, Strikers X
- `fists | fists dash - -`: Bare Fists C, Martial Arts C, Strikers C
- `fists | fists nova - -`: Bare Fists V, Power Gauntlets V, Strikers V
- `one | edge arc/blade - -`: Sword M1, Sword X, Katana M1, Hand Axe M1, Hand Axe C, Dagger M1, Dagger X
- `one | edge dash/blade - -`: Sword Z, Katana Z, Dagger Z, Dagger V
- `one | edge line/blade - -`: Sword C, Katana C, Hand Axe X
- `one | blunt arc - -`: Mace M1, Mace Z, Mace X, Baton M1, Baton Z, Baton X
- `one | blunt nova - -`: Mace V, Baton V
- `two | heavy arc/blade - -`: Greatsword M1, Greatsword Z, Great Axe M1, Scythe M1, Scythe Z
- `two | heavy line/blade - -`: Greatsword X, Greatsword V, Great Axe X, Great Axe V
- `two | heavy arc/blade/channel - -`: Greatsword C, Great Axe Z, Scythe X
- `two | blunt arc - -`: Warhammer M1, Warhammer Z
- `two | blunt nova - -`: Warhammer C, Warhammer V
- `two | pole arc - -`: Spear M1, Spear C, Bo Staff M1, Bo Staff C
- `two | pole dash - -`: Spear Z, Spear V, Bo Staff Z
- `two | pole line - -`: Spear X, Bo Staff V
- `dual | edge arc/blade - -`: Twin Blades M1, Claws M1, Sai M1, Sai X
- `dual | edge dash/blade - -`: Twin Blades Z, Twin Blades V, Claws Z, Claws V
- `dual | edge arc/blade/channel - -`: Twin Blades X, Claws C
- `dual | edge buff - -`: Claws X, Sai Z
- `dual | blunt arc - -`: Tonfa M1, Tonfa V
- `dual | edge arc - -`: Nunchucks M1, Nunchucks Z
- `dual | edge arc/channel - -`: Nunchucks X, Nunchucks V
- `shield | shield arc - -`: Round Shield M1, Tower Shield M1
- `shield | shield buff - -`: Round Shield Z, Tower Shield Z, Tower Shield X
- `shield | shield dash - -`: Round Shield X, Tower Shield C
- `shield | shield nova - -`: Round Shield V, Tower Shield V
- `ranged | shot bolt - -`: Blaster Pistol M1, Blaster Pistol C, Twin Blasters M1, Blaster Rifle M1, Blaster Rifle C, Arm Cannon M1, Arm Cannon X
- `ranged | shot line - -`: Blaster Pistol Z, Blaster Pistol V, Blaster Rifle Z, Blaster Rifle V, Arm Cannon V
- `ranged | shot cone - -`: Blaster Pistol X, Twin Blasters C, Blaster Rifle X, Arm Cannon Z
- `ranged | shot nova - -`: Twin Blasters Z, Arm Cannon C
- `ranged | arrow bolt - -`: Bow M1, Bow C, Crossbow M1, Crossbow X, Crossbow C
- `ranged | arrow line - -`: Bow Z, Crossbow Z, Crossbow V
- `ranged | thrown chain - -`: Throwing Stars X, Throwing Stars V
- `exotic | tether arc - -`: Chain Whip M1, Yo-yo M1, Yo-yo X, Rope Dart M1
- `exotic | tether bolt - -`: Chain Whip Z, Yo-yo C, Rope Dart Z
- `exotic | tether dash - -`: Chain Whip C, Yo-yo Z
- `exotic | tether arc/channel - -`: Chain Whip V, Rope Dart X

#### Across every weapon: same sig recipe + particles + cast clip
- `all | - - rush`: Bare Fists C, Claws V, Tonfa C, Nunchucks C
- `all | - - groundPound`: Bare Fists V, Power Gauntlets V, Mace V, Warhammer C
- `all | - - sweepKick`: Martial Arts X, Bo Staff C
- `all | - - flurryBurst`: Martial Arts V, Nunchucks V
- `all | - - slash`: Sword M1, Hand Axe M1, Twin Blades M1, Sword and Shield M1
- `all | - - iaiDash`: Sword Z, Katana Z, Twin Blades Z
- `all | - - crescent`: Sword C, Katana C, Sword and Shield V
- `all | - - spin`: Sword V, Mace C, Greatsword C, Claws C, Tonfa X
- `all | - - throw`: Hand Axe Z, Baton C, Boomerang M1
- `all | - - spinThrow`: Hand Axe V, Boomerang V
- `all | - - wideSweep`: Baton X, Greatsword Z, Spear C
- `all | - - stab`: Dagger M1, Sai M1
- `all | - - fanThrow`: Dagger C, Throwing Stars Z, Boomerang C
- `all | - - flipStrike`: Dagger V, Twin Blades V
- `all | - - heavy`: Greatsword M1, Great Axe M1, Warhammer M1
- `all | - - groundSplit`: Greatsword V, Great Axe X
- `all | - - grimSpin`: Great Axe Z, Scythe X, Twin Blades X
- `all | - - thrust`: Spear M1, Bo Staff M1
- `all | - - vault`: Spear Z, Bo Staff Z
- `all | - - twinToss`: Twin Blades C, Sai C
- `all | - - whirlChain`: Nunchucks X, Rope Dart X
- `all | - - shieldUp`: Round Shield Z, Tower Shield Z, Sword and Shield Z
- `all | - - shieldCharge`: Round Shield X, Tower Shield C
- `all | - - bulwarkSlam`: Round Shield V, Tower Shield V
- `all | - - shove`: Tower Shield M1, Sword and Shield X
- `all | - - shot`: Blaster Pistol M1, Twin Blasters M1
- `all | - - chargeShot`: Blaster Pistol Z, Blaster Rifle Z, Crossbow Z
- `all | - - spreadShot`: Blaster Pistol X, Blaster Rifle X, Crossbow X, Arm Cannon Z
- `all | - - megaBeam`: Blaster Pistol V, Arm Cannon V
- `all | - - cannonShot`: Blaster Rifle C, Crossbow C, Arm Cannon M1
- `all | - - railshot`: Blaster Rifle V, Crossbow V
- `all | - - sideThrow`: Throwing Stars X, Boomerang Z

Samey groups: 36 inside a weapon, 38 inside a category, 32 across all.


## After

Every weapon has its own look (25 new looks; the 11 old ones kept, one weapon each) and every move its own sig drawn by
one of 67 recipes. Samey groups: 0 inside a weapon, 0 inside a category, 0 across all.

| id | weapon | key | move | look | shape | sig (recipe) | particles | hit | screen | clip |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Bare Fists | M1 | Jab Combo | fists | arc | fistJab (pop) | hitspark |  | - | jab |
| 1 | Bare Fists | Z | Haymaker | fists | arc | haymaker (bonk) | dust+hitspark+shock | hitstar | - | haymaker |
| 1 | Bare Fists | X | Grab Slam | fists | arc | grabSlam (dent) | dust+rock | dust | - | grabSlam |
| 1 | Bare Fists | C | Rush Combo | fists | dash | rushCombo (streak) | dust+hitspark |  | - | rush |
| 1 | Bare Fists | V | Ground Slam | fists | nova | groundSlam (quake) | dust+rock+shock | hitstar | cine | groundPound |
| 2 | Martial Arts | M1 | Strike Chain | kata | arc | strikeChain (needle) | photon |  | - | palmJab |
| 2 | Martial Arts | Z | Counter Stance | kata | buff | counterStance (sigil) | glyph+wisp |  | - | counterStance |
| 2 | Martial Arts | X | Sweep Kick | kata | arc | sweepKick (sweep) | dust |  | - | sweepKick |
| 2 | Martial Arts | C | Flying Kick | kata | dash | flyingKick (comet) | ember+shock |  | - | flyingKick |
| 2 | Martial Arts | V | Hundred Fists | kata | arc/channel | hundredFists (barrage) | hitspark+photon |  | cine | flurryBurst |
| 3 | Power Gauntlets | M1 | Heavy Jabs | gauntlet | arc | heavyJab (piston) | eqspark+shock |  | - | heavyJab |
| 3 | Power Gauntlets | Z | Shock Punch | gauntlet | line | shockPunch (ray) | crackle+eqspark+shock |  | - | powerPunch |
| 3 | Power Gauntlets | X | Uppercut | gauntlet | arc | uppercut (pillar) | crackle+eqspark |  | - | uppercut |
| 3 | Power Gauntlets | C | Shockwave | gauntlet | cone | shockwave (ripple) | eqspark+ripple |  | - | doubleFist |
| 3 | Power Gauntlets | V | Ground Pound | gauntlet | nova | gauntletPound (crater) | crackle+dust+rock | hitspark | cine | groundPound |
| 4 | Strikers | M1 | Kick Combo | striker | arc | kickCombo (slash) | ember+flame |  | - | frontKick |
| 4 | Strikers | Z | Spinning Launcher | striker | arc | launcher (twister) | ember+flame |  | - | dragonRise |
| 4 | Strikers | X | Axe Kick | striker | arc | axeKick (chop) | dust+ember+scorch |  | - | axeKick |
| 4 | Strikers | C | Knee Rush | striker | dash | kneeRush (ram) | dust+flame |  | - | kneeRush |
| 4 | Strikers | V | Tornado Kick | striker | nova | tornadoKick (spinring) | dust+ember+flame | hitstar | cine | tornadoKick |
| 5 | Sword | M1 | Sword Combo | edge | arc/blade | swordCombo (slash) | hitspark+slash |  | - | slash |
| 5 | Sword | Z | Dash Cut | edge | dash/blade | dashCut (streak) | shard+slash |  | - | iaiDash |
| 5 | Sword | X | Rising Slash | edge | arc/blade | risingSlash (pillar) | shard+slash |  | - | risingCut |
| 5 | Sword | C | Blade Wave | edge | line/blade | bladeWave (wave) | shard+slash |  | - | crescent |
| 5 | Sword | V | Whirl Strike | edge | nova/blade | whirlStrike (spinring) | dust+hitspark+slash |  | flash | spin |
| 6 | Katana | M1 | Iai Combo | katana | arc/blade | iaiCombo (thincut) | petal |  | - | iaiDraw |
| 6 | Katana | Z | Quick Draw | katana | dash/blade | quickDraw (flashstep) | petal+slash |  | - | iaiDash |
| 6 | Katana | X | Sheathe Counter | katana | buff | sheatheCounter (glint) | mirrorglint+petal |  | - | sheathe |
| 6 | Katana | C | Crescent Cut | katana | line/blade | crescentCut (wave) | petal+slash |  | - | crescent |
| 6 | Katana | V | Thousand Cuts | katana | arc/blade/channel | thousandCuts (cutstorm) | petal+slash |  | slash | cutStorm |
| 7 | Hand Axe | M1 | Chop Combo | hatchet | arc/blade | chopCombo (chop) | chip |  | - | slash |
| 7 | Hand Axe | Z | Axe Throw | hatchet | bolt | axeThrow (spinner) | chip | chip | - | throw |
| 7 | Hand Axe | X | Recall Strike | hatchet | line/blade | axeRecall (comeback) | chip+slash |  | - | recall |
| 7 | Hand Axe | C | Rending Chop | hatchet | arc/blade | rendingChop (xcut) | chip+hitspark |  | - | rend |
| 7 | Hand Axe | V | Splinter Storm | hatchet | chain | splinterStorm (pellets) | chip+dust | chip | cine | spinThrow |
| 8 | Mace | M1 | Mace Combo | blunt | arc | maceCombo (bonk) | chime+hitspark |  | - | blunt |
| 8 | Mace | Z | Staggering Blow | blunt | arc | staggerBlow (dent) | dust+star | star | - | smashDown |
| 8 | Mace | X | Guard Breaker | blunt | arc | guardBreaker (shatter) | hardlight+shard |  | - | guardSmash |
| 8 | Mace | C | Spin Smash | blunt | arc/channel | spinSmash (orbiters) | dust+hitspark |  | - | spin |
| 8 | Mace | V | Quake Strike | blunt | nova | quakeStrike (quake) | dust+rock+scorch | hitstar | cine | groundPound |
| 9 | Baton | M1 | Baton Combo | baton | arc | batonCombo (zap) | crackle+spark |  | - | batonTap |
| 9 | Baton | Z | Stun Tap | baton | arc | stunTap (needle) | bolt+crackle | crackle+star | - | thrustOne |
| 9 | Baton | X | Crowd Sweep | baton | arc | crowdSweep (slash) | crackle+spark |  | - | wideSweep |
| 9 | Baton | C | Shock Throw | baton | chain | shockThrow (spinner) | bolt | crackle | - | throw |
| 9 | Baton | V | Riot Ring | baton | nova | riotRing (fence) | crackle+shock+spark |  | cine | ringSpin |
| 10 | Dagger | M1 | Stab Combo | dagger | arc/blade | stabCombo (needle) | gloom |  | - | stab |
| 10 | Dagger | Z | Vanish Step | dagger | dash/blade | vanishStep (smokebomb) | gloom+puff |  | - | vanish |
| 10 | Dagger | X | Backstab | dagger | arc/blade | backstab (pierce) | gloom+voidmote |  | - | backstab |
| 10 | Dagger | C | Fan of Knives | dagger | cone | fanKnives (fanout) | gloom+shard |  | - | fanThrow |
| 10 | Dagger | V | Shadow Flurry | dagger | dash/blade | shadowFlurry (ghosts) | gloom+slash |  | cine | flipStrike |
| 11 | Greatsword | M1 | Cleave Combo | heavy | arc/blade | cleaveCombo (slash) | dust+slash |  | - | heavy |
| 11 | Greatsword | Z | Wide Sweep | heavy | arc/blade | wideSweep (sweep) | dust+slash |  | - | wideSweep |
| 11 | Greatsword | X | Charged Overhead | heavy | line/blade | chargedOverhead (chop) | dust+rock+shock |  | - | chargedOver |
| 11 | Greatsword | C | Spin Cleave | heavy | arc/blade/channel | spinCleave (spinring) | dust+slash |  | - | spin |
| 11 | Greatsword | V | Earth Splitter | heavy | line/blade | earthSplitter (fissure) | dust+rock+scorch |  | flash | groundSplit |
| 12 | Great Axe | M1 | Hew Combo | greataxe | arc/blade | hewCombo (xcut) | flake+shard |  | - | heavy |
| 12 | Great Axe | Z | Spinning Cleave | greataxe | arc/blade/channel | frostSpin (twister) | flake+polar |  | - | grimSpin |
| 12 | Great Axe | X | Ground Split | greataxe | line/blade | iceSplit (pins) | flake+shard |  | - | groundSplit |
| 12 | Great Axe | C | Leaping Chop | greataxe | dash/blade | leapChop (comet) | dust+flake |  | - | leapChop |
| 12 | Great Axe | V | Executioner | greataxe | line/blade | executioner (guillotine) | dust+flake+shard |  | flash | executioner |
| 13 | Warhammer | M1 | Hammer Combo | warhammer | arc | hammerCombo (bonk) | crackle+dust |  | - | heavy |
| 13 | Warhammer | Z | Uplift | warhammer | arc | uplift (pillar) | dust+rock |  | - | uplift |
| 13 | Warhammer | X | Hurl Hammer | warhammer | bolt | hammerHurl (spinner) | bolt+crackle | crackle+dust | - | hammerToss |
| 13 | Warhammer | C | Shock Slam | warhammer | nova | shockSlam (quake) | crackle+dust+ripple |  | - | groundPound |
| 13 | Warhammer | V | Meteor Hammer | warhammer | nova | meteorHammer (meteor) | bolt+dust+rock |  | flash | meteorHammer |
| 14 | Spear | M1 | Thrust Combo | pole | arc | thrustCombo (needle) | shard |  | - | thrust |
| 14 | Spear | Z | Vault Strike | pole | dash | vaultStrike (vault) | dust+wisp |  | - | vault |
| 14 | Spear | X | Pierce | pole | line | pierce (ray) | shard+slash |  | - | pierce |
| 14 | Spear | C | Spear Sweep | pole | arc | spearSweep (gale) | slash+wisp |  | - | wideSweep |
| 14 | Spear | V | Skewer Charge | pole | dash | skewerCharge (ram) | shard+wisp |  | cine | charge2 |
| 15 | Scythe | M1 | Reap Combo | scythe | arc/blade | reapCombo (slash) | voidmote+wisp |  | - | reap |
| 15 | Scythe | Z | Reaping Pull | scythe | arc/blade | reapingPull (vacuum) | implode+wisp |  | - | soulHook |
| 15 | Scythe | X | Grim Spin | scythe | arc/blade/channel | grimSpin (orbiters) | slash+wisp |  | - | grimSpin |
| 15 | Scythe | C | Soul Hook | scythe | bolt | soulHook (links) | glyph+wisp |  | - | fireWhip |
| 15 | Scythe | V | Harvest | scythe | nova/blade | harvest (reap) | soulfire+wisp |  | flash | harvest |
| 16 | Bo Staff | M1 | Staff Combo | staff | arc | staffCombo (piston) | photon+ripple |  | - | thrust |
| 16 | Bo Staff | Z | Pole Vault | staff | dash | poleVault (streak) | dust+photon |  | - | vault |
| 16 | Bo Staff | X | Windmill | staff | arc/channel | windmill (windmill) | dust+photon+ripple |  | - | staffSpin |
| 16 | Bo Staff | C | Sweep the Leg | staff | arc | sweepLeg (ripple) | dust+ripple |  | - | sweepKick |
| 16 | Bo Staff | V | Dragon Staff | staff | line | dragonStaff (serpent) | ember+photon |  | cine | dragonStaff |
| 17 | Twin Blades | M1 | Flurry | twin | arc/blade | twinFlurry (slash) | slash |  | - | slash |
| 17 | Twin Blades | Z | Cross Dash | twin | dash/blade | crossDash (xcut) | mirrorglint+slash |  | - | iaiDash |
| 17 | Twin Blades | X | Whirlwind | twin | arc/blade/channel | whirlwind (spinring) | hitspark+slash |  | - | grimSpin |
| 17 | Twin Blades | C | Blade Toss | twin | chain/blade | bladeToss (spinner) | shard+slash | shard | - | twinToss |
| 17 | Twin Blades | V | Phantom Rush | twin | dash/blade | phantomRush (ghosts) | mirrorglint+slash |  | slash | flipStrike |
| 18 | Claws | M1 | Rake Combo | claws | arc/blade | rakeCombo (rake) | fur+slash |  | - | rake |
| 18 | Claws | Z | Pounce | claws | dash/blade | pounce (comet) | dust+fur |  | - | pounce |
| 18 | Claws | X | Frenzy | claws | buff | frenzy (aura) | ember+fur |  | - | frenzy |
| 18 | Claws | C | Shred | claws | arc/blade/channel | shred (cutstorm) | fur+slash |  | - | spin |
| 18 | Claws | V | Primal Rend | claws | dash/blade | primalRend (fissure) | dust+fur+rock |  | cine | rush |
| 19 | Sai | M1 | Sai Combo | sai | arc/blade | saiCombo (needle) | mirrorglint+shard |  | - | stab |
| 19 | Sai | Z | Catch | sai | buff | saiCatch (guard) | hardlight+mirrorglint |  | - | saiCatch |
| 19 | Sai | X | Disarm | sai | arc/blade | disarm (shatter) | chip+shard |  | - | disarm |
| 19 | Sai | C | Pin Toss | sai | chain | pinToss (pins) | shard | shard | - | twinToss |
| 19 | Sai | V | Pinning Storm | sai | cone | pinningStorm (rain) | dust+shard | dust | cine | pinStorm |
| 20 | Tonfa | M1 | Tonfa Combo | tonfa | arc | tonfaCombo (pop) | hitspark+ripple |  | - | tonfaJab |
| 20 | Tonfa | Z | Guard Stance | tonfa | buff | guardStance (sigil) | hex+rune |  | - | tonfaGuard |
| 20 | Tonfa | X | Spinning Strikes | tonfa | arc/channel | spinStrikes (orbiters) | eqspark+hitspark |  | - | spin |
| 20 | Tonfa | C | Jab Rush | tonfa | dash | jabRush (streak) | eqspark+hitspark |  | - | rush |
| 20 | Tonfa | V | Twin Hammer | tonfa | arc | twinHammer (quake) | dust+hitstar+rock |  | cine | twinHammer |
| 21 | Nunchucks | M1 | Chuck Chain | chucks | arc | chuckChain (lash) | hitspark+photon |  | - | chuck |
| 21 | Nunchucks | Z | Juggle | chucks | arc | juggle (pillar) | photon+star | star | - | juggle |
| 21 | Nunchucks | X | Whirl Chain | chucks | arc/channel | whirlChain (windmill) | photon+ripple |  | - | whirlChain |
| 21 | Nunchucks | C | Snap Dash | chucks | dash | snapDash (flashstep) | mirrorglint+photon |  | - | rush |
| 21 | Nunchucks | V | Dragon Flurry | chucks | arc/channel | dragonFlurry (barrage) | ember+photon |  | cine | flurryBurst |
| 22 | Round Shield | M1 | Shield Bash | shield | arc | shieldBash (bonk) | hitspark+ripple |  | - | shieldBash |
| 22 | Round Shield | Z | Brace Up | shield | buff | braceUp (guard) | hardlight+hex |  | - | shieldUp |
| 22 | Round Shield | X | Bull Rush | shield | dash | bullRush (ram) | dust+hitspark |  | - | shieldCharge |
| 22 | Round Shield | C | Ricochet Disc | shield | chain | ricochetDisc (spinner) | spark | hitspark | - | shieldThrow |
| 22 | Round Shield | V | Bulwark Slam | shield | nova | bulwarkSlam (bulwark) | dust+rock+shock |  | cine | bulwarkSlam |
| 23 | Tower Shield | M1 | Shield Shove | tower | arc | shieldShove (ripple) | dust+hardlight |  | - | shove |
| 23 | Tower Shield | Z | Wall Up | tower | buff | wallUp (rampart) | hardlight |  | - | shieldUp |
| 23 | Tower Shield | X | Cover Allies | tower | buff | coverAllies (dome) | hardlight+hexmote |  | - | coverAllies |
| 23 | Tower Shield | C | Ram | tower | dash | ram (streak) | dust+rock |  | - | shieldCharge |
| 23 | Tower Shield | V | Fortress Slam | tower | nova | fortressSlam (fence) | dust+hardlight+rock |  | cine | bulwarkSlam |
| 24 | Sword and Shield | M1 | Slash and Bash | knight | arc/blade | slashBash (slash) | hitspark+slash+star |  | - | slash |
| 24 | Sword and Shield | Z | Block Stance | knight | buff | blockStance (sigil) | glyph+star |  | - | shieldUp |
| 24 | Sword and Shield | X | Shield Bash | knight | arc | knightBash (pop) | ripple+star |  | - | shove |
| 24 | Sword and Shield | C | Lunge | knight | dash/blade | lunge (comet) | photon+star |  | - | thrustLunge |
| 24 | Sword and Shield | V | Valor Strike | knight | line/blade | valorStrike (wave) | glow+slash+star |  | flash | crescent |
| 25 | Blaster Pistol | M1 | Quick Shot | shot | bolt | quickShot (muzzle) | spark |  | - | shot |
| 25 | Blaster Pistol | Z | Charged Shot | shot | line | chargedShot (charge) | implode+plasma |  | - | chargeShot |
| 25 | Blaster Pistol | X | Spread Shot | shot | cone | spreadShot (pellets) | photon+spark |  | - | spreadShot |
| 25 | Blaster Pistol | C | Stun Round | shot | bolt | stunRound (zap) | bolt+crackle | star | - | quickDraw |
| 25 | Blaster Pistol | V | Overcharge Beam | shot | line | overchargeBeam (ray) | plasma+shock+spark |  | flash | megaBeam |
| 26 | Twin Blasters | M1 | Twin Shots | twinGun | bolt | twinShots (muzzle) | ember+puff |  | - | shot |
| 26 | Twin Blasters | Z | Spin Volley | twinGun | nova | spinVolley (spinring) | ember+spark |  | - | spinVolley |
| 26 | Twin Blasters | X | Run and Gun | twinGun | dash | runGun (streak) | ember+smoke |  | - | runGun |
| 26 | Twin Blasters | C | Crossfire | twinGun | cone | crossfire (xcut) | ember+hitspark |  | - | crossfire |
| 26 | Twin Blasters | V | Bullet Storm | twinGun | field | bulletStorm (cyclone) | ember+spark |  | cine | bulletStorm |
| 27 | Blaster Rifle | M1 | Rifle Shot | rifle | bolt | rifleShot (needle) | photon |  | - | rifleShot |
| 27 | Blaster Rifle | Z | Charged Shot | rifle | line | rifleCharge (scope) | glow+photon |  | - | chargeShot |
| 27 | Blaster Rifle | X | Scatter Round | rifle | cone | scatterRound (fanout) | photon+spark |  | - | spreadShot |
| 27 | Blaster Rifle | C | Concussion Round | rifle | bolt | concussionRound (blast) | shock+smoke |  | - | cannonShot |
| 27 | Blaster Rifle | V | Railshot | rifle | line | railshot (ray) | photon+shock+spark |  | slash | railshot |
| 28 | Bow | M1 | Arrow | arrow | bolt | arrowShot (arrow) | feather |  | - | bowDraw |
| 28 | Bow | Z | Power Shot | arrow | line | powerShot (comet) | feather+shock |  | - | powerDraw |
| 28 | Bow | X | Split Arrow | arrow | cone | splitArrow (split) | feather+glitter |  | - | splitArrow |
| 28 | Bow | C | Pinning Arrow | arrow | bolt | pinningArrow (pins) | dust+feather | dust | - | bow |
| 28 | Bow | V | Skyfall Volley | arrow | field | skyfallVolley (rain) | dust+feather+glitter |  | cine | arrowRain |
| 29 | Crossbow | M1 | Bolt Shot | crossbow | bolt | boltShot (quarrel) | chip |  | - | crossShot |
| 29 | Crossbow | Z | Heavy Bolt | crossbow | line | heavyBolt (pierce) | chip+shock |  | - | chargeShot |
| 29 | Crossbow | X | Net Bolt | crossbow | bolt | netBolt (net) | dust+glitter | dust | - | spreadShot |
| 29 | Crossbow | C | Blast Bolt | crossbow | bolt | blastBolt (crater) | flame+rock+scorch |  | - | cannonShot |
| 29 | Crossbow | V | Siege Bolt | crossbow | line | siegeBolt (fissure) | dust+flame+rock |  | cine | railshot |
| 30 | Arm Cannon | M1 | Cannon Shot | cannon | bolt | cannonShot (piston) | plasma+ripple |  | - | cannonShot |
| 30 | Arm Cannon | Z | Blast Wave | cannon | cone | blastWave (ripple) | plasma+shock |  | - | spreadShot |
| 30 | Arm Cannon | X | Charge Blast | cannon | bolt | chargeBlast (charge) | glow+implode+plasma |  | - | cannonBrace |
| 30 | Arm Cannon | C | Ground Blast | cannon | nova | groundBlast (quake) | dust+plasma+rock |  | - | cannonGround |
| 30 | Arm Cannon | V | Mega Beam | cannon | line | megaBeam (ray) | dust+plasma+scorch |  | flash | megaBeam |
| 31 | Throwing Stars | M1 | Star Toss | thrown | bolt | starToss (spinner) | stardust |  | - | starToss |
| 31 | Throwing Stars | Z | Fan Throw | thrown | cone | fanThrow (fanout) | shard+stardust |  | - | fanThrow |
| 31 | Throwing Stars | X | Ricochet | thrown | chain | ricochet (zap) | spark+stardust | spark | - | sideThrow |
| 31 | Throwing Stars | C | Smoke Star | thrown | field | smokeStar (smokebomb) | smoke+stardust |  | - | smokeSlam |
| 31 | Throwing Stars | V | Steel Monsoon | thrown | chain | steelMonsoon (rain) | dust+shard+stardust |  | cine | starStorm |
| 32 | Chain Whip | M1 | Lash Combo | tether | arc | lashCombo (lash) | spark |  | - | whipLash |
| 32 | Chain Whip | Z | Pull Lash | tether | bolt | pullLash (links) | filing+spark |  | - | whipPull |
| 32 | Chain Whip | X | Whip Crack | tether | cone | whipCrack (pop) | hitspark+shock |  | - | whipCrack |
| 32 | Chain Whip | C | Swing Away | tether | dash | swingAway (vault) | spark+wisp |  | - | swingCatch |
| 32 | Chain Whip | V | Chain Cyclone | tether | arc/channel | chainCyclone (orbiters) | dust+filing+spark |  | cine | whipCyclone |
| 33 | War Fan | M1 | Fan Strikes | wind | arc/blade | fanStrikes (gale) | feather |  | - | fanCut |
| 33 | War Fan | Z | Wind Slash | wind | line/blade | windSlash (wave) | feather+wisp |  | - | gust |
| 33 | War Fan | X | Gust | wind | cone | gust (ripple) | dust+wisp |  | - | sweep |
| 33 | War Fan | C | Glide Step | wind | buff | glideStep (twister) | feather+wisp |  | - | fanGlide |
| 33 | War Fan | V | Typhoon | wind | field | typhoon (cyclone) | dust+feather+wisp |  | cine | typhoon |
| 34 | Yo-yo | M1 | Trick Strikes | yoyo | arc | trickStrikes (spinner) | glitter |  | - | yoyoThrow |
| 34 | Yo-yo | Z | Walk the Dog | yoyo | dash | walkDog (streak) | dust+glitter |  | - | walkDog |
| 34 | Yo-yo | X | Around the World | yoyo | arc | aroundWorld (windmill) | glitter+halftone |  | - | aroundWorld |
| 34 | Yo-yo | C | Tether Snag | yoyo | bolt | tetherSnag (links) | glitter+halftone |  | - | tetherSnag |
| 34 | Yo-yo | V | Cat's Cradle | yoyo | field | catsCradle (web) | glitter+halftone |  | cine | cradle |
| 35 | Rope Dart | M1 | Dart Spin | dart | arc | dartSpin (spinring) | ember+flame |  | - | dartSpin |
| 35 | Rope Dart | Z | Wrap and Pull | dart | bolt | wrapPull (vacuum) | flame+implode |  | - | dartWrap |
| 35 | Rope Dart | X | Long Spin | dart | arc/channel | longSpin (twister) | ember+flame |  | - | whirlChain |
| 35 | Rope Dart | C | Viper Snap | dart | line | viperSnap (needle) | ember+flame |  | - | dartSnap |
| 35 | Rope Dart | V | Serpent Strike | dart | chain | serpentStrike (serpent) | ember+flame+scorch |  | cine | serpent |
| 36 | Boomerang | M1 | Rang Throw | rang | bolt | rangThrow (spinner) | wisp |  | - | throw |
| 36 | Boomerang | Z | Curve Throw | rang | chain | curveThrow (curve) | ripple+wisp |  | - | sideThrow |
| 36 | Boomerang | X | Return Strike | rang | line | returnStrike (comeback) | slash+wisp |  | - | rangCatch |
| 36 | Boomerang | C | Twin Rang | rang | cone | twinRang (fanout) | ripple+shard |  | - | fanThrow |
| 36 | Boomerang | V | Cyclone Rang | rang | field | cycloneRang (cyclone) | ripple+shard+wisp |  | cine | spinThrow |
| 37 | Trident | M1 | Tide Thrusts | tide | arc | tines (tines) | bubble |  | - | tideJab |
| 37 | Trident | Z | Maelstrom Drill | tide | dash | drill (drill) | bubble+wisp |  | - | drillSpin |
| 37 | Trident | X | Riptide Return | tide | line | recall (recall) | bubble | bubble | - | tridentHurl |
| 37 | Trident | C | Geyser Spike | tide | field | geyser (geyser) | bubble+cloud |  | - | tridentPlunge |
| 37 | Trident | V | Forked Tempest | tide | cone | fork (fork) | crackle+spark | spark | - | tempestSweep |
| 38 | Orb Scepter | M1 | Orb Bolts | arcane | bolt | orbBolt (orbBolt) | wisp |  | - | orbPoint |
| 38 | Orb Scepter | Z | Seeker Orbs | arcane | chain | seekers (seekers) | glyph+wisp |  | - | orbFlourish |
| 38 | Orb Scepter | X | Wisp Orbit | arcane | field | orbit (orbit) | wisp | spark | - | orbRaise |
| 38 | Orb Scepter | C | Warding Circle | arcane | field | ward (ward) | glyph+rune |  | - | wardPlant |
| 38 | Orb Scepter | V | Orb Nova | arcane | nova | nova (nova) | implode+wisp |  | flash | orbNovaCast |
| 39 | Trick Cards | M1 | Card Flick | cards | bolt | card (card) | star |  | - | cardFlick |
| 39 | Trick Cards | Z | Fanned Deal | cards | cone | fan (fan) | star |  | - | cardFan |
| 39 | Trick Cards | X | Sticky Aces | cards | bolt | sticky (sticky) | star | hex+star | - | cardDart |
| 39 | Trick Cards | C | Card Wall | cards | line | wall (wall) | dust |  | - | cardSlam |
| 39 | Trick Cards | V | Card Storm | cards | field | storm (storm) | cloud+star |  | - | cardStorm |
| 40 | Skyrend | M1 | Rend Combo | colossal | arc/blade | rend (rend) | slash |  | - | heavy |
| 40 | Skyrend | Z | Mountain Cleave | colossal | arc/blade | cleave (cleave) | dust+slash |  | - | mountainCleave |
| 40 | Skyrend | X | Skyfall Crash | colossal | leap | crash (crash) | dust+rock+scorch |  | - | skyfallCrash |
| 40 | Skyrend | C | Crescent Gale | colossal | line/blade | crescent (crescent) | ember+slash |  | - | crescentGale |
| 40 | Skyrend | V | Sky Rend | colossal | line/blade | skyrend (skyrend) | dust+ember+slash |  | slash | skyRend |

### Inside one weapon: same look + shape + sig recipe + particles
- none

### Inside one category: same look + shape + sig recipe + particles
- none

### Across every weapon: same sig recipe + particles + cast clip
- none

Samey groups: 0 inside a weapon, 0 inside a category, 0 across all.

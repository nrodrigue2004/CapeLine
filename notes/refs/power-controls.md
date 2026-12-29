# Capeline power controls today (generated 2026-12-29 from Config.Abilities on Duet's branch `claude/capeline-overhaul-if89fv`)

How each of the 226 moves is controlled. aim = press once, aimed at the moment of the press; self = press once, happens around you; melee = press, hits in front; charge = hold to power up, release to fire (Shared.ChargeRules); channel = holds on one target; recast = press again for a second part; ride = a mount you steer; HOLD+STEER = held and steered while it runs (Shared.SweepRules). Mods and capstones can change a move; this list is the base row.

## Volt
- Zap Bolt (basic, bolt): aim
- Chain Lightning (skill, chain): aim + charge
- Bolt Ride (skill, dash): aim
- Static Field (skill, field): self (no aim)
- Arc Flash (skill, cone): aim
- Overcharge (skill, buff): self (no aim)
- Ground Spark (skill, line): aim
- Thunder Drop (super, nova): self (no aim)

## Frost
- Ice Shard (basic, bolt): aim
- Freeze Beam (skill, bolt): channel (locked target)
- Glacier Slide (skill, ramp): aim
- Frost Nova (skill, nova): self (no aim) + charge
- Snow Wall (skill, wall): aim
- Glacier Armor (skill, buff): self (no aim)
- Shatter (skill, bolt): aim
- Blizzard Dome (super, field): self (no aim)
- Rime Breath (skill, cone): HOLD+STEER

## Titan
- Punch Combo (basic, arc): melee
- Lift and Throw (skill, throw): aim
- Ground Slam (skill, nova): self (no aim) + charge
- Shoulder Charge (skill, dash): aim
- Brace (skill, buff): self (no aim)
- Haymaker (skill, arc): melee
- Rally Roar (skill, buff): self (no aim)
- Meteor Leap (super, leap): aim

## Gravity (shown as Space)
- Star Shards (basic, cone): aim
- Fold Strike (skill, dash): aim
- Portal Gate (skill, place): aim
- Wormhole (skill, field): aim
- Rift Burst (skill, nova): self (no aim) + charge
- Zero Point (skill, buff): self (no aim)
- Pocket Dimension (skill, bolt): aim
- Black Rift (super, field): aim

## Blade
- Blade Slash (basic, arc): melee
- Flash Step (skill, dash): aim
- Crescent Wave (skill, line): aim + charge
- Rising Blade (skill, arc): melee
- Thousand Cuts (skill, arc): channel (locked target)
- Parry Stance (skill, buff): self (no aim)
- Steel Tempest (skill, field): self (no aim)
- Heaven Splitter (super, line): aim

## Fire
- Flare Shot (basic, bolt): aim
- Flame Jets (skill, ride): ride (steered travel)
- Fire Whip (skill, bolt): aim + charge
- Ember Ring (skill, field): self (no aim)
- Flashpoint (skill, bolt): aim
- Heat Haze (skill, field): self (no aim)
- Phoenix Dive (skill, leap): aim
- Sunfall (super, field): aim
- Searing Gaze (skill, line): HOLD+STEER

## Earth
- Stone Barrage (basic, bolt): aim
- Rock Ride (skill, ride): ride (steered travel)
- Stone Pillar (skill, launch): aim
- Quicksand (skill, field): aim
- Mud Wave (skill, line): aim + charge
- Vine Snare (skill, field): aim
- Sandstorm (skill, field): aim
- Overgrowth (super, field): aim

## Tide
- Water Jet (basic, bolt): aim
- Wave Surf (skill, ride): ride (steered travel)
- Water Prison (skill, bolt): aim
- Riptide (skill, field): aim
- Geyser (skill, bolt): aim + charge
- Healing Rain (skill, field): aim
- Tide Mirror (skill, buff): self (no aim)
- Tsunami (super, line): aim

## Gunslinger (Marksman)
- Light Rifle (basic, bolt): aim
- Grapple Shot (skill, launch): recast
- Bank Shot (skill, chain): aim
- Pierce Shot (skill, line): aim + charge
- Smoke and Scope (skill, field): self (no aim)
- Flare Roll (skill, dash): aim
- Weak Spot (skill, bolt): aim
- Railbreaker (super, line): aim

## Gadgeteer (Engineer)
- Rivet Driver (basic, bolt): aim
- Light Bridge (skill, ride): ride (steered travel)
- Sentry Construct (skill, field): self (no aim)
- Hook-Shot (skill, bolt): aim + charge
- Piston Fist (skill, cone): aim
- Guard Drone (skill, field): self (no aim)
- Shield Dome (skill, nova): self (no aim)
- Lightforge Mech (super, field): self (no aim)

## Shadow (Trickster)
- Trick Knives (basic, bolt): aim
- Switcheroo (skill, dash): recast
- Vanishing Act (skill, nova): self (no aim)
- Mirror Clones (skill, field): self (no aim)
- Chain Blade (skill, bolt): aim + charge
- Wild Card (skill, bolt): aim
- Card Trap (skill, field): aim
- Hall of Mirrors (super, field): self (no aim)

## Martial
- Ki Strike (basic, arc): melee
- Sky Step (skill, launch): recast
- Dragon Blast (skill, line): aim + charge
- Hundred Fists (skill, arc): channel (locked target)
- Counter Palm (skill, buff): self (no aim)
- Dragon Rise (skill, arc): melee
- Spirit Focus (skill, buff): self (no aim)
- Heavenfall Beam (super, line): aim

## Juggernaut
- Gauntlet Smash (basic, arc): melee
- Unstoppable (skill, dash): aim
- Iron Hide (skill, buff): self (no aim)
- Girder Swing (skill, arc): melee
- Shockwave Stomp (skill, nova): self (no aim) + charge
- Bulldoze (skill, dash): aim
- Challenge (skill, buff): self (no aim)
- Siege Mode (super, field): self (no aim)

## Beast
- Feral Claws (basic, arc): melee
- Pounce (skill, leap): aim
- Primal Roar (skill, cone): aim + charge
- Maul (skill, arc): channel (locked target)
- Wild Mend (skill, buff): self (no aim)
- Wild Bound (skill, launch): aim
- Savage Frenzy (skill, buff): self (no aim)
- Apex Rampage (super, field): self (no aim)

## Nature
- Thorn Volley (basic, bolt): aim
- Petal Glide (skill, ride): ride (steered travel)
- Sprout Brood (skill, place): aim
- Bramble Lash (skill, chain): aim
- Root Eruption (skill, line): aim + charge
- Pollen Burst (skill, nova): self (no aim)
- Heartwood Bloom (skill, buff): self (no aim)
- Elderwood Rising (super, field): aim

## Colossus
- Giant Swipe (basic, arc): melee
- Quake Stride (skill, launch): recast
- Grow (skill, buff): self (no aim)
- Car Toss (skill, throw): aim
- Thunder Clap (skill, cone): aim
- Boulder Fist (skill, bolt): aim + charge
- Shrink (skill, buff): self (no aim)
- Titan Form (super, field): self (no aim)

## Mind
- Psi Bolt (basic, bolt): aim
- Thought Bridge (skill, ride): ride (steered travel)
- Telekinesis (skill, throw): aim + charge
- Override (skill, bolt): aim
- Mind Shield (skill, buff): self (no aim)
- Psychic Link (skill, buff): self (no aim)
- Foresight (skill, buff): self (no aim)
- Neural Storm (super, field): aim

## Spirit (shown as Soul)
- Phantom Palm (basic, arc): melee
- Out of Body (skill, ride): ride (steered travel)
- Spectral Double (skill, buff): self (no aim)
- Soul Chains (skill, chain): aim + charge
- Soul Fire (skill, bolt): aim
- Soul Harvest (skill, buff): self (no aim)
- Core Rip (skill, throw): aim
- Soul Colossus (super, field): self (no aim)

## Light
- Light Lance (basic, bolt): aim
- Prism Rail (skill, ride): ride (steered travel)
- Prism Beam (skill, chain): aim + charge
- Radiant Heal (skill, buff): self (no aim)
- Flash (skill, nova): self (no aim)
- Sanctuary (skill, field): self (no aim)
- Halo Blades (skill, field): self (no aim)
- Dawnburst (super, nova): self (no aim)

## Time
- Second Hand (basic, bolt): aim
- Skip Ahead (skill, dash): aim
- Dilation Dome (skill, field): aim
- Frozen Moment (skill, bolt): aim
- Rewind (skill, buff): self (no aim)
- Quickening (skill, buff): self (no aim)
- Rust of Ages (skill, cone): aim + charge
- Zero Hour (super, field): self (no aim)

## Dark
- Gloom Spike (basic, bolt): aim
- Umbra Walk (skill, dash): aim
- Umbral Legion (skill, place): aim
- Ink Grasp (skill, line): aim + charge
- Dread Pulse (skill, nova): self (no aim)
- Pitch Veil (skill, field): aim
- Night Siphon (skill, bolt): channel (locked target)
- Nightfall (super, field): self (no aim)

## Sound
- Sonic Clap (basic, bolt): aim
- Supersonic (skill, dash): aim
- Bass Drop (skill, nova): self (no aim)
- Shatter Shriek (skill, cone): aim + charge
- Resonance (skill, field): aim
- Echo Pulse (skill, nova): self (no aim)
- Sonic Shield (skill, buff): self (no aim)
- Bassquake (super, field): self (no aim)

## Morph
- Tendril Lash (basic, arc): melee
- Wild Wings (skill, buff): self (no aim)
- Prowler Shift (skill, leap): aim
- Ramhorn Charge (skill, dash): aim
- Tendril Grab (skill, bolt): aim + charge
- Tendril Snare (skill, field): aim
- Many Arms (skill, buff): self (no aim)
- Chimera Stampede (super, field): self (no aim)

## Reality
- Frame Break (basic, bolt): aim
- Unreal Step (skill, dash): aim
- Petrify (skill, place): aim
- Frame Flip (skill, field): aim
- Sketch Drop (skill, throw): aim + charge
- Glitch Slice (skill, line): aim
- What-If Double (skill, place): aim
- Page Tear (super, field): self (no aim)

## Mimic
- Quicksilver Jab (basic, bolt): aim
- Liquid Slide (skill, dash): aim
- Robot Guise (skill, buff): self (no aim)
- Material Skin (skill, buff): self (no aim)
- Blade Arms (skill, cone): aim + charge
- Mirror Double (skill, place): aim
- Echo Shot (skill, bolt): aim
- Grand Mimicry (super, field): self (no aim)

## Magnet
- Lodestone Shot (basic, bolt): aim
- Scrap Surf (skill, ride): ride (steered travel)
- Attract (skill, cone): aim
- Polarity Flip (skill, bolt): aim
- Scrap Orbit (skill, field): self (no aim)
- Plate Ripper (skill, field): aim
- Repel Wave (skill, cone): aim + charge
- Iron Maelstrom (super, field): aim

## Energy
- Kinetic Bolt (basic, bolt): aim
- Pulse Bound (skill, launch): aim
- Kinetic Sink (skill, buff): self (no aim)
- Primed Pitch (skill, throw): aim
- Energy Lance (skill, line): aim + charge
- Hex Barrier (skill, wall): aim
- Burn Bright (skill, buff): self (no aim)
- Go Nova (super, field): self (no aim)

## Gale
- Gust Dart (basic, bolt): aim
- Jet Stream (skill, ride): ride (steered travel)
- Calm Eye (skill, field): self (no aim)
- Updraft (skill, field): aim
- Pressure Front (skill, line): aim + charge
- Low Pressure (skill, field): aim
- Fair Wind (skill, buff): self (no aim)
- Howling Funnel (super, field): aim

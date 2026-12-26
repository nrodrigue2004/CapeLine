-- Robots (and later citizens) as plain Roblox characters (nate, 2026-11-17: "i want the characters to feel like
-- roblox but not the combat or the environment"): the blocky R15 body, a classic clothes image (Roblox's Shirt and
-- Pants templates side by side, art/clothes/uniforms.py), a face decal that swaps to the
-- turned face, and real Roblox hair from the catalog (free items made by Roblox, loaded by the server with
-- InsertService and checked to be Roblox's own). nate is trying both looks in game (Dev panel "Robots:"): this
-- one and the Blender superhero shell (Config.Enemies body.art).
return {
	-- which look robots wear: "auto" = these clothes once their images are uploaded, else the Blender shell once
	-- imported, else the plain look; "roblox", "shell" and "plain" force one (the Dev panel cycles them)
	style = "auto",
	-- every rig on Roblox's own blocky R15 body in real Shirt and Pants (Config.ClothesSplit), Roblox catalog faces
	-- and catalog hair, like the heroes (nate's playtest 2026-11-19); false goes back to the painted-on clothes
	robloxBody = true,
	-- (tone pass, nate 2026-12-24: robot uniforms muted, military, worn) the uniforms are uploaded pictures, so they are
	-- dyed on the body with Shirt.Color3 and Pants.Color3: a dusty field wash per kind (`default` for the rest), each
	-- robot up to `vary` darker by its id; `fake` is the famous fakes' and the villains' own suits, only dulled a little;
	-- `people` the named people's street clothes
	worn = {
		default = { 134, 132, 118 },
		vary = 0.12,
		BruteBot = { 118, 110, 98 },
		SneakBot = { 112, 116, 104 },
		SparkDrone = { 108, 112, 106 }, -- the blue jet suit reads slate
		MedicUnit = { 138, 138, 124 }, -- the white tunic, dirty
		Interceptor = { 130, 132, 126 },
		Captain = { 146, 134, 118 },
		Swarmer = { 128, 122, 106 },
		WindupToy = { 120, 106, 92 },
		fake = { 222, 216, 206 },
		people = { 214, 208, 196 },
		-- (nate: "NPCs in normal clothes") these people leave the costume drawn for them in the wardrobe and wear the
		-- heroes' own uploaded shirts and trousers (Config.Creator.clothes), each half dyed: shirt, trousers, the two
		-- colours. `person` rows below are for costumes that stay
		plain = {
			Scoops = { "Flannel", "Jeans", { 112, 62, 52 }, { 58, 66, 82 } }, -- Ray, a truck driver
			Penny = { "Turtleneck", "Slacks", { 72, 76, 84 }, { 40, 42, 48 } },
			Milo = { "Hoodie", "Jeans", { 78, 88, 72 }, { 56, 62, 76 } },
			Toby = { "Sweater", "Chinos", { 104, 98, 86 }, { 66, 62, 56 } },
			Wes = { "Hoodie", "Cargo", { 74, 82, 94 }, { 70, 66, 58 } },
			Delphine = { "Bomber", "Cargo", { 62, 78, 82 }, { 48, 50, 54 } },
			Roxy = { "Blazer", "Slacks", { 96, 44, 58 }, { 32, 32, 38 } },
			Frank = { "Blazer", "Slacks", { 54, 52, 56 }, { 40, 40, 44 } }, -- Frank Dorsey, a developer in a dark suit
			Glitterbomb = { "LeatherJacket", "Slacks", { 78, 60, 84 }, { 30, 30, 36 } }, -- Limelight
		},
		-- the outfits drawn loud (candy stripes, sequins, a cartoon crest) are dyed harder, by people key: the shape
		-- and the cut stay, the colour goes to a dusty dark cloth (no new pictures needed)
		person = {
			Primrose = { 150, 142, 146 },
			Bree = { 176, 164, 158 },
			Tilly = { 156, 144, 140 },
			Ana = { 158, 158, 160 },
			Rocco = { 178, 168, 158 },
			-- the finale villains
			MasqueARade = { 126, 118, 118 },
			HarvestKing = { 164, 154, 138 },
			Superfan = { 132, 126, 120 },
			Saucerman = { 118, 120, 126 },
			Barnacle = { 122, 126, 124 },
			Volume = { 152, 146, 148 },
			Bram = { 156, 148, 140 },
			Lugnut = { 158, 152, 146 },
			Firebug = { 150, 136, 126 },
			Facet = { 142, 146, 146 },
		},
	},
	-- +1, or -1 if Studio shows the clothes shifted the wrong way on every face (one number fixes them all)
	offsetSign = 1,
	-- free Roblox-made hair (catalog ids; the server skips any that fail to load or are not made by Roblox)
	hairs = {
		BrownCharmer = 376548738,
		BlondeSpiked = 376524487,
		BlackPonytail = 376527350,
		Pal = 63690008,
		LavenderUpdo = 451220849,
		LongRed = 2956239660,
	},
	-- the faces every robot shares (art/clothes/faces.py, comic-book style; nate: "not super kiddish"): the
	-- uploaded image ids of each face and its turned version (0 until uploaded; a face with no id is skipped).
	-- A robot picks one by its id, so the same kind looks different robot to robot.
	-- `cracked` (lore step 4): the face a famous fake shows once unmasked, half torn away to a metal plate with a
	-- glowing eye (Face_<Name>_Cracked.png; PLACEHOLDER ART until uploaded: a part-built crack overlay shows then)
	faces = {
		Hero = { human = 133484834811069, turned = 91030559134106, cracked = 75700481415234 },
		Stern = { human = 71517229731763, turned = 116208968937100, cracked = 133605760520870 },
		Sharp = { human = 77935805270769, turned = 130155254650366, cracked = 91406047209259 },
		Scarred = { human = 124504020000182, turned = 135498571181216, cracked = 118349164009362 },
		Rookie = { human = 102156518738098, turned = 109293108603661, cracked = 111997856507457 },
		Cold = { human = 74497624847653, turned = 72204836895000, cracked = 112851438053889 },
	},
	faceOrder = { "Hero", "Stern", "Sharp", "Scarred", "Rookie", "Cold" },
	-- every robot kind's uniform comes in three versions (nate, 2026-11-17: "Dont want enemies to get
	-- repetitive"), drawn by art/clothes/uniforms.py: each robot picks one by its id at these odds (out of 10),
	-- so most are Grunts, some Veterans and a few Elites. Only the versions with an uploaded image are picked.
	versions = { "Grunt", "Veteran", "Elite" },
	versionOdds = { Grunt = 6, Veteran = 3, Elite = 1 },
	-- per robot kind (Config.Enemies key): each version's uploaded clothes image id (0 until nate uploads
	-- art/export/clothes/uniforms/<Kind>_<Version>.png; the Grunt Spark Trooper is Trooper_Clothes.png) and the
	-- hairs it may wear (one picked per robot by its id). With the six faces and the skins that makes every
	-- robot of a kind look like a different person.
	robots = {
		-- Spark Trooper: the blue jet suit; veterans white shoulders and chevrons, elites navy and gold
		SparkDrone = {
			clothes = { Grunt = 75412471248820, Veteran = 119251902662277, Elite = 93575353816776 },
			hair = { "BrownCharmer", "BlondeSpiked", "Pal" },
		},
		-- Burglar Bot: a striped top and a loot strap (grey, red, then black and gold)
		BurglarBot = {
			clothes = { Grunt = 103865735736820, Veteran = 136600732911957, Elite = 117882907071898 },
			hair = { "Pal", "BrownCharmer", "LongRed" },
		},
		-- Sneak Bot: a wrapped stealth suit with a sash (purple, ice blue, then black and red)
		SneakBot = {
			clothes = { Grunt = 84836148007377, Veteran = 87282480614941, Elite = 100569194395596 },
			hair = { "BlackPonytail", "LavenderUpdo", "BlondeSpiked" },
		},
		-- Brute Bot: a sleeveless brawler's top, champion's belt, wrist wraps
		BruteBot = {
			clothes = { Grunt = 102749556863478, Veteran = 138255201065410, Elite = 107003406606377 },
			hair = { "BrownCharmer", "Pal", "BlondeSpiked" },
		},
		-- Sentry: a security guard's uniform with the shield badge and armband
		Turret = {
			clothes = { Grunt = 115536862963665, Veteran = 123813380247253, Elite = 73308610261875 },
			hair = { "BlackPonytail", "BrownCharmer", "LongRed" },
		},
		-- Warden (NullSentinel): the commander's long coat (black, purple, then white)
		NullSentinel = {
			clothes = { Grunt = 86219226491588, Veteran = 125686678741368, Elite = 121724294074117 },
			hair = { "LavenderUpdo", "BlondeSpiked", "BlackPonytail" },
		},
		-- Diver: a wetsuit with side panels and harness straps
		Diver = {
			clothes = { Grunt = 80285162131616, Veteran = 134245598443277, Elite = 83969275131232 },
			hair = { "LongRed", "Pal", "BlondeSpiked" },
		},
		-- Anchor: dock overalls over a tee, rolled sleeves, riveted boots
		Anchor = {
			clothes = { Grunt = 93936642093865, Veteran = 125881689801261, Elite = 73130952642527 },
			hair = { "BrownCharmer", "Pal", "LongRed" },
		},
		-- Torpedo Sentry: a naval gunner's jacket with a sailor collar
		TorpedoSentry = {
			clothes = { Grunt = 113718668813530, Veteran = 126150685490396, Elite = 122709543145770 },
			hair = { "BlackPonytail", "BlondeSpiked", "BrownCharmer" },
		},
		-- Shield Bearer: riot armour, plated vest and shoulder pads, the shield-wall mark (navy, worn, then black
		-- and gold)
		ShieldBearer = {
			clothes = { Grunt = 78808159299792, Veteran = 80707701098596, Elite = 101048301031137 },
			hair = { "BrownCharmer", "BlackPonytail", "Pal" },
		},
		-- Captain: an officer's tunic with epaulettes, cuff rings for rank and a cape (hussar braid on Elites)
		Captain = {
			clothes = { Grunt = 137189601915510, Veteran = 88048010234567, Elite = 127825057441532 },
			hair = { "LavenderUpdo", "BrownCharmer", "BlondeSpiked" },
		},
		-- Sniper: camouflage with a chest rig of pouches (woodland, urban grey, then night with gold)
		Sniper = {
			clothes = { Grunt = 130832029671075, Veteran = 140436197361236, Elite = 124942144345352 },
			hair = { "Pal", "BlackPonytail", "LongRed" },
		},
		-- Bomber: a quilted demolition jacket, crossed bandoliers, hazard stripes (scorched, then black and gold)
		Bomber = {
			clothes = { Grunt = 127681840773515, Veteran = 116665973979609, Elite = 73811426930683 },
			hair = { "BlondeSpiked", "LongRed", "BrownCharmer" },
		},
		-- Medic Unit: a white field tunic with a green yoke and the green plus (never a red cross)
		MedicUnit = {
			clothes = { Grunt = 107674922787196, Veteran = 115424497328477, Elite = 93775071608784 },
			hair = { "LavenderUpdo", "Pal", "BlackPonytail" },
		},
		-- Swarmer: a hive-patterned runner's top, shorts and long socks (olive, black, then glowing lime)
		Swarmer = {
			clothes = { Grunt = 75594674258291, Veteran = 110449968748394, Elite = 140676799385969 },
			hair = { "BlondeSpiked", "LongRed", "BlackPonytail" },
		},
		-- Mimic: an ordinary citizen's street clothes, no mark (tee and jeans, flannel and chinos, hoodie and
		-- joggers); everyday hair so it passes for a civilian
		Mimic = {
			clothes = { Grunt = 91893872203491, Veteran = 84758803872576, Elite = 127135458061527 },
			hair = { "BrownCharmer", "Pal", "BlackPonytail" },
		},
		-- Interceptor: a white and blue flight suit with a harness and wings across the back
		Interceptor = {
			clothes = { Grunt = 73558169876935, Veteran = 136956526379079, Elite = 75815403990001 },
			hair = { "BlondeSpiked", "LavenderUpdo", "BrownCharmer" },
		},
		-- Grappler: a heavy work jacket with one armoured hook arm, a chain across the chest, the hook mark
		Grappler = {
			clothes = { Grunt = 87725495385541, Veteran = 85792580044149, Elite = 112233440624940 },
			hair = { "Pal", "LongRed", "BrownCharmer" },
		},
		-- The Toymaker's clockwork toys (lore step 11, the Suburbs chain): each version is its own toy, a tin
		-- soldier (red coat, white cross belts, brass buttons), a lawn gnome (blue smock, brown belt, red boots)
		-- and a patchwork plush bear (big cross-stitched patches, a big bow), each with the wind-up key on its back.
		-- The art is final (preview art/preview/uniforms_chains.png); 0 until nate uploads
		-- art/export/clothes/uniforms/WindupToy_<Version>.png, and until then the toys wear the plain look in
		-- their toy colours (PLACEHOLDER ART)
		WindupToy = {
			clothes = { Grunt = 125338535543008, Veteran = 94901321309103, Elite = 137346260559470 },
			hair = { "BlondeSpiked", "Pal", "BrownCharmer" },
		},
		-- The Wind-Up Giant: the giant tin soldier as the toy band's drummer (2026-11-18 art pass): its chest a toy
		-- drum laced with a zigzag cord between brass rims, gold fringed epaulettes, two drumsticks crossed over the
		-- big key plate on the back (Grunt red, Veteran blue, Elite white and gold), so it never reads as one of the
		-- tin soldiers it leads. 0 until nate uploads WindupGiant_<Version>.png (its imported finale model,
		-- Config.FinaleArt, wins over the clothes once it is in)
		WindupGiant = {
			clothes = { Grunt = 116267858023319, Veteran = 133930944910258, Elite = 89355233489116 },
			hair = { "Pal", "BrownCharmer", "BlackPonytail" },
		},
		-- Captain Brine's Salt Dogs (lore step 11, the Coast chain): each version a rank of the robot crew, a
		-- striped deckhand's jersey with a rope belt and the crew's red neckerchief (Grunt), a gunner's navy pea
		-- coat with brass buttons, the neckerchief, a cutlass strap and a big buckled belt (Veteran) and the
		-- bosun's long red coat worn open over the crew's striped jersey, gold braid and a whistle chain (Elite),
		-- each with the crew's crossed-hooks patch on the back. The art is final (art/preview/uniforms_chains.png);
		-- 0 until nate uploads art/export/clothes/uniforms/SaltDog_<Version>.png, the plain look until then
		-- (PLACEHOLDER ART)
		SaltDog = {
			clothes = { Grunt = 122780860811722, Veteran = 84435688682067, Elite = 81909675312609 },
			hair = { "BlackPonytail", "LongRed", "Pal" },
		},
	},
	-- The side quests' people (2026-11-18 art pass, PLACEHOLDER ART until nate approves): each giver, named
	-- helper and finale villain in a classic outfit of their own (art/clothes/people.py: the Shirt and Pants
	-- side by side, like the robots' uniforms) and, where the six shared faces do not fit (the old, the kids,
	-- a machine, a famous face), a face of their own (Face_<Name>.png; `cracked` for a famous fake's unmasked
	-- face). Keys: a Config.SideQuests giver, a Config.SideQuests.dress row, a finale villain's Config.Enemies
	-- kind, or a helper below. Shared.PeopleLooks reads it: a person with a clothes id wears it in place of the
	-- suit, shirt, pants and legs pieces of their look (hats, coats, gloves and boots stay); a face id replaces
	-- their visage's face. 0 until nate uploads art/export/clothes/people/<Name>.png: then today's look shows.
	people = {
		-- the givers
		Gus = { clothes = 90835372619189, face = 128011914556574 }, -- the janitor's grey-blue work shirt, name patch, knee-padded work trousers
		Benny = { clothes = 77647909642570, face = 0 }, -- a crimson valet jacket with gold buttons and braid, a bow tie
		Scoops = { clothes = 82546057607636, face = 0 }, -- a pink and mint striped apron over a white tee, the cone badge
		Dot = { clothes = 94130935264159, face = 0 }, -- a patched denim overall bib over an olive plaid shirt
		Nell = { clothes = 118792768088018, face = 99065613077192 }, -- a navy cable-knit fisherman's sweater, oilskin trousers, the ferry badge
		Pearl = { clothes = 89614858893997, face = 0 }, -- a teal wetsuit with coral side panels and the Reef Station patch
		Brick = { clothes = 89934186422139, face = 134476856538221 }, -- an old champion's faded gym tank, track pants, hand wraps
		Vanta = { clothes = 77552251176771, face = 0 }, -- a deep purple velvet gown with gold damask and a brooch
		Nora = { clothes = 119652152249492, face = 0 }, -- a tan belted trench coat, a press pass, dark slacks
		Okafor = { clothes = 84163299196364, face = 0 }, -- a lab coat over a teal blouse, the Ashgrove badge (struck through)
		Ruth = { clothes = 125426921158688, face = 108844421504161 }, -- a mustard radio-wave cardigan, brown corduroys
		Moth = { clothes = 85006947184834, face = 102562165830329, keepFeet = true }, -- a plum tunic with embroidered moths, a long patterned skirt
		Tess = { clothes = 123985374881711, face = 0 }, -- an orange mechanic's coverall, rolled sleeves, grease, the gear patch
		Kiko = { clothes = 121345005850958, face = 118870206618802, keepFeet = true }, -- a white student's gi with red trim
		-- the named helpers (helpers below)
		Wren = { clothes = 120770462105211, face = 80053424284031 }, -- Halo Academy's navy blazer with the crest, a grey skirt
		Toby = { clothes = 109459450455037, face = 99017455954019 }, -- a rocket tee and denim dungaree shorts
		Flint = { clothes = 101651817037827, face = 104664739780211 }, -- a young fighter's red training top with tape, fight shorts
		Finn = { clothes = 85243876151673, face = 93652943274966 }, -- a deckhand's striped jersey under an orange life vest
		Dace = { clothes = 105970090962187, face = 0 }, -- a salvage diver's orange and black drysuit with a harness
		Ambrose = { clothes = 80795628424941, face = 120870507467317 }, -- a faded midnight tailcoat sewn with stars, a gold waistcoat
		Hoshi = { clothes = 89076211480009, face = 71993929343764 }, -- a master's grey-blue gi over dark hakama
		-- the finale villains
		HeadmasterHalo = { clothes = 119362793722129, face = 0 }, -- an academic gown with the gold halo crest
		Redline = { clothes = 137315512930413, face = 0 }, -- a red racing suit with checker stripes and flames
		MasqueARade = { clothes = 135724181224991, face = 0 }, -- a purple and gold harlequin bodice and tights
		HarvestKing = { clothes = 88230514152184, face = 0 }, -- mustard thresher overalls over a forest shirt, the wheat crown
		Bramblebeast = { clothes = 124844408639153, face = 0 }, -- bark and vine skin with pumpkin rind plates (a creature)
		CaptainBrine = { clothes = 73940003834451, face = 0 }, -- a riveted brass diving rig under a pirate coat's cuffs
		Pitboss = { clothes = 130674751567319, face = 113644132018382 }, -- a maroon pinstripe tuxedo, gold lapels, a cummerbund
		Tidewright = { clothes = 80385625640032, face = 139965967699019 }, -- a bronze and teal plated guardian's robe grown with coral
		Vesper = { clothes = 123283726201797, face = 139460377829042, cracked = 71995160895460 }, -- a night-sky starfield bodysuit, the evening star
		Catchpole = { clothes = 91345650758578, face = 0 }, -- an olive ranger's harness, net pattern, pouches
		Scorch = { clothes = 87879659440939, face = 0 }, -- a charcoal suit cracked with glowing magma veins
		Censor = { clothes = 77509575101532, face = 0 }, -- a black tuxedo crossed with white redaction bars
		Holloway = { clothes = 103073226710624, face = 132445003909609 }, -- a director's lab coat with steel plates, indigo shirt and tie
		Voidhound = { clothes = 72605441879492, face = 0 }, -- a starfield machine shell with ultraviolet seams
		Morrow = { clothes = 124073096104760, face = 0 }, -- a stage tuxedo lined in violet, mirror shards and card suits
		Clawback = { clothes = 118389979001189, face = 0 }, -- a mustard repo jumpsuit, charcoal panels, the hook mark
		Gale = { clothes = 93321209543915, face = 0, keepFeet = true }, -- a teal fighter's sash top with wind swirls, black hakama
		-- the one-side chains (2026-11-22): Night Shift (Vigil) and The Double Cross (Syndicate)
		Rosa = { clothes = 79350996291205, face = 0 }, -- teal night-shift scrubs, the St. Brigid's cross, white clogs
		Tilly = { clothes = 84114825692447, face = 0 }, -- a two-tone cherry and cream driver's jacket, the dice patch
		NightDoctor = { clothes = 140410728977396, face = 0 }, -- a black surgeon's coat, violet piping, glowing Spark vials
		MarshalBrass = { clothes = 126803213811053, face = 0 }, -- a bounty marshal's leather coat, tin star, cuff bandolier
		Penny = { clothes = 134443093138468, face = 0 }, -- a pink varsity jacket with white sleeves, the fan club's star on the back
		Juniper = { clothes = 134064310606357, face = 0 }, -- a mustard keeper's jumper with a navy wave band, a red kerchief, rubber boots
		Roxy = { clothes = 108495229179496, face = 0 }, -- a magenta velvet tuxedo jacket, black satin lapels, the gold microphone brooch
		Superfan = { clothes = 99064329705063, face = 0 }, -- a home-made blue and gold hero suit, a lopsided felt star, stitches showing
		Wrecker = { clothes = 128004179105911, face = 0 }, -- an olive oilskin salvage coat over a diver's rig, rope coil, rubber waders
		Glitterbomb = { clothes = 116499084160760, face = 0 }, -- a hot pink sequinned stage suit, gold sparkle bursts, white gloves
		-- The Curfew Bell (Old Town district chain, 2026-11-23)
		Ines = { clothes = 98678625758206, face = 0 }, -- a soot-brown lamplighter's work coat, brass buttons, a stitched lantern
		Bellman = { clothes = 107977980896762, face = 0 }, -- a night-black frock coat in bell brass, a maroon waistcoat, the clock on its chain
		Marisol = { clothes = 110624349240113, face = 0 }, -- hi-vis orange overalls over a navy tee, reflective bands, the co-op anchor and 9 on the back
		Harbourmaster = { clothes = 126849970654829, face = 0 }, -- a navy double-breasted harbour coat, gold braid, a gull bell badge, the anchor on the back
		Des = { clothes = 117060842837496, face = 0 }, -- a navy security guard shirt, mustard flashes, a gold shield badge, the tower Z on the back
		Architect = { clothes = 109437919221730, face = 0 }, -- a charcoal long coat over blueprint panels, sky-blue circuit trim, a drafting compass on the back
		Milo = { clothes = 136035254540188, face = 0 }, -- a green and orange striped tee, a pencil and notebook patch, a treehouse drawn on the back
		Primrose = { clothes = 111520420588936, face = 0 }, -- a lilac twinset with pearls, a green gardening apron, a clipped hedge and rule book on the back
		Bree = { clothes = 133661954583813, face = 0 }, -- a red lifeguard top with a white cross and whistle, red board shorts
		Beachcomber = { clothes = 101029913372252, face = 0 }, -- a mustard oilskin with shell necklaces, a teal neckerchief, a metal detector on the back
		Odessa = { clothes = 108931616346341, face = 0 }, -- a green cardigan over a cream blouse, seed-packet pockets, the library key, wheat on the back
		Thrapp = { clothes = 118543837389447, face = 0 }, -- a mustard three-piece suit, black waistcoat, a blue prize ribbon, the Thrapp sunburst on the back
		Rico = { clothes = 110260844057508, face = 0 }, -- a deep purple busker's jacket with gold trim and a J pocket, black jeans, red-and-white sneakers
		Conductor = { clothes = 133940804235767, face = 0 }, -- a crimson conductor's coat, double brass buttons, the ticket punch, Brightharbor Transit's winged wheel on the back
		Hollis = { clothes = 88002366093542, face = 0 }, -- an orange hi-vis vest with reflective bands over a sky-blue work shirt, pencils, a crossed pick on the back
		Surveyor = { clothes = 109309434211640, face = 0 }, -- a khaki field coat with teal trim, four flap pockets, a measuring tape strap, contour lines and a theodolite on the back
		Juno = { clothes = 98364738021337, face = 0 }, -- a teal wetsuit with orange side panels, a dive knife strap, an orange salvage float on the back
		SalvageKing = { clothes = 104631055781262, face = 0 }, -- a navy dive jacket with gold piping, a ship's-wheel crest, a spotlight star and waves on the back
		Priya = { clothes = 139235674952245, face = 0 }, -- an Exchange runner's green floor jacket, lanyard pass, a runner's card with a rising chart on the back
		Crasher = { clothes = 130142948462241, face = 0 }, -- a black power suit with gold pinstripes, a gold coin brooch, a red falling chart and coins on the back
		Ludo = { clothes = 134009691312096, face = 0 }, -- an orange cable-knit jumper with a navy band and anchor badge, a life ring and crossed oars on the back
		Fogmaker = { clothes = 84685833598290, face = 0 }, -- a grey oilskin coat with gold buttons and a tug badge, two fog tanks and fog on the back
		Fenn = { clothes = 83828638023093, face = 0 }, -- a white baker's jacket, a flour-dusted brown apron with a rolling pin, a wheat sheaf and a bun on the back
		Confectioner = { clothes = 98285126454065, face = 0 }, -- a pink and white candy-striped coat, a lollipop crest, a whisk and a swirl lollipop on the back
		Kofi = { clothes = 79932254333329, face = 0 }, -- a purple bomber jacket, headphones round the neck, a bolt patch, a record and signal arcs on the back
		Bea = { clothes = 111671632166189, face = 0 }, -- mint vet's scrubs, a stethoscope, a paw print pocket, a big paw print and a bone on the back
		KennelKing = { clothes = 124609797795410, face = 0 }, -- a royal-purple judge's coat, gold braid, a red sash, a rosette, a crown and a bone on the back
		Mags = { clothes = 136187320825733, face = 0 }, -- a navy and white striped top, a yellow oilskin apron with a fish, a big fish and crossed hooks on the back
		GullKing = { clothes = 73348350139659, face = 0 }, -- a white feathered coat, a yellow beak collar, a crown crest with a chip fork, grey gull wings on the back
		Clem = { clothes = 76655958522105, face = 0 }, -- a red plaid shirt under denim overalls, a pencil in the bib, a horseshoe and a cow-print patch on the back
		Saucerman = { clothes = 111125359778333, face = 0 }, -- a silver sequin showman's jacket, an alien-head badge, a flying saucer with a green beam on the back
		Rory = { clothes = 140725432550637, face = 0 }, -- a khaki field shirt, a red bandana, a brush and trowel, an ammonite and a dino footprint on the back
		FossilQueen = { clothes = 133273722697865, face = 0 }, -- a deep-green safari coat, gold buttons, an amber pendant, crossed pickaxes and a gold ammonite on the back
		Coralie = { clothes = 105140982924681, face = 0 }, -- a sea-green wetsuit top, a coral-pink stripe, a dive torch, a seahorse and coral sprigs on the back
		Angler = { clothes = 102407052014177, face = 0 }, -- a deep-navy long coat, a jagged white collar, a glowing bulb crest, a rod and glowing lure on the back
		Odile = { clothes = 106719156235867, face = 0 }, -- a burgundy blazer, a white shirt and black bow, a gallery pass, a palette pin, a framed sunrise on the back
		Forger = { clothes = 77797690384648, face = 0 }, -- a paint-splattered white smock, a black turtleneck, a gold brush crest, two identical paintings on the back
		Hattie = { clothes = 113117140494255, face = 0 }, -- a royal-blue post shirt, a mail bag strap, an envelope badge, a gold post horn on the back
		Postmaster = { clothes = 113412596153165, face = 0 }, -- a charcoal postmaster's coat, a red bow tie, a gold stamp crest, a whirlwind of envelopes on the back
		Dex = { clothes = 85855869273186, face = 0 }, -- a tan turnout coat with reflective stripes, red braces, an Engine 9 badge, a red 9 shield on the back
		Firebug = { clothes = 119030194725771, face = 0 }, -- a slick orange suit, a flame tie, a sprinkler badge, a sprinkler spraying little flames on the back
		Suki = { clothes = 85139093689558, face = 0 }, -- a sky-blue hoodie, a pink kite with a bow tail, a ball of string, a rainbow kite on the back
		SkyBaron = { clothes = 120271431853912, face = 0 }, -- a navy pilot's coat, a white silk scarf, gold wings, a parcel badge, a gold propeller on the back
		Tali = { clothes = 112226385391977, face = 0 }, -- a khaki ranger shirt, a green neckerchief, a shell badge, a sea turtle on the back
		Goldtooth = { clothes = 114606826634001, face = 0 }, -- a red pirate captain's coat with gold braid, a ruffled shirt, a skull-and-coins crest, a treasure map on the back
		Hank = { clothes = 115487760106721, face = 0 }, -- a red-and-white striped carnival waistcoat, a wrench, ride tickets, a Ferris wheel on the back
		Oriel = { clothes = 79021975629006, face = 0 }, -- a violet starry fortune teller's robe, a gold sash, a crystal ball crest, an eye in a crescent moon on the back
		Wes = { clothes = 94791554688950, face = 0 }, -- a sky-blue tee with a torch beam, a question mark on the back, denim shorts, red sneakers
		HollowGhost = { clothes = 88720077042412, face = 0 }, -- a ragged grey ghost sheet over a black suit, green eye holes, a chain of old keys on the back
		Ozzie = { clothes = 102171700701099, face = 0 }, -- an olive work shirt under an orange hi-vis vest, a rock hammer, a glowing crystal on the back
		Facet = { clothes = 84705530377438, face = 0 }, -- a teal gown cut like a gem, a collar of stones, a jeweler's loupe, a cut gem on the back
		Ana = { clothes = 84616453263736, face = 0 }, -- a sky-blue wetsuit top, headphones, a sonar screen, a whale tail on the back, orange fins
		Barnacle = { clothes = 119583554369602, face = 0 }, -- a barnacled sea-green ringmaster's tailcoat, a cream waistcoat, an anchor crest, a rope net on the back
		Benji = { clothes = 107378953884026, face = 0 }, -- a red usher's jacket with gold buttons, a name badge, a film strip, a gold star on the back
		Critic = { clothes = 104875548036949, face = 0 }, -- a black velvet dinner jacket, a red cravat, a press pass, a thumbs-down on the back
		Kai = { clothes = 107164184757838, face = 0 }, -- an orange striped tank over a sky tee, a spade and a bucket, a sandcastle on the back
		Gritt = { clothes = 124089326764392, face = 0 }, -- a gold-trimmed sand blazer, a trophy crest, champion's ribbons, a crowned tower on the back
		Abe = { clothes = 115103444056348, face = 0 }, -- a white beekeeper's jacket, olive pockets, a smoker and a honey dipper, a honeycomb on the back
		Buzz = { clothes = 122151880369950, face = 0 }, -- a yellow-and-black striped gown, a honeycomb collar, a crown crest, bee wings on the back
		Theo = { clothes = 82934305508973, face = 0 }, -- a blue club hoodie, a gold atom crest, a pencil and a screwdriver, a storm cloud on the back
		Dazzle = { clothes = 74364551618584, face = 0 }, -- a sparkling purple lab coat, a gold bow tie and star badge, goggles, a light bulb on the back
		Luna = { clothes = 137086015967008, face = 0 }, -- a starry navy hoodie, a gold crescent moon, a star chart, a ringed planet on the back
		Meteor = { clothes = 82749524512718, face = 0 }, -- a star-spangled navy showman's jacket, orange lapels, a rock on a chain, a meteor on the back
		Jojo = { clothes = 89215195561359, face = 0 }, -- a black crew tee, an orange CREW band, a pass on a lanyard, an amp on the back
		Volume = { clothes = 70835840691757, face = 0 }, -- a studded black leather tour jacket, a pink bolt, a gold VIP pass, a speaker stack on the back
		Isla = { clothes = 73589026133447, face = 0 }, -- a green wetsuit top, a cream chest panel, a kelp frond, an otter badge, a rope coil and a kelp leaf on the back
		Dredge = { clothes = 118679695143720, face = 0 }, -- a navy admiral's coat, gold braid and buttons, a net across the chest, a gold anchor on the back
		Remy = { clothes = 99860516678404, face = 0 }, -- a sky-blue rescue tee, an orange life vest, a seal badge and whistle, a white seal on the back
		Undertow = { clothes = 100207764944768, face = 0 }, -- a white linen blazer over a wave shirt, gold sunglasses, a gold wave crest on the back
		Peggy = { clothes = 71985701622577, face = 0 }, -- a mustard plaid flannel, brown dungarees, an ear of corn in the bib, a pumpkin on the back
		Husk = { clothes = 111956544714198, face = 0 }, -- a plum showman's coat, orange lapels, a corn-husk fringe, a jack-o'-lantern on the back
		Ramon = { clothes = 78175908810444, face = 0 }, -- a red marshal's jacket, gold epaulettes, a white sash, a whistle, a gold star on the back
		Confetti = { clothes = 102653623702047, face = 0 }, -- a confetti-spattered violet tailcoat, gold lapels, a party popper, a pink gift bow on the back
		Otto = { clothes = 97557549821310, face = 0 }, -- a moss-green cardigan, a cream shirt and bow tie, chisels in an apron pocket, a red curtain on the back
		Marionette = { clothes = 73881888962022, face = 0 }, -- a plum velvet coat, gold control-bar epaulettes, silver strings, a control bar on the back
		Lani = { clothes = 76259906864384, face = 0 }, -- a teal wave-striped rash guard, a sun badge, a whistle, a white wave on the back, hibiscus board shorts
		Wade = { clothes = 97271963268795, face = 0 }, -- a patch-covered orange wetsuit jacket, a cracked gold trophy crest, a snapped surfboard on the back
		Rocco = { clothes = 111686058286079, face = 0 }, -- a white cook's jacket, red buttons, an orange neckerchief, a striped apron with a ladle, paper lanterns on the back, checked trousers
		Frank = { clothes = 99144735445769, face = 0 }, -- a mustard suit jacket with ketchup drips, a red tie, a gold burger crest, a neon OPEN sign on the back
		Delphine = { clothes = 106456046902796, face = 0 }, -- a teal pilot's jumpsuit, a gold zip and wing badge, bubbles, a porthole with a fish on the back, knee pads, white boots
		Bram = { clothes = 115403092807535, face = 0 }, -- a rust diving coverall with brass rivets, a porthole with a coin, a map tube on the back, a tool belt with wrenches, patched knees
		Hazel = { clothes = 85015478765508, face = 0 }, -- a moss-green jumper with a knitted sheep, a blue rosette, a crook and rope on the back, cord trousers with green patches, wellies
		Mohair = { clothes = 131508034344604, face = 0 }, -- a hot-pink cable-knit gown, a fur collar, a yarn ball brooch, crossed knitting needles on the back, striped tights
		Roxie = { clothes = 83404596991192, face = 0 }, -- a red racing jacket with black flames, a checkered patch, a grinning monster truck wheel on the back, striped racing trousers
		Lugnut = { clothes = 134092132723223, face = 0 }, -- a black racing suit with hazard stripes, patches of his own face, a lug nut medallion, a dented LOU helmet on the back, checkered trousers
		Ingrid = { clothes = 110501660492760, face = 0 }, -- an ice-blue fleece with snowflakes, a whistle on a red lanyard, a COACH patch, crossed skates on the back, navy leggings
		Slush = { clothes = 78785352768256, face = 0 }, -- a flame-orange sales suit, a red tie, thermometers in the pocket, a SunDome sun badge on the back, tan trousers
		Kailani = { clothes = 107750334873852, face = 0 }, -- a teal wetsuit with pink hibiscus flowers, a pearl pouch, an open oyster with a pearl on the back, pink knee pads
		Percival = { clothes = 96686332407094, face = 0 }, -- a midnight-blue velvet diving tailcoat, pearl buttons, a monocle porthole, ropes of pearls on the back, striped silk trousers
		Daisy = { clothes = 122999374589157, face = 0 }, -- a red and white gingham shirt, a suede vest, a gold horseshoe pocket, a pony rosette on the back, jeans with brown knee patches
		Bixby = { clothes = 115523730238697, face = 0 }, -- a purple rodeo shirt with a white yoke and silver fringe, rhinestone stars, a lasso on the back, black studded chaps, a horseshoe buckle
		Petra = { clothes = 70764644947718, face = 0 }, -- a green climbing tank top with a mountain badge and chalk handprints, a rope coil on the back, a red harness, a chalk bag
		Gorman = { clothes = 138793880493042, face = 0 }, -- a black and gold tracksuit with his own mountain logo, a whistle and stopwatch on lanyards, gold stripes, white trainers
		Lottie = { clothes = 132557940356601, face = 0 }, -- a red-and-white striped waistcoat over a cream blouse, a carousel-horse badge, a painted horse on the back, a key ring
		Sterling = { clothes = 79644843467966, face = 0 }, -- an auctioneer's mustard-check three-piece suit, a red bow tie, a gold watch chain, a LOT tag, a gold gavel on the back
		Wendell = { clothes = 134179026683966, face = 0 }, -- green overalls over a yellow shirt, a leaf park badge, a canvas coin pouch, a skimmer net on the back, green rubber boots
		Mint = { clothes = 100977670813039, face = 0 }, -- a bottle-green velvet frock coat with gold coin buttons, a sash of gold coins, a loupe on a chain, a giant gold coin on the back
		Olive = { clothes = 135764089116935, face = 0 }, -- a red bandleader's jacket with gold frogging, shoulder boards and cuffs, a gold lyre on the back, white trousers with a red stripe
		Prim = { clothes = 80659050520055, face = 0 }, -- a lilac skirt suit, a pearl necklace, a silver ear trumpet on a chain, a crossed-out music note on the back
		Greta = { clothes = 129485167139197, face = 0 }, -- a blue cardigan over a white blouse, a gold chess-knight brooch, a chessboard on the back, brown trousers
		Gambit = { clothes = 129490715597444, face = 0 }, -- a black-and-white checked waistcoat, a black bow tie, a gold king on a chain, a chess knight on the back
		Static = { clothes = 90514260183559, face = 0 }, -- a grey TV-static coat, a black collar, a microphone crest, a broken antenna on the back
		-- the famous fakes (lore step 4; finale villains too): a hero suit each in place of the creator suit (its
		-- cape, gloves, boots, shoulders, belt and chest emblem stay; the chest leaves the emblem's spot as a
		-- field), a famous face of its own and that face cracked to the metal for the unmask. Preview
		-- art/preview/people_6.png (front and back).
		Radiant = { clothes = 98068500967035, face = 106699728660409, cracked = 137005297509723 }, -- gold, a white dawn yoke, sunrise rays; a rising sun on the back
		Bulwark = { clothes = 116363104603810, face = 129527751609547, cracked = 140144429385939 }, -- royal blue armour, a yellow-edged silver chest plate, a hex back
		Skylance = { clothes = 88797281558131, face = 75221313254249, cracked = 130978478789779 }, -- azure, three white streaks edged in cyan; chevrons on the back
		-- Act 3 (missions lane, 2026-11-23; Config.Story.dress): the Hero Hall gatekeepers' Mk II suits (each famous
		-- fake's suit in the upgrade's colours with glowing circuit traces and a II chevron badge; the same famous
		-- face cracks on the unmask) and Crane's body of stolen powers (black plate lit by cyan Spark veins and stars,
		-- a burst of light in a gold ring, the gold C on the back). Preview art/preview/people_9.png.
		RadiantMk2 = { clothes = 105656063861906, face = 0, cracked = 137005297509723 }, -- black and gold, electric yellow rays, orange traces
		BulwarkMk2 = { clothes = 119648207410240, face = 0, cracked = 140144429385939 }, -- charcoal and gold armour, red edges and traces
		SkylanceMk2 = { clothes = 133793889595699, face = 0, cracked = 130978478789779 }, -- midnight, ultraviolet streaks, cyan traces
		CraneStolen = { clothes = 97002612082474, face = 0 }, -- black plate lit by cyan Spark veins, the burst of light, gold trim
	},
	-- The named cast with no creator look (2026-11-19, the hair fit pass): each one's Roblox catalog face and hair,
	-- by name from Config.CatalogLooks, picked for who they are (hair = false: none, a hood or bald). Keys are
	-- Config.Story.guides.speakers keys and Config.Mentors ids. The game wears these on the helpers' rigs, the
	-- mentors' allies and Crane on the stage (NpcRig.wearCast), and art/panels/cast.luau draws the portraits
	-- with them, so the art matches the world. People with a creator look name catalog pieces in the look itself.
	-- (beard: an optional Config.CatalogLooks.beards name, gap-villains 2026-11-19)
	cast = {
		patch = { face = "Check It", hair = "Pal Hair" }, -- the Vigil's hacker kid: quick and cocky
		crane = { face = "Know-It-All Grin", hair = "Brown Charmer Hair" }, -- the smiling CEO on every screen
		insider = { face = "Stare", hair = false }, -- a voice in a hood
		copy = { face = "Sinister", hair = "Black Short Wolf Cut" }, -- your robot copy
		squall = { face = "Bandage", hair = false }, -- Gale Warning's robot officer (EL 873): a patched steel face under his cap
		WeatherDesk = { face = "Friendly Grin", hair = "Blonde Action Ponytail" }, -- Winnie Weatherby, BHN 24's weather presenter (Gale Warning)
		toymaker = { face = "Mr. Chuckles", hair = false, beard = "Styled Beard White" }, -- the toy shop's old inventor, bald and sly
		lark = { face = "Alright", hair = "Shimmering Brown French Braids" }, -- Patch's big sister, a flier
		wren = { face = "Smiling Girl", hair = "Black Flowy Pigtails" }, -- the runaway student
		toby = { face = "Big Sad Eyes", hair = "Blonde Spiked Hair" }, -- the boy whose Spark winds when upset
		flint = { face = "Bandage", hair = "Crimson Shaggy 2.0" }, -- a young fighter, a plaster across the nose
		finn = { face = "Joyful Smile", hair = "Cool Boy Hair" }, -- Skipper Nell's deckhand grandson
		dace = { face = "Awkward Grin", hair = "Short Blue Hair" }, -- the diver whose dredger cracked the seal
		ambrose = { face = "Winky", hair = "Platinum Blonde Bundles", beard = "Fancy Moustache" }, -- an old stage magician, long white hair
		-- the hangouts' hosts (Everything Left 737, Config.Hangouts)
		dot = { face = "Friendly Grin", hair = "Lavender Updo" }, -- the Starlite Diner's owner
		rook = { face = "Mildly Irritated Face", hair = false, beard = "Captain's Beard Black" }, -- the Rusty Hook's barman
		bea = { face = "Glee", hair = "Blonde Action Ponytail" }, -- the Vigil's coach
		vale = { face = "Good Intentioned", hair = "Supermodel Sidepart Hair (Black)" }, -- Crane Tower's receptionist
		hoshi = { face = "Chill", hair = "Messy Samurai Ponytail in Brown", beard = "Styled Beard White" }, -- the calm old master
		CaptainMeridian = { face = "Smile", hair = "Beautiful Hair for Beautiful People" }, -- the by-the-book flyer
		OldBeacon = { face = "Friendly Grin", hair = "Hair Base In Brown", beard = "Styled Beard Brown" }, -- the old street hero, the drill coach
		TheMargrave = { face = "Take Over the World", hair = "Purple and Blue Male Hair Slick" }, -- the money man
		TheVelvetPaw = { face = "Slickfang", hair = "Black Trendy Messy Buns" }, -- the cat burglar (buns for ears)
		-- missions lane (2026-11-20): Act 1's mission talks
		driver = { face = "Aghast", hair = "Hair Base In Brown" }, -- Framed: the bus driver on the bridge
		lookout = { face = "Slickfang", hair = "Black Short Parted Hair" }, -- Framed: the Syndicate's lookout
		grocer = { face = "Mildly Irritated Face", hair = "Cinnamon Hair" }, -- The Copy: the robbed shop owner
		fence = { face = "Meanie", hair = "Black Messy Hairstyle" }, -- The Copy: the Syndicate's fence
		producer = { face = "Good Intentioned", hair = "Black Ponytail" }, -- Live: the show's producer
		stagehand = { face = "Blinky", hair = false }, -- Live: the stagehand under a hood
		parent = { face = "Bad News Face", hair = "Black Braid" }, -- Most Wanted: the Spark family's parent
		freed = { face = "Anime Surprise", hair = "Braided Ponytail Redhead" }, -- Most Wanted: a freed Spark
		-- Act 2 (2026-11-22): June Crane, Silas's little sister (her portrait card; seen only as a hologram)
		june = { face = "Freckled Grin", hair = "Light Brown Ethereal Hairstyle" },
		-- Act 3 (2026-11-22): Duchess Vanta in person after the truce's unmasking (her side quest giver look's face and hair)
		vanta = { face = "Sinister", hair = "Supermodel Sidepart Hair (Black)" },
	},
	-- The named helpers a side quest step draws (who stands in for a `find` step's witness, or the one carried in
	-- a `carry` step): chain id, step number and side; `speaker` is their Config.Story.guides.speakers card (its
	-- portrait's skin and hair); shirt and pants colour them until their outfit is uploaded. Tests check each row
	-- still points at a witness or carry step.
	helpers = {
		Wren = {
			chain = "HeroAcademy",
			step = 4,
			side = "hero",
			speaker = "wren",
			shirt = { 30, 45, 100 },
			pants = { 120, 124, 132 },
		},
		Toby = {
			chain = "WindUpLane",
			step = 3,
			side = "hero",
			speaker = "toby",
			shirt = { 90, 170, 230 },
			pants = { 60, 90, 150 },
		},
		Flint = {
			chain = "ThePit",
			step = 2,
			side = "hero",
			speaker = "flint",
			shirt = { 200, 50, 45 },
			pants = { 40, 40, 46 },
		},
		Finn = {
			chain = "SaltDogs",
			step = 6,
			side = "hero",
			speaker = "finn",
			shirt = { 250, 130, 40 },
			pants = { 190, 175, 140 },
		},
		Dace = {
			chain = "SunkenCity",
			step = 3,
			side = "hero",
			speaker = "dace",
			shirt = { 240, 120, 30 },
			pants = { 30, 30, 36 },
		},
		Ambrose = {
			chain = "LastOwner",
			step = 2,
			side = "hero",
			speaker = "ambrose",
			shirt = { 30, 34, 80 },
			pants = { 24, 24, 30 },
		},
		Hoshi = {
			chain = "TakenMaster",
			step = 5,
			side = "hero",
			speaker = "hoshi",
			shirt = { 120, 140, 160 },
			pants = { 30, 32, 44 },
		},
	},
}

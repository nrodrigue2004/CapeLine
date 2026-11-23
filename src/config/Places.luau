-- Place table (spec: Fly-in planet travel). Phase 1 is one place; Phase 3 adds the moon Calder as its own
-- place reached by flying through the orbit ring. Ids are filled in by nate when the places are published.
-- 2026-11-21 (Everything Left 736): the orbit, Calder and the alien planet are built as zones in this place for
-- now (Config.Space, SpaceService); a world whose placeId is set here can later move to its own place, reached by
-- the same rings and entry (the arrival burst plays as that place's loading screen, spec).
-- 2026-11-22 (Everything Left 357, 501): the places moved under `places` and the teleport helper's numbers sit in
-- `teleport` (Shared.TeleportRules, TeleportHub): a party hop puts a squad in one server of a place (0: the place
-- is not published yet and nobody moves), and a failed hop retries after `backoff` s.
return {
	places = {
		Brightharbor = { placeId = 0, role = "City" }, -- 0: this place (game.PlaceId) for joins
		Calder = { placeId = 0, role = "Planet", phase = 3 },
		Thalyx = { placeId = 0, role = "Planet", phase = 3 }, -- the alien planet (DRAFT name)
		Ironmere = { placeId = 0, role = "City", phase = 2 },
	},
	teleport = {
		retries = 3, -- a hop that fails for a reason worth retrying tries again up to this many times
		backoff = { 2, 4, 8 }, -- s before each retry
		partyMax = 4, -- a squad (Config.Squad.max) hops together
		near = 40, -- studs: squadmates this close travel with the leader (spec: friends within 40 studs)
		-- Enum.TeleportResult names worth another try (the rest stop and say why)
		retryOn = { "Failure", "Flooded" },
	},
}

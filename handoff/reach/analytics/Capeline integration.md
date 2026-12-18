# Capeline: adding the studio-wide FunnelKit

For the Capeline thread. Ragdoll Rides (commit 494bd88 on `claude/project-thread-tgvwmu`) and Mossbell Stand (8bc487d) already run it, so use them as the worked examples (`src/server/Services/Analytics.luau` in Ragdoll Rides).

## Files
- `analytics/FunnelKit.luau` goes to `src/shared/FunnelKit.luau` unchanged. It is the same file in every game, so copy it and never fork it.
- `analytics/funnelkit_test.luau` goes to `tests/funnelkit_test.luau` unchanged. Call it from `tests/run.luau` with `require("./funnelkit_test")(test, check, FunnelKit, FunnelDef, ProfileSchema.default())`.
- `analytics/capeline/FunnelDef.luau` is a draft that goes to `src/shared/FunnelDef.luau`. It has 12 stages: Joined, Opening done, Hero created, Level 5, First world boss, Level 10, Level 15, Level 20, Act 1 done, Level 30, Level 40, First legacy. Tested against the M12 ProfileSchema: a new profile is at stage 1, and opening + created + level 12 + one boss gives stage 6. Reorder it if the real pacing differs. Once the game is live, only add stages at the end.

## Wiring (about 60 lines, as in Ragdoll Rides)
1. Add `funnel = FunnelKit.blank()` to `ProfileSchema.default()` and keep it out of the client view.
2. In Analytics, call `FunnelKit.new(FunnelDef, sink, os.time)`. The sink calls `AnalyticsService:LogFunnelStepEvent` and `:LogCustomEvent` directly, takes a slot from the existing per-minute budget at top priority, and prints `[Funnel]` lines in Studio, because events only send from published games.
3. Register the 4 new event names in `AnalyticsSchema.EVENTS` if `Analytics.event` is reused: `session_start`, `stage_reached`, `session_end`, `first_session_end`. Capeline would then have 39 of Roblox's 100 names. The funnels `Progress` and `Returns` bring Capeline to 7 of Roblox's 10.
4. Hook it up in four places:
   - On `DataService.Loaded`, run `profile.funnel = FunnelKit.fill(profile.funnel)` and then `funnels:join(player, profile.funnel, profile)`.
   - Every 5 s, or on level, story and boss changes, call `funnels:check(player, profile)` and `funnels:activity(player, state)`. The `leaving()` state in AnalyticsHooks is a ready-made activity: downed, the scene, boss, pvp or idle.
   - On `DataService.Leaving`, call `funnels:leave(player, reason)` before the save. The reason comes from `Enum.PlayerExitReason`: CreatorKick becomes `kicked` and PlatformKick becomes `kicked_roblox`. If IdleWatch or Player.Idled fired in the last 150 s, the reason is `idle`.
   - On `game:BindToClose`, call `funnels:shutdown()`.
5. Call `funnels:hop(player)` before any teleport to another Capeline place (the planets). A rejoin within 180 s then counts as the same session.
6. The existing `leave` event covers the same ground as `session_end`. Keep it or drop it; that is the Capeline thread's call.

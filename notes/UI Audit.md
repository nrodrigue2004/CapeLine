# Capeline UI and menu audit

Written by `bash tests/ui_audit.sh` (every screen and panel drawn headless by tests/uishot.luau at each size, then tests/ui_audit.py).

**Findings:** 0 Critical, 0 High, 1 Medium, 21 Low.

**Drawn:** PC 35 screens; Tablet 35 screens; Phone 35 screens; SmallPhone 35 screens; TallPhone 35 screens.

## Medium
- **busy** (SmallPhone): the button "★" (TextButton) is 28 px, small for a thumb

## Low
- **creator** (SmallPhone): the text "Drag to turn" (TextLabel) is 8 px
- **creator_body** (SmallPhone): the text "Drag to turn" (TextLabel) is 8 px
- **creator_hair** (PC, Tablet): the text "Beautiful Hair for Beautiful People" (TextLabel) is 10 px
- **creator_hair** (PC, Tablet): the text "Belle Of Belfast Long Red Hair" (TextLabel) is 10 px
- **creator_hair** (SmallPhone): the text "Drag to turn" (TextLabel) is 8 px
- **creator_head** (SmallPhone): the text "Drag to turn" (TextLabel) is 8 px
- **creator_suit** (SmallPhone): the text "Drag to turn" (TextLabel) is 8 px
- **creator_visage** (SmallPhone): the text "Drag to turn" (TextLabel) is 8 px
- **creator_weapon** (SmallPhone): the text "Drag to turn" (TextLabel) is 8 px
- **gear** (SmallPhone): the text "Legendary Head ilvl 11  WORN" (TextButton) is 9 px
- **journal** (Tablet): "Radar" (Radar) is partly under "QUESTS" (Journal), which is drawn on top
- **journal** (PC, Phone, SmallPhone): "Radar" (Radar) is partly under "STORY" (Journal), which is drawn on top
- **journal_jobs** (Tablet): "Radar" (Radar) is partly under "QUESTS" (Journal), which is drawn on top
- **journal_jobs** (PC, Phone, SmallPhone): "Radar" (Radar) is partly under "STORY" (Journal), which is drawn on top
- **journal_lore** (Tablet): "Radar" (Radar) is partly under "QUESTS" (Journal), which is drawn on top
- **journal_lore** (PC, Phone, SmallPhone): "Radar" (Radar) is partly under "STORY" (Journal), which is drawn on top
- **journal_rep** (Tablet): "Radar" (Radar) is partly under "QUESTS" (Journal), which is drawn on top
- **journal_rep** (PC, Phone, SmallPhone): "Radar" (Radar) is partly under "STORY" (Journal), which is drawn on top
- **journal_rogues** (Tablet): "Radar" (Radar) is partly under "QUESTS" (Journal), which is drawn on top
- **journal_rogues** (PC, Phone, SmallPhone): "Radar" (Radar) is partly under "STORY" (Journal), which is drawn on top
- **menu** (TallPhone): "Leap" (Hud) is partly under "BOARDS" (DockMenu), which is drawn on top


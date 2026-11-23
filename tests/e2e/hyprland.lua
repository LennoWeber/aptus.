-- The nested Hyprland's config (07 §13). nested.py copies this file to <tmp>/cfg/hyprland.lua
-- beside an aptus → <repo>/hypr link (nothing in the repo), with HOME the temporary home.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
hl.config({ input = { kb_layout = "de,us" } })   -- two layouts: the layout OSD test switches them
-- A fresh temporary HOME has no lastVersion: Hyprland would open its "Hyprland Updated" and
-- donation windows, which ignore a close request and so hold the graceful end (S6) open.
hl.config({ ecosystem = { no_update_news = true, no_donation_nag = true } })

-- >>> aptus >>>
require("aptus.init")
-- <<< aptus <<<

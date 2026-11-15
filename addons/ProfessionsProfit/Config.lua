-- Config.lua | ProfessionsProfit | WoW Forever 1.60.1 (interface 16001)
-- Tuning constants only. Do not recreate the table (Init.lua owns the namespace).

local Addon = _G.ProfessionsProfit
local Config = {}
Addon.Config = Config

-- String passed to every Auctionator API call (their API requires a caller id).
Config.CALLER_ID = "ProfessionsProfit"

-- Delay before re-reading visible rows after a price database update, seconds.
Config.REFRESH_DELAY = 1.0

-- Row label.
Config.FONT = "GameFontHighlightSmall"
Config.LABEL_X = -2
Config.COLOR_PROFIT = { 0.30, 0.90, 0.35 }
Config.COLOR_PARTIAL = { 0.55, 0.85, 0.55 }

-- Negative and zero profit values are not shown (see README).
Config.HIDE_NON_POSITIVE = true

_G.ProfessionsProfit = Addon

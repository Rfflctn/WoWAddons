-- Config.lua | ProfessionsProfit | WoW Forever 1.60.1 (interface 16001)
-- Tuning constants only. Do not recreate the table (Init.lua owns the namespace).

local Addon = _G.ProfessionsProfit
local Config = {}
Addon.Config = Config

-- String passed to every Auctionator API call (their API requires a caller id).
Config.CALLER_ID = "ProfessionsProfit"

-- Delay before re-reading visible rows after a price database update, seconds.
Config.REFRESH_DELAY = 1.0

-- How often to compare used prices with the Auctionator DB while the profession
-- window is open (live refresh without reopening the window).
Config.POLL_INTERVAL = 2

-- Retry rows that have no price at all every N polls (2 s * 5 = 10 s).
Config.RETRY_POLLS = 5

-- Row label.
Config.FONT = "GameFontHighlightSmall"
Config.LABEL_X = -2
Config.COLOR_PROFIT = { 0.30, 0.90, 0.35 }
Config.COLOR_PARTIAL = { 0.55, 0.85, 0.55 }

-- Auction house tooltip: profit of the item crafted by the hovered recipe item.
-- Independent from the recipe-list display; /pp ah on|off toggles it.
Config.AH_TOOLTIP_DEFAULT = true
Config.COLOR_COST = { 0.90, 0.82, 0.45 }
Config.COLOR_PRICE = { 0.80, 0.80, 0.80 }
Config.COLOR_MUTED = { 0.62, 0.62, 0.62 }
Config.COLOR_LOSS = { 0.90, 0.45, 0.40 }

-- "Profitable" group in the recipe list (/pp adv on|off). Off by default: the
-- tree API is undocumented, so the section is opt-in until it proves stable.
Config.ADV_SECTION_DEFAULT = false

-- Minimum-profit filter (ProfessionsProfitDB.minProfit, edited in the box at the
-- top of the recipe list). 0 = no threshold: loss-making rows stay visible in the
-- recipe list (red). The "Profitable" section (/pp adv) never lists losses.

_G.ProfessionsProfit = Addon

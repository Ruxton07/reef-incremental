-- Client initialization script

-- Initialize the sanctuary claim system
local SanctuaryClaimClient = require(script.SanctuaryClaim)
SanctuaryClaimClient.init()

-- Export GuiManager for utility use
local GuiManager = require(script.GuiManager)

-- Make updateGuis available globally for easy access
_G.updateGuis = function()
	GuiManager.updateGuis()
end

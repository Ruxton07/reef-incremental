-- Server initialization script
-- This script runs when the server starts and initializes core server systems

-- Initialize SaveDataManager
-- This must be required to activate ProfileService integration
-- SaveDataManager will automatically handle loading/saving player profiles
local SaveDataManager = require(script.SaveDataManager)

print("[Server] SaveDataManager initialized - ProfileService integration active")

-- Initialize AdminCommands
-- This sets up admin chat command handling
require(script.AdminCommands)

print("[Server] AdminCommands initialized")

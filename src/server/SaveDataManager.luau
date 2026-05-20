-- SaveDataManager module
-- Handles all ProfileService integration for saving and loading player data
-- This module is responsible for:
--   1. Creating the ProfileStore with the correct data template
--   2. Loading player profiles when they join
--   3. Providing methods to access and modify player save data
--   4. Handling profile saving and cleanup when players leave
--
-- USAGE:
--   This module should be required once in server initialization code
--   It automatically handles loading profiles when players join and releasing them when they leave.
--
--   Example usage in other scripts:
--     local SaveDataManager = require(script.Parent.SaveDataManager)
--     local saveData = SaveDataManager.getSaveData(player)
--     if saveData then
--         saveData.Essence = saveData.Essence + 100
--         SaveDataManager.saveProfile(player) -- Manually trigger save
--     end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProfileService = require(game:GetService("ServerScriptService").ProfileService)

--[[
	PROFILE DATA STRUCTURE:
	
	SaveData = {
		Algae = 0,                      -- Player's algae currency (persists across sessions)
		Essence = 0,                    -- Player's essence currency (persists across sessions)
		BubblesUnlocked = 2,            -- Number of bubbles the player has unlocked (default: 2)
		BubbleSlots = {                 -- Array of bubble slot data
			[1] = {                     -- Slot 1: BrickFish at Level 1 (default)
				Fish = "BrickFish",
				Level = 1,
			},
			[2] = {                     -- Slot 2: BrickFish at Level 1 (default)
				Fish = "BrickFish",
				Level = 1,
			},
			-- Future slots will be nil until unlocked
		},
		EquippedTool = nil,             -- Currently equipped tool (e.g., "StudWand")
		EquippedBag = "PaperBag",       -- Currently equipped bag (e.g., "PaperBag")
	}
]]

-- The profile template defines the default structure for new players
-- This is what ProfileService uses when a player's data doesn't exist yet
local PROFILE_TEMPLATE = {
	Algae = 0, -- Player's algae currency (starts at 0)
	Essence = 0,
	BubblesUnlocked = 2, -- Base number of bubbles unlocked (Bubbles 1 and 2)
	BubbleSlots = {
		[1] = { -- Default: BrickFish at Level 1 in slot 1
			Fish = "BrickFish",
			Level = 1,
		},
		[2] = { -- Default: BrickFish at Level 1 in slot 2
			Fish = "BrickFish",
			Level = 1,
		},
	},
	EquippedTool = nil, -- No tool equipped by default
	EquippedBag = "PaperBag", -- Default: PaperBag (starter bag)
}

-- ProfileStore name - this is the DataStore name in Roblox
-- All player data will be stored under this DataStore
local PROFILE_STORE_NAME = "SaveData"

-- Create the ProfileStore using ProfileService
-- This ProfileStore will be used to load/save all player profiles
-- ProfileService.GetProfileStore() returns a ProfileStore object that wraps
-- the underlying Roblox DataStore and provides session-locking functionality
local ProfileStore = ProfileService.GetProfileStore(
	PROFILE_STORE_NAME,  -- DataStore name
	PROFILE_TEMPLATE     -- Default data structure for new players
)

-- Export the SaveData type for use in other modules
export type BubbleSlotData = {
	Fish: string,
	Level: number,
}

export type SaveData = {
	Algae: number,
	Essence: number,
	BubblesUnlocked: number,
	BubbleSlots: { [number]: BubbleSlotData }, -- Maps slot index to bubble slot data
	EquippedTool: string?,
	EquippedBag: string?, -- Name of equipped bag (e.g., "PaperBag")
}

-- Export the Profile type from ProfileService for type checking
export type Profile = typeof(ProfileStore:LoadProfileAsync("_")) -- Approximate type

local SaveDataManager = {}

-- Internal storage of loaded profiles
-- Maps Player -> Profile object (from ProfileService)
-- This allows us to access a player's profile without reloading it
local loadedProfiles: { [Player]: Profile } = {}

--[[
	Generate a profile key for a player
	Profile keys are unique identifiers used to store/retrieve data from the DataStore
	Format: "Player_<UserId>"
	
	Example: "Player_123456789"
]]
local function getProfileKey(player: Player): string
	return "Player_" .. tostring(player.UserId)
end

--[[
	Custom handler for when a profile is locked by another server
	This function is called by ProfileService when it detects that a profile
	is locked by a different server session.
	
	We choose to return "Cancel" to avoid data corruption - this means we won't
	load the profile and LoadProfileAsync will return nil. We then handle this
	by kicking the player with an appropriate message.
	
	Parameters:
		place_id: The place ID of the server that has the lock (or nil)
		game_job_id: The job ID of the server that has the lock (or nil)
		
	Returns:
		"Cancel" - Don't load the profile, return nil instead
]]
local function handleProfileLocked(place_id: number?, game_job_id: string?): string
	-- Profile is locked by another server - cancel loading to prevent data corruption
	-- This is safer than ForceLoad/Steal which could cause data loss
	return "Cancel"
end

--[[
	Load a player's profile from the DataStore
	This function:
	1. Generates the profile key for the player
	2. Calls ProfileStore:LoadProfileAsync() to load the profile
	3. Uses a custom handler that cancels if the profile is locked (safer than ForceLoad)
	4. Stores the loaded profile in loadedProfiles for quick access
	5. Returns the profile object, or nil if locked/cancelled
	
	Parameters:
		player: The Player object to load data for
		
	Returns:
		Profile object on success, nil if profile is locked or failed to load
]]
function SaveDataManager.loadProfile(player: Player): Profile?
	-- Generate the unique profile key for this player
	local profileKey = getProfileKey(player)
	
	-- Load the profile from ProfileService
	-- We use a custom handler (handleProfileLocked) that returns "Cancel" when
	-- the profile is locked by another server. This prevents data corruption
	-- that could occur with ForceLoad or Steal.
	--
	-- If the profile is locked, LoadProfileAsync returns nil, and we handle
	-- this by kicking the player (see the error handling below).
	local profile = ProfileStore:LoadProfileAsync(profileKey, handleProfileLocked)
	
	if profile then
		-- Profile loaded successfully - store it for later access
		loadedProfiles[player] = profile
		
		-- Associate the profile with the player's UserId
		profile:AddUserId(player.UserId)
		
		-- Fill in missing template values (in case template was updated)
		profile:Reconcile()
		
		-- Migrate old BubbleSlots format (strings) to new format (tables with Fish and Level)
		local saveData = profile.Data :: SaveData
		if saveData.BubbleSlots then
			for slotNumber, slotValue in pairs(saveData.BubbleSlots) do
				-- If slot value is a string (old format), convert to new format
				if typeof(slotValue) == "string" then
					saveData.BubbleSlots[slotNumber] = {
						Fish = slotValue,
						Level = 1, -- Default level for migrated data
					}
				-- If slot value is a table but missing Level, add default Level
				elseif typeof(slotValue) == "table" and not slotValue.Level then
					saveData.BubbleSlots[slotNumber] = {
						Fish = slotValue.Fish or "BrickFish",
						Level = 1, -- Default level
					}
				end
			end
		end
		
		return profile
	else
		-- Profile failed to load - this happens when the profile is locked by another server
		-- Kick the player with an informative message
		player:Kick("Your profile is currently loaded in another server. Please wait a moment and try again. If this message persists, contact Ruxton07.")
		warn("[SaveDataManager] Failed to load profile for player: " .. player.Name .. " (profile locked by another server)")
		return nil
	end
end

--[[
	Get a player's SaveData
	If the profile hasn't been loaded yet, returns nil
	Use loadProfile() first to ensure the profile is loaded
	
	IMPORTANT - DATA CACHING EXPLANATION:
	ProfileService keeps Profile.Data in memory (RAM) as a cache. When you modify
	Profile.Data, the changes are NOT immediately saved to the DataStore. Instead:
	
	1. AUTO-SAVE: ProfileService automatically saves all profiles every 30 seconds
	   (distributed across all loaded profiles to avoid API rate limits)
	
	2. MANUAL SAVE: You can call SaveDataManager.saveProfile(player) to trigger
	   an immediate save (useful for critical changes like purchases)
	
	3. FINAL SAVE: When a player leaves, Profile:Release() automatically saves
	   the profile one last time before releasing the session lock
	
	This caching approach:
	- Reduces DataStore API calls (avoids rate limits)
	- Improves performance (no delay on every data change)
	- Still ensures data is saved regularly and on player leave
	
	Parameters:
		player: The Player object to get data for
		
	Returns:
		SaveData table on success, nil if profile not loaded
		NOTE: This returns a direct reference to Profile.Data - modifications
		to the returned table will modify the cached data in memory!
]]
function SaveDataManager.getSaveData(player: Player): SaveData?
	local profile = loadedProfiles[player]
	if profile then
		-- Profile.Data contains the actual save data (matching PROFILE_TEMPLATE structure)
		-- This is the in-memory cache - changes here will be saved automatically
		-- (every ~30 seconds) or manually via SaveDataManager.saveProfile()
		return profile.Data :: SaveData
	end
	warn("[SaveDataManager] Failed to get save data for player: " .. player.Name .. " (profile not loaded)")
	return nil
end

--[[
	Get the Profile object for a player
	This gives direct access to ProfileService methods like :Save() and :Release()
	
	Parameters:
		player: The Player object
		
	Returns:
		Profile object if loaded, nil otherwise
]]
function SaveDataManager.getProfile(player: Player): Profile?
	if not loadedProfiles[player] then
		warn("[SaveDataManager] Failed to get profile for player: " .. player.Name .. " (profile not loaded)")
		return nil
	end
	return loadedProfiles[player] :: Profile
end

--[[
	Manually save a player's profile to the DataStore
	NOTE: ProfileService automatically saves all profiles every ~30 seconds, so
	you usually don't need to call this manually. However, it's useful for:
	- Critical changes (purchases, important state changes)
	- Ensuring data is saved before a player might leave
	- Testing/debugging
	
	When you modify Profile.Data (via getSaveData()), those changes are stored
	in memory. This function forces an immediate write to the DataStore.
	
	Parameters:
		player: The Player object to save data for
]]
function SaveDataManager.saveProfile(player: Player): ()
	local profile = loadedProfiles[player]
	if profile then
		-- Profile:Save() immediately writes the current Profile.Data to the DataStore
		-- This bypasses the auto-save schedule for critical saves
		profile:Save()
	end
end

--[[
	Send stats update to client
	Reads Algae and Essence from SaveData and sends to client
	Also includes bag capacity for displaying "Algae: X / Y" format
	This can be called after any save data modification to immediately update GUIs
	
	Parameters:
		player: The Player object to send stats to
]]
function SaveDataManager.sendStatsUpdate(player: Player): ()
	local saveData = SaveDataManager.getSaveData(player)
	if not saveData then
		return
	end
	
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local statsUpdateEvent = remotes:WaitForChild("StatsUpdate")
	local Dictionary = require(ReplicatedStorage.Shared.Dictionary)
	
	-- Get bag capacity from Dictionary
	local bagName = saveData.EquippedBag or "PaperBag"
	local bagData = Dictionary.Bag[bagName]
	local bagCapacity = bagData and bagData.Capacity or 50 -- Default to 50 if bag not found
	
	-- Send stats to client (both Algae and Essence are in SaveData, plus bag capacity and BubbleSlots)
	statsUpdateEvent:FireClient(player, {
		Algae = saveData.Algae or 0,
		Essence = saveData.Essence or 0,
		BagCapacity = bagCapacity,
		BubbleSlots = saveData.BubbleSlots or {},
	})
end

--[[
	Release a player's profile (cleanup when player leaves)
	This:
	1. Saves the profile one final time
	2. Releases the session lock (allows other servers to load it)
	3. Removes the profile from loadedProfiles
	4. ProfileService handles the actual cleanup
	
	Parameters:
		player: The Player object
]]
function SaveDataManager.releaseProfile(player: Player): ()
	local profile = loadedProfiles[player]
	if profile then
		-- Save the profile one last time before releasing
		profile:Save()
		
		-- Release the profile (unlocks it for other servers)
		profile:Release()
		
		-- Remove from our internal storage
		loadedProfiles[player] = nil
	end
end

-- Handle players joining - load their profile automatically
Players.PlayerAdded:Connect(function(player: Player)
	-- Load the player's profile when they join
	-- This will create a new profile if they're a new player (using PROFILE_TEMPLATE)
	-- Or load their existing data if they've played before
	-- Note: This happens before other scripts' PlayerAdded handlers, ensuring profile
	-- is loaded when Harvest.server.luau tries to access it
	local profile = SaveDataManager.loadProfile(player)
	
	if profile then
		-- Profile loaded successfully
		print("[SaveDataManager] Loaded profile for player: " .. player.Name)
		
		-- Send initial stats update to client so GUI displays the loaded data
		local saveData = SaveDataManager.getSaveData(player)
		if saveData then
			local remotes = ReplicatedStorage:WaitForChild("Remotes")
			local statsUpdateEvent = remotes:WaitForChild("StatsUpdate")
			-- Get bag capacity from Dictionary
			local Dictionary = require(ReplicatedStorage.Shared.Dictionary)
			local bagName = saveData.EquippedBag or "PaperBag"
			local bagData = Dictionary.Bag[bagName]
			local bagCapacity = bagData and bagData.Capacity or 50 -- Default to 50 if bag not found
			statsUpdateEvent:FireClient(player, {
				Algae = saveData.Algae or 0,
				Essence = saveData.Essence or 0,
				BagCapacity = bagCapacity,
				BubbleSlots = saveData.BubbleSlots or {},
			})
		end
	else
		warn("[SaveDataManager] Failed to load profile for player: " .. player.Name)
	end
end)

-- Handle players leaving - release their profile
Players.PlayerRemoving:Connect(function(player: Player)
	-- Release the profile when the player leaves
	-- This saves their data and unlocks the profile for other servers
	SaveDataManager.releaseProfile(player)
	print("[SaveDataManager] Released profile for player: " .. player.Name)
end)

return SaveDataManager


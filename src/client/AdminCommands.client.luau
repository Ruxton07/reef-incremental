-- AdminCommands client script
-- Receives admin command responses from the server and displays them

local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local adminChatResponseEvent = remotes:WaitForChild("AdminChatResponse") :: RemoteEvent

-- Get the default text channel for displaying system messages
local textChannels = TextChatService:WaitForChild("TextChannels", 10)
local defaultTextChannel = textChannels and textChannels:WaitForChild("RBXGeneral", 10)

-- Listen for admin command responses from server
adminChatResponseEvent.OnClientEvent:Connect(function(responseText: string)
	print("[AdminCommands Client] Received response: " .. responseText)
	
	-- Use Rich Text Markup to add orange color (Color3.new(1, 0.518, 0) = RGB(255, 131, 0) = #FF8300)
	local messageText = "<font color='#FF8300'><b>[Admin]</b> " .. responseText .. "</font>"
	
	-- Use TextChatService DisplaySystemMessage for new chat system
	if defaultTextChannel then
		defaultTextChannel:DisplaySystemMessage(messageText)
		print("[AdminCommands Client] DisplaySystemMessage called: " .. messageText)
	else
		-- Fallback to legacy chat system
		warn("[AdminCommands Client] TextChannel not found, using legacy chat")
		local StarterGui = game:GetService("StarterGui")
		StarterGui:SetCore("ChatMakeSystemMessage", {
			Text = "[Admin] " .. responseText,
			Color = Color3.new(1, 0.518, 0), -- Orange/yellow color for admin messages
		})
	end
end)

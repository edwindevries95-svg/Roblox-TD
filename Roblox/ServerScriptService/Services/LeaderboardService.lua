--[[
	LeaderboardService
	Plek in Studio: ServerScriptService > Services > LeaderboardService (ModuleScript)

	Taak: de drie ranglijsten in Prism Haven (zuidoost) vullen:
	- Meeste overwinningen   (Stats.Victories uit de DataService)
	- Hoogste wave           (Stats.HighestWave)
	- Meeste Guardians       (aantal Guardians in bezit)
	De cijfers zelf houdt de DataService bij (in het profiel); deze service maakt er alleen
	ranglijsten van. De server beslist: de client kan niets aan de cijfers veranderen.

	Opslag: per lijst een OrderedDataStore (ProfileConfig.Leaderboards.Stores), sleutel = UserId.
	- Schrijven: iedere WriteInterval seconden, alleen cijfers die veranderd zijn, en bij weggaan.
	  Een tijdelijk profiel (laden mislukte) wordt nooit geschreven.
	- Lezen: iedere RefreshInterval seconden de top 10 (GetSortedAsync), namen met cache.
	Alles in pcall: lukt opslaan of lezen niet (bijvoorbeeld in Studio zonder "Enable Studio
	Access to API Services"), dan tonen de borden de spelers in deze server. Er komt dan één
	waarschuwing in de Output, geen foutmelding.

	Afhankelijk van: DataService (cijfers), MapService (de borden, GetLeaderboards).
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local ProfileConfig = require(ModulesFolder:WaitForChild("ProfileConfig"))
local ServicesFolder = ServerScriptService:WaitForChild("Services")
local DataService = require(ServicesFolder:WaitForChild("DataService"))
local MapService = require(ServicesFolder:WaitForChild("MapService"))

local LOG_PREFIX = "[LeaderboardService]"
local STATS = { "Victories", "HighestWave", "Guardians" }
local SUFFIX = { Victories = "", HighestWave = "", Guardians = "" }

local LeaderboardService = {}

local initialized = false
local stores: { [string]: OrderedDataStore } = {}
local storesWork = false
local warned = false
-- Wat we het laatst per speler hebben geschreven: [userId][stat] = waarde.
local written: { [number]: { [string]: number } } = {}
local nameCache: { [number]: string } = {}

local function warnOnce(message: string)
	if not warned then
		warned = true
		warn(LOG_PREFIX, message)
	end
end

local function getName(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nameCache[userId] = player.DisplayName
		return player.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = if ok and type(name) == "string" then name else ("Speler " .. tostring(userId))
	nameCache[userId] = result
	return result
end

-- Schrijft de cijfers van één speler die veranderd zijn.
local function writePlayer(player: Player)
	if not storesWork then
		return
	end
	local stats = DataService.GetLeaderboardStats(player)
	if not stats or not stats.Saveable then
		return
	end
	local userId = player.UserId
	if userId <= 0 then
		return -- testspelers in Studio (negatieve UserId) niet opslaan
	end
	written[userId] = written[userId] or {}
	for _, stat in ipairs(STATS) do
		local value = math.floor(stats[stat] or 0)
		if value > 0 and written[userId][stat] ~= value then
			local ok, err = pcall(function()
				stores[stat]:SetAsync(tostring(userId), value)
			end)
			if ok then
				written[userId][stat] = value
			else
				warn(LOG_PREFIX, "Opslaan van", stat, "mislukt voor", player.Name, err)
			end
		end
	end
end

-- Top-lijst uit de OrderedDataStore: { { Name, Value } }, of nil als lezen mislukt.
local function readTop(stat: string, count: number)
	local ok, pages = pcall(function()
		return stores[stat]:GetSortedAsync(false, count)
	end)
	if not ok or not pages then
		return nil
	end
	local ok2, entries = pcall(function()
		return pages:GetCurrentPage()
	end)
	if not ok2 or type(entries) ~= "table" then
		return nil
	end
	local list = {}
	for _, entry in ipairs(entries) do
		local userId = tonumber(entry.key)
		if userId then
			table.insert(list, { Name = getName(userId), Value = entry.value })
		end
	end
	return list
end

-- Zonder opslag: de spelers in deze server.
local function localTop(stat: string, count: number)
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local stats = DataService.GetLeaderboardStats(player)
		if stats and (stats[stat] or 0) > 0 then
			table.insert(list, { Name = player.DisplayName, Value = stats[stat] })
		end
	end
	table.sort(list, function(a, b)
		return a.Value > b.Value
	end)
	while #list > count do
		table.remove(list)
	end
	return list
end

-- Zet de lijsten op de borden.
local function refreshBoards()
	local settings = ProfileConfig.Leaderboards
	for _, board in ipairs(MapService.GetLeaderboards()) do
		local rows = board.Rows
		local list = nil
		if storesWork then
			list = readTop(board.Stat, #rows)
			if not list then
				warnOnce("Ranglijst lezen mislukt; de borden tonen voorlopig de spelers in deze server.")
			end
		end
		if not list then
			list = localTop(board.Stat, #rows)
		end
		for index, row in ipairs(rows) do
			local entry = list[index]
			if entry then
				row.Text = string.format("%d.  %s  ·  %d%s", index, entry.Name, entry.Value, SUFFIX[board.Stat] or "")
			else
				row.Text = string.format("%d.  -", index)
			end
		end
		task.wait(settings.ReadSpacing) -- de lijsten niet allemaal tegelijk lezen
	end
end

-- Eén keer aanroepen bij het opstarten, na DataService.Init en nadat de lobby gebouwd is.
function LeaderboardService.Init()
	if initialized then
		return
	end
	initialized = true
	local settings = ProfileConfig.Leaderboards

	storesWork = true
	for _, stat in ipairs(STATS) do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(settings.Stores[stat])
		end)
		if ok and store then
			stores[stat] = store
		else
			storesWork = false
		end
	end
	if not storesWork then
		warnOnce("Ranglijsten worden niet opgeslagen (geen DataStore). De borden tonen de spelers in deze server. In Studio: Game Settings > Security > Enable Studio Access to API Services.")
	end

	Players.PlayerRemoving:Connect(function(player)
		task.spawn(function()
			pcall(writePlayer, player)
			nameCache[player.UserId] = nil
		end)
	end)
	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			pcall(writePlayer, player)
		end
	end)

	-- Schrijven en lezen in een eigen lus, met pcall eromheen: een fout stopt de lus nooit.
	task.spawn(function()
		local sinceRead = math.huge
		while true do
			for _, player in ipairs(Players:GetPlayers()) do
				local ok, err = pcall(writePlayer, player)
				if not ok then
					warn(LOG_PREFIX, "Fout bij schrijven:", err)
				end
			end
			-- Zonder opslag is er niets te lezen: dan iedere ronde de spelers in deze server tonen.
			if sinceRead >= settings.RefreshInterval or not storesWork then
				sinceRead = 0
				local ok, err = pcall(refreshBoards)
				if not ok then
					warn(LOG_PREFIX, "Fout bij verversen:", err)
				end
			end
			task.wait(settings.WriteInterval)
			sinceRead += settings.WriteInterval
		end
	end)
end

return LeaderboardService

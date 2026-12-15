--[[
	GameSpeedService
	Plek in Studio: ServerScriptService > Services > GameSpeedService (ModuleScript)

	Wie kiest de snelheid (1x of 2x)? Battle-start stap 4, Architectuurvoorstel 8.2 punt 7.
	De snelheid zelf zit in de GameClock (één spelklok voor alle services).

	Regels (besluit eigenaar 15-12-2026):
	- Alleen tijdens het gevecht (na "BATTLE START!" en voor het einde).
	- Een verandering moet door ALLE spelers in de arena goedgekeurd worden.
	  Ben je alleen, dan gaat het meteen.
	- Zegt iemand "nee", of is de tijd om (WaveConfig.Speed.VoteSeconds), dan blijft de
	  huidige snelheid.
	- Gaat iemand weg of terug naar de lobby, dan telt hij niet meer mee.
	- Ieder nieuw potje begint op 1x. Aan het einde gaat de snelheid terug naar 1x.

	Remote: ReplicatedStorage > Remotes > GameSpeed (RemoteEvent)
	  client -> server: ("Propose", snelheid)   een andere snelheid voorstellen (telt als ja)
	                    ("Vote", true/false)    ja of nee op het lopende voorstel
	  server -> clients: ("Result", "Accepted"/"Rejected"/"Expired", snelheid, naam)
	Attributen voor de HUD:
	  Workspace: GameSpeed, SpeedVoteTarget, SpeedVoteBy (naam), SpeedVoteEndsAt,
	             SpeedVoteCount, SpeedVoteNeeded
	  Speler:    SpeedVote (true = heeft ja gezegd)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local WaveConfig = require(ModulesFolder:WaitForChild("WaveConfig"))

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local GameClock = require(ServicesFolder:WaitForChild("GameClock"))
local WaveService = require(ServicesFolder:WaitForChild("WaveService"))

local LOG_PREFIX = "[GameSpeedService]"
local REQUEST_COOLDOWN = 0.5 -- seconden tussen twee verzoeken van dezelfde speler
local DEFAULT_OPTIONS = { 1, 2 }
local DEFAULT_VOTE_SECONDS = 15

local GameSpeedService = {}

local initialized = false
local remote: RemoteEvent
local lastRequest: { [Player]: number } = {}

-- Het lopende voorstel, of nil. Yes = { [UserId] = true }
type Vote = { Target: number, By: string, Yes: { [number]: boolean }, EndsAt: number }
local vote: Vote? = nil

--------------------------------------------------------------------------------
-- Instellingen
--------------------------------------------------------------------------------

local function isNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- De toegestane snelheden. Ongeldige config: terug naar { 1, 2 }.
function GameSpeedService.GetOptions(): { number }
	local config = WaveConfig.Speed
	local options = type(config) == "table" and config.Options
	if type(options) ~= "table" or #options == 0 then
		return DEFAULT_OPTIONS
	end
	for _, value in ipairs(options) do
		if not isNumber(value) or value <= 0 or value > 10 then
			return DEFAULT_OPTIONS
		end
	end
	return options
end

local function voteSeconds(): number
	local config = WaveConfig.Speed
	local value = type(config) == "table" and config.VoteSeconds
	if isNumber(value) and value > 0 then
		return value
	end
	return DEFAULT_VOTE_SECONDS
end

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

-- True tussen "BATTLE START!" en het einde van het potje.
local function inBattle(): boolean
	return WaveService.IsMatchActive()
		and WaveService.GetPhase() == nil
		and type(Workspace:GetAttribute("BattleStartedAt")) == "number"
		and Workspace:GetAttribute("BattleEndedAt") == nil
end

local function isParticipant(player: Player): boolean
	return table.find(WaveService.GetParticipants(), player) ~= nil
end

local function setIfChanged(instance: Instance, name: string, value: any)
	if instance:GetAttribute(name) ~= value then
		instance:SetAttribute(name, value)
	end
end

-- Zet de stemgegevens voor de HUD.
local function publish()
	local current = vote
	local count, needed = 0, 0
	if current then
		for _, player in ipairs(WaveService.GetParticipants()) do
			needed += 1
			if current.Yes[player.UserId] then
				count += 1
			end
		end
	end
	setIfChanged(Workspace, "SpeedVoteTarget", if current then current.Target else nil)
	setIfChanged(Workspace, "SpeedVoteBy", if current then current.By else nil)
	setIfChanged(Workspace, "SpeedVoteEndsAt", if current then current.EndsAt else nil)
	setIfChanged(Workspace, "SpeedVoteCount", if current then count else nil)
	setIfChanged(Workspace, "SpeedVoteNeeded", if current then needed else nil)
	for _, player in ipairs(Players:GetPlayers()) do
		setIfChanged(player, "SpeedVote", if current and current.Yes[player.UserId] then true else nil)
	end
end

local function finish(result: string, target: number, by: string)
	vote = nil
	publish()
	if remote then
		remote:FireAllClients("Result", result, target, by)
	end
end

-- Iedereen ja? Dan de nieuwe snelheid. Wordt na iedere verandering aangeroepen.
-- leaving: een speler die net weggaat en niet meer mag meetellen.
local function checkVote(leaving: Player?)
	local current = vote
	if not current then
		return
	end
	if not inBattle() then
		vote = nil
		publish()
		return
	end
	local list = WaveService.GetParticipants()
	local index = if leaving then table.find(list, leaving) else nil
	if index then
		table.remove(list, index)
	end
	local allYes = #list > 0
	for _, player in ipairs(list) do
		if not current.Yes[player.UserId] then
			allYes = false
		end
	end
	if allYes then
		GameClock.SetSpeed(current.Target)
		print(string.format("%s Iedereen akkoord: snelheid %dx", LOG_PREFIX, current.Target))
		finish("Accepted", current.Target, current.By)
	else
		publish()
	end
end

local function reset()
	vote = nil
	GameClock.SetSpeed(1)
	publish()
end

--------------------------------------------------------------------------------
-- Publieke functies
--------------------------------------------------------------------------------

-- Een speler stelt een andere snelheid voor. Telt meteen als zijn eigen "ja".
-- Loopt er al een voorstel voor dezelfde snelheid, dan is dit gewoon "ja".
-- Geeft true als het verwerkt is.
function GameSpeedService.Propose(player: Player, target: number): boolean
	if not isNumber(target) or not table.find(GameSpeedService.GetOptions(), target) then
		return false
	end
	if not inBattle() or not isParticipant(player) then
		return false
	end
	local current = vote
	if current then
		if current.Target ~= target then
			return false -- eerst het lopende voorstel afmaken
		end
		current.Yes[player.UserId] = true
		checkVote()
		return true
	end
	if target == GameClock.GetSpeed() then
		return false
	end
	vote = {
		Target = target,
		By = player.DisplayName,
		Yes = { [player.UserId] = true },
		EndsAt = Workspace:GetServerTimeNow() + voteSeconds(),
	}
	print(string.format("%s %s stelt %dx voor", LOG_PREFIX, player.Name, target))
	checkVote()
	return true
end

-- Ja (true) of nee (false) op het lopende voorstel. Eén "nee" = afgewezen.
function GameSpeedService.Vote(player: Player, yes: boolean): boolean
	local current = vote
	if not current or type(yes) ~= "boolean" or not isParticipant(player) then
		return false
	end
	if yes then
		current.Yes[player.UserId] = true
		checkVote()
	else
		print(string.format("%s %s zegt nee: snelheid blijft %dx", LOG_PREFIX, player.Name, GameClock.GetSpeed()))
		finish("Rejected", current.Target, player.DisplayName)
	end
	return true
end

function GameSpeedService.GetSpeed(): number
	return GameClock.GetSpeed()
end

-- Het lopende voorstel (doelsnelheid) of nil. Voor tests.
function GameSpeedService.GetVoteTarget(): number?
	return if vote then vote.Target else nil
end

-- Eén keer aanroepen bij het opstarten van de server, ná WaveService.Init().
function GameSpeedService.Init()
	if initialized then
		return
	end
	initialized = true

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "GameSpeed"
	remote.Parent = remotes
	remote.OnServerEvent:Connect(function(player: Player, kind, value)
		local now = os.clock()
		local last = lastRequest[player]
		if last and now - last < REQUEST_COOLDOWN then
			return
		end
		lastRequest[player] = now
		if kind == "Propose" and type(value) == "number" then
			GameSpeedService.Propose(player, value)
		elseif kind == "Vote" and type(value) == "boolean" then
			GameSpeedService.Vote(player, value)
		end
	end)

	-- Ieder potje begint op 1x, en aan het einde terug naar 1x.
	WaveService.MatchStarted:Connect(reset)
	WaveService.MatchEnded:Connect(reset)

	-- Iemand weg of naar de lobby: opnieuw tellen (misschien is nu iedereen akkoord).
	local function watchPlayer(player: Player)
		player:GetAttributeChangedSignal("Location"):Connect(function()
			checkVote()
		end)
	end
	Players.PlayerAdded:Connect(function(player)
		watchPlayer(player)
		checkVote() -- een nieuwe speler moet ook akkoord zijn
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		watchPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
		checkVote(player) -- opnieuw tellen zonder deze speler
	end)

	-- Tijd om: voorstel vervalt, snelheid blijft.
	RunService.Heartbeat:Connect(function()
		local current = vote
		if current and Workspace:GetServerTimeNow() >= current.EndsAt then
			print(string.format("%s Geen antwoord van iedereen: snelheid blijft %dx", LOG_PREFIX, GameClock.GetSpeed()))
			finish("Expired", current.Target, current.By)
		end
	end)

	reset()
	print(LOG_PREFIX, "Klaar")
end

return GameSpeedService

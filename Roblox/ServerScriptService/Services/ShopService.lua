--[[
	ShopService
	Plek in Studio: ServerScriptService > Services > ShopService (ModuleScript)

	Taak: kisten openen in de lobby (GDD hoofdstuk 6 en 12).
	- Kristalkist: met Coins, of gratis (ShopConfig: FreePerDay per UTC-dag).
	- Prismakist: met Robux (Developer Product), betere kansen op zeldzame Guardians.

	Alles gebeurt op de server: de client vraagt alleen "open deze kist". De server
	controleert prijs, gratis kisten, Roblox-regels en trekt de Guardian.

	Trekken: eerst een rarity volgens ShopConfig.Odds (dezelfde getallen als in beeld),
	daarna een willekeurige Guardian van die rarity. Heb je hem al, dan krijg je
	ShopConfig.DuplicateCoins in plaats daarvan.

	Robux (Roblox-regels):
	- PolicyService: in landen waar betaalde willekeurige items niet mogen, staat
	  PaidBoxesAllowed op false en weigert de server de Prismakist.
	- ProcessReceipt bewaart het PurchaseId. Komt dezelfde aankoop nog een keer binnen,
	  dan krijg je niets dubbel. PurchaseGranted pas nadat het opslaan gelukt is.

	Remotes:
	- ShopRequest (RemoteFunction): "OpenCoins" / "OpenFree" met een kist-id.
	  Antwoord: (gelukt, resultaat of foutmelding).
	- BoxOpened (RemoteEvent, server -> client): het resultaat, ook voor Robux-kisten.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local ShopConfig = require(ModulesFolder:WaitForChild("ShopConfig"))
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))

local DataService = require(ServerScriptService:WaitForChild("Services"):WaitForChild("DataService"))

local LOG_PREFIX = "[ShopService]"

local ShopService = {}

local initialized = false
local random = Random.new()
local lastRequest: { [Player]: number } = {}
local openedRemote: RemoteEvent

--------------------------------------------------------------------------------
-- Trekken
--------------------------------------------------------------------------------

-- Alleen Guardians die uit een kist mogen komen: niet exclusief, niet limited, en "Boxes" in
-- ObtainableFrom (GuardianConfig.CanDropFromBoxes). Zo komt een seizoens- of top 10-Guardian nooit uit een kist.
local function guardiansOfRarity(rarity: string): { string }
	local list = {}
	for _, id in ipairs(GuardianConfig.ButtonOrder) do
		local config = GuardianConfig.Guardians[id]
		if config and config.Rarity == rarity and GuardianConfig.CanDropFromBoxes(id) then
			table.insert(list, id)
		end
	end
	return list
end

-- Kiest een rarity volgens de kansen van de kist. `roll` (0..100) kan meegegeven worden voor tests.
function ShopService.RollRarity(boxId: string, roll: number?): string?
	local box = ShopConfig.Boxes[boxId]
	if not box then
		return nil
	end
	local total = 0
	for _, rarity in ipairs(GuardianConfig.RarityOrder) do
		total += box.Odds[rarity] or 0
	end
	local value = (roll or random:NextNumber() * 100) * total / 100
	local last = nil
	for _, rarity in ipairs(GuardianConfig.RarityOrder) do
		local chance = box.Odds[rarity] or 0
		if chance > 0 then
			last = rarity
			if value < chance then
				return rarity
			end
			value -= chance
		end
	end
	return last
end

-- Trekt een Guardian-id uit een kist.
function ShopService.Roll(boxId: string): string?
	local rarity = ShopService.RollRarity(boxId)
	if not rarity then
		return nil
	end
	-- Bestaat er (nog) geen Guardian van deze rarity, ga dan een rarity omlaag.
	local index = table.find(GuardianConfig.RarityOrder, rarity) or 1
	for i = index, 1, -1 do
		local list = guardiansOfRarity(GuardianConfig.RarityOrder[i])
		if #list > 0 then
			return list[random:NextInteger(1, #list)]
		end
	end
	return nil
end

-- Geeft het resultaat van een kist aan de speler. Geeft een tabel voor de client.
local function grantRoll(player: Player, boxId: string)
	local guardianId = ShopService.Roll(boxId)
	if not guardianId then
		return nil
	end
	local config = GuardianConfig.Guardians[guardianId]
	local isNew = DataService.GrantGuardian(player, guardianId)
	local refund = 0
	if not isNew then
		refund = ShopConfig.DuplicateCoins[config.Rarity] or 0
		if refund > 0 then
			DataService.AddCoins(player, refund, "dubbele " .. guardianId)
		end
	end
	DataService.CountBoxOpened(player)
	local result = {
		BoxId = boxId,
		GuardianId = guardianId,
		Rarity = config.Rarity,
		IsNew = isNew,
		RefundCoins = refund,
	}
	print(string.format("%s %s opende %s: %s (%s)%s", LOG_PREFIX, player.Name, boxId, guardianId, config.Rarity,
		if isNew then " NIEUW" else string.format(", al in bezit: +%d Coins", refund)))
	openedRemote:FireClient(player, result)
	DataService.PushSnapshot(player)
	return result
end

--------------------------------------------------------------------------------
-- Roblox-regels voor betaalde kisten
--------------------------------------------------------------------------------

local function checkPolicy(player: Player)
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	-- Lukt de controle niet, dan gaan we uit van "niet toegestaan" (veilig).
	local allowed = ok and type(info) == "table" and info.ArePaidRandomItemsRestricted == false
	if player.Parent then
		player:SetAttribute("PaidBoxesAllowed", allowed)
	end
end

local function robuxBoxFor(productId: number): string?
	for _, boxId in ipairs(ShopConfig.BoxOrder) do
		local box = ShopConfig.Boxes[boxId]
		if box.ProductId and box.ProductId ~= 0 and box.ProductId == productId then
			return boxId
		end
	end
	return nil
end

-- Wordt door Roblox aangeroepen bij iedere Robux-aankoop (ook opnieuw na een fout).
function ShopService.ProcessReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local boxId = robuxBoxFor(receipt.ProductId)
	if not boxId then
		warn(LOG_PREFIX, "Onbekend product", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not DataService.WaitForProfile(player, 15) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if not DataService.HasPurchase(player, purchaseId) then
		DataService.RecordPurchase(player, purchaseId)
		grantRoll(player, boxId)
	end
	-- Pas "gelukt" zeggen als het ook echt opgeslagen is. Anders probeert Roblox het later
	-- opnieuw; dankzij het PurchaseId krijgt de speler dan niets dubbel.
	if DataService.Save(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

--------------------------------------------------------------------------------
-- Verzoeken van de client
--------------------------------------------------------------------------------

local function handleRequest(player: Player, action, boxId)
	local now = os.clock()
	if lastRequest[player] and now - lastRequest[player] < ShopConfig.RequestCooldown then
		return false, "Even wachten."
	end
	lastRequest[player] = now

	if type(boxId) ~= "string" or not ShopConfig.Boxes[boxId] then
		return false, "Ongeldig verzoek."
	end
	if player:GetAttribute("Location") == "Arena" then
		return false, "Kisten open je in de lobby."
	end
	if not DataService.GetProfile(player) then
		return false, "Je gegevens worden nog geladen."
	end
	local box = ShopConfig.Boxes[boxId]

	if action == "OpenCoins" then
		if not box.CoinPrice then
			return false, "Deze kist is niet te koop met Coins."
		end
		if not DataService.TrySpendCoins(player, box.CoinPrice, boxId) then
			return false, string.format("Je hebt %d Coins nodig.", box.CoinPrice)
		end
		local result = grantRoll(player, boxId)
		DataService.Save(player)
		return true, result
	elseif action == "OpenFree" then
		if not box.FreePerDay then
			return false, "Deze kist is niet gratis."
		end
		if not DataService.UseFree(player, boxId, box.FreePerDay) then
			return false, "Je gratis kisten zijn op. Morgen weer nieuwe!"
		end
		local result = grantRoll(player, boxId)
		DataService.Save(player)
		return true, result
	elseif action == "CanBuyRobux" then
		if not box.ProductId then
			return false, "Deze kist is niet te koop met Robux."
		end
		if box.ProductId == 0 then
			return false, "Deze kist is nog niet te koop (product nog niet ingesteld)."
		end
		if player:GetAttribute("PaidBoxesAllowed") ~= true then
			return false, "Betaalde kisten zijn in jouw land niet beschikbaar."
		end
		return true, box.ProductId
	end
	return false, "Ongeldig verzoek."
end

-- Eén keer aanroepen bij het opstarten van de server, na DataService.Init.
-- Klopt wat er in beeld staat? Een kist met een kans op een rarity zonder Guardians die uit
-- kisten mogen komen, valt terug naar een lagere rarity: dan kloppen de getoonde kansen niet.
local function checkOdds()
	for _, boxId in ipairs(ShopConfig.BoxOrder) do
		local box = ShopConfig.Boxes[boxId]
		for rarity, chance in pairs(box.Odds) do
			if chance > 0 and #guardiansOfRarity(rarity) == 0 then
				warn(LOG_PREFIX, string.format("%s: kans %s%% op %s, maar er is geen %s-Guardian die uit kisten kan komen. Pas de kansen in ShopConfig aan.", boxId, tostring(chance), rarity, rarity))
			end
		end
	end
end

function ShopService.Init()
	if initialized then
		return
	end
	initialized = true
	checkOdds()

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	openedRemote = Instance.new("RemoteEvent")
	openedRemote.Name = "BoxOpened"
	openedRemote.Parent = remotes
	local requestRemote = Instance.new("RemoteFunction")
	requestRemote.Name = "ShopRequest"
	requestRemote.Parent = remotes
	requestRemote.OnServerInvoke = handleRequest

	MarketplaceService.ProcessReceipt = ShopService.ProcessReceipt

	Players.PlayerAdded:Connect(function(player)
		task.spawn(checkPolicy, player)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(checkPolicy, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return ShopService

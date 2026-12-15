--[[
	CombatService
	Plek in Studio: ServerScriptService > Services > CombatService (ModuleScript)

	Taak: Guardians laten aanvallen (GDD hoofdstuk 4, 5 en 16).

	- Eén Heartbeat-lus voor alle Guardians. Iedere Guardian wacht AttackInterval seconden.
	- Alle schade loopt via EnemyService.DealDamage (telt Hexa's Fracture mee, Vesper maakt af).
	- Soorten Guardians (Kind in GuardianConfig):
	  * Projectile (standaard): schiet op 1 of meer doelen volgens de doelkeuze. Met extra's:
	    Splash (rond het doel), Slow, Chain (springt door, Sparkwright), Stun (iedere Ne klap,
	    Brakka), Fracture (Hexa), extra schade tegen vertraagde vijanden (Lyra), lava die blijft
	    liggen (Ignar), minimale range (Ignar), afmaken onder x% HP (Vesper).
	  * Aura: constante schade aan iedereen in de cirkel, plus vertraging (Sylvaran).
	  * Hybrid: één vijand = zware treffer, een groep = lichtgolf op iedereen (Kael).
	  * Support: valt niet aan; Guardians in de cirkel doen meer schade en krijgen meer range
	    (Seraphine). De sterkste Support telt, ze stapelen niet.
	  * Farm: valt niet aan; geeft de eigenaar na iedere wave Essence (Mossback Tender).
	- Vuur (Burns in GuardianConfig: Lavahamer, Ignar en de lava) houdt de genezing van een
	  Mossmender even tegen.
	- Grondslag van een Runebound Colossus (EnemyService.EnemySlam): Guardians binnen de straal
	  vallen een paar seconden niet aan. Attribuut Disabled op het Guardian-model, en
	  Remotes > EnemyEffect("Slam", positie, straal) voor de client.
	- Na iedere aanval stuurt de server Remotes > GuardianFired(model, van, naar) naar alle
	  clients. De client tekent het effect (zie VFXController). Alleen voor het oog.

	- Critical Hits (CritEnabled, CritChance, CritMultiplier in GuardianConfig): de server gooit
	  één keer per aanval. Een crit telt voor alle vijanden van die aanval, per vijand één keer
	  (alreadyHit). Lava doet geen crits. Standaard heeft geen enkele Guardian crits.
	- Attributie: iedere aanval krijgt een bron (source) met Guardian, speler, aanvalstype, crit,
	  aanval-ID en potje-ID. Die gaat mee naar EnemyService.DealDamage, dat DamageDealt vuurt.
	- Gebiedsaanvallen (AOE-tabel in GuardianConfig): Circle (rond het doel of rond de Guardian),
	  Chain, Persistent (alleen een blijvend gebied), Line, Cone en Global (EnemyService.FindInShape).
	  Iedere vijand wordt per aanval hoogstens één keer geraakt. Lijn, kegel en hele veld sturen
	  hun vorm als 4e argument mee met GuardianFired, zodat de client de vorm kan tekenen.
	- AOE-debug (alleen Studio): attribuut AOEDebug = true op je speler. De server stuurt via
	  Remotes > AOEDebug de vorm en de treffers van jouw gebiedsaanvallen.
	- Schade-overzicht: per potje telt deze service per Guardian de schade, treffers, kills,
	  crits en bossschade (GetMatchStats). Aan het eind van het potje komt een samenvatting
	  in de Output.

	Controle in de Output: bij de eerste aanval van een potje en na iedere wave schrijft
	deze service een regel, bijvoorbeeld "[CombatService] Wave 1: 34 aanvallen door 2 Guardians".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local EnemyService = require(ServicesFolder:WaitForChild("EnemyService"))
local GameClock = require(ServicesFolder:WaitForChild("GameClock"))
local GuardianService = require(ServicesFolder:WaitForChild("GuardianService"))
local WaveService = require(ServicesFolder:WaitForChild("WaveService"))
local EssenceService = require(ServicesFolder:WaitForChild("EssenceService"))
local GuardianConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GuardianConfig"))

local MUZZLE_FALLBACK_HEIGHT = 3 -- studs boven de grond als een model geen Muzzle-part heeft
local MAX_AREA_TARGETS = 100 -- Aura en Pulse (zelfde als GuardianConfig.Combat.MaxAreaTargets)
local LOG_PREFIX = "[CombatService]"

local CombatService = {}

local initialized = false
local firedRemote: RemoteEvent
local effectRemote: RemoteEvent
local debugRemote: RemoteEvent? = nil -- alleen in Studio
local attacksThisWave = 0
local firstAttackLogged = false
local critRandom = Random.new() -- alleen de server bepaalt crits
local attackCounter = 0 -- aanval-ID's: iedere aanval een eigen nummer

-- Schade-overzicht van dit potje: [GuardianId] = { Damage, ShieldDamage, BossDamage, DotDamage,
-- AOEDamage, Hits, AOEHits, DotHits, Crits, Kills, Attacks }
local matchStats = {}
-- Per speler: [UserId] = { UserId, Name, Damage, AOEDamage, DotDamage, BossDamage, Kills,
-- Guardians = { [GuardianId] = { Damage, AOEDamage, DotDamage, BossDamage, Kills } } }
local playerStats = {}
local summaryRemote: RemoteEvent? = nil

-- Doet deze Guardian vuurschade? (houdt de genezing van een Mossmender tegen)
local function burns(record): boolean
	local base = GuardianConfig.Guardians[record.GuardianId]
	return base ~= nil and base.Burns == true
end

-- Blijvende gebieden (lava van Ignar, AOE met DOT): { Position, Radius, Dps, TimeLeft, Interval, TickTimer, Burns, Source }
local lavaPools = {}

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

-- Draai de Guardian om zijn eigen as, zodat hij naar het doel kijkt.
local function faceTarget(record, targetPosition: Vector3)
	local pivot = record.Model:GetPivot()
	local from = pivot.Position
	local flatTarget = Vector3.new(targetPosition.X, from.Y, targetPosition.Z)
	if (flatTarget - from).Magnitude < 0.05 then
		return
	end
	record.Model:PivotTo(CFrame.lookAt(from, flatTarget))
end

local function getMuzzlePosition(record): Vector3
	if record.Muzzle and record.Muzzle.Parent then
		return record.Muzzle.Position
	end
	return record.Position + Vector3.new(0, MUZZLE_FALLBACK_HEIGHT, 0)
end

local function horizontalDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- De sterkste Support (Seraphine) die deze Guardian in haar cirkel heeft.
-- Geeft (schade-factor, range-factor) terug, bijvoorbeeld (1.15, 1.10).
local function getSupportBuff(record, guardians): (number, number)
	local bestDamage, bestRange = 0, 0
	for _, other in ipairs(guardians) do
		local stats = other.Stats
		if other ~= record and stats.Kind == "Support" and horizontalDistance(other.Position, record.Position) <= stats.Range then
			bestDamage = math.max(bestDamage, stats.BuffDamage)
			bestRange = math.max(bestRange, stats.BuffRange)
		end
	end
	return 1 + bestDamage, 1 + bestRange
end

-- shape (optioneel): "Line", "Cone" of "Global" als dit schot een vorm-aanval was.
local function fire(record, from: Vector3, to: Vector3, shape: string?)
	if shape then
		firedRemote:FireAllClients(record.Model, from, to, shape)
	else
		firedRemote:FireAllClients(record.Model, from, to)
	end
end

-- AOE-debug (alleen in Studio): zet het attribuut AOEDebug = true op je speler, dan stuurt de
-- server jou iedere gebiedsaanval van jouw Guardians (vorm en treffers). Later ook voor admins
-- via het admin-paneel.
local function debugTarget(record): Player?
	if not debugRemote then
		return nil
	end
	local owner = record.Owner
	if owner and owner.Parent and owner:GetAttribute("AOEDebug") == true then
		return owner
	end
	return nil
end

local function statsFor(guardianId: string)
	local entry = matchStats[guardianId]
	if not entry then
		entry = { Damage = 0, ShieldDamage = 0, BossDamage = 0, DotDamage = 0, AOEDamage = 0, Hits = 0, AOEHits = 0, DotHits = 0, Crits = 0, Kills = 0, Attacks = 0 }
		matchStats[guardianId] = entry
	end
	return entry
end

-- Eén bron per aanval: alle treffers van die aanval delen hem (en dus ook de crit).
local function newSource(record, stats, attackType: string, isCrit: boolean)
	attackCounter += 1
	return {
		GuardianId = record.GuardianId,
		GuardianUid = record.Uid,
		Player = record.Owner,
		AttackType = attackType,
		IsCrit = isCrit,
		AttackId = attackCounter,
		MatchId = WaveService.GetMatchId(),
		BossMultiplier = stats.BossDamageMultiplier or 1,
	}
end

-- De crit-worp: één keer per aanval. Zonder crit-kans wordt er niet gegooid.
local function rollCrit(stats): (boolean, number)
	local chance = stats.CritChance or 0
	if chance > 0 and critRandom:NextNumber() < chance then
		return true, stats.CritMultiplier or 1
	end
	return false, 1
end

local function countAttack(record, targetName: string)
	attacksThisWave += 1
	statsFor(record.GuardianId).Attacks += 1
	if not firstAttackLogged then
		firstAttackLogged = true
		print(string.format("%s Eerste aanval: %s op %s", LOG_PREFIX, record.GuardianId, targetName))
	end
end

--------------------------------------------------------------------------------
-- Aanvallen
--------------------------------------------------------------------------------

-- Een gewone aanval op één of meer doelen, met alle extra's en de gebiedsaanval (AOE).
local function attackProjectile(record, stats, damageFactor: number, range: number): boolean
	local targets = EnemyService.FindTargets(record.Position, range, record.TargetMode, stats.Targets, stats.MinRange)
	if #targets == 0 then
		return false
	end

	record.AttackCount = (record.AttackCount or 0) + 1
	countAttack(record, targets[1].Model.Name)
	faceTarget(record, targets[1].Root.Position)
	local muzzlePosition = getMuzzlePosition(record)
	local stunNow = stats.StunEvery > 0 and record.AttackCount % stats.StunEvery == 0
	local alreadyHit = {} -- iedere vijand maximaal één keer per aanval
	local isBurning = burns(record)
	local isCrit, critFactor = rollCrit(stats)
	-- Gebiedsaanval klaar? Met AOE.Cooldown valt de Guardian tussendoor alleen zijn doel aan.
	local areaReady = stats.AOECooldown <= 0 or (record.AOECooldownLeft or 0) <= 0
	local aoeType = if areaReady then stats.AOEType else "None"
	local source = newSource(record, stats, if aoeType == "None" then "Single" else aoeType, isCrit)
	local usedArea = false
	local debugPlayer = debugTarget(record)
	local debugHits = if debugPlayer then {} else nil
	local debugShapes = if debugPlayer then {} else nil

	local function hit(enemy, amount: number, hitType: string)
		if alreadyHit[enemy.Model] then
			return
		end
		alreadyHit[enemy.Model] = true
		local damage = amount
		if stats.BonusVsSlowed > 0 and EnemyService.IsSlowed(enemy.Model) then
			damage *= 1 + stats.BonusVsSlowed
		end
		if stats.FractureStep > 0 then
			EnemyService.ApplyFracture(enemy.Model, stats.FractureStep, stats.FractureMax, stats.FractureDuration)
		end
		if stats.SlowPercent > 0 then
			EnemyService.ApplySlow(enemy.Model, stats.SlowPercent, stats.SlowDuration)
		end
		if stunNow then
			EnemyService.ApplyStun(enemy.Model, stats.StunDuration)
		end
		local dealt = EnemyService.DealDamage(enemy.Model, damage, stats.ExecuteBelow, isBurning, source, hitType)
		if debugHits then
			table.insert(debugHits, { Position = enemy.Root.Position, Damage = dealt, Crit = isCrit })
		end
	end

	-- Schade aan alle vijanden in een gebied, met afname naar de rand (DamageFalloff).
	-- distanceOf geeft per vijand 0 (midden) tot 1 (rand).
	local function hitArea(list, amount: number, distanceOf)
		for _, enemy in ipairs(list) do
			local enemyDamage = amount
			if stats.AOEFalloff > 0 then
				enemyDamage *= 1 - stats.AOEFalloff * math.clamp(distanceOf(enemy), 0, 1)
			end
			hit(enemy, enemyDamage, "AOE")
		end
		usedArea = true
	end

	local damage = stats.Damage * damageFactor
	if isCrit then
		damage *= critFactor
	end
	local areaDamage = if stats.AOEDamage ~= 1 then damage * stats.AOEDamage else damage

	for _, target in ipairs(targets) do
		local targetPosition = target.Root.Position
		local shotEnd = targetPosition
		local shotShape = nil
		if aoeType == "Persistent" then
			-- Geen inslag: alleen het gebied hieronder doet schade.
			usedArea = true
		elseif aoeType == "Line" or aoeType == "Cone" or aoeType == "Global" then
			-- Vorm vanaf de Guardian richting het doel (Global: het hele veld).
			local origin = record.Position
			local direction = Vector3.new(targetPosition.X - origin.X, 0, targetPosition.Z - origin.Z)
			if direction.Magnitude < 1e-3 then
				local look = record.Model:GetPivot().LookVector
				direction = Vector3.new(look.X, 0, look.Z)
			end
			local shape = {
				Type = aoeType,
				Origin = origin,
				Direction = direction,
				Length = stats.AOELength,
				Width = stats.AOEWidth,
				Angle = stats.AOEAngle,
				Max = stats.AOEMaxTargets,
			}
			hitArea(EnemyService.FindInShape(shape), areaDamage, function(enemy)
				return enemy.Distance01
			end)
			if aoeType ~= "Global" and direction.Magnitude > 1e-3 then
				shotEnd = origin + direction.Unit * stats.AOELength + Vector3.new(0, targetPosition.Y - origin.Y, 0)
			end
			shotShape = aoeType
			if debugShapes then
				table.insert(debugShapes, shape)
			end
		elseif areaReady and stats.SplashRadius > 0 then
			local center = if stats.AOECenter == "Self" then record.Position else targetPosition
			local radius = stats.SplashRadius
			hitArea(EnemyService.FindTargets(center, radius, "First", stats.AOEMaxTargets), areaDamage, function(enemy)
				return horizontalDistance(enemy.Root.Position, center) / radius
			end)
			if debugShapes then
				table.insert(debugShapes, { Type = "Circle", Origin = center, Radius = radius })
			end
		else
			hit(target, damage, "Normal")
		end
		fire(record, muzzlePosition, shotEnd, shotShape)

		-- Een gebied dat blijft liggen op de plek van de inslag (lava van Ignar).
		if areaReady and stats.LavaDps > 0 and stats.LavaDuration > 0 then
			table.insert(lavaPools, {
				Position = targetPosition,
				Radius = math.max(stats.SplashRadius, GuardianConfig.Combat.MinPoolRadius),
				Dps = stats.LavaDps * damageFactor,
				TimeLeft = stats.LavaDuration,
				Interval = stats.DOTInterval,
				TickTimer = stats.DOTInterval,
				Burns = isBurning,
				-- Eigen bron zonder crit: het gebied telt voor deze Guardian, maar doet nooit crits.
				Source = newSource(record, stats, "Persistent", false),
			})
			usedArea = true
		end

		-- Kettingbliksem: spring naar de dichtstbijzijnde vijand die nog niet geraakt is.
		if areaReady and stats.ChainCount > 1 then
			local from = targetPosition
			local chainDamage = damage
			for _ = 2, stats.ChainCount do
				local nextTarget = nil
				for _, candidate in ipairs(EnemyService.FindTargets(from, stats.ChainRange, "Closest", 10)) do
					if not alreadyHit[candidate.Model] then
						nextTarget = candidate
						break
					end
				end
				if not nextTarget then
					break
				end
				chainDamage *= 1 - stats.ChainFalloff
				hit(nextTarget, chainDamage, "AOE")
				local nextPosition = nextTarget.Root.Position
				fire(record, from, nextPosition)
				from = nextPosition
			end
			usedArea = true
		end
	end
	if usedArea and stats.AOECooldown > 0 then
		record.AOECooldownLeft = stats.AOECooldown
	end
	if debugPlayer and debugRemote and #debugShapes > 0 then
		debugRemote:FireClient(debugPlayer, record.GuardianId, debugShapes, debugHits)
	end
	return true
end

-- Schade aan iedereen in de cirkel (Sylvaran, en de lichtgolf van Kael).
local function attackArea(record, amount: number, range: number, slowPercent: number, slowDuration: number, attackType: string): boolean
	local targets = EnemyService.FindTargets(record.Position, range, "First", MAX_AREA_TARGETS)
	if #targets == 0 then
		return false
	end
	countAttack(record, targets[1].Model.Name)
	local isCrit, critFactor = rollCrit(record.Stats)
	if isCrit then
		amount *= critFactor
	end
	local source = newSource(record, record.Stats, attackType, isCrit)
	for _, target in ipairs(targets) do
		if slowPercent > 0 then
			EnemyService.ApplySlow(target.Model, slowPercent, slowDuration)
		end
		EnemyService.DealDamage(target.Model, amount, record.Stats.ExecuteBelow, nil, source, "AOE")
	end
	local debugPlayer = debugTarget(record)
	if debugPlayer and debugRemote then
		debugRemote:FireClient(debugPlayer, record.GuardianId, { { Type = "Circle", Origin = record.Position, Radius = range } }, {})
	end
	-- "van" en "naar" zijn allebei het midden: de client tekent een golf rond de Guardian.
	fire(record, record.Position, record.Position)
	return true
end

local function stepGuardian(record, deltaTime: number, guardians)
	local stats = record.Stats
	local kind = stats.Kind
	if kind == "Support" or kind == "Farm" then
		return
	end
	if record.AOECooldownLeft and record.AOECooldownLeft > 0 then
		record.AOECooldownLeft -= deltaTime
	end
	-- Uitgeschakeld door de grondslag van een Colossus.
	if record.DisabledTime and record.DisabledTime > 0 then
		record.DisabledTime -= deltaTime
		if record.DisabledTime <= 0 then
			record.DisabledTime = 0
			record.Model:SetAttribute("Disabled", false)
		end
		return
	end

	record.Cooldown -= deltaTime
	if record.Cooldown > 0 then
		return
	end

	local damageFactor, rangeFactor = getSupportBuff(record, guardians)
	local range = stats.Range * rangeFactor
	local attacked = false
	local interval = stats.AttackInterval

	if kind == "Aura" then
		attacked = attackArea(record, stats.Damage * damageFactor, range, stats.AuraSlow, stats.AttackInterval + 0.3, "Aura")
	elseif kind == "Hybrid" then
		local nearby = EnemyService.FindTargets(record.Position, range, "First", MAX_AREA_TARGETS)
		if stats.PulseMinEnemies > 0 and #nearby >= stats.PulseMinEnemies then
			attacked = attackArea(record, stats.PulseDamage * damageFactor, range, 0, 0, "Pulse")
			interval = stats.PulseInterval
		elseif #nearby > 0 then
			attacked = attackProjectile(record, stats, damageFactor, range)
		end
	else
		attacked = attackProjectile(record, stats, damageFactor, range)
	end

	-- Niemand in range: klaar om meteen aan te vallen zodra er iemand komt.
	record.Cooldown = if attacked then interval else 0
end

local function stepLava(deltaTime: number)
	local index = 1
	while index <= #lavaPools do
		local pool = lavaPools[index]
		pool.TimeLeft -= deltaTime
		pool.TickTimer -= deltaTime
		if pool.TickTimer <= 0 then
			pool.TickTimer += pool.Interval
			for _, target in ipairs(EnemyService.FindTargets(pool.Position, pool.Radius, "First", MAX_AREA_TARGETS)) do
				EnemyService.DealDamage(target.Model, pool.Dps * pool.Interval, nil, pool.Burns, pool.Source, "DoT")
			end
		end
		if pool.TimeLeft <= 0 then
			table.remove(lavaPools, index)
		else
			index += 1
		end
	end
end

local function step(deltaTime: number)
	if not WaveService.IsMatchActive() then
		if #lavaPools > 0 then
			table.clear(lavaPools)
		end
		return
	end
	deltaTime = GameClock.Scale(deltaTime) -- op 2x vallen Guardians twee keer zo vaak aan; schade per aanval gelijk
	local guardians = GuardianService.GetGuardians()
	for _, record in ipairs(guardians) do
		stepGuardian(record, deltaTime, guardians)
	end
	stepLava(deltaTime)
end

-- Farm-Guardians (Mossback Tender) betalen hun eigenaar na iedere wave.
local function payFarms()
	for _, record in ipairs(GuardianService.GetGuardians()) do
		local stats = record.Stats
		if stats.Kind == "Farm" and stats.Income > 0 and record.Owner and record.Owner.Parent then
			EssenceService.Add(record.Owner, stats.Income, "oogst " .. record.GuardianId)
			fire(record, record.Position, record.Position)
		end
	end
end

--------------------------------------------------------------------------------
-- Publieke functies
--------------------------------------------------------------------------------

-- Schakelt een Guardian `duration` seconden uit: hij valt niet aan (grondslag van een
-- Colossus, doornmuur van Thornmaw). Een langere tijd vervangt een kortere.
function CombatService.DisableGuardian(record, duration: number)
	if type(duration) ~= "number" or duration ~= duration or duration <= 0 then
		return
	end
	record.DisabledTime = math.max(record.DisabledTime or 0, duration)
	if record.Model then
		record.Model:SetAttribute("Disabled", true)
	end
end

-- Het schade-overzicht van het huidige (of laatste) potje: [GuardianId] = tabel met
-- Damage, ShieldDamage, BossDamage, DotDamage, Hits, AOEHits, DotHits, Crits, Kills en Attacks.
-- Geeft een kopie: aanpassen verandert niets aan de telling.
function CombatService.GetMatchStats()
	local copy = {}
	for guardianId, entry in pairs(matchStats) do
		copy[guardianId] = table.clone(entry)
	end
	return copy
end

local function newTally()
	return { Damage = 0, AOEDamage = 0, DotDamage = 0, BossDamage = 0, Kills = 0 }
end

-- Telt een treffer bij een speler en bij zijn Guardian (voor het statistiekenscherm).
local function tallyPlayer(info, damage: number)
	local userId = info.UserId
	if type(userId) ~= "number" then
		return
	end
	local entry = playerStats[userId]
	if not entry then
		local owner = info.Player
		entry = newTally()
		entry.UserId = userId
		entry.Name = if typeof(owner) == "Instance" then owner.DisplayName else tostring(userId)
		entry.Guardians = {}
		playerStats[userId] = entry
	end
	local guardian = entry.Guardians[info.GuardianId]
	if not guardian then
		guardian = newTally()
		entry.Guardians[info.GuardianId] = guardian
	end
	for _, tally in ipairs({ entry, guardian }) do
		tally.Damage += damage
		if info.HitType == "AOE" then
			tally.AOEDamage += damage
		elseif info.HitType == "DoT" then
			tally.DotDamage += damage
		end
		if info.IsBoss then
			tally.BossDamage += damage
		end
		if info.Killed then
			tally.Kills += 1
		end
	end
end

local function onDamageDealt(info)
	if type(info) ~= "table" or type(info.GuardianId) ~= "string" then
		return
	end
	local entry = statsFor(info.GuardianId)
	local damage = info.Damage or 0
	entry.Damage += damage
	entry.ShieldDamage += info.ShieldDamage or 0
	entry.Hits += 1
	tallyPlayer(info, damage)
	if info.HitType == "AOE" then
		entry.AOEHits += 1
		entry.AOEDamage += damage
	elseif info.HitType == "DoT" then
		entry.DotDamage += damage
		entry.DotHits += 1
	end
	if info.IsCrit then
		entry.Crits += 1
	end
	if info.IsBoss then
		entry.BossDamage += damage
	end
	if info.Killed then
		entry.Kills += 1
	end
end

-- De samenvatting voor het statistiekenscherm na het potje (afgeronde getallen).
-- { MatchId, Result, Wave, Duration, Players = { { UserId, Name, Damage, AOEDamage, DotDamage,
--   BossDamage, Kills, Guardians = { { Id, Damage, AOEDamage, DotDamage, BossDamage, Kills } } } } }
function CombatService.GetMatchSummary(result: string?, wave: number?)
	local function round(tally, into)
		for _, key in ipairs({ "Damage", "AOEDamage", "DotDamage", "BossDamage" }) do
			into[key] = math.floor((tally[key] or 0) + 0.5)
		end
		into.Kills = tally.Kills or 0
		return into
	end
	local players = {}
	for userId, entry in pairs(playerStats) do
		local guardians = {}
		for guardianId, tally in pairs(entry.Guardians) do
			table.insert(guardians, round(tally, { Id = guardianId }))
		end
		table.sort(guardians, function(a, b)
			return a.Damage > b.Damage
		end)
		local row = round(entry, { UserId = userId, Name = entry.Name })
		row.Guardians = guardians
		table.insert(players, row)
	end
	table.sort(players, function(a, b)
		return a.Damage > b.Damage
	end)
	local startedAt = Workspace:GetAttribute("BattleStartedAt")
	local endedAt = Workspace:GetAttribute("BattleEndedAt") or Workspace:GetServerTimeNow()
	return {
		MatchId = WaveService.GetMatchId(),
		Result = result,
		Wave = wave,
		Duration = if type(startedAt) == "number" then math.max(0, math.floor(endedAt - startedAt)) else 0,
		Players = players,
	}
end

local function printMatchStats()
	local list = {}
	for guardianId, entry in pairs(matchStats) do
		table.insert(list, { Id = guardianId, Entry = entry })
	end
	if #list == 0 then
		return
	end
	table.sort(list, function(a, b)
		return a.Entry.Damage > b.Entry.Damage
	end)
	local matchId = WaveService.GetMatchId() or "?"
	print(string.format("%s Schade-overzicht potje %s:", LOG_PREFIX, string.sub(matchId, 1, 8)))
	for _, item in ipairs(list) do
		local e = item.Entry
		local perAttack = if e.Attacks > 0 then (e.Hits - e.DotHits) / e.Attacks else 0
		print(string.format(
			"%s   %s: %d schade (boss %d, lava/DoT %d), %d treffers (%d AOE), %d crits, %d kills, %d aanvallen, gem. %.1f treffers per aanval",
			LOG_PREFIX, item.Id, math.floor(e.Damage + 0.5), math.floor(e.BossDamage + 0.5), math.floor(e.DotDamage + 0.5),
			e.Hits, e.AOEHits, e.Crits, e.Kills, e.Attacks, perAttack
		))
	end
end

-- Eén keer aanroepen bij het opstarten van de server, ná GuardianService.Init().
function CombatService.Init()
	if initialized then
		return
	end
	initialized = true

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local existing = remotes:FindFirstChild("GuardianFired")
	if existing then
		firedRemote = existing
	else
		firedRemote = Instance.new("RemoteEvent")
		firedRemote.Name = "GuardianFired"
		firedRemote.Parent = remotes
	end

	effectRemote = Instance.new("RemoteEvent")
	effectRemote.Name = "EnemyEffect"
	effectRemote.Parent = remotes

	-- Statistiekenscherm na het potje: de server stuurt iedereen de samenvatting.
	local summary = Instance.new("RemoteEvent")
	summary.Name = "MatchSummary"
	summary.Parent = remotes
	summaryRemote = summary

	-- AOE-debug bestaat alleen in Studio; in een gepubliceerde game is er geen remote.
	if RunService:IsStudio() then
		local remote = Instance.new("RemoteEvent")
		remote.Name = "AOEDebug"
		remote.Parent = remotes
		debugRemote = remote
	end

	RunService.Heartbeat:Connect(step)

	-- Grondslag van een Runebound Colossus: Guardians in de buurt even uitgeschakeld.
	EnemyService.EnemySlam:Connect(function(_model, position: Vector3, radius: number, duration: number)
		local count = 0
		for _, record in ipairs(GuardianService.GetGuardians()) do
			if horizontalDistance(record.Position, position) <= radius then
				CombatService.DisableGuardian(record, duration)
				count += 1
			end
		end
		effectRemote:FireAllClients("Slam", position, radius)
		print(string.format("%s Grondslag van een Colossus: %d Guardian(s) %d s uitgeschakeld", LOG_PREFIX, count, duration))
	end)

	EnemyService.DamageDealt:Connect(onDamageDealt)

	WaveService.MatchStarted:Connect(function()
		attacksThisWave = 0
		firstAttackLogged = false
		table.clear(lavaPools)
		table.clear(matchStats)
		table.clear(playerStats)
	end)
	WaveService.MatchEnded:Connect(function(result, lastWave)
		printMatchStats()
		if summaryRemote then
			summaryRemote:FireAllClients(CombatService.GetMatchSummary(result, lastWave))
		end
	end)
	WaveService.WaveCompleted:Connect(function(waveNumber)
		payFarms()
		print(string.format("%s Wave %d: %d aanvallen door %d Guardians", LOG_PREFIX, waveNumber, attacksThisWave, #GuardianService.GetGuardians()))
		attacksThisWave = 0
	end)
	print(LOG_PREFIX, "Klaar")
end

return CombatService

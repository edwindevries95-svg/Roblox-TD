local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local WaveConfig = require(ModulesFolder:WaitForChild("WaveConfig"))

local EnemiesFolder = Workspace:FindFirstChild("ActiveEnemies") or Instance.new("Folder")
EnemiesFolder.Name = "ActiveEnemies"
EnemiesFolder.Parent = Workspace

local EnemyTemplates = ReplicatedStorage:WaitForChild("EnemyTemplates")
local WaypointsFolder = Workspace:WaitForChild("Waypoints") -- Verwacht Parts genaamd "1", "2", "3", ...

local function getOrderedWaypoints(): { BasePart }
	local list = {}
	for _, child in ipairs(WaypointsFolder:GetChildren()) do
		if child:IsA("BasePart") then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		return (tonumber(a.Name) or 0) < (tonumber(b.Name) or 0)
	end)
	return list
end

local waypoints = getOrderedWaypoints()

local function spawnEnemy(enemyTypeKey: string, waveNumber: number)
	local stats = WaveConfig.EnemyTypes[enemyTypeKey]
	if not stats then
		warn("Onbekend enemy-type:", enemyTypeKey)
		return
	end

	local template = EnemyTemplates:FindFirstChild(stats.ModelName)
	if not template or not template:IsA("Model") then
		warn("Geen EnemyTemplate model gevonden voor:", stats.ModelName)
		return
	end

	local enemy = template:Clone()
	local humanoid = enemy:FindFirstChildOfClass("Humanoid")
	local rootPart = enemy.PrimaryPart or enemy:FindFirstChild("HumanoidRootPart")

	if not humanoid or not rootPart then
		warn("Enemy mist Humanoid of PrimaryPart/HumanoidRootPart:", stats.ModelName)
		enemy:Destroy()
		return
	end

	local scaledHp = math.round(stats.MaxHealth * WaveConfig.GetHealthMultiplier(waveNumber))
	humanoid.MaxHealth = scaledHp
	humanoid.Health = scaledHp
	humanoid.WalkSpeed = stats.WalkSpeed

	enemy:SetAttribute("EnemyType", enemyTypeKey)
	enemy:SetAttribute("RewardCash", stats.RewardCash)
	enemy:SetAttribute("BaseDamage", stats.BaseDamage)

	if waypoints[1] then
		enemy:PivotTo(waypoints[1].CFrame + Vector3.new(0, 3, 0))
	end

	enemy.Parent = EnemiesFolder

	task.spawn(function()
		for i = 2, #waypoints do
			if not enemy.Parent or humanoid.Health <= 0 then
				return
			end
			humanoid:MoveTo(waypoints[i].Position)
			humanoid.MoveToFinished:Wait()
		end

		-- Einde van het pad bereikt
		if enemy.Parent and humanoid.Health > 0 then
			enemy:Destroy()
		end
	end)

	humanoid.Died:Connect(function()
		task.delay(0.35, function()
			if enemy.Parent then
				enemy:Destroy()
			end
		end)
	end)
end

local function runWave(waveNumber: number)
	print(string.format("[WaveManager] Start Wave %d", waveNumber))
	local groups = WaveConfig.GetWaveGroups(waveNumber)

	for _, group in ipairs(groups) do
		for _ = 1, group.Count do
			spawnEnemy(group.Type, waveNumber)
			task.wait(group.Interval)
		end
		if group.DelayAfter and group.DelayAfter > 0 then
			task.wait(group.DelayAfter)
		end
	end

	-- Wacht tot alle enemies van deze wave zijn verslagen of het einde hebben bereikt
	while #EnemiesFolder:GetChildren() > 0 do
		task.wait(0.5)
	end

	print(string.format("[WaveManager] Wave %d voltooid!", waveNumber))
end

-- Voorbeeldloop: start wave 1 t/m 5 met pauze tussendoor
task.spawn(function()
	task.wait(3)
	for wave = 1, 5 do
		runWave(wave)
		task.wait(5) -- Intermission tussen waves
	end
end)
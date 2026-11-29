-- Persistent, non-pay-to-win account progression for PANDEMIA.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local STORE_NAME = "PandemiaPlayerData_v1"
local COSMETICS = {
	Circuito = 40,
	Neon = 80,
}
local Progression = {}
local profiles = {}
local sessionAbilities = {}
local persistedRevisions = {}
local savesInProgress = {}

local function todayUtc()
	return os.date("!%Y-%m-%d")
end

local function weekUtc()
	return os.date("!%Y-W%W")
end

local function seasonUtc()
	return os.date("!%Y-%m")
end

local function safeInteger(value, fallback)
	if typeof(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return fallback
	end
	return math.max(0, math.floor(value))
end

local function freshProfile()
	return {
		xp = 0,
		tokens = 0,
		games = 0,
		wins = 0,
		bestAlive = 0,
		bestRescued = 0,
		bestTeamScore = 0,
		teamScore = 0,
		totalRescued = 0,
		abilitiesUsed = 0,
		achievements = {},
		seasonId = seasonUtc(),
		seasonXp = 0,
		dailyDate = todayUtc(),
		dailyRounds = 0,
		dailyWins = 0,
		dailyRescues = 0,
		dailyAbilities = 0,
		dailyClaimed = {},
		weeklyDate = weekUtc(),
		weeklyWins = 0,
		weeklyClaimed = false,
		ownedCosmetics = { BASE = true },
		equippedCosmetic = "BASE",
	}
end

local function normalize(raw)
	local profile = freshProfile()
	if typeof(raw) == "table" then
		profile.xp = safeInteger(raw.xp, 0)
		profile.tokens = safeInteger(raw.tokens, 0)
		profile.games = safeInteger(raw.games, 0)
		profile.wins = safeInteger(raw.wins, 0)
		profile.bestAlive = safeInteger(raw.bestAlive, 0)
		profile.bestRescued = safeInteger(raw.bestRescued, 0)
		profile.bestTeamScore = safeInteger(raw.bestTeamScore, 0)
		profile.teamScore = safeInteger(raw.teamScore, 0)
		profile.totalRescued = safeInteger(raw.totalRescued, 0)
		profile.abilitiesUsed = safeInteger(raw.abilitiesUsed, 0)
		if raw.seasonId == seasonUtc() then
			profile.seasonId = raw.seasonId
			profile.seasonXp = safeInteger(raw.seasonXp, 0)
		end
		if typeof(raw.achievements) == "table" then
			for _, achievementId in ipairs({ "FIRST_ROUND", "FIRST_WIN", "FIRST_RESCUE", "TEAM_SPECIALIST", "FIELD_CAPTAIN" }) do
				profile.achievements[achievementId] = raw.achievements[achievementId] == true
			end
		end
		if raw.weeklyDate == weekUtc() then
			profile.weeklyDate = raw.weeklyDate
			profile.weeklyWins = safeInteger(raw.weeklyWins, 0)
			profile.weeklyClaimed = raw.weeklyClaimed == true
		end
		if typeof(raw.ownedCosmetics) == "table" then
			for cosmeticId in pairs(COSMETICS) do
				profile.ownedCosmetics[cosmeticId] = raw.ownedCosmetics[cosmeticId] == true
			end
		end
		if raw.equippedCosmetic == "BASE" or (typeof(raw.equippedCosmetic) == "string" and profile.ownedCosmetics[raw.equippedCosmetic]) then
			profile.equippedCosmetic = raw.equippedCosmetic
		end
		if raw.dailyDate == todayUtc() then
			profile.dailyDate = raw.dailyDate
			profile.dailyRounds = safeInteger(raw.dailyRounds, 0)
			profile.dailyWins = safeInteger(raw.dailyWins, 0)
			profile.dailyRescues = safeInteger(raw.dailyRescues, 0)
			profile.dailyAbilities = safeInteger(raw.dailyAbilities, 0)
			if typeof(raw.dailyClaimed) == "table" then
				profile.dailyClaimed = {
					Round = raw.dailyClaimed.Round == true,
					Rescue = raw.dailyClaimed.Rescue == true,
					Ability = raw.dailyClaimed.Ability == true,
				}
			end
		end
	end
	return profile
end

local function ensureWeekly(profile)
	if profile.weeklyDate ~= weekUtc() then
		profile.weeklyDate = weekUtc()
		profile.weeklyWins = 0
		profile.weeklyClaimed = false
	end
end

local function ensureSeason(profile)
	if profile.seasonId ~= seasonUtc() then
		profile.seasonId = seasonUtc()
		profile.seasonXp = 0
	end
end

local function ensureDaily(profile)
	if profile.dailyDate ~= todayUtc() then
		profile.dailyDate = todayUtc()
		profile.dailyRounds = 0
		profile.dailyWins = 0
		profile.dailyRescues = 0
		profile.dailyAbilities = 0
		profile.dailyClaimed = {}
	end
end

local function cosmeticForLevel(level)
	if level >= 10 then
		return "AURORA"
	elseif level >= 5 then
		return "BRUMA"
	end
	return "BASE"
end

local function publish(player, profile)
	local level = math.floor(profile.xp / 100) + 1
	if level >= 5 then
		profile.ownedCosmetics.BRUMA = true
	end
	if level >= 10 then
		profile.ownedCosmetics.AURORA = true
	end
	if profile.equippedCosmetic == "BASE" and level >= 10 then
		profile.equippedCosmetic = "AURORA"
	elseif profile.equippedCosmetic == "BASE" and level >= 5 then
		profile.equippedCosmetic = "BRUMA"
	end
	player:SetAttribute("XP", profile.xp)
	player:SetAttribute("Level", level)
	player:SetAttribute("Tokens", profile.tokens)
	player:SetAttribute("GamesPlayed", profile.games)
	player:SetAttribute("RoundsWon", profile.wins)
	player:SetAttribute("BestCivilians", profile.bestAlive)
	player:SetAttribute("BestRescued", profile.bestRescued)
	player:SetAttribute("TeamScore", profile.teamScore or 0)
	player:SetAttribute("BestTeamScore", profile.bestTeamScore)
	player:SetAttribute("WeeklyWins", profile.weeklyWins)
	player:SetAttribute("WeeklyClaimed", profile.weeklyClaimed)
	player:SetAttribute("AchievementCount", (function()
		local count = 0
		for _, unlocked in pairs(profile.achievements) do
			if unlocked then
				count += 1
			end
		end
		return count
	end)())
	player:SetAttribute("SeasonId", profile.seasonId or seasonUtc())
	player:SetAttribute("SeasonXP", profile.seasonXp or 0)
	player:SetAttribute("SeasonTier", math.min(Config.SeasonTierCap, math.floor((profile.seasonXp or 0) / Config.SeasonTierXp)))
	player:SetAttribute("LatestAchievement", profile.latestAchievement or "")
	player:SetAttribute("DailyRounds", profile.dailyRounds)
	player:SetAttribute("DailyWins", profile.dailyWins)
	player:SetAttribute("DailyRescues", profile.dailyRescues)
	player:SetAttribute("DailyAbilities", profile.dailyAbilities)
	player:SetAttribute("DailyRoundClaimed", profile.dailyClaimed.Round == true)
	player:SetAttribute("DailyRescueClaimed", profile.dailyClaimed.Rescue == true)
	player:SetAttribute("DailyAbilityClaimed", profile.dailyClaimed.Ability == true)
	player:SetAttribute("FreeCosmetic", profile.equippedCosmetic or cosmeticForLevel(level))
	player:SetAttribute("CosmeticCircuitoOwned", profile.ownedCosmetics.Circuito == true)
	player:SetAttribute("CosmeticNeonOwned", profile.ownedCosmetics.Neon == true)

	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end
	for _, definition in ipairs({ { "Nivel", level }, { "XP", profile.xp }, { "Rescatados", profile.bestRescued }, { "Puntaje", profile.teamScore or 0 } }) do
		local value = leaderstats:FindFirstChild(definition[1])
		if not value then
			value = Instance.new("IntValue")
			value.Name = definition[1]
			value.Parent = leaderstats
		end
		value.Value = definition[2]
	end
end

local function unlockAchievement(profile, achievementId, title, earned, xp, tokens, unlocked)
	if not earned or profile.achievements[achievementId] then
		return false
	end
	profile.achievements[achievementId] = true
	profile.xp += xp
	profile.tokens += tokens
	profile.latestAchievement = title .. " (+" .. tostring(xp) .. " XP / " .. tostring(tokens) .. " fichas)"
	table.insert(unlocked, profile.latestAchievement)
	return true
end

local function claim(profile, key, reached, xp, tokens)
	if reached and profile.dailyClaimed[key] ~= true then
		profile.dailyClaimed[key] = true
		profile.xp += xp
		profile.tokens += tokens
		return true
	end
	return false
end

function Progression.Load(player)
	local profile = freshProfile()
	local success, data = pcall(function()
		local store = DataStoreService:GetDataStore(STORE_NAME)
		return store:GetAsync("player_" .. tostring(player.UserId))
	end)
	if player.Parent == nil then
		return false
	end
	if success then
		profile = normalize(data)
		persistedRevisions[player] = if typeof(data) == "table" then safeInteger(data.revision, 0) else 0
	end
	ensureDaily(profile)
	ensureWeekly(profile)
	ensureSeason(profile)
	profiles[player] = profile
	sessionAbilities[player] = 0
	publish(player, profile)
	player:SetAttribute("ProgressionLoaded", success)
	return success
end

function Progression.RecordAbility(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	ensureDaily(profile)
	ensureWeekly(profile)
	ensureSeason(profile)
	sessionAbilities[player] = (sessionAbilities[player] or 0) + 1
	profile.abilitiesUsed += 1
	profile.dailyAbilities += 1
	claim(profile, "Ability", profile.dailyAbilities >= 3, 25, 10)
	local unlocked = {}
	unlockAchievement(profile, "TEAM_SPECIALIST", "Especialista: usa 25 habilidades", profile.abilitiesUsed >= 25, 50, 20, unlocked)
	publish(player, profile)
end

function Progression.AwardRound(player, alive, won, rescued, xpMultiplier)
	local profile = profiles[player]
	if not profile then
		return
	end
	ensureDaily(profile)
	ensureWeekly(profile)
	ensureSeason(profile)
	rescued = safeInteger(rescued, 0)
	local abilityCount = sessionAbilities[player] or 0
	xpMultiplier = if typeof(xpMultiplier) == "number" then math.clamp(xpMultiplier, 0.5, 2) else 1
	local baseXp = math.floor((20 + math.floor(alive / 10) + math.floor(rescued / 10) + (if won then 25 else 0)) * xpMultiplier)
	local previousSeasonTier = math.min(Config.SeasonTierCap, math.floor(profile.seasonXp / Config.SeasonTierXp))
	profile.seasonXp += baseXp
	local seasonTier = math.min(Config.SeasonTierCap, math.floor(profile.seasonXp / Config.SeasonTierXp))
	local seasonReward = math.max(0, seasonTier - previousSeasonTier) * 10
	profile.tokens += seasonReward
	profile.xp += baseXp
	profile.games += 1
	profile.bestAlive = math.max(profile.bestAlive, alive)
	profile.bestRescued = math.max(profile.bestRescued, rescued)
	profile.totalRescued += rescued
	profile.dailyRounds += 1
	if won then
		profile.wins += 1
		profile.dailyWins += 1
		profile.weeklyWins += 1
	end
	if rescued >= Config.DailyRescueTarget then
		profile.dailyRescues += 1
	end
	local bonuses = {}
	if seasonReward > 0 then
		table.insert(bonuses, "Temporada " .. seasonUtc() .. ": nivel " .. tostring(seasonTier) .. " +" .. tostring(seasonReward) .. " fichas gratis")
	end
	local unlockedAchievements = {}
	unlockAchievement(profile, "FIRST_ROUND", "Primera respuesta", profile.games >= 1, 25, 10, unlockedAchievements)
	unlockAchievement(profile, "FIRST_WIN", "Brote contenido", profile.wins >= 1, 40, 15, unlockedAchievements)
	unlockAchievement(profile, "FIRST_RESCUE", "Primera evacuación", rescued >= 1, 20, 10, unlockedAchievements)
	unlockAchievement(profile, "FIELD_CAPTAIN", "Capitán de campo: 5 victorias", profile.wins >= 5, 75, 25, unlockedAchievements)
	if claim(profile, "Round", profile.dailyRounds >= 1, 35, 10) then
		table.insert(bonuses, "Misión diaria: primera ronda +35 XP / 10 fichas")
	end
	if claim(profile, "Rescue", profile.dailyRescues >= 1, 50, 15) then
		table.insert(bonuses, "Misión diaria: extracción de " .. tostring(Config.DailyRescueTarget) .. " civiles +50 XP / 15 fichas")
	end
	if profile.weeklyWins >= Config.WeeklyWinTarget and not profile.weeklyClaimed then
		profile.weeklyClaimed = true
		profile.xp += 100
		profile.tokens += 35
		table.insert(bonuses, "Reto semanal: " .. tostring(Config.WeeklyWinTarget) .. " victorias +100 XP / 35 fichas")
	end
	local teamScore = alive + rescued * 2 + (if won then 100 else 0)
	profile.teamScore = teamScore
	profile.bestTeamScore = math.max(profile.bestTeamScore, teamScore)
	local summary = {
		xp = baseXp,
		alive = alive,
		rescued = rescued,
		won = won,
		teamScore = teamScore,
		seasonId = profile.seasonId,
		seasonXp = profile.seasonXp,
		seasonTier = seasonTier,
		abilities = abilityCount,
		bonuses = bonuses,
		achievements = unlockedAchievements,
	}
	sessionAbilities[player] = 0
	publish(player, profile)
	return summary
end

function Progression.GetDaily(player)
	local profile = profiles[player]
	if not profile then
		return nil
	end
	ensureDaily(profile)
	return {
		rounds = profile.dailyRounds,
		wins = profile.dailyWins,
		rescues = profile.dailyRescues,
		abilities = profile.dailyAbilities,
		claimed = profile.dailyClaimed,
		weeklyWins = profile.weeklyWins,
		weeklyClaimed = profile.weeklyClaimed,
	}
end

function Progression.BuyOrEquipCosmetic(player, cosmeticId)
	local profile = profiles[player]
	local price = COSMETICS[cosmeticId]
	if not profile or not price then
		return false
	end
	if profile.ownedCosmetics[cosmeticId] then
		profile.equippedCosmetic = cosmeticId
	else
		if profile.tokens < price then
			return false
		end
		profile.tokens -= price
		profile.ownedCosmetics[cosmeticId] = true
		profile.equippedCosmetic = cosmeticId
	end
	publish(player, profile)
	Progression.Save(player)
	return true
end

function Progression.Save(player)
	-- Failed reads allow session play, but must never overwrite stored progress.
	if persistedRevisions[player] == nil then
		return false
	end
	while savesInProgress[player] do
		task.wait()
	end

	local profile = profiles[player]
	local revision = persistedRevisions[player]
	if not profile or revision == nil then
		return false
	end

	savesInProgress[player] = true
	local snapshot = table.clone(profile)
	snapshot.dailyClaimed = table.clone(profile.dailyClaimed)
	snapshot.ownedCosmetics = table.clone(profile.ownedCosmetics)
	snapshot.achievements = table.clone(profile.achievements)
	snapshot.revision = revision + 1

	local success, saved = pcall(function()
		local store = DataStoreService:GetDataStore(STORE_NAME)
		return store:UpdateAsync("player_" .. tostring(player.UserId), function(current)
			local storedRevision = if typeof(current) == "table" then safeInteger(current.revision, 0) else 0
			if storedRevision ~= revision then
				return nil
			end
			return snapshot
		end)
	end)
	local committed = success and typeof(saved) == "table" and saved.revision == snapshot.revision
	if committed then
		persistedRevisions[player] = snapshot.revision
	elseif success then
		-- A newer session saved first. Keep playing without replacing its data.
		persistedRevisions[player] = nil
		player:SetAttribute("ProgressionLoaded", false)
	end
	savesInProgress[player] = nil
	return committed
end

function Progression.Forget(player)
	profiles[player] = nil
	sessionAbilities[player] = nil
	persistedRevisions[player] = nil
end

return Progression

assert(game.PlaceId == 0 and game.ServerScriptService:FindFirstChild("BehaviorPlaytestServer"),
	"Open the isolated playtest fixture")
local test = game:GetService("StudioTestService")
local result = test:ExecuteMultiplayerTestAsync(3, "PandemiaBehaviorPlaytest")
print("PANDEMIA PLAYTEST RESULT", result)
assert(string.sub(result, 1, 4) == "PASS", result)

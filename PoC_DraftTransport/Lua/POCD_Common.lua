-------------------------------------------------------------------------------
-- Ability Draft 0.2.0: shared pure logic, included into each context that uses it
-- (PlayerSetupLogic.lua and UI/POCD_LobbyLayer.lua). Uses no UI controls of its own:
-- reads/writes PlayerConfigurations / GameConfiguration and the configuration DB.
-------------------------------------------------------------------------------

POCD_UI_VERSION = "0.2.0";

POCD_MENUS = {
	{ ParameterId = "PocdCiv",         Key = "POCD_CIV", Cat = "C", Random = "LOC_POCD_RANDOM_CIV",         Title = "LOC_POCD_MENU_CIV" },
	{ ParameterId = "PocdDistrict",    Key = "POCD_UD",  Cat = "D", Random = "LOC_POCD_RANDOM_DISTRICT",  Title = "LOC_POCD_MENU_DISTRICT" },
	{ ParameterId = "PocdBuilding",    Key = "POCD_UB",  Cat = "B", Random = "LOC_POCD_RANDOM_BUILDING",  Title = "LOC_POCD_MENU_BUILDING" },
	{ ParameterId = "PocdImprovement", Key = "POCD_UI",  Cat = "I", Random = "LOC_POCD_RANDOM_IMPROVEMENT", Title = "LOC_POCD_MENU_IMPROVEMENT" },
	{ ParameterId = "PocdUnit",        Key = "POCD_UU",  Cat = "U", Random = "LOC_POCD_RANDOM_UNIT",      Title = "LOC_POCD_MENU_UNIT" },
};

local POCD_ITEM_CATS = { "D", "B", "I", "U" };
local POCD_ITEM_PARAMS = { D = "PocdDistrict", B = "PocdBuilding", I = "PocdImprovement", U = "PocdUnit" };
local POCD_BAN_CATS = { "L", "C", "D", "B", "I", "U" };
local POCD_PARAM_TO_CAT = { PocdCiv = "C", PocdDistrict = "D", PocdBuilding = "B", PocdImprovement = "I", PocdUnit = "U" };
POCD_BAN_CATS_ALL = POCD_BAN_CATS;
POCD_ITEM_CATS_ALL = POCD_ITEM_CATS;
POCD_ITEM_PARAMS_MAP = POCD_ITEM_PARAMS;

function PocdLog(msg)
	print("[POCD] " .. tostring(msg));
end

local function PocdQuery(sql, ...)
	local ok, rows = pcall(DB.ConfigurationQuery, sql, ...);
	if ok and type(rows) == "table" then return rows; end
	return {};
end

local function PocdQueryOne(sql, ...)
	local rows = PocdQuery(sql, ...);
	return rows[1];
end

function PocdQueryConfig(sql, ...) return PocdQuery(sql, ...); end
function PocdQueryConfigOne(sql, ...) return PocdQueryOne(sql, ...); end

local function PocdGetPlayerValue(playerConfig, key)
	if playerConfig == nil then return nil; end
	local ok, v = pcall(function() return playerConfig:GetValue(key); end);
	if ok then return v; end
	return nil;
end
function PocdReadPlayerValue(playerConfig, key) return PocdGetPlayerValue(playerConfig, key); end

function PocdDraftActive()
	local ok, active = pcall(function()
		if GameConfiguration.GetRuleSet() ~= "RULESET_EXPANSION_2" then return false; end
		if GameConfiguration.IsPlayByCloud() then return false; end
		return true;
	end);
	return ok and active == true;
end

function PocdIsRandomValue(val)
	return val == "RANDOM" or val == "RANDOM_POOL1" or val == "RANDOM_POOL2" or val == "RANDOM_POOL3";
end

function PocdChosenCiv(playerConfig)
	if not PocdDraftActive() then return nil; end
	local civ = PocdGetPlayerValue(playerConfig, "POCD_CIV");
	if type(civ) == "string" and civ ~= "" and not PocdIsRandomValue(civ) then return civ; end
	return nil;
end

function PocdHiddenCats(playerConfig)
	local s = PocdGetPlayerValue(playerConfig, "POCD_HIDDEN");
	if type(s) ~= "string" then return ""; end
	return s;
end

function PocdIsHidden(playerId, cat)
	local s = PocdHiddenCats(PlayerConfigurations[playerId]);
	return s ~= "" and string.find(s, cat, 1, true) ~= nil;
end

function PocdVisibleCiv(playerConfig)
	if string.find(PocdHiddenCats(playerConfig), "C", 1, true) then return nil; end
	return PocdChosenCiv(playerConfig);
end

function PocdIsMajorSlot(cfg)
	if cfg == nil then return false; end
	local ok, r = pcall(function()
		if cfg:GetCivilizationLevelTypeID() ~= CivilizationLevelTypes.CIVILIZATION_LEVEL_FULL_CIV then return false; end
		local status = cfg:GetSlotStatus();
		return status == SlotStatus.SS_TAKEN or status == SlotStatus.SS_COMPUTER;
	end);
	return ok and r == true;
end

-------------------------------------------------------------------------------
-- Index and pool availability (only entities present in this DB can be picked/rolled)
-------------------------------------------------------------------------------
local _pocdIndex = nil;
function PocdIndexOf(cat, entity)
	if entity == nil then return nil; end
	if _pocdIndex == nil then
		_pocdIndex = {};
		for _, r in ipairs(PocdQuery("SELECT Cat, Idx, Entity FROM POCD_Index")) do
			if r.Cat and r.Idx and r.Entity then _pocdIndex[r.Cat .. "|" .. tostring(r.Entity)] = r.Idx; end
		end
	end
	return _pocdIndex[cat .. "|" .. tostring(entity)];
end

local _pocdAvail = nil;
local function PocdAvailability(cat)
	if _pocdAvail == nil then _pocdAvail = {}; end
	if _pocdAvail[cat] ~= nil then return _pocdAvail[cat]; end
	local set = {};
	local domain = "Players:Expansion2_Players";
	if cat == "L" then
		for _, r in ipairs(PocdQuery("SELECT DISTINCT LeaderType AS E FROM Players WHERE Domain = ?", domain)) do
			if r.E then set[r.E] = true; end
		end
		if next(set) == nil then
			for _, r in ipairs(PocdQuery("SELECT DISTINCT LeaderType AS E FROM Players")) do if r.E then set[r.E] = true; end end
		end
	elseif cat == "C" then
		for _, r in ipairs(PocdQuery("SELECT DISTINCT CivilizationType AS E FROM Players WHERE Domain = ?", domain)) do
			if r.E then set[r.E] = true; end
		end
		if next(set) == nil then
			for _, r in ipairs(PocdQuery("SELECT DISTINCT CivilizationType AS E FROM Players")) do if r.E then set[r.E] = true; end end
		end
	else
		for _, r in ipairs(PocdQuery("SELECT DISTINCT Type AS E FROM PlayerItems WHERE Domain = ?", domain)) do
			if r.E then set[r.E] = true; end
		end
		if next(set) == nil then
			for _, r in ipairs(PocdQuery("SELECT DISTINCT Type AS E FROM PlayerItems")) do if r.E then set[r.E] = true; end end
		end
	end
	_pocdAvail[cat] = set;
	return set;
end

function PocdIsEntityAvailable(cat, entity)
	if type(entity) ~= "string" or entity == "" then return false; end
	if PocdIndexOf(cat, entity) == nil then return false; end
	return PocdAvailability(cat)[entity] == true;
end

-------------------------------------------------------------------------------
-- Mechanics (items never in the menus/rolls: Bolivar's Comandante, Austria's Great Diplomat)
-------------------------------------------------------------------------------
local _pocdMechanics = nil;
function PocdIsMechanicItem(item)
	if item == nil then return false; end
	if _pocdMechanics == nil then
		_pocdMechanics = {};
		for _, r in ipairs(PocdQuery("SELECT ItemType FROM POCD_LeaderMechanics")) do
			if r.ItemType then _pocdMechanics[r.ItemType] = true; end
		end
	end
	return _pocdMechanics[item] == true;
end

-------------------------------------------------------------------------------
-- Bans: stored as 6 hidden Array parameters in GameConfiguration
-------------------------------------------------------------------------------
local _pocdBanCacheSeq = nil;
local _pocdBanCache = {};
function PocdBanKey(cat) return "POCD_BAN_" .. tostring(cat); end

local function PocdRawToList(raw)
	local out = {};
	if type(raw) == "table" then
		for _, v in ipairs(raw) do
			if type(v) == "string" and v ~= "" then
				table.insert(out, v);
			elseif type(v) == "table" and type(v.Value) == "string" and v.Value ~= "" then
				table.insert(out, v.Value);
			end
		end
	elseif type(raw) == "string" and raw ~= "" then
		if string.find(raw, "[,;]") then
			for v in string.gmatch(raw, "[^,;]+") do
				if v ~= "" then table.insert(out, v); end
			end
		else
			table.insert(out, raw);
		end
	end
	return out;
end

function PocdGetBannedList(cat)
	local raw = nil;
	pcall(function() raw = GameConfiguration.GetValue(PocdBanKey(cat)); end);
	return PocdRawToList(raw);
end

local _pocdBanStamp = nil;
function PocdIsBanned(cat, entity)
	if entity == nil or PocdIsRandomValue(entity) then return false; end
	-- cheap: arrays are small (typically 0-40 entries)
	local raw = nil;
	pcall(function() raw = GameConfiguration.GetValue(PocdBanKey(cat)); end);
	local list = PocdRawToList(raw);
	for _, v in ipairs(list) do if v == entity then return true; end end
	return false;
end

function PocdSetBannedList(cat, entityList)
	local clean = {};
	local seen = {};
	for _, v in ipairs(entityList or {}) do
		if type(v) == "string" and v ~= "" and not PocdIsRandomValue(v) and not seen[v] then
			table.insert(clean, v);
			seen[v] = true;
		end
	end
	table.sort(clean);
	local ok, err = pcall(function() GameConfiguration.SetValue(PocdBanKey(cat), clean); end);
	if not ok then PocdLog("write bans " .. tostring(cat) .. " failed: " .. tostring(err)); end
	return ok, #clean;
end

function PocdBroadcastConfig()
	pcall(function() if Network.IsInSession() then Network.BroadcastGameConfig(); end end);
end

function PocdTotalBannedCount()
	local n = 0;
	for _, cat in ipairs(POCD_BAN_CATS) do n = n + #PocdGetBannedList(cat); end
	return n;
end

function PocdIsHostOrSolo()
	local ok, solo = pcall(function() return not Network.IsInSession() or GameConfiguration.IsHotseat(); end);
	if ok and solo then return true; end
	local ok2, host = pcall(Network.IsGameHost);
	return ok2 and host == true;
end

-------------------------------------------------------------------------------
-- Filter values hook for PlayerLeader and the 5 draft menus
-------------------------------------------------------------------------------
function PocdPlayer_FilterValues(o, parameter, values)
	local base = SetupParameters.Parameter_FilterValues(o, parameter, values);
	if type(base) ~= "table" or not PocdDraftActive() then return base; end

	local cat = (parameter and parameter.ParameterId == "PlayerLeader") and "L" or POCD_PARAM_TO_CAT[parameter and parameter.ParameterId];
	if cat == nil then return base; end

	if cat ~= "L" then
		local out = {};
		for _, v in ipairs(base) do
			if v.Value == "RANDOM" or (not PocdIsBanned(cat, v.Value) and PocdIsEntityAvailable(cat, v.Value) and not PocdIsMechanicItem(v.Value)) then
				table.insert(out, v);
			end
		end
		return out;
	end

	-- leader menu: leaders are unique (mark taken ones, clear duplicate-civ/leader marks from civ uniqueness),
	-- exclude banned leaders and leaders without a POCD_Index number
	local used = {};
	pcall(function()
		for _, pid in ipairs(GameConfiguration.GetParticipatingPlayerIDs()) do
			if pid ~= o.PlayerId then
				local cfg = PlayerConfigurations[pid];
				local l = cfg and cfg:GetLeaderTypeName();
				if type(l) == "string" then used[l] = true; end
			end
		end
	end);
	local out = {};
	for _, v in ipairs(base) do
		local val = v.Value;
		local nv = v;
		if PocdIsRandomValue(val) then
			table.insert(out, v);
		elseif type(val) == "string" and not PocdIsBanned("L", val) and PocdIndexOf("L", val) ~= nil and PocdAvailability("L")[val] then
			if v.Invalid and (v.InvalidReason == "LOC_SETUP_ERROR_NO_DUPLICATE_CIVILIZATIONS"
					or v.InvalidReason == "LOC_SETUP_ERROR_NO_DUPLICATE_LEADERS") then
				nv = {};
				for k, x in pairs(v) do nv[k] = x; end
				nv.Invalid = nil;
				nv.InvalidReason = nil;
			end
			if not nv.Invalid and used[val] then
				local c = {};
				for k, x in pairs(nv) do c[k] = x; end
				c.Invalid = true;
				c.InvalidReason = "LOC_SETUP_ERROR_NO_DUPLICATE_LEADERS";
				nv = c;
			end
			table.insert(out, nv);
		end
	end
	return out;
end

-------------------------------------------------------------------------------
-- Civilization config write when PocdCiv changes (same role as in 0.1.x)
-------------------------------------------------------------------------------
function PocdWriteCivConfig(o)
	local playerConfig = PlayerConfigurations[o.PlayerId];
	if playerConfig == nil then return; end
	local civ = PocdChosenCiv(playerConfig);
	if civ == nil then
		local leader = playerConfig:GetLeaderTypeName();
		if type(leader) == "string" and leader ~= "" then
			local domain = PocdGetPlayerValue(playerConfig, "LEADER_VALUE_DOMAIN") or PocdGetPlayerValue(playerConfig, "LEADER_DOMAIN");
			local r = (domain and PocdQueryOne("SELECT CivilizationType FROM Players WHERE Domain = ? AND LeaderType = ? LIMIT 1", domain, leader))
				or PocdQueryOne("SELECT CivilizationType FROM Players WHERE LeaderType = ? ORDER BY CASE Domain WHEN 'Players:Expansion2_Players' THEN 0 ELSE 1 END LIMIT 1", leader);
			civ = r and r.CivilizationType;
		end
	end
	if civ == nil then return; end
	pcall(function()
		o:Config_Write("Player", "CIVILIZATION_TYPE_NAME", civ);
		o:Config_Write("Player", "CIVILIZATION_TYPE_ID", DB.MakeHash(civ));
	end);
end

-------------------------------------------------------------------------------
-- Tooltip/value info helpers (used by the external layer)
-------------------------------------------------------------------------------
function PocdLeaderCivFor(leader_type)
	if leader_type == nil then return nil, nil; end
	local civ, holder = nil, nil;
	pcall(function()
		for _, pid in ipairs(GameConfiguration.GetParticipatingPlayerIDs()) do
			local cfg = PlayerConfigurations[pid];
			if holder == nil and cfg ~= nil and cfg:GetLeaderTypeName() == leader_type then
				holder = cfg;
				civ = PocdChosenCiv(cfg);
			end
		end
	end);
	return civ, holder;
end

local _pocdInfoCache = {};
local function PocdItemTip(cat, itemType, name, icon)
	local key = cat .. "|" .. tostring(itemType);
	if _pocdInfoCache[key] then return _pocdInfoCache[key]; end
	local tip = {
		CivilizationName = "POCD_ITEM",
		Uniques = { { Name = name, Description = nil, Icon = icon, SortIndex = 0 } },
	};
	pcall(function()
		for _, row in ipairs(PocdQuery("SELECT Description FROM PlayerItems WHERE Type = ? AND Domain = 'Players:Expansion2_Players' LIMIT 1", itemType)) do
			if row.Description then tip.Uniques[1].Description = row.Description; end
		end
		if tip.Uniques[1].Description == nil then
			local r = PocdQueryOne("SELECT Description FROM PlayerItems WHERE Type = ? LIMIT 1", itemType);
			if r then tip.Uniques[1].Description = r.Description; end
		end
	end);
	_pocdInfoCache[key] = tip;
	return tip;
end

-- caption, icon and flyout data of a chosen value (v = { Value, Name?, Icon?, RawName?, RawDescription? } or value string)
function PocdValueInfo(cat, v)
	if v == nil then return { Random = true, Icon = "ICON_CIVILIZATION_UNKNOWN", Caption = "" }; end
	local val = (type(v) == "table") and v.Value or v;
	local info = { Caption = (type(v) == "table" and v.Name) or tostring(val), Icon = (type(v) == "table" and v.Icon) or "ICON_CIVILIZATION_UNKNOWN" };
	if PocdIsRandomValue(val) or val == nil then
		info.Random = true;
		info.Icon = "ICON_CIVILIZATION_UNKNOWN";
		return info;
	end
	if cat == "C" then
		local ck = "C|TIP|" .. tostring(val);
		local cachedC = _pocdInfoCache[ck];
		if cachedC ~= nil then
			info.Tip = cachedC.Tip;
			info.Icon = cachedC.Icon or info.Icon;
			info.Caption = cachedC.Caption or info.Caption;
			return info;
		end
		local r = PocdQueryOne("SELECT CivilizationName, CivilizationIcon, CivilizationAbilityName, CivilizationAbilityDescription, CivilizationAbilityIcon FROM Players WHERE CivilizationType = ? ORDER BY CASE Domain WHEN 'Players:Expansion2_Players' THEN 0 ELSE 1 END LIMIT 1", val);
		if r then
			info.Icon = r.CivilizationIcon or info.Icon;
			info.Tip = {
				CivilizationName = r.CivilizationName,
				CivilizationIcon = r.CivilizationIcon,
				CivilizationAbility = { Name = r.CivilizationAbilityName, Description = r.CivilizationAbilityDescription, Icon = r.CivilizationAbilityIcon },
				Uniques = {},
			};
			info.Caption = r.CivilizationName or info.Caption;
			_pocdInfoCache[ck] = { Tip = info.Tip, Icon = info.Icon, Caption = info.Caption };
		end
	else
		info.Tip = PocdItemTip(cat, val, (type(v) == "table" and (v.RawName or v.Name)) or nil, info.Icon);
	end
	return info;
end

-- display info for the currently chosen value of a menu on a slot (reads PlayerConfigurations live)
function PocdCurrentMenuDisplay(playerId, menu)
	local cfg = PlayerConfigurations[playerId];
	local val = PocdGetPlayerValue(cfg, menu.Key);
	if PocdIsHidden(playerId, menu.Cat) then val = "RANDOM"; end
	if val == nil or val == "" or PocdIsRandomValue(val) then
		return { Random = true, Icon = "ICON_CIVILIZATION_UNKNOWN", Value = val or "RANDOM" };
	end
	local v = { Value = val };
	if menu.Cat == "C" then
		local r = PocdQueryOne("SELECT CivilizationName AS Name, CivilizationIcon AS Icon FROM Players WHERE CivilizationType = ? ORDER BY CASE Domain WHEN 'Players:Expansion2_Players' THEN 0 ELSE 1 END LIMIT 1", val);
		if r then v.Name, v.Icon = r.Name, r.Icon; end
	else
		local r = PocdQueryOne("SELECT Name, RawName, Icon, Description FROM PlayerItems WHERE Type = ? AND Domain = 'Players:Expansion2_Players' LIMIT 1", val)
			or PocdQueryOne("SELECT Name, Icon, Description FROM PlayerItems WHERE Type = ? LIMIT 1", val);
		if r then v.Name, v.Icon, v.RawDescription = r.Name, r.Icon, r.Description; v.RawName = r.RawName; end
	end
	local info = PocdValueInfo(menu.Cat, v);
	info.Value = val;
	return info;
end

-- Cached menu display per entity value (avoids repeated DB queries on lobby redraws)
local _pocdDispCache = {};
local _pocdMenuPool = nil;
local _pocdLeaderPool = nil;
local PocdBaseCurrentMenuDisplay = PocdCurrentMenuDisplay;
function PocdCurrentMenuDisplay(playerId, menu)
	local cfg = PlayerConfigurations[playerId];
	local val = PocdGetPlayerValue(cfg, menu.Key);
	if PocdIsHidden(playerId, menu.Cat) then val = "RANDOM"; end
	if val == nil or val == "" or PocdIsRandomValue(val) then
		return { Random = true, Icon = "ICON_CIVILIZATION_UNKNOWN", Value = val or "RANDOM" };
	end
	local ck = menu.Cat .. "|" .. tostring(val);
	local cached = _pocdDispCache[ck];
	if cached ~= nil then
		return { Random = cached.Random, Icon = cached.Icon, Caption = cached.Caption, Tip = cached.Tip, Value = val };
	end
	local info = PocdBaseCurrentMenuDisplay(playerId, menu);
	_pocdDispCache[ck] = info;
	return info;
end

-- Invalidate config-DB pool/menu caches (lobby domain rebuild, map/ruleset change, ban window open)
function PocdInvalidatePoolCache()
	_pocdAvail = nil;
	_pocdIndex = nil;
	_pocdMechanics = nil;
	_pocdInfoCache = {};
	_pocdDispCache = {};
	_pocdMenuPool = nil;
	_pocdLeaderPool = nil;
end

-- Menu picker choices straight from config DB (independent of child-context parameters)
function PocdMenuChoicesFromDb(cat)
	if _pocdMenuPool == nil then _pocdMenuPool = {}; end
	local pool = _pocdMenuPool[cat];
	if pool == nil then
		pool = {};
		local rows = {};
		if cat == "C" then
			rows = PocdQuery("SELECT CivilizationType AS Value, CivilizationName AS Name, CivilizationIcon AS Icon FROM Players WHERE Domain = 'Players:Expansion2_Players' AND CivilizationType IS NOT NULL GROUP BY CivilizationType");
			if #rows == 0 then
				rows = PocdQuery("SELECT CivilizationType AS Value, CivilizationName AS Name, CivilizationIcon AS Icon FROM Players WHERE CivilizationType IS NOT NULL GROUP BY CivilizationType");
			end
		else
			rows = PocdQuery("SELECT Type AS Value, Name, Icon FROM PlayerItems WHERE Domain = 'Players:Expansion2_Players' AND Type IS NOT NULL GROUP BY Type");
			if #rows == 0 then
				rows = PocdQuery("SELECT Type AS Value, Name, Icon FROM PlayerItems WHERE Type IS NOT NULL GROUP BY Type");
			end
		end
		for _, r in ipairs(rows) do
			local val = r.Value;
			if val and val ~= "" and PocdIsEntityAvailable(cat, val) and not PocdIsMechanicItem(val) then
				table.insert(pool, { Value = val, Name = r.Name, Icon = r.Icon or "ICON_CIVILIZATION_UNKNOWN", Caption = r.Name });
			end
		end
		if #pool > 0 then _pocdMenuPool[cat] = pool; end
		PocdLog("menu pool " .. tostring(cat) .. " size=" .. tostring(#pool));
	end
	local banSet = {};
	for _, b in ipairs(PocdGetBannedList(cat)) do banSet[b] = true; end
	local out = { { Value = "RANDOM", IsRandom = true } };
	for _, item in ipairs(pool) do
		if not banSet[item.Value] then table.insert(out, item); end
	end
	return out;
end

function PocdLeaderChoicesDb()
	if _pocdLeaderPool == nil then
		local pool = {};
		local rows = PocdQuery("SELECT LeaderType AS Value, LeaderName AS Name, LeaderIcon AS Icon FROM Players WHERE Domain = 'Players:Expansion2_Players' AND LeaderType IS NOT NULL GROUP BY LeaderType");
		if #rows == 0 then
			rows = PocdQuery("SELECT LeaderType AS Value, LeaderName AS Name, LeaderIcon AS Icon FROM Players WHERE LeaderType IS NOT NULL GROUP BY LeaderType");
		end
		for _, r in ipairs(rows) do
			local val = r.Value;
			if val and val ~= "" and not PocdIsRandomValue(val) and val ~= "LEADER_SPECTATOR" and PocdIsEntityAvailable("L", val) then
				table.insert(pool, { Value = val, Name = r.Name, RawName = r.Name, Icon = r.Icon, Domain = "Players:Expansion2_Players" });
			end
		end
		_pocdLeaderPool = pool;
		PocdLog("leader pool size=" .. tostring(#pool));
	end
	local banSet = {};
	for _, b in ipairs(PocdGetBannedList("L")) do banSet[b] = true; end
	local out = {};
	for _, item in ipairs(_pocdLeaderPool) do
		if not banSet[item.Value] then table.insert(out, item); end
	end
	return out;
end

-- Apply a menu choice inside the parent lobby context (where player parameters belong)
function PocdApplyMenuPick(playerId, cat, value)
	if not PocdDraftActive() or value == nil then return false; end
	local menu = nil;
	for _, m in ipairs(POCD_MENUS) do if m.Cat == cat then menu = m; break; end end
	local cfg = playerId ~= nil and PlayerConfigurations[playerId] or nil;
	if menu == nil or cfg == nil then return false; end
	if not PocdIsRandomValue(value) then
		if not PocdIsEntityAvailable(cat, value) or PocdIsBanned(cat, value) or PocdIsMechanicItem(value) then
			PocdLog("rejected menu pick " .. tostring(cat) .. "=" .. tostring(value) .. " on slot " .. tostring(playerId));
			return false;
		end
	end
	local wrote = false;
	local parameters = nil;
	pcall(function() parameters = GetPlayerParameters(playerId); end);
	if parameters == nil then pcall(function() parameters = CreatePlayerParameters(playerId, true); end); end
	if parameters ~= nil and parameters.Parameters ~= nil then
		local p = parameters.Parameters[menu.ParameterId];
		if p ~= nil then
			local target = nil;
			if type(p.Values) == "table" then
				for _, v in ipairs(p.Values) do if v.Value == value then target = v; break; end end
			end
			if target == nil then
				for _, c in ipairs(PocdMenuChoicesFromDb(cat)) do
					if c.Value == value then target = { Value = c.Value, Name = c.Name, Icon = c.Icon, RawName = c.Caption }; break; end
				end
			end
			if target ~= nil then
				local okW, resW = pcall(function() p.Value = target; return parameters:Config_WriteParameterValues(p); end);
				wrote = (okW and resW == true);
				if not okW then PocdLog("menu pick write error " .. tostring(menu.ParameterId) .. ": " .. tostring(resW)); end
			end
		end
	end
	if not wrote then
		local okS = pcall(function() cfg:SetValue(menu.Key, value); end);
		wrote = okS;
		if cat == "C" then
			pcall(function() PocdWriteCivConfig(parameters or { PlayerId = playerId }); end);
		end
	end
	pcall(PocdMarkUI);
	pcall(function() if Network.IsInSession() then Network.BroadcastPlayerInfo(playerId); end end);
	return wrote;
end

-------------------------------------------------------------------------------
-- Random resolution on Ready (secret via POCD_HIDDEN), revert on Unready, host rolls
-------------------------------------------------------------------------------
local POCD_RANDOMIZABLE = {
	{ ParameterId = "PlayerLeader",    Cat = "L" },
	{ ParameterId = "PocdCiv",         Cat = "C" },
	{ ParameterId = "PocdDistrict",    Cat = "D" },
	{ ParameterId = "PocdBuilding",    Cat = "B" },
	{ ParameterId = "PocdImprovement", Cat = "I" },
	{ ParameterId = "PocdUnit",        Cat = "U" },
};
POCD_RANDOMIZABLE_ALL = POCD_RANDOMIZABLE;

local _pocdSeeded = false;
function PocdRandomInt(n)
	if n <= 1 then return 1; end
	if not _pocdSeeded then
		_pocdSeeded = true;
		local seed = 0;
		pcall(function() seed = seed + (GameConfiguration.GetValue("GAME_SYNC_RANDOM_SEED") or 0); end);
		pcall(function() seed = seed + os.time(); end);
		pcall(function() seed = seed + math.floor((Automation and Automation.GetTime and Automation.GetTime() or 0) * 1000); end);
		pcall(function() seed = seed + (Network.GetLocalPlayerID() or 0) * 7919; end);
		pcall(function() math.randomseed(seed % 2147483647); end);
		math.random(); math.random();
	end
	return math.random(1, n);
end

local function PocdLeaderShare()
	local humans = {};
	for _, id in ipairs(GameConfiguration.GetParticipatingPlayerIDs()) do
		local cfg = PlayerConfigurations[id];
		if cfg ~= nil and cfg:GetSlotStatus() == SlotStatus.SS_TAKEN then table.insert(humans, id); end
	end
	table.sort(humans);
	local count = #humans;
	if count <= 1 or GameConfiguration.IsHotseat() then return function() return true; end; end
	local localId = Network.GetLocalPlayerID();
	local rank = 0;
	for i, id in ipairs(humans) do if id == localId then rank = i - 1; end end
	local shift = 0;
	pcall(function() shift = math.abs(math.floor(GameConfiguration.GetValue("GAME_SYNC_RANDOM_SEED") or 0)); end);
	return function(idx)
		if idx == nil then return false; end
		return ((idx + shift) % count) == rank;
	end
end

g_PocdBatchWrite = false;
local function PocdWriteValue(parameters, p, v)
	p.Value = v;
	return parameters:Config_WriteParameterValues(p);
end

local function PocdCurrentParamValue(parameters, parameterId)
	local p = parameters.Parameters[parameterId];
	if p ~= nil and type(p.Value) == "table" then return p.Value.Value; end
	return nil;
end

local function PocdFindParamValue(p, value)
	if p == nil or type(p.Values) ~= "table" or value == nil then return nil; end
	for _, v in ipairs(p.Values) do
		if v.Value == value then return v; end
	end
	return nil;
end

local function PocdChoiceAllowed(cat, val)
	if val == nil or PocdIsRandomValue(val) then return false; end
	if cat == "L" then
		return val ~= "LEADER_SPECTATOR" and PocdIsEntityAvailable("L", val) and not PocdIsBanned("L", val);
	end
	return not PocdIsMechanicItem(val) and PocdIsEntityAvailable(cat, val) and not PocdIsBanned(cat, val);
end

-- own slots this computer may resolve: own one; host / solo / hotseat also AI (and other hotseat humans)
function PocdOwnSlotIds(localPlayerId)
	local targets = {};
	local isHost = (not Network.IsInSession()) or Network.IsGameHost();
	if localPlayerId ~= nil then table.insert(targets, localPlayerId); end
	if isHost or GameConfiguration.IsHotseat() then
		for _, id in ipairs(GameConfiguration.GetParticipatingPlayerIDs()) do
			local cfg = PlayerConfigurations[id];
			if id ~= localPlayerId and PocdIsMajorSlot(cfg) then
				local status = cfg:GetSlotStatus();
				if status == SlotStatus.SS_COMPUTER or (GameConfiguration.IsHotseat() and status == SlotStatus.SS_TAKEN) then
					table.insert(targets, id);
				end
			end
		end
	end
	return targets;
end

local function PocdBatchIds(label, ids, f)
	local changed = {};
	g_PocdBatchWrite = true;
	for _, id in ipairs(ids) do
		local ok, res = pcall(f, id);
		if not ok then
			PocdLog(label .. " for player " .. tostring(id) .. " failed: " .. tostring(res));
		elseif res then
			table.insert(changed, id);
		end
	end
	g_PocdBatchWrite = false;
	for _, id in ipairs(changed) do
		pcall(function() Network.BroadcastPlayerInfo(id); end);
	end
	if #changed > 0 and label ~= "random" and label ~= "revert" then
		pcall(function() if type(GameSetup_ConfigurationChanged) == "function" then GameSetup_ConfigurationChanged(); end end);
	end
	return #changed;
end

local function PocdIsLeaderRandomCfg(cfg)
	local ok, name = pcall(function() return cfg:GetLeaderTypeName(); end);
	if not ok or name == nil or name == "" or PocdIsRandomValue(name) then return true; end
	local ok2, lid = pcall(function() return cfg:GetLeaderTypeID(); end);
	if ok2 and lid == -1 then return true; end
	return false;
end

local function PocdResolveRandomsFor(playerId, takenLeaders, inShare)
	local cfg = PlayerConfigurations[playerId];
	if cfg == nil then return false; end
	-- Determine random categories from live config values (no parameters:Refresh(), no parameter object creation)
	local todo, letters = {}, "";
	if PocdIsLeaderRandomCfg(cfg) then table.insert(todo, "L"); letters = letters .. "L"; end
	for _, menu in ipairs(POCD_MENUS) do
		local v = PocdGetPlayerValue(cfg, menu.Key);
		if v == nil or v == "" or PocdIsRandomValue(v) then
			table.insert(todo, menu.Cat);
			letters = letters .. menu.Cat;
		end
	end
	if #todo == 0 then return false; end

	local prevBatch = g_PocdBatchWrite;
	g_PocdBatchWrite = true;
	cfg:SetValue("POCD_HIDDEN", PocdHiddenCats(cfg) .. letters);
	for _, cat in ipairs(todo) do
		if cat == "L" then
			local choices, shared = {}, {};
			for _, v in ipairs(PocdLeaderChoicesDb()) do
				if not takenLeaders[v.Value] then
					table.insert(choices, v);
					if inShare(PocdIndexOf("L", v.Value)) then table.insert(shared, v); end
				end
			end
			if #shared > 0 then choices = shared; end
			if #choices > 0 then
				local v = choices[PocdRandomInt(#choices)];
				takenLeaders[v.Value] = true;
				pcall(function() cfg:SetLeaderTypeName(v.Value); end);
				pcall(function() if cfg.SetLeaderName then cfg:SetLeaderName(v.RawName or v.Name or v.Value); end end);
				pcall(function() if cfg.SetLeaderRandomPoolID then cfg:SetLeaderRandomPoolID(LeaderRandomPoolTypes.LEADER_RANDOM_POOL_DEFAULT); end end);
				pcall(function() cfg:SetValue("LEADER_DOMAIN", "Players:Expansion2_Players"); end);
				PocdLog("player " .. tostring(playerId) .. ": random leader rolled (secret)");
			else
				PocdLog("player " .. tostring(playerId) .. ": random leader has no free value");
			end
		else
			local key = nil;
			for _, menu in ipairs(POCD_MENUS) do if menu.Cat == cat then key = menu.Key; break; end end
			local pool = PocdMenuChoicesFromDb(cat);
			local choices = {};
			for _, item in ipairs(pool) do
				if not item.IsRandom and item.Value ~= "RANDOM" and PocdChoiceAllowed(cat, item.Value) then table.insert(choices, item); end
			end
			if #choices > 0 and key ~= nil then
				local v = choices[PocdRandomInt(#choices)];
				cfg:SetValue(key, v.Value);
				if cat == "C" then
					pcall(function() cfg:SetValue("CIVILIZATION_TYPE_NAME", v.Value); end);
					pcall(function() if DB and DB.MakeHash then cfg:SetValue("CIVILIZATION_TYPE_ID", DB.MakeHash(v.Value)); end end);
				end
				PocdLog("player " .. tostring(playerId) .. ": random " .. tostring(key) .. " rolled (secret)");
			else
				PocdLog("player " .. tostring(playerId) .. ": random " .. tostring(cat) .. " has no free value");
			end
		end
	end
	g_PocdBatchWrite = prevBatch;
	return true;
end

local function PocdRevertRandomsFor(playerId)
	local cfg = PlayerConfigurations[playerId];
	if cfg == nil then return false; end
	local letters = PocdHiddenCats(cfg);
	if letters == "" then return false; end
	local prevBatch = g_PocdBatchWrite;
	g_PocdBatchWrite = true;
	cfg:SetValue("POCD_HIDDEN", "");
	for _, r in ipairs(POCD_RANDOMIZABLE) do
		if string.find(letters, r.Cat, 1, true) then
			if r.Cat == "L" then
				pcall(function() cfg:SetLeaderName(nil); end);
				pcall(function() cfg:SetLeaderTypeName(nil); end);
				pcall(function() if cfg.SetLeaderRandomPoolID then cfg:SetLeaderRandomPoolID(LeaderRandomPoolTypes.LEADER_RANDOM_POOL_DEFAULT); end end);
			else
				local menu = nil;
				for _, m in ipairs(POCD_MENUS) do if m.Cat == r.Cat then menu = m; break; end end
				if menu ~= nil then
					pcall(function() cfg:SetValue(menu.Key, "RANDOM"); end);
					if r.Cat == "C" then
						local civ = nil;
						local okC, c = pcall(function() return cfg:GetCivilizationTypeName(); end);
						if okC and type(c) == "string" then civ = c end;
						pcall(function() PocdWriteCivConfig({ PlayerId = playerId, Config_Write = function(_, grp, cidKey, val) cfg:SetValue(cidKey, val); return true; end }); end);
					end
				end
			end
		end
	end
	g_PocdBatchWrite = prevBatch;
	PocdLog("player " .. tostring(playerId) .. ": secret random picks returned to random");
	return true;
end

local function PocdReadyRollIds(localPlayerId)
	if Network.IsInSession() and not GameConfiguration.IsHotseat() then
		return { localPlayerId };
	end
	return PocdOwnSlotIds(localPlayerId);
end

function PocdResolveRandoms(localPlayerId)
	if not PocdDraftActive() then return 0; end
	local taken = {};
	for _, id in ipairs(GameConfiguration.GetParticipatingPlayerIDs()) do
		local cfg = PlayerConfigurations[id];
		local l = cfg and cfg:GetLeaderTypeName();
		if type(l) == "string" then taken[l] = true; end
	end
	local inShare = PocdLeaderShare();
	return PocdBatchIds("random", PocdReadyRollIds(localPlayerId), function(id) return PocdResolveRandomsFor(id, taken, inShare); end);
end

function PocdRevertRandoms(localPlayerId)
	if not PocdDraftActive() then return 0; end
	return PocdBatchIds("revert", PocdReadyRollIds(localPlayerId), PocdRevertRandomsFor);
end

-- host: AI slots with Random leader/items get them resolved via parameters (visible as Random to all until launch because POCD_HIDDEN is set)
function PocdHostFinishRandoms(reason)
	if not PocdDraftActive() then return 0; end
	if Network.IsInSession() and not Network.IsGameHost() then return 0; end
	local localPlayerId = Network.GetLocalPlayerID();
	local ids = {};
	for _, id in ipairs(PocdOwnSlotIds(localPlayerId)) do
		local cfg = PlayerConfigurations[id];
		if id ~= localPlayerId and cfg ~= nil and PocdIsMajorSlot(cfg) then
			local st = cfg:GetSlotStatus();
			if st == SlotStatus.SS_COMPUTER and PocdHiddenCats(cfg) == "" then
				if PocdIsLeaderRandomCfg(cfg) then
					table.insert(ids, id);
				else
					for _, menu in ipairs(POCD_MENUS) do
						local v = PocdGetPlayerValue(cfg, menu.Key);
						if v == nil or v == "" or PocdIsRandomValue(v) then table.insert(ids, id); break; end
					end
				end
			end
		end
	end
	if #ids == 0 then return 0; end
	local taken = {};
	for _, id in ipairs(GameConfiguration.GetParticipatingPlayerIDs()) do
		local cfg = PlayerConfigurations[id];
		local l = cfg and cfg:GetLeaderTypeName();
		if type(l) == "string" then taken[l] = true; end
	end
	local inShare = PocdLeaderShare();
	return PocdBatchIds("random", ids, function(id) return PocdResolveRandomsFor(id, taken, inShare); end);
end

-- host secret rolls kept only on host and only put into the bits (players without draft menus or
-- menus still "Random" at start)
g_PocdHostRolls = g_PocdHostRolls or {};
local function PocdItemChoices(playerId, cat)
	local out = {};
	local avail = PocdAvailability(cat);
	local banSet = {};
	for _, b in ipairs(PocdGetBannedList(cat)) do banSet[b] = true; end
	for entity, _ in pairs(avail) do
		if not banSet[entity] and not PocdIsMechanicItem(entity) and PocdIndexOf(cat, entity) ~= nil then table.insert(out, entity); end
	end
	table.sort(out);
	return out;
end

function PocdHostRollRemaining(reason)
	if not PocdDraftActive() then return 0; end
	if Network.IsInSession() and not Network.IsGameHost() then return 0; end
	local keys = {};
	for _, menu in ipairs(POCD_MENUS) do keys[menu.Cat] = menu.Key; end
	local count = 0;
	for _, id in ipairs(GameConfiguration.GetParticipatingPlayerIDs()) do
		local cfg = PlayerConfigurations[id];
		if PocdIsMajorSlot(cfg) then
			local rolls = g_PocdHostRolls[id] or {};
			local done = "";
			for _, cat in ipairs(POCD_ITEM_CATS) do
				local v = PocdGetPlayerValue(cfg, keys[cat]);
				local cur = rolls[cat];
				if v == nil or PocdIsRandomValue(v) or PocdIsBanned(cat, v) or PocdIsMechanicItem(v) then
					if cur == nil or PocdIsBanned(cat, cur.Item) then
						local choices = PocdItemChoices(id, cat);
						if #choices > 0 then cur = { Item = choices[PocdRandomInt(#choices)] }; else cur = nil; end
					end
					rolls[cat] = cur;
					if cur ~= nil then done = done .. cat; end
				else
					rolls[cat] = nil;
				end
			end
			g_PocdHostRolls[id] = rolls;
			if done ~= "" then
				count = count + 1;
				PocdLog("host rolled player " .. tostring(id) .. " menus still random: " .. done .. " (" .. tostring(reason) .. ")");
			end
		end
	end
	return count;
end

-- clears picks that are now banned on slots this computer owns (called after bans apply and pre-launch)
function PocdEnforceBansOnOwnedSlots()
	if not PocdDraftActive() then return 0; end
	if _pocdEnforcingBans then return 0; end
	_pocdEnforcingBans = true;
	local localId = Network.GetLocalPlayerID();
	local slotIds = PocdOwnSlotIds(localId);
	-- Cheap pre-check on raw config values: skip parameters/Refresh entirely when nothing is banned
	local dirtyIds = {};
	for _, playerId in ipairs(slotIds) do
		local cfg = PlayerConfigurations[playerId];
		if cfg ~= nil then
			local need = false;
			for _, menu in ipairs(POCD_MENUS) do
				local v = PocdGetPlayerValue(cfg, menu.Key);
				if type(v) == "string" and not PocdIsRandomValue(v) and PocdIsBanned(menu.Cat, v) then need = true; break; end
			end
			if not need then
				local okL, curLeader = pcall(function() return cfg:GetLeaderTypeName(); end);
				if okL and type(curLeader) == "string" and PocdIsBanned("L", curLeader) then need = true; end
			end
			if need then table.insert(dirtyIds, playerId); end
		end
	end
	if #dirtyIds == 0 then
		_pocdEnforcingBans = false;
		return 0;
	end
	local n = PocdBatchIds("ban cleanup", dirtyIds, function(playerId)
		local cfg = PlayerConfigurations[playerId];
		if cfg == nil then return false; end
		local changed = false;
		for _, menu in ipairs(POCD_MENUS) do
			local v = PocdGetPlayerValue(cfg, menu.Key);
			if v and not PocdIsRandomValue(v) and PocdIsBanned(menu.Cat, v) then
				cfg:SetValue(menu.Key, "RANDOM");
				changed = true;
			end
		end
		local okL, curLeader = pcall(function() return cfg:GetLeaderTypeName(); end);
		if okL and type(curLeader) == "string" and PocdIsBanned("L", curLeader) then
			pcall(function() cfg:SetLeaderName(nil); end);
			pcall(function() cfg:SetLeaderTypeName(nil); end);
			pcall(function() if cfg.SetLeaderRandomPoolID then cfg:SetLeaderRandomPoolID(LeaderRandomPoolTypes.LEADER_RANDOM_POOL_DEFAULT); end end);
			changed = true;
		end
		return changed;
	end);
	_pocdEnforcingBans = false;
	return n;
end

-------------------------------------------------------------------------------
-- Slots, picks -> bits (all-or-nothing per slot: never write C/items without L)
-------------------------------------------------------------------------------
local _pocdCats = nil;
local _pocdMaxSlots = 14;
local function PocdCatsInfo()
	if _pocdCats == nil then
		_pocdCats = {};
		for _, r in ipairs(PocdQuery("SELECT Cat, Bits FROM POCD_Cats")) do
			if r.Cat and r.Bits then table.insert(_pocdCats, { Cat = r.Cat, Bits = r.Bits }); end
		end
		local s = PocdQueryOne("SELECT Value FROM POCD_Settings WHERE Name = 'MaxSlots'");
		if s and s.Value then _pocdMaxSlots = s.Value; end
	end
	return _pocdCats, _pocdMaxSlots;
end

function PocdMaxSlots()
	local _, m = PocdCatsInfo();
	return m;
end

function PocdSlotPicks(playerId)
	local picks = {};
	local cfg = PlayerConfigurations[playerId];
	if not PocdIsMajorSlot(cfg) then return picks; end
	local leader = cfg:GetLeaderTypeName();
	if type(leader) == "string" and PocdIndexOf("L", leader) ~= nil and not PocdIsBanned("L", leader) then
		picks.L = PocdIndexOf("L", leader);
	end
	picks.C = PocdIndexOf("C", PocdChosenCiv(cfg));
	if picks.C ~= nil and PocdIsBanned("C", PocdChosenCiv(cfg)) then picks.C = nil; end
	-- when civ menu still Random, the civ in the slot counts as drafted civ (only its ability)
	if picks.C == nil and picks.L ~= nil and PocdDraftActive() then
		local okC, real = pcall(function() return cfg:GetCivilizationTypeName(); end);
		if okC and type(real) == "string" and not PocdIsBanned("C", real) then picks.C = PocdIndexOf("C", real); end
	end
	local rolls = g_PocdHostRolls[playerId];
	for _, menu in ipairs(POCD_MENUS) do
		if menu.Cat ~= "C" then
			local v = PocdGetPlayerValue(cfg, menu.Key);
			if type(v) == "string" and not PocdIsRandomValue(v) and not PocdIsBanned(menu.Cat, v) and not PocdIsMechanicItem(v) then
				picks[menu.Cat] = PocdIndexOf(menu.Cat, v);
			elseif rolls ~= nil and rolls[menu.Cat] ~= nil and not PocdIsBanned(menu.Cat, rolls[menu.Cat].Item) then
				picks[menu.Cat] = PocdIndexOf(menu.Cat, rolls[menu.Cat].Item);
			end
		end
	end
	return picks;
end

function PocdHostWriteBits(reason)
	if Network.IsInSession() and not Network.IsGameHost() then return false; end
	local cats, maxSlots = PocdCatsInfo();
	local active = PocdDraftActive();
	local changed = 0;
	for slot = 0, maxSlots - 1 do
		local picks = active and PocdSlotPicks(slot) or {};
		if active and picks.L == nil then picks = {}; end	-- all-or-nothing per slot
		for _, c in ipairs(cats) do
			local n = picks[c.Cat] or 0;
			for b = 0, c.Bits - 1 do
				local key = "POCD_S" .. slot .. "_" .. c.Cat .. "_B" .. b;
				local want = (math.floor(n / (2 ^ b)) % 2 == 1) and 1 or 0;
				local ok, cur = pcall(GameConfiguration.GetValue, key);
				if not ok or cur == nil then cur = 0; end
				if cur ~= want then
					GameConfiguration.SetValue(key, want);
					changed = changed + 1;
				end
			end
		end
	end
	if changed > 0 then
		local okS, seq = pcall(GameConfiguration.GetValue, "POCD_BITS_SEQ");
		if not okS or type(seq) ~= "number" then seq = 0; end
		GameConfiguration.SetValue("POCD_BITS_SEQ", seq + 1);
		PocdBroadcastConfig();
		PocdLog("host wrote " .. changed .. " bit values (" .. tostring(reason) .. ")");
	end
	return changed > 0;
end

function PocdLogPicks(reason)
	local _, maxSlots = PocdCatsInfo();
	for slot = 0, maxSlots - 1 do
		local cfg = PlayerConfigurations[slot];
		local picks = PocdSlotPicks(slot);
		if picks.L ~= nil and cfg ~= nil then
			local parts = { "leader=" .. tostring(cfg:GetLeaderTypeName()) .. "#" .. tostring(picks.L),
				"civ=" .. tostring(cfg:GetCivilizationTypeName()) .. "/" .. tostring(PocdGetPlayerValue(cfg, "POCD_CIV")) .. "#" .. tostring(picks.C) };
			for _, menu in ipairs(POCD_MENUS) do
				if menu.Cat ~= "C" then table.insert(parts, menu.Cat .. "=" .. tostring(PocdGetPlayerValue(cfg, menu.Key)) .. "#" .. tostring(picks[menu.Cat])); end
			end
			table.insert(parts, "secret=" .. PocdHiddenCats(cfg));
			PocdLog(tostring(reason) .. " slot " .. slot .. ": " .. table.concat(parts, " "));
		end
	end
end

function PocdBeforeLaunch(reason)
	reason = reason or "launch";
	local finalCall = (reason == "Network.LaunchGame" or reason == "Network.HostGame");
	-- Never leave the local player's leader Random at bit-write time: all-or-nothing slot bits would zero out.
	pcall(function()
		local lid = Network.GetLocalPlayerID();
		if lid ~= nil then PocdResolveRandoms(lid); end
	end);
	pcall(PocdEnforceBansOnOwnedSlots);
	pcall(function() PocdHostFinishRandoms(reason); end);
	pcall(function() PocdHostRollRemaining(reason); end);
	local okB, resB = pcall(PocdHostWriteBits, reason);
	local changed = (okB and resB == true);
	if changed or finalCall then pcall(function() PocdLogPicks(reason); end); end
end

function PocdMarkUI()
	if not PocdDraftActive() then return false; end
	local id = Network.GetLocalPlayerID();
	local cfg = id ~= nil and PlayerConfigurations[id] or nil;
	if cfg == nil or not PocdIsMajorSlot(cfg) then return false; end
	if PocdGetPlayerValue(cfg, "POCD_LOBBYUI") == POCD_UI_VERSION then return false; end
	cfg:SetValue("POCD_LOBBYUI", POCD_UI_VERSION);
	pcall(function() if Network.IsInSession() then Network.BroadcastPlayerInfo(id); end end);
	return true;
end

----------------------------
-- Civ 6 Enumerated Types --
----------------------------
--
-- PLOT_TYPE
--
-- Civ 4 and 5 had separate types for Plots (water, hills, land, mountain) and Terrain (grassland, plains, tundra).  But once map generation was complete and the game
-- commenced there was no longer a need for the distinction between the two.  For Civ 6 we are going to still generate the map in these two passes.  However inside the
-- game we will store the data as a single type (Terrain).  We therefore need a new intermediate data type (PLOT_TYPE) just for map generation.  This data is stored using
-- the enumeration below
function GetGameInfoIndex(table_name, type_name) 
	local index;
	local table = GameInfo[table_name];
	if(table) then
		local t = table[type_name];
		if(t) then
			index = t.Index;
		end
	end

	return index;
end

-- These are internal to the map generator code, it is ok they are hard-coded.
g_PLOT_TYPE_NONE		= -1;
g_PLOT_TYPE_MOUNTAIN	= 0;
g_PLOT_TYPE_HILLS		= 1;
g_PLOT_TYPE_LAND		= 2;
g_PLOT_TYPE_OCEAN		= 3;

-- These come from the database.  Get the runtime index values.
g_TERRAIN_TYPE_NONE					= -1;
g_TERRAIN_TYPE_GRASS				= GetGameInfoIndex("Terrains", "TERRAIN_GRASS");
g_TERRAIN_TYPE_GRASS_HILLS			= GetGameInfoIndex("Terrains", "TERRAIN_GRASS_HILLS");
g_TERRAIN_TYPE_GRASS_MOUNTAIN		= GetGameInfoIndex("Terrains", "TERRAIN_GRASS_MOUNTAIN");
g_TERRAIN_TYPE_PLAINS				= GetGameInfoIndex("Terrains", "TERRAIN_PLAINS");
g_TERRAIN_TYPE_PLAINS_HILLS			= GetGameInfoIndex("Terrains", "TERRAIN_PLAINS_HILLS");
g_TERRAIN_TYPE_PLAINS_MOUNTAIN		= GetGameInfoIndex("Terrains", "TERRAIN_PLAINS_MOUNTAIN");
g_TERRAIN_TYPE_DESERT				= GetGameInfoIndex("Terrains", "TERRAIN_DESERT");
g_TERRAIN_TYPE_DESERT_HILLS			= GetGameInfoIndex("Terrains", "TERRAIN_DESERT_HILLS");
g_TERRAIN_TYPE_DESERT_MOUNTAIN		= GetGameInfoIndex("Terrains", "TERRAIN_DESERT_MOUNTAIN");
g_TERRAIN_TYPE_TUNDRA				= GetGameInfoIndex("Terrains", "TERRAIN_TUNDRA");
g_TERRAIN_TYPE_TUNDRA_HILLS			= GetGameInfoIndex("Terrains", "TERRAIN_TUNDRA_HILLS");
g_TERRAIN_TYPE_TUNDRA_MOUNTAIN		= GetGameInfoIndex("Terrains", "TERRAIN_TUNDRA_MOUNTAIN");
g_TERRAIN_TYPE_SNOW					= GetGameInfoIndex("Terrains", "TERRAIN_SNOW");
g_TERRAIN_TYPE_SNOW_HILLS			= GetGameInfoIndex("Terrains", "TERRAIN_SNOW_HILLS");
g_TERRAIN_TYPE_SNOW_MOUNTAIN		= GetGameInfoIndex("Terrains", "TERRAIN_SNOW_MOUNTAIN");
g_TERRAIN_TYPE_COAST				= GetGameInfoIndex("Terrains", "TERRAIN_COAST");
g_TERRAIN_TYPE_OCEAN				= GetGameInfoIndex("Terrains", "TERRAIN_OCEAN");

-- We are stil going to make an assumption about the ordering if the TerrainTypes, relative to the 'base' type.  
-- This may change, probably to a lookup table to avoid database ordering dependencies.
g_TERRAIN_BASE_TO_HILLS_DELTA		= 1;
g_TERRAIN_BASE_TO_MOUNTAIN_DELTA	= 2;

g_FEATURE_NONE						= -1;
g_FEATURE_FLOODPLAINS				= GetGameInfoIndex("Features", "FEATURE_FLOODPLAINS");
g_FEATURE_FLOODPLAINS_GRASSLAND		= GetGameInfoIndex("Features", "FEATURE_FLOODPLAINS_GRASSLAND");
g_FEATURE_FLOODPLAINS_PLAINS		= GetGameInfoIndex("Features", "FEATURE_FLOODPLAINS_PLAINS");
g_FEATURE_ICE						= GetGameInfoIndex("Features", "FEATURE_ICE");
g_FEATURE_JUNGLE					= GetGameInfoIndex("Features", "FEATURE_JUNGLE");
g_FEATURE_FOREST					= GetGameInfoIndex("Features", "FEATURE_FOREST");
g_FEATURE_OASIS						= GetGameInfoIndex("Features", "FEATURE_OASIS");
g_FEATURE_MARSH						= GetGameInfoIndex("Features", "FEATURE_MARSH");
g_FEATURE_REEF						= GetGameInfoIndex("Features", "FEATURE_REEF");
g_FEATURE_GEOTHERMAL_FISSURE		= GetGameInfoIndex("Features", "FEATURE_GEOTHERMAL_FISSURE");
g_FEATURE_VOLCANIC_SOIL				= GetGameInfoIndex("Features", "FEATURE_VOLCANIC_SOIL");
g_FEATURE_VOLCANO					= GetGameInfoIndex("Features", "FEATURE_VOLCANO");

g_FEATURE_BARRIER_REEF				= GetGameInfoIndex("Features", "FEATURE_BARRIER_REEF");
g_FEATURE_CLIFFS_DOVER				= GetGameInfoIndex("Features", "FEATURE_CLIFFS_DOVER");
g_FEATURE_CRATER_LAKE				= GetGameInfoIndex("Features", "FEATURE_CRATER_LAKE");
g_FEATURE_DEAD_SEA					= GetGameInfoIndex("Features", "FEATURE_DEAD_SEA");
g_FEATURE_EVEREST					= GetGameInfoIndex("Features", "FEATURE_EVEREST");
g_FEATURE_GALAPAGOS					= GetGameInfoIndex("Features", "FEATURE_GALAPAGOS");
g_FEATURE_KILIMANJARO				= GetGameInfoIndex("Features", "FEATURE_KILIMANJARO");
g_FEATURE_PANTANAL					= GetGameInfoIndex("Features", "FEATURE_PANTANAL");
g_FEATURE_PIOPIOTAHI				= GetGameInfoIndex("Features", "FEATURE_PIOPIOTAHI");
g_FEATURE_TORRES_DEL_PAINE			= GetGameInfoIndex("Features", "FEATURE_TORRES_DEL_PAINE");
g_FEATURE_TSINGY					= GetGameInfoIndex("Features", "FEATURE_TSINGY");
g_FEATURE_YOSEMITE					= GetGameInfoIndex("Features", "FEATURE_YOSEMITE");

g_YIELD_FOOD						= GetGameInfoIndex("Yields", "YIELD_FOOD");
g_YIELD_PRODUCTION					= GetGameInfoIndex("Yields", "YIELD_PRODUCTION");
g_YIELD_GOLD						= GetGameInfoIndex("Yields", "YIELD_GOLD");
g_YIELD_SCIENCE						= GetGameInfoIndex("Yields", "YIELD_SCIENCE");
g_YIELD_CULTURE						= GetGameInfoIndex("Yields", "YIELD_CULTURE");
g_YIELD_FAITH						= GetGameInfoIndex("Yields", "YIELD_FAITH");

DirectionTypes = {
		DIRECTION_NORTHEAST = 0,
		DIRECTION_EAST = 1,
		DIRECTION_SOUTHEAST = 2,
		DIRECTION_SOUTHWEST = 3,
		DIRECTION_WEST= 4,
		DIRECTION_NORTHWEST = 5,
		NUM_DIRECTION_TYPES = 6,
};

-------------------------------------------------------------------------------
-- Ability Draft 0.2.0: start biases from the draft for BBS and BBM
-- (everything above is the unchanged Gathering Storm MapEnums.lua).
--
-- BBS asks for biases by civilization (BBS_AssignStartingPlots.__FindBias); the hook maps
-- the n-th call for a civilization to the n-th player of that civilization in
-- GetAliveMajorIDs() order and applies POCD_SlotBias rows for that slot (all origins).
-- BBM builds biases per player instance (CivilizationAssignSpawn:GetBiases); the hook wraps
-- that method, knows self.Player directly (no order guessing), starts from BBM's own
-- civilization biases and applies POCD_SlotBias Origin='RULE' rules only:
--   * leader / civ / item rules (Leader rules except Menelik's hills; no naval unit rules,
--     because in BBM any coastal preference forces a coastal start), plus BBM flags
--     (IsCoastalBias, IsKingNorthBias, IsHydrophobicBias...) and HighestBias recalculation.
-- Lazy arming via print and MapConfiguration.GetValue; triggers removed once a hook ran.
-------------------------------------------------------------------------------
if POCD_SB == nil and TerrainBuilder ~= nil then
	POCD_SB = { ver = "0.2.0", armed = false, done = false, mine = {}, checks = 0, budget = 20000 };
end

if POCD_SB ~= nil and not POCD_SB.armed then
	local S = POCD_SB;
	S.armed = true;
	S.print = print;

	local function SB_Log(msg)
		pcall(S.print, "POCD_SB: " .. tostring(msg));
	end

	local SB_TABLES = { TERRAINS = "Terrains", FEATURES = "Features", RESOURCES = "Resources" };

	local function SB_TypeIndex(biasType, target)
		local tbl = SB_TABLES[biasType];
		if tbl == nil then return nil; end
		local ok, v = pcall(GetGameInfoIndex, tbl, target or "");
		if ok and type(v) == "number" then return v; end
		return nil;
	end

	local function SB_Data()
		if S.data ~= nil then return S.data; end
		local d = { slots = {}, rows = 0, civPlayers = {}, calls = {}, ocean = {}, kotn = {}, civOf = {}, nonSpecIds = {} };
		S.data = d;
		local ok, rows = pcall(DB.Query, "SELECT Slot, Mode, BiasType, TargetType, Tier, Source, Origin FROM POCD_SlotBias");
		if ok and type(rows) == "table" then
			for _, r in pairs(rows) do
				local slot = tonumber(r.Slot);
				if slot ~= nil and type(r.BiasType) == "string" then
					local list = d.slots[slot];
					if list == nil then list = {}; d.slots[slot] = list; end
					local target = r.TargetType;
					if target == "" then target = nil; end
					table.insert(list, { Mode = r.Mode or "ADD", BiasType = r.BiasType, TargetType = target, Tier = tonumber(r.Tier) or 1,
						Source = tostring(r.Source or ""), Origin = tostring(r.Origin or "RULE") });
					d.rows = d.rows + 1;
				end
			end
		else
			SB_Log("no draft start biases (" .. tostring(rows) .. ")");
		end
		local oceanLeaders = {};
		pcall(function()
			for row in GameInfo.Leaders_XP2() do
				if row.OceanStart == true or row.OceanStart == 1 then oceanLeaders[row.LeaderType] = true; end
			end
		end);
		local okP, errP = pcall(function()
			local ids = PlayerManager.GetAliveMajorIDs();
			for i = 1, PlayerManager.GetAliveMajorsCount() do
				local id = ids[i];
				local cfg = PlayerConfigurations[id];
				if cfg ~= nil then
					local leader = cfg:GetLeaderTypeName();
					if leader ~= "LEADER_SPECTATOR" and cfg:GetHandicapTypeID() ~= 2021024770 then
						local civ = cfg:GetCivilizationTypeName();
						local list = d.civPlayers[civ];
						if list == nil then list = {}; d.civPlayers[civ] = list; end
						table.insert(list, id);
						d.civOf[id] = civ;
						table.insert(d.nonSpecIds, id);
						if oceanLeaders[leader] then d.ocean[id] = true; end
						local extras = d.slots[id];
						if extras ~= nil and not d.ocean[id] then
							for _, e in ipairs(extras) do
								if e.Mode == "ADD" and e.BiasType == "CUSTOM_KING_OF_THE_NORTH" then d.kotn[id] = true; end
							end
						end
					end
				end
			end
		end);
		if not okP then
			SB_Log("cannot list players (" .. tostring(errP) .. "), standard biases for everyone");
			d.civPlayers = {};
			d.kotn = {};
			d.nonSpecIds = {};
		end
		SB_Log("loaded " .. d.rows .. " draft bias rows (0.2.0 BBS+BBM)");
		return d;
	end

	-- ---------------- BBS ----------------
	local function SB_Augment(biases, civ)
		local d = SB_Data();
		local list = d.civPlayers[civ];
		if list == nil or #list == 0 then return nil; end
		local n = (d.calls[civ] or 0) + 1;
		d.calls[civ] = n;
		local id = list[((n - 1) % #list) + 1];
		local extras = d.slots[id];
		if extras == nil or #extras == 0 then
			SB_Log("player " .. id .. " " .. tostring(civ) .. ": standard biases");
			return nil;
		end
		if d.ocean[id] then
			SB_Log("player " .. id .. " " .. tostring(civ) .. ": ocean start leader, standard biases");
			return nil;
		end
		local out = {};
		if type(biases) == "table" then
			for _, b in ipairs(biases) do
				local c = {}; for k, v in pairs(b) do c[k] = v; end
				table.insert(out, c);
			end
		end
		local notes = {};
		for _, e in ipairs(extras) do
			if e.Mode == "DROP" or e.Mode == "SET" then
				local tbl = SB_TABLES[e.BiasType];
				local v = nil;
				if tbl ~= nil then v = SB_TypeIndex(e.BiasType, e.TargetType); end
				if tbl == nil or (v ~= nil and v >= 0) then
					local kept, hit = {}, 0;
					for _, b in ipairs(out) do
						local same = (b.Type == e.BiasType) and (tbl == nil or b.Value == v);
						if same then
							hit = hit + 1;
							if e.Mode == "SET" then b.Tier = e.Tier; table.insert(kept, b); end
						else
							table.insert(kept, b);
						end
					end
					out = kept;
					if hit > 0 then table.insert(notes, (e.Mode == "SET" and ("set " .. tostring(e.TargetType) .. " t" .. e.Tier) or ("drop " .. tostring(e.TargetType)))); end
				end
			end
		end
		for _, e in ipairs(extras) do
			if e.Mode == "ADD" and SB_TABLES[e.BiasType] ~= nil and e.TargetType ~= nil then
				local v = SB_TypeIndex(e.BiasType, e.TargetType);
				if v ~= nil and v >= 0 then
					local found = nil;
					for _, b in ipairs(out) do if b.Type == e.BiasType and b.Value == v then found = b; break; end end
					if found == nil then
						table.insert(out, { Type = e.BiasType, Value = v, Tier = e.Tier });
						table.insert(notes, e.TargetType .. " t" .. e.Tier);
					elseif e.Tier < found.Tier then
						found.Tier = e.Tier;
						table.insert(notes, e.TargetType .. " -> t" .. e.Tier);
					end
				end
			elseif e.Mode == "ADD" and string.sub(e.BiasType, 1, 7) == "CUSTOM_" then
				local found = false;
				for _, b in ipairs(out) do if b.Type == e.BiasType then found = true; break; end end
				if not found then
					table.insert(out, { Type = e.BiasType, Tier = 1, Value = -1 });
					table.insert(notes, e.BiasType);
				end
			end
		end
		table.sort(out, function(a, b) return a.Tier < b.Tier; end);
		SB_Log("BBS player " .. id .. " " .. tostring(civ) .. ": " .. (#notes > 0 and table.concat(notes, ", ") or "no change"));
		return out;
	end

	local function SB_AllKotN(civ)
		local d = SB_Data();
		local list = d.civPlayers[civ];
		if list == nil or #list == 0 then return false; end
		for _, id in ipairs(list) do if not d.kotn[id] then return false; end end
		return true;
	end

	local function SB_IsDesertCiv(civ)
		local f = IsDesertCiv;
		if f == nil and type(_G) == "table" then f = _G.IsDesertCiv; end
		if type(f) ~= "function" then return false; end
		local ok, r = pcall(f, civ);
		return ok and r == true;
	end

	-- ---------------- BBM ----------------
	local function BBM_FindPlayerId(self)
		local p = self.Player;
		if type(p) == "number" then return p; end
		if p ~= nil then
			local ok, id = pcall(function() return p:GetID(); end);
			if ok and type(id) == "number" then return id; end
		end
		-- fallback: PlayerIndex (1..N over non-spectator majors in GetAliveMajorIDs order)
		local pi = self.PlayerIndex;
		if type(pi) == "number" then
			local d = SB_Data();
			return d.nonSpecIds[pi];
		end
		return nil;
	end

	local function BBM_Augment(self, biases)
		local id = BBM_FindPlayerId(self);
		local d = SB_Data();
		if id == nil then return nil; end
		local extras = d.slots[id];
		if extras == nil or #extras == 0 then return nil; end
		if d.ocean[id] then
			SB_Log("BBM player " .. id .. ": ocean start leader, BBM biases");
			return nil;
		end

		local out = {};
		if type(biases) == "table" then
			for _, b in ipairs(biases) do
				local c = {}; for k, v in pairs(b) do c[k] = v; end
				table.insert(out, c);
			end
		end
		local changed = false;

		-- BBM treats TERRAIN_COAST rows, IsCoastalBias and CUSTOM hard rules as mandatory tile filters.
		-- Only primary tiers (1-2) may go into BBM; secondary tiers (3-5) and naval unit coast rules are skipped,
		-- otherwise several soft coastal rules force hard coastal starts, BBM fails its 5 placement tries and
		-- falls back to Firaxis placement without any balanced starts.
		for _, e in ipairs(extras) do
			local tier = tonumber(e.Tier) or 1;
			if e.Mode == "ADD" and tier <= 2 and e.Origin ~= "CIV_EDIT" and e.Source ~= "LEADER_MENELIK" and string.sub(e.Source, 1, 5) ~= "UNIT_" then
				if SB_TABLES[e.BiasType] ~= nil and e.TargetType ~= nil then
					local v = SB_TypeIndex(e.BiasType, e.TargetType);
					if v ~= nil and v >= 0 then
						local found = nil;
						for _, b in ipairs(out) do if b.Type == e.BiasType and b.Value == v and not b.IsNegative then found = b; break; end end
						if found == nil then
							table.insert(out, { Type = e.BiasType, Value = v, Tier = tier, IsNegative = false });
							changed = true;
						elseif tier < (found.Tier or 6) then
							found.Tier = tier;
							changed = true;
						end
						if e.BiasType == "TERRAINS" then
							if e.TargetType == "TERRAIN_COAST" then self.IsCoastalBias = true;
							elseif e.TargetType == "TERRAIN_DESERT" or e.TargetType == "TERRAIN_DESERT_HILLS" or e.TargetType == "TERRAIN_DESERT_MOUNTAIN" then self.IsDesertBias = true;
							elseif e.TargetType == "TERRAIN_TUNDRA" or e.TargetType == "TERRAIN_TUNDRA_HILLS" or e.TargetType == "TERRAIN_TUNDRA_MOUNTAIN" then self.IsTundraBias = true; end
						elseif e.BiasType == "FEATURES" and e.TargetType == "FEATURE_JUNGLE" then
							self.IsJungleBias = true;
						end
					end
				elseif string.sub(e.BiasType, 1, 7) == "CUSTOM_" then
					local found = false;
					for _, b in ipairs(out) do if b.Type == e.BiasType then found = true; break; end end
					if not found then
						table.insert(out, { Type = e.BiasType, Tier = tier, Value = -1, IsNegative = false });
						changed = true;
					end
					if e.BiasType == "CUSTOM_KING_OF_THE_NORTH" then
						if self.IsKingNorthBias ~= true then changed = true; end
						self.IsKingNorthBias = true;
					elseif e.BiasType == "CUSTOM_HYDROPHOBIC" then
						if self.IsHydrophobicBias ~= true then changed = true; end
						self.IsHydrophobicBias = true;
						self.IsNoFreshWaterBias = true;
					end
				end
			end
		end

		if not changed then return nil; end
		table.sort(out, function(a, b) return (a.Tier or 6) < (b.Tier or 6); end);
		self.HighestBias = 6;
		for _, b in ipairs(out) do
			if self.HighestBias == 6 and b.Type ~= "NEGATIVE_FEATURES" and b.Type ~= "NEGATIVE_TERRAINS" and b.Type ~= "NEGATIVE_RESOURCES" then
				self.HighestBias = b.Tier or 1;
			end
		end
		self.IsNoBias = (#out == 0);

		local notes = {};
		for _, b in ipairs(out) do table.insert(notes, tostring(b.Type) .. ":" .. tostring(b.Value) .. "/t" .. tostring(b.Tier)); end
		SB_Log("BBM player " .. id .. " applied primary draft RULE biases; highestBias=" .. tostring(self.HighestBias));
		return out;
	end

		local function SB_Release()
		if S.gvWrapper ~= nil and MapConfiguration.GetValue == S.gvWrapper then
			pcall(function() MapConfiguration.GetValue = S.origGetValue; end);
		end
		if S.printWrapper ~= nil and print == S.printWrapper then
			print = S.print;
		end
	end

	local function SB_Check()
		if S.inCheck or S.done then return; end
		S.inCheck = true;
		S.checks = S.checks + 1;
		local t = BBS_AssignStartingPlots;
		if t == nil and type(_G) == "table" then t = _G.BBS_AssignStartingPlots; end
		if type(t) == "table" then
			local f = t.__FindBias;
			if type(f) == "function" and not S.mine[f] then
				local orig = f;
				local w = function(self, civilizationType)
					local biases = orig(self, civilizationType);
					S.used = true;
					local ok, res = pcall(SB_Augment, biases, civilizationType);
					if ok and res ~= nil then return res; end
					return biases;
				end
				S.mine[w] = true;
				t.__FindBias = w;
				S.seenBBS = true;
				SB_Log("BBS start bias hook installed (" .. S.ver .. ")");
			end
		end

		-- BBM per-player GetBiases hook
		local CAS = CivilizationAssignSpawn;
		if CAS == nil and type(_G) == "table" then CAS = _G.CivilizationAssignSpawn; end
		if not S.bbmWrapped and type(CAS) == "table" and type(CAS.GetBiases) == "function" then
			local orig = CAS.GetBiases;
			local w = function(self)
				local biases = orig(self);
				S.bbmUsed = true;
				local ok, res = pcall(BBM_Augment, self, biases);
				if ok and type(res) == "table" then return res; end
				return biases;
			end
			S.mine[w] = true;
			CAS.GetBiases = w;
			S.bbmWrapped = true;
			SB_Log("BBM GetBiases hook installed (" .. S.ver .. ")");
		end

		local g = IsTundraCiv;
		local gInG = false;
		if g == nil and type(_G) == "table" and type(_G.IsTundraCiv) == "function" then g = _G.IsTundraCiv; gInG = true; end
		if type(g) == "function" and not S.mine[g] then
			local orig = g;
			local w = function(civilizationType)
				local r = orig(civilizationType);
				if r then return r; end
				if SB_IsDesertCiv(civilizationType) then return r; end
				local ok, x = pcall(SB_AllKotN, civilizationType);
				if ok and x then return true; end
				return r;
			end
			S.mine[w] = true;
			if gInG then _G.IsTundraCiv = w; else IsTundraCiv = w; end
			S.bbsTundraWrapped = true;
		end

		local curTundra = IsTundraCiv;
		if curTundra == nil and type(_G) == "table" then curTundra = _G.IsTundraCiv; end
		if (S.used and S.bbsTundraWrapped) or S.bbmUsed then
			S.done = true;
			SB_Release();
			SB_Log("draft bias hooks active, triggers removed");
		elseif S.checks > S.budget then
			S.done = true;
			SB_Release();
			SB_Log("no BBS/BBM seen after " .. S.checks .. " calls, triggers removed");
		end
		S.inCheck = false;
	end

	local function SB_Guarded(source)
		if S.firstTrigger == nil then
			S.firstTrigger = source;
			SB_Log("first trigger: " .. source);
		end
		local ok, err = pcall(SB_Check);
		S.inCheck = false;
		if not ok then
			S.errors = (S.errors or 0) + 1;
			if S.errors <= 3 then SB_Log("check failed: " .. tostring(err)); end
		end
	end

	local okP = pcall(function()
		local origPrint = S.print;
		local w = function(...)
			if not S.done then SB_Guarded("print"); end
			return origPrint(...);
		end
		S.printWrapper = w;
		print = w;
	end);
	local okG = pcall(function()
		local origGV = MapConfiguration.GetValue;
		if origGV == nil then error("no MapConfiguration.GetValue"); end
		S.origGetValue = origGV;
		local w = function(...)
			if not S.done then SB_Guarded("MapConfiguration.GetValue"); end
			return origGV(...);
		end
		MapConfiguration.GetValue = w;
		if MapConfiguration.GetValue ~= w then error("not writable"); end
		S.gvWrapper = w;
	end);
	if not okG then S.gvWrapper = nil; end
	SB_Log("armed for BBS/BBM (print " .. tostring(okP) .. ", MapConfiguration.GetValue " .. tostring(okG) .. ")");
end

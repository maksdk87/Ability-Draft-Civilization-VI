-- POCD v19 in-game UI context script
-- For the local player (hot seat switches it), what the capital may produce:
-- each drafted item next to the base item it replaces.

local TAG = "[POCD][UI] "
local function Log(msg) print(TAG .. tostring(msg)) end

local m_logged = {}

-- drafted items of a slot and the base items they replace
local function ItemsToCheck(slot)
	local out = {}
	pcall(function()
		for row in GameInfo.POCD_SlotItems() do
			if row.Slot == slot then
				local it = row.ItemType
				table.insert(out, it)
				local base = nil
				pcall(function() for r in GameInfo.UnitReplaces() do if r.CivUniqueUnitType == it then base = r.ReplacesUnitType end end end)
				pcall(function() for r in GameInfo.BuildingReplaces() do if r.CivUniqueBuildingType == it then base = r.ReplacesBuildingType end end end)
				pcall(function() for r in GameInfo.DistrictReplaces() do if r.CivUniqueDistrictType == it then base = r.ReplacesDistrictType end end end)
				if base ~= nil then table.insert(out, base) end
			end
		end
	end)
	return out
end

local function Check(q, itemType)
	local row, kind = GameInfo.Units[itemType], "unit"
	if row == nil then row, kind = GameInfo.Buildings[itemType], "building" end
	if row == nil then row, kind = GameInfo.Districts[itemType], "district" end
	if row == nil then
		if GameInfo.Improvements[itemType] ~= nil then return itemType .. "=improvement (built by builders)" end
		return itemType .. "=not in database"
	end
	local ok, can, results = pcall(function() return q:CanProduce(row.Hash, false, true) end)
	local reasons = {}
	if ok and results ~= nil then
		local fr = results[CityCommandResults.FAILURE_REASONS]
		if fr ~= nil then for _, v in pairs(fr) do table.insert(reasons, tostring(v)) end end
	end
	local okC, cost = pcall(function()
		if kind == "unit" then return q:GetUnitCost(row.Index) end
		if kind == "building" then return q:GetBuildingCost(row.Index) end
		return q:GetDistrictCost(row.Index)
	end)
	return itemType .. "=" .. (ok and tostring(can) or ("error " .. tostring(can)))
		.. " cost=" .. (okC and tostring(cost) or "?")
		.. (#reasons > 0 and (" [" .. table.concat(reasons, " ; ") .. "]") or "")
end

local function OnLocalPlayerTurnBegin()
	local localID = Game.GetLocalPlayer()
	if localID == nil or localID < 0 then return end
	local pCity = Players[localID]:GetCities():GetCapitalCity()
	if pCity == nil then return end
	m_logged[localID] = (m_logged[localID] or 0) + 1
	if m_logged[localID] > 2 then return end
	local q = pCity:GetBuildQueue()
	local cfg = PlayerConfigurations[localID]
	local out = {}
	for _, t in ipairs(ItemsToCheck(localID)) do table.insert(out, Check(q, t)) end
	Log("turn " .. tostring(Game.GetCurrentGameTurn()) .. " player " .. localID .. " civ=" .. tostring(cfg:GetCivilizationTypeName())
		.. " leader=" .. tostring(cfg:GetLeaderTypeName()) .. " capital=" .. tostring(pCity:GetName()) .. " | " .. table.concat(out, " | "))
end

Events.LocalPlayerTurnBegin.Add(OnLocalPlayerTurnBegin)
Log("0.1.3 UI script loaded")

-------------------------------------------------------------------------------
-- In-game draft picks viewer: round civ-colored button under each MET player's
-- ribbon stats opens a vertical list of his 6 picks; leader & civ rows show ability text.
-------------------------------------------------------------------------------
local function POCD_InitDraftViewer()
	pcall(function() include("InstanceManager"); end)
	if InstanceManager == nil or Controls.POCD_DraftRoot == nil then return; end

	local m_panelOpen = false;
	local m_selectedPid = nil;
	local m_selectedRow = 1;
	local m_entries = {};
	local m_rowIM = nil;
	local m_btnIM = nil;
	local m_btnsByPid = {};
	local m_btnPosByPid = {};
	local m_slotMap = nil;
	local m_abilityCache = {};
	local m_itemTraitSet = nil;
	local m_lastTick = 0;
	local m_diploHidden = false;
	local m_lastBtnSig = nil;

	local function LogV(msg) print("[POCD][Viewer] " .. tostring(msg)); end

	local function SetIconSafe(img, icon)
		if img == nil then return; end
		local ok, res = pcall(function() return img:SetIcon(icon or "ICON_CIVILIZATION_UNKNOWN"); end);
		if (not ok or res == false) and icon ~= "ICON_CIVILIZATION_UNKNOWN" then
			pcall(function() img:SetIcon("ICON_CIVILIZATION_UNKNOWN"); end);
		end
	end

	local function OriginX(ctrl)
		local sx = ctrl:GetScreenOffset();
		return sx - ctrl:GetOffsetX();
	end
	local function OriginY(ctrl)
		local _, sy = ctrl:GetScreenOffset();
		return sy - ctrl:GetOffsetY();
	end

	local function RowQuery(sql)
		local ok, rows = pcall(function() return DB.Query(sql); end);
		if ok and type(rows) == "table" then return rows; end
		return {};
	end

	local function TableExists(name)
		return #RowQuery("SELECT name FROM sqlite_master WHERE type='table' AND name='" .. tostring(name) .. "'") > 0;
	end

	local function LoadDraftMap(force)
		if m_slotMap ~= nil and not force then return m_slotMap; end
		local map = {};
		if TableExists("POCD_Slots") then
			for _, s in ipairs(RowQuery("SELECT Slot, LeaderType FROM POCD_Slots ORDER BY Slot")) do
				local slot = tonumber(s.Slot);
				if slot ~= nil then
					local civType = nil;
					for _, c in ipairs(RowQuery("SELECT CivilizationType FROM POCD_SlotCivs WHERE Slot = " .. string.format("%d", slot))) do
						civType = c.CivilizationType;
					end
					if civType == nil then
						pcall(function()
							local cfg = PlayerConfigurations and PlayerConfigurations[slot];
							if cfg ~= nil then civType = cfg:GetCivilizationTypeName(); end
						end);
					end
					local items = { D = nil, B = nil, I = nil, U = nil };
					for _, r in ipairs(RowQuery("SELECT p.Cat AS Cat, x.Entity AS Entity FROM POCD_SlotPicks p JOIN POCD_Index x ON x.Cat = p.Cat AND x.Idx = p.Idx WHERE p.Slot = " .. string.format("%d", slot) .. " AND p.Cat IN ('D','B','I','U')")) do
						if r.Cat ~= nil and r.Entity ~= nil then items[r.Cat] = r.Entity; end
					end
					map[slot] = { Slot = slot, LeaderType = s.LeaderType, CivType = civType, Items = items };
				end
			end
		end
		m_slotMap = map;
		return map;
	end

	local function LookupRowName(tblName, typeName)
		if typeName == nil then return "—"; end
		local txt = tostring(typeName);
		pcall(function()
			local tbl = GameInfo and GameInfo[tblName];
			local row = tbl and tbl[typeName] or nil;
			if row ~= nil and row.Name ~= nil then txt = Locale.Lookup(row.Name); end
		end);
		return txt;
	end

	local function ItemGameInfoRow(cat, entity)
		if entity == nil then return nil; end
		local tblName = (cat == "D" and "Districts") or (cat == "B" and "Buildings") or (cat == "I" and "Improvements") or "Units";
		local row = nil;
		pcall(function() row = GameInfo[tblName] and GameInfo[tblName][entity] or nil; end);
		return row;
	end

	local function ItemTraitSet()
		if m_itemTraitSet ~= nil then return m_itemTraitSet; end
		local set = {};
		for _, iterName in ipairs({ "Units", "Buildings", "Districts", "Improvements" }) do
			pcall(function()
				for row in GameInfo[iterName]() do
					if row.TraitType ~= nil then set[row.TraitType] = true; end
				end
			end);
		end
		m_itemTraitSet = set;
		return set;
	end

	-- Same rule as the Civilopedia: leader/civ traits not tied to a unique item, with Name & Description.
	local function GetAbilities(leaderType, civType)
		local key = tostring(leaderType) .. "|" .. tostring(civType);
		if m_abilityCache[key] ~= nil then return m_abilityCache[key]; end
		local notAb = ItemTraitSet();
		local function validTrait(tt)
			if tt == nil or notAb[tt] then return nil; end
			local tr = nil;
			pcall(function() tr = GameInfo.Traits and GameInfo.Traits[tt] or nil; end);
			if tr ~= nil and tr.Name ~= nil and tr.Description ~= nil and not tr.InternalOnly then return tr; end
			return nil;
		end
		local lAb, cAb = nil, nil;
		pcall(function()
			for row in GameInfo.LeaderTraits() do
				if row.LeaderType == leaderType and lAb == nil then lAb = validTrait(row.TraitType); end
			end
		end);
		pcall(function()
			for row in GameInfo.CivilizationTraits() do
				if row.CivilizationType == civType and cAb == nil then cAb = validTrait(row.TraitType); end
			end
		end);
		local res = { L = lAb, C = cAb };
		m_abilityCache[key] = res;
		return res;
	end

	local function BuildEntries(s)
		local lName = LookupRowName("Leaders", s.LeaderType);
		local cName = (s.CivType ~= nil) and LookupRowName("Civilizations", s.CivType) or "—";
		local ab = GetAbilities(s.LeaderType, s.CivType);
		local function abilityText(a, fallback)
			if a ~= nil then
				return Locale.Lookup(a.Name), Locale.Lookup(a.Description);
			end
			return fallback, "";
		end
		local lAbTitle, lAbDesc = abilityText(ab.L, lName);
		local cAbTitle, cAbDesc = abilityText(ab.C, cName);
		local entries = {
			{ Cat = "L", Entity = s.LeaderType, Icon = s.CivType and ("ICON_" .. tostring(s.CivType)) or "ICON_CIVILIZATION_UNKNOWN",
			  RowText = lName, DescTitle = lAbTitle, Desc = lAbDesc },
			{ Cat = "C", Entity = s.CivType, Icon = s.CivType and ("ICON_" .. tostring(s.CivType)) or "ICON_CIVILIZATION_UNKNOWN",
			  RowText = cName, DescTitle = cAbTitle, Desc = cAbDesc },
		};
		for _, cat in ipairs({ "D", "B", "I", "U" }) do
			local entity = s.Items[cat];
			local row = ItemGameInfoRow(cat, entity);
			local nm = (row ~= nil and row.Name ~= nil) and Locale.Lookup(row.Name) or "—";
			local desc = (row ~= nil and row.Description ~= nil) and Locale.Lookup(row.Description) or "";
			table.insert(entries, { Cat = cat, Entity = entity, Icon = entity and ("ICON_" .. tostring(entity)) or "ICON_CIVILIZATION_UNKNOWN",
				RowText = nm, DescTitle = nm, Desc = desc });
		end
		return entries;
	end

	local m_panelH = 400;
	local m_screenBlocked = false;

	local function EstimateWrappedHeight(text, wrapW)
		local t = tostring(text or ""):gsub("%[[^%]]*%]", "")
		if t == "" then return 18; end
		-- byte length fallback (used only if engine stack measurement is unavailable)
		local approxChars = math.max(1, math.floor(#t / 1.5));
		local charsPerLine = math.max(12, math.floor(wrapW / 7.4));
		local lines = math.max(1, math.ceil(approxChars / charsPerLine));
		return lines * 19 + 2;
	end

	local function ShowRowDescription(idx)
		if idx == nil or m_entries[idx] == nil then return; end
		m_selectedRow = idx;
		local e = m_entries[idx];
		Controls.DraftDescTitle:SetText(e.DescTitle or "");
		local descText = (e.Desc ~= nil and e.Desc ~= "") and e.Desc or "—";
		Controls.DraftDescText:SetText(descText);
		pcall(function() Controls.DraftDescStack:CalculateSize(); Controls.DraftDescStack:ReprocessAnchoring(); end);
		local stackH = 0;
		pcall(function() stackH = Controls.DraftDescStack:GetSizeY(); end);
		if stackH == nil or stackH < 20 then
			stackH = EstimateWrappedHeight(e.DescTitle, 270) + 4 + EstimateWrappedHeight(descText, 270);
		end
		local descBoxH = math.ceil(stackH) + 18;
		Controls.DraftDescBox:SetSizeY(descBoxH);
		m_panelH = 262 + descBoxH + 12;
		Controls.POCD_DraftPanel:SetSizeY(m_panelH);
		if m_rowIM ~= nil then
			for i, inst in ipairs(m_rowIM.m_AllocatedInstances or {}) do
				pcall(function() inst.RowButton:SetSelected(i == idx); end);
			end
		end
	end

	local PositionPanelFor;

	local function RenderSelectedList()
		if m_rowIM == nil then m_rowIM = InstanceManager:new("POCD_DraftPickRow", "RowButton", Controls.DraftRowsStack); end
		m_rowIM:ResetInstances();
		m_entries = {};
		local s = m_selectedPid and LoadDraftMap(false)[m_selectedPid] or nil;
		if s == nil and m_selectedPid ~= nil then
			s = { Slot = m_selectedPid, LeaderType = nil, CivType = nil, Items = { D = nil, B = nil, I = nil, U = nil } };
			pcall(function()
				local cfg = PlayerConfigurations and PlayerConfigurations[m_selectedPid];
				if cfg ~= nil then s.LeaderType = cfg:GetLeaderTypeName(); s.CivType = cfg:GetCivilizationTypeName(); end
			end);
		end
		if s == nil then return; end
		local playerTag = nil;
		pcall(function() local p = Players and Players[s.Slot]; if p ~= nil and p.GetName then playerTag = p:GetName(); end end);
		local lName = LookupRowName("Leaders", s.LeaderType);
		local cName = (s.CivType ~= nil) and LookupRowName("Civilizations", s.CivType) or "—";
		Controls.DraftSubTitle:SetText((type(playerTag) == "string" and playerTag ~= "" and (playerTag .. ":  ") or "") .. lName .. "  —  " .. cName);
		m_entries = BuildEntries(s);
		for i, e in ipairs(m_entries) do
			local inst = m_rowIM:GetInstance();
			SetIconSafe(inst.RowIcon, e.Icon);
			inst.RowText:SetText(e.RowText or "—");
			local tip = (e.DescTitle or "") .. ((e.Desc ~= nil and e.Desc ~= "") and ("[NEWLINE]" .. e.Desc) or "");
			pcall(function() inst.RowButton:SetToolTipString(tip); end);
			inst.RowButton:RegisterCallback(Mouse.eLClick, function()
				ShowRowDescription(i);
				if m_selectedPid ~= nil then PositionPanelFor(m_selectedPid); end
			end);
		end
		pcall(function() Controls.DraftRowsStack:CalculateSize(); end);
		m_selectedRow = 1;
		ShowRowDescription(1);
	end

	PositionPanelFor = function(pid)
		if pid == nil or Controls.POCD_DraftPanel == nil then return; end
		local pos = m_btnPosByPid[pid];
		local sw, sh = 1920, 1080;
		pcall(function() sw, sh = UIManager:GetScreenSizeVal(); end);
		local panel = Controls.POCD_DraftPanel;
		panel:SetSizeVal(310, m_panelH);
		local px, py = 8, 80;
		if pos ~= nil then
			px = pos.x - 14;
			py = pos.y + 40;
		end
		if px + 310 > sw - 8 then px = sw - 8 - 310; end
		if px < 8 then px = 8; end
		if py + m_panelH > sh - 8 then py = math.max(8, (pos and pos.y or 100) - m_panelH - 6); end
		local root = Controls.POCD_DraftRoot;
		panel:SetOffsetVal(px - OriginX(root), py - OriginY(root));
	end

	local function StyleButtonFor(inst, pid, civType)
		inst._civShown = civType;
		local icon = civType and ("ICON_" .. tostring(civType)) or "ICON_CIVILIZATION_UNKNOWN";
		SetIconSafe(inst.Icon, icon);
		pcall(function()
			local backColor, frontColor = UI.GetPlayerColors(pid);
			if backColor ~= nil and inst.BG.SetColor then inst.BG:SetColor(backColor); end
			if frontColor ~= nil and inst.Icon.SetColor then inst.Icon:SetColor(frontColor); end
		end);
		local s = LoadDraftMap(false)[pid];
		local lName = LookupRowName("Leaders", s and s.LeaderType or nil);
		inst.Button:SetToolTipString(lName .. "[NEWLINE]" .. Locale.Lookup("LOC_POCD_INGAME_VIEWER_TT"));
	end

	local function GetRibbonOrderedPlayers()
		local orderedIds, metSet = {}, {};
		local localPlayerID = -1;
		pcall(function() localPlayerID = Game.GetLocalPlayer(); end);
		local kPlayers = {};
		pcall(function() kPlayers = PlayerManager.GetAliveMajors() or {}; end);
		if type(kPlayers) ~= "table" then return orderedIds, metSet, false; end

		if localPlayerID ~= -1 and Players ~= nil and Players[localPlayerID] ~= nil then
			local localDiplomacy = nil;
			pcall(function() localDiplomacy = Players[localPlayerID]:GetDiplomacy(); end);
			local function metTurn(pid)
				local t = 0;
				pcall(function() t = localDiplomacy:GetMetTurn(pid) or 0; end);
				return t;
			end
			table.sort(kPlayers, function(a, b)
				local pa, pb = a:GetID(), b:GetID();
				if pa == localPlayerID then return false; end
				if pb == localPlayerID then return true; end
				return metTurn(pa) < metTurn(pb);
			end);
			table.insert(orderedIds, localPlayerID);
			metSet[localPlayerID] = true;
			for _, p in ipairs(kPlayers) do
				local pid = p:GetID();
				if pid ~= localPlayerID then
					local isMet = false;
					pcall(function() isMet = localDiplomacy and localDiplomacy:HasMet(pid) or false; end);
					local isHumanMP = false;
					pcall(function()
						if GameConfiguration.IsAnyMultiplayer() and PlayerConfigurations[pid] ~= nil and PlayerConfigurations[pid]:IsHuman() then isHumanMP = true; end
					end);
					if isMet or isHumanMP then
						table.insert(orderedIds, pid);
						metSet[pid] = isMet == true;
					end
				end
			end
			return orderedIds, metSet, true;
		else
			for _, p in ipairs(kPlayers) do
				local pid = p:GetID();
				table.insert(orderedIds, pid);
				metSet[pid] = true;
			end
			return orderedIds, metSet, #orderedIds > 0;
		end
	end

	local m_blockReason = "";

	local function IsAnyBlockingMenuVisible()
		local reason = "";
		local grp = nil;
		pcall(function() grp = ContextPtr:LookUpControl("/InGame/Screens"); end);
		if grp ~= nil then
			local ok, kids = pcall(function() return grp:GetChildren() or {}; end);
			if ok and type(kids) == "table" then
				for _, c in ipairs(kids) do
					local okV, vis = pcall(function() return c:IsVisible(); end);
					if okV and vis == true then reason = "Screens child visible"; break; end
				end
			end
		end
		if reason == "" then
			for _, item in ipairs({ { "/InGame/PartialScreens/ProductionPanel", "ProductionPanel" }, { "/InGame/PartialScreens/ProductionManager", "ProductionManager" } }) do
				local c = nil;
				pcall(function() c = ContextPtr:LookUpControl(item[1]); end);
				if c ~= nil then
					local okV, vis = pcall(function() return c:IsVisible(); end);
					if okV and vis == true then reason = item[2] .. " visible"; break; end
				end
			end
		end
		if reason ~= m_blockReason then
			m_blockReason = reason;
			LogV("block reason changed: " .. (reason ~= "" and reason or "none"));
		end
		return reason ~= "";
	end

	local function ApplyVisibility()
		local hasDraft = next(LoadDraftMap(false)) ~= nil;
		m_screenBlocked = IsAnyBlockingMenuVisible();
		local hideAll = (not hasDraft) or m_diploHidden or m_screenBlocked;
		Controls.POCD_DraftRoot:SetHide(hideAll);
		Controls.POCD_DraftPanel:SetHide((not m_panelOpen) or hideAll);
		pcall(function() ContextPtr:SetHide(false); end);
		if hideAll then
			for _, b in pairs(m_btnsByPid) do
				if b.Button ~= nil then b.Button:SetHide(true); end
			end
		end
	end

	local function UpdateRibbonButtons()
		local root = Controls.POCD_DraftRoot;
		if root == nil or root:IsHidden() then return; end
		local stack = nil;
		pcall(function() stack = ContextPtr:LookUpControl("/InGame/DiplomacyRibbon/LeaderStack"); end);
		if stack == nil then
			for _, b in pairs(m_btnsByPid) do if b.Button then b.Button:SetHide(true); end end
			return;
		end
		local kids = stack:GetChildren() or {};
		local orderedIds, metSet, okList = GetRibbonOrderedPlayers();
		if not okList or #kids == 0 or #kids ~= #orderedIds then
			for _, b in pairs(m_btnsByPid) do if b.Button then b.Button:SetHide(true); end end
			return;
		end
		local items = {};
		for _, c in ipairs(kids) do
			local okX, sx = pcall(function() return c:GetScreenOffset(); end);
			if okX and sx ~= nil then table.insert(items, { ctrl = c, x = sx }); end
		end
		if #items ~= #orderedIds then return; end
		table.sort(items, function(a, b) return a.x > b.x; end);

		local map = LoadDraftMap(false);
		local seenPid = {};
		local rx, ry = OriginX(root), OriginY(root);
		for i, entry in ipairs(items) do
			local pid = orderedIds[i];
			local c = entry.ctrl;
			if pid ~= nil and metSet[pid] then
				local _, sy = c:GetScreenOffset();
				local cyBottom = sy + c:GetSizeY();
				local bx = entry.x + math.floor((c:GetSizeX() - 36) / 2);
				local by = cyBottom + 4;
				m_btnPosByPid[pid] = { x = bx, y = by };
				seenPid[pid] = true;
				if m_btnIM == nil then m_btnIM = InstanceManager:new("POCD_DraftPlayerBtn", "Button", root); end
				local inst = m_btnsByPid[pid];
				if inst == nil then
					inst = m_btnIM:GetInstance();
					inst.Button:RegisterCallback(Mouse.eLClick, function()
						if m_panelOpen and m_selectedPid == pid then
							m_panelOpen = false;
						else
							m_selectedPid = pid;
							m_panelOpen = true;
							RenderSelectedList();
						end
						ApplyVisibility();
						if m_panelOpen then PositionPanelFor(pid); end
					end);
					m_btnsByPid[pid] = inst;
					inst._civShown = "INIT";
				end
				local civType = map[pid].CivType;
				if inst._civShown ~= civType then StyleButtonFor(inst, pid, civType); end
				if not m_diploHidden then inst.Button:SetHide(false); end
				inst.Button:SetOffsetVal(bx - rx, by - ry);
			end
		end
		for pid, inst in pairs(m_btnsByPid) do
			if not seenPid[pid] then
				inst.Button:SetHide(true);
				if m_selectedPid == pid and m_panelOpen then m_panelOpen = false; end
			end
		end
		local nShown = 0; for _, _ in pairs(seenPid) do nShown = nShown + 1; end
		local sig = tostring(nShown) .. "/" .. tostring(#kids) .. "/" .. tostring(#orderedIds);
		if sig ~= m_lastBtnSig then m_lastBtnSig = sig; LogV("ribbon buttons shown=" .. sig); end
	end

	Controls.DraftCloseBtn:RegisterCallback(Mouse.eLClick, function()
		m_panelOpen = false;
		ApplyVisibility();
	end);

	pcall(function()
		LuaEvents.DiplomacyActionView_HideIngameUI.Add(function()
			m_diploHidden = true;
			for _, b in pairs(m_btnsByPid) do if b.Button then b.Button:SetHide(true); end end
			ApplyVisibility();
		end);
		LuaEvents.DiplomacyActionView_ShowIngameUI.Add(function()
			m_diploHidden = false;
			UpdateRibbonButtons();
			ApplyVisibility();
		end);
	end);
	Events.LocalPlayerTurnBegin.Add(function()
		LoadDraftMap(true);
		UpdateRibbonButtons();
		ApplyVisibility();
	end);
	Events.LoadGameViewStateDone.Add(function()
		LoadDraftMap(true);
		UpdateRibbonButtons();
		ApplyVisibility();
	end);

	ApplyVisibility();
	UpdateRibbonButtons();
	local mCount = 0; for _ in pairs(LoadDraftMap(false)) do mCount = mCount + 1; end;
	LogV("ribbon draft viewer init, draft slots=" .. tostring(mCount));

	local function DraftViewerTick()
		pcall(ApplyVisibility);
		local now = os.clock();
		if now - m_lastTick > 0.25 then
			m_lastTick = now;
			pcall(UpdateRibbonButtons);
			if m_panelOpen and m_selectedPid ~= nil then pcall(PositionPanelFor, m_selectedPid); end
		end
		if Controls.POCD_DraftTicker ~= nil then Controls.POCD_DraftTicker:RegisterAnimCallback(DraftViewerTick); end
	end
	if Controls.POCD_DraftTicker ~= nil then Controls.POCD_DraftTicker:RegisterAnimCallback(DraftViewerTick); end
end

local okViewer, errViewer = pcall(function()
	if Controls ~= nil and Controls.POCD_DraftRoot ~= nil then POCD_InitDraftViewer(); end
end)
if not okViewer then print("[POCD][Viewer] init failed: " .. tostring(errViewer)); end

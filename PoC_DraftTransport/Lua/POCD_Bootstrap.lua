-------------------------------------------------------------------------------
-- Ability Draft 0.2.0: lobby/setup bootstrap.
-- Included at the bottom of PlayerSetupLogic.lua, so it runs inside the caller's Lua
-- context environment (StagingRoom or AdvancedSetup). Never replaces StagingRoom.lua/xml,
-- so the lobby stays vanilla (or Multiplayer Helper's) with all its own buttons intact.
-- Wrapped in pcall so it can never break the game's own script load.
-------------------------------------------------------------------------------

local function POCD_BootstrapRun()

	local cid = nil;
	pcall(function() if ContextPtr then cid = ContextPtr:GetID(); end end);
	if cid ~= "StagingRoom" and cid ~= "AdvancedSetup" and cid ~= "HostGame" then return; end
	if POCD_BootstrapInstalledInThisContext then return; end
	POCD_BootstrapInstalledInThisContext = true;

	local function Log(m) print("[POCD][Boot:" .. tostring(cid) .. "] " .. tostring(m)); end

	local function IsChainVisible(ctrl)
		if ctrl == nil then return false; end
		local cur, depth = ctrl, 0;
		while cur ~= nil and depth < 8 do
			local hidden = true;
			pcall(function() hidden = cur:IsHidden(); end);
			if hidden then return false; end
			local nxt = nil;
			pcall(function() nxt = cur:GetParent(); end);
			cur = nxt;
			depth = depth + 1;
		end
		return true;
	end

	-- Shared one-time wrappers on Network launch entry points (once per frontend process).
	pcall(function()
		if type(Network) ~= "table" then Log("Network is not a table"); return; end
		Log("Network wrapper state: LaunchGame type=" .. tostring(type(Network.LaunchGame)) .. " alreadyWrapped=" .. tostring(Network.POCD_OrigLaunchGame ~= nil));
		if type(Network.LaunchGame) == "function" and Network.POCD_OrigLaunchGame == nil then
			Network.POCD_OrigLaunchGame = Network.LaunchGame;
			Network.LaunchGame = function(...)
				print("[POCD][Boot] Network.LaunchGame intercepted");
				pcall(function() if PocdDraftActive() then PocdBeforeLaunch("Network.LaunchGame"); end end);
				return Network.POCD_OrigLaunchGame(...);
			end
		end
		if type(Network.HostGame) == "function" and Network.POCD_OrigHostGame == nil then
			Network.POCD_OrigHostGame = Network.HostGame;
			Network.HostGame = function(...)
				print("[POCD][Boot] Network.HostGame intercepted");
				pcall(function() if PocdDraftActive() then PocdBeforeLaunch("Network.HostGame"); end end);
				return Network.POCD_OrigHostGame(...);
			end
		end
		Log("after wrap: POCD_OrigLaunchGame=" .. tostring(Network.POCD_OrigLaunchGame ~= nil) .. " POCD_OrigHostGame=" .. tostring(Network.POCD_OrigHostGame ~= nil));
	end);

	local layerHandle = nil;
	local banDirty = false;
	local function EV(name) return LuaEvents["POCD_" .. name .. "_" .. cid]; end

	pcall(function()
		EV("ParentPick").Add(function(playerId, cat, value)
			local ok, err = pcall(PocdApplyMenuPick, playerId, cat, value);
			if not ok then Log("ParentPick failed: " .. tostring(err)); end
			pcall(function() EV("LayerRowsDirty")(); end);
		end);
		EV("ParentSortBanRow").Add(function(btn, stack, sortingMap)
			if btn == nil or stack == nil then return; end
			pcall(function()
				local smap = (type(sortingMap) == "table" and sortingMap) or (type(g_SortingMap) == "table" and g_SortingMap) or nil;
				local lp2Sort = nil;
				local minAbove = nil;
				local inStack, btnPos, lp2Pos = false, nil, nil;
				local children = stack:GetChildren() or {};
				for i, c in ipairs(children) do
					if c == btn then inStack = true; btnPos = i; end
					local p = smap and smap[tostring(c)] or nil;
					if type(p) == "table" then
						if p.ParameterId == "LeaderPool2" then
							lp2Pos = i;
							if type(p.SortIndex) == "number" then lp2Sort = p.SortIndex; end
						end
					end
				end
				if smap then
					for _, p in pairs(smap) do
						if type(p) == "table" then
							if p.ParameterId == "LeaderPool2" and type(p.SortIndex) == "number" then lp2Sort = lp2Sort or p.SortIndex; end
							if type(p.SortIndex) == "number" and lp2Sort ~= nil and p.SortIndex > lp2Sort then
								if minAbove == nil or p.SortIndex < minAbove then minAbove = p.SortIndex; end
							end
						end
					end
				end
				lp2Sort = lp2Sort or 222;
				local mySort = lp2Sort + 0.5;
				if minAbove ~= nil and (minAbove - lp2Sort) > 0 and (minAbove - lp2Sort) < 1 then
					mySort = lp2Sort + (minAbove - lp2Sort) * 0.5;
				end
				local existing = smap and smap[tostring(btn)] or nil;
				local alreadyPlaced = inStack and lp2Pos ~= nil and btnPos == lp2Pos + 1 and type(existing) == "table" and existing.ParameterId == "POCD_BanRow";
				if alreadyPlaced then return; end
				if smap then
					smap[tostring(btn)] = { SortIndex = mySort, Name = "POCD_BanRow", ParameterId = "POCD_BanRow" };
				end
				if not inStack then
					pcall(function() btn:ChangeParent(stack); end);
				end
				local sortFn = function(a, b)
					local ap = smap and smap[tostring(a)] or nil;
					local bp = smap and smap[tostring(b)] or nil;
					if ap == nil and bp ~= nil then
						return true;
					elseif ap == nil and bp == nil then
						return tostring(a) < tostring(b);
					elseif ap ~= nil and bp == nil then
						return false;
					else
						if (ap.SortIndex or 0) ~= (bp.SortIndex or 0) then return (ap.SortIndex or 0) < (bp.SortIndex or 0); end
						return tostring(ap.Name or "") < tostring(bp.Name or "");
					end
				end;
				stack:SortChildren(sortFn);
				pcall(function() stack:CalculateSize(); stack:ReprocessAnchoring(); end);
				pcall(function() if Controls.ParametersStack then Controls.ParametersStack:CalculateSize(); Controls.ParametersStack:ReprocessAnchoring(); end end);
				pcall(function() if Controls.ParametersScrollPanel and Controls.ParametersScrollPanel.CalculateInternalSize then Controls.ParametersScrollPanel:CalculateInternalSize(); end end);
				Log("ban row placed after LeaderPool2 (SortIndex " .. tostring(mySort) .. ")");
			end);
		end);
		EV("ParentApplyBans").Add(function()
			pcall(PocdEnforceBansOnOwnedSlots);
			pcall(function() PocdHostWriteBits("bans applied"); end);
		end);
	end);

	local function TryLoadLayerContext(parentControl)
		if parentControl == nil then
			Log("no parent control for layer context");
			return nil;
		end
		local paths = {};
		local seen = {};
		local function addPath(p)
			if type(p) == "string" and p ~= "" and not seen[p] then
				seen[p] = true;
				table.insert(paths, p);
			end
		end

		local okUI, uis = pcall(function() return Modding.GetUserInterfaces("POCD_Lobby"); end);
		Log("GetUserInterfaces('POCD_Lobby') ok=" .. tostring(okUI) .. " count=" .. tostring(type(uis) == "table" and #uis or 0));
		if okUI and type(uis) == "table" then
			for _, u in ipairs(uis) do
				addPath(u.ContextPath);
				if type(u.Path) == "string" then
					addPath(u.Path);
					addPath(u.Path:gsub("%.xml$", ""));
				end
			end
		end
		local reordered = { "UI/POCD_LobbyLayer" };
		local seenR = { ["UI/POCD_LobbyLayer"] = true };
		for _, p in ipairs(paths) do
			if not seenR[p] then seenR[p] = true; table.insert(reordered, p); end
		end
		paths = reordered;

		for _, p in ipairs(paths) do
			pcall(function() GameConfiguration.SetValue("POCD_LAYER_CH", cid); end);
			local ok, res = pcall(function() return ContextPtr:LoadNewContext(p, parentControl, "POCD_LobbyLayer_" .. cid, false); end);
			pcall(function() GameConfiguration.SetValue("POCD_LAYER_CH", nil); end);
			Log("LoadNewContext('" .. tostring(p) .. "') ok=" .. tostring(ok) .. " res=" .. tostring(res));
			if ok and res ~= nil then return res, p; end
		end
		return nil;
	end

	local function SendRefsAndBind(refs)
		if layerHandle == nil then return false; end
		refs.Handle = layerHandle;
		refs.Cid = cid;
		pcall(function() EV("LayerBind")(refs); end);
		return true;
	end

	local function FindChild(ctrl, wantId, depth)
		if ctrl == nil or (depth or 0) > 5 then return nil; end
		local ok, kids = pcall(function() return ctrl:GetChildren(); end);
		if not ok or type(kids) ~= "table" then return nil; end
		for _, k in ipairs(kids) do
			local okId, kid = pcall(function() return k:GetID(); end);
			if okId and kid == wantId then return k; end
		end
		for _, k in ipairs(kids) do
			local r = FindChild(k, wantId, (depth or 0) + 1);
			if r ~= nil then return r; end
		end
		return nil;
	end

	if cid == "StagingRoom" then

		local function ApplySecretLeaderVisual(entry)
			if type(entry) ~= "table" or entry.PlayerPullDown == nil then return; end
			local pid = entry.POCD_PlayerId;
			if pid == nil then return; end
			local ok, hidden = pcall(PocdIsHidden, pid, "L");
			if ok and hidden then
				pcall(function()
					local scroll = entry.ScrollText or FindChild(entry.PlayerPullDown, "ScrollText", 0);
					if scroll then scroll:SetText(Locale.Lookup("LOC_RANDOM_LEADER")); end
				end);
			end
		end

		local origGetEntry = GetPlayerEntry;
		local origUpdateEntry = UpdatePlayerEntry;
		local origUpdateAllEntries = UpdateAllPlayerEntries;
		local origSetLocalReady = SetLocalReady;
		local installDone = false;
		local uiBatching = false;
		local uiDirtyIds = {};
		local uiDirtyAll = false;

		local function FlushBatchedRows()
			if uiDirtyAll and type(origUpdateAllEntries) == "function" then
				pcall(origUpdateAllEntries);
			else
				for id, _ in pairs(uiDirtyIds) do
					pcall(origUpdateEntry, id);
					local e = origGetEntry and origGetEntry(id) or nil;
					if type(e) == "table" then pcall(ApplySecretLeaderVisual, e); end
				end
			end
			uiDirtyIds = {};
			uiDirtyAll = false;
			pcall(function() EV("LayerBatchRows")(CollectRows()); end);
		end
		local bitsSeqLast = nil;
		pcall(function()
			local s = GameConfiguration.GetValue("POCD_BITS_SEQ");
			bitsSeqLast = (type(s) == "number") and s or 0;
		end);

		local function AttachLeaderDriver(playerId, entry)
			if entry == nil then return; end
			entry.POCD_PlayerId = playerId;
			pcall(function()
				local parameters = GetPlayerParameters(playerId);
				if parameters == nil then parameters = CreatePlayerParameters(playerId); end
				if parameters == nil then return; end
				parameters.POCD_CurrentEntry = entry;
				if not parameters.POCD_LeaderDriverAdded then
					parameters.POCD_LeaderDriverAdded = true;
					local controls = parameters.Controls["PlayerLeader"];
					if controls == nil then controls = {}; parameters.Controls["PlayerLeader"] = controls; end
					table.insert(controls, {
						UpdateValue = function(v)
							local e = parameters.POCD_CurrentEntry;
							if e ~= nil then pcall(ApplySecretLeaderVisual, e); end
						end,
						UpdateValues = function() end,
						SetEnabled = function() end,
					});
				end
			end);
		end

		local function CollectRows()
			local rows = {};
			local ids = {};
			pcall(function() ids = GameConfiguration.GetParticipatingPlayerIDs(); end);
			for _, id in ipairs(ids) do
				local cfg = PlayerConfigurations[id];
				if PocdIsMajorSlot(cfg) then
					local okE, entry = pcall(function() return origGetEntry(id); end);
					if okE and type(entry) == "table" then
						table.insert(rows, { Id = id, Entry = entry });
						AttachLeaderDriver(id, entry);
					end
				end
			end
			return rows;
		end

		local function Install()
			if installDone then return true; end
			if type(GetPlayerEntry) ~= "function" or type(UpdatePlayerEntry) ~= "function"
				or type(SetLocalReady) ~= "function" or type(StartLaunchCountdown) ~= "function" then
				return false;
			end
			origGetEntry = GetPlayerEntry;
			origUpdateEntry = UpdatePlayerEntry;
			origSetLocalReady = SetLocalReady;
			installDone = true;

			GetPlayerEntry = function(playerId)
				local entry = origGetEntry(playerId);
				if type(entry) == "table" then
					AttachLeaderDriver(playerId, entry);
					pcall(function() EV("LayerRowReady")(playerId, entry); end);
				end
				return entry;
			end

			UpdatePlayerEntry = function(playerId)
				if uiBatching then
					uiDirtyIds[playerId] = true;
					return;
				end
				origUpdateEntry(playerId);
				local entry = origGetEntry(playerId);
				if type(entry) == "table" then
					AttachLeaderDriver(playerId, entry);
					pcall(ApplySecretLeaderVisual, entry);
					pcall(function() EV("LayerRowReady")(playerId, entry); end);
				end
			end

			if type(UpdateAllPlayerEntries) == "function" then
				origUpdateAllEntries = UpdateAllPlayerEntries;
				UpdateAllPlayerEntries = function(...)
					if uiBatching then
						uiDirtyAll = true;
						return;
					end
					origUpdateAllEntries(...);
					pcall(function() EV("LayerBatchRows")(CollectRows()); end);
				end
			end

			SetLocalReady = function(newReady)
				if PocdDraftActive() then
					local okS, seq = pcall(GameConfiguration.GetValue, "POCD_BITS_SEQ");
					if okS and type(seq) == "number" then
						local bitsOnly = (bitsSeqLast ~= nil and seq ~= bitsSeqLast);
						bitsSeqLast = seq;
						if newReady == false and bitsOnly then
							Log("bits-only settings change: local player stays ready");
							return;
						end
					end
					local localId = nil;
					pcall(function() localId = Network.GetLocalPlayerID(); end);
					if localId ~= nil then
						uiBatching = true;
						uiDirtyIds = {};
						uiDirtyAll = false;
						if newReady == true then pcall(PocdResolveRandoms, localId); else pcall(PocdRevertRandoms, localId); end
						uiBatching = false;
						pcall(FlushBatchedRows);
						pcall(function() PocdHostWriteBits("ready rolls"); end);
					end
				end
				return origSetLocalReady(newReady);
			end

			local origStartCountdown = StartLaunchCountdown;
			StartLaunchCountdown = function(...)
				pcall(PocdBeforeLaunch, "countdown");
				return origStartCountdown(...);
			end

			EV("ParentTimer").Add(function()
				if ContextPtr and ContextPtr:IsHidden() then return; end
				pcall(function()
					if PocdDraftActive() then pcall(PocdMarkUI); end
				end);
			end);

			EV("QueryRows").Add(function()
				if ContextPtr and ContextPtr:IsHidden() then return; end
				pcall(function() EV("LayerBatchRows")(CollectRows()); end);
			end);

			Log("StagingRoom hooks installed");
			return true;
		end

		local parentCtrl = Controls.TooltipContainer or Controls.MainWindow;
		local function EnsureLayer()
			if layerHandle ~= nil then return true; end
			layerHandle = TryLoadLayerContext(parentCtrl);
			if layerHandle ~= nil then
				SendRefsAndBind({
					Kind = "StagingRoom",
					RootWindow = Controls.MainWindow,
					MainWindow = Controls.MainWindow,
					TooltipContainer = Controls.TooltipContainer,
					PlayerListStack = Controls.PlayerListStack,
					InfoTabs = Controls.InfoTabs,
					ShellTabs = Controls.ShellTabs,
					GameSummaryStack = Controls.GameSummaryStack,
					PrimaryParametersStack = Controls.PrimaryParametersStack,
					SecondaryParametersStack = Controls.SecondaryParametersStack,
				});
			end
			return layerHandle ~= nil;
		end

		local frames = 0;
		ContextPtr:SetUpdate(function()
			frames = frames + 1;
			pcall(Install);
			local vis = true;
			pcall(function() vis = not ContextPtr:IsHidden(); end);
			if vis and (frames == 1 or frames % 15 == 0) then pcall(EnsureLayer); end
			if (installDone and layerHandle ~= nil and vis) or frames > 9000 then
				pcall(function() ContextPtr:ClearUpdate(); end);
			end
		end);

	elseif cid == "AdvancedSetup" then

		local lastSPLogKey = nil;
		local function CollectSPRows()
			local player_ids = {};
			pcall(function() player_ids = GameConfiguration.GetParticipatingPlayerIDs() or {}; end);
			if #player_ids == 0 then
				for id = 0, 23 do if PlayerConfigurations[id] ~= nil then table.insert(player_ids, id); end end
			end
			local humanId = nil;
			for _, id in ipairs(player_ids) do
				local cfg = PlayerConfigurations[id];
				if cfg ~= nil then
					local okS, st = pcall(function() return cfg:GetSlotStatus(); end);
					if okS and st == SlotStatus.SS_TAKEN then humanId = id; break; end
				end
			end
			if humanId == nil then
				if PlayerConfigurations[0] ~= nil then humanId = 0; else humanId = player_ids[1]; end
			end
			local nonLocalIds = {};
			for _, id in ipairs(player_ids) do if id ~= humanId then table.insert(nonLocalIds, id); end end

			local slotControls = {};
			pcall(function()
				local kids = Controls.NonLocalPlayersSlotStack and Controls.NonLocalPlayersSlotStack:GetChildren() or {};
				for _, k in ipairs(kids) do
					local pd = FindChild(k, "PlayerPullDown", 0);
					if pd ~= nil then table.insert(slotControls, { Root = k, PullDown = pd }); end
				end
			end);

			local rows = {};
			if humanId ~= nil then table.insert(rows, { Id = humanId, IsLocalHuman = true }); end
			local nPairs = math.min(#nonLocalIds, #slotControls);
			for i = 1, nPairs do
				local id, sc = nonLocalIds[i], slotControls[i];
				table.insert(rows, { Id = id, RowRoot = sc.Root, PullDown = sc.PullDown });
			end
			local basicVisible = true;
			pcall(function()
				if Controls.AdvancedOptionsWindow ~= nil then basicVisible = Controls.AdvancedOptionsWindow:IsHidden(); end
			end);
			local logKey = tostring(humanId) .. "|" .. tostring(#rows) .. "|" .. tostring(#nonLocalIds) .. "|" .. tostring(#slotControls) .. "|" .. tostring(basicVisible);
			if logKey ~= lastSPLogKey then
				lastSPLogKey = logKey;
				Log("SP CollectSPRows: humanId=" .. tostring(humanId) .. " nIds=" .. tostring(#player_ids) .. " pairs=" .. tostring(nPairs) .. " slotCtrls=" .. tostring(#slotControls) .. " basic=" .. tostring(basicVisible));
			end
			return rows, humanId, basicVisible;
		end

		local function SendBatch()
			local rows, humanId, basicVisible = CollectSPRows();
			pcall(function() EV("LayerBatchRows")({ Kind = "AdvancedSetup", Rows = rows, HumanId = humanId, IsBasicView = basicVisible }); end);
		end

		local parentCtrl = Controls.MainWindow or Controls.OptionsSection;
		local function EnsureLayer()
			if layerHandle ~= nil then return true; end
			layerHandle = TryLoadLayerContext(parentCtrl);
			if layerHandle ~= nil then
				SendRefsAndBind({
					Kind = "AdvancedSetup",
					RootWindow = Controls.MainWindow,
					MainWindow = Controls.MainWindow,
					OptionsSection = Controls.OptionsSection,
					PrimaryParametersStack = Controls.PrimaryParametersStack,
					SecondaryParametersStack = Controls.SecondaryParametersStack,
					NonLocalSlotStack = Controls.NonLocalPlayersSlotStack,
					LocalPulldownAdv = Controls.Advanced_LocalPlayerPulldown,
					LocalPulldownBasic = Controls.Basic_LocalPlayerPulldown,
					LocalColorAdv = Controls.Advanced_LocalColorPullDown,
					OptionsStack = Controls.ParametersStack or Controls.PrimaryParametersStack,
					SortingMap = (type(g_SortingMap) == "table") and g_SortingMap or nil,
				});
			end
			return layerHandle ~= nil;
		end

		local installed = false;
		local frames = 0;
		ContextPtr:SetUpdate(function()
			frames = frames + 1;
			pcall(function()
				if not installed and Controls ~= nil and Controls.NonLocalPlayersSlotStack ~= nil and type(OnStartButton) == "function" then
					installed = true;


					EV("QueryRows").Add(function()
						if ContextPtr and ContextPtr:IsHidden() then return; end
						SendBatch();
					end);
					local lastViewSig = nil;
					EV("ParentTimer").Add(function()
						if ContextPtr and ContextPtr:IsHidden() then return; end
						local bv = true;
						pcall(function() if Controls.AdvancedOptionsWindow then bv = Controls.AdvancedOptionsWindow:IsHidden(); end end);
						local nk = 0;
						pcall(function() nk = #(Controls.NonLocalPlayersSlotStack:GetChildren() or {}); end);
						local sig = tostring(bv) .. "|" .. tostring(nk);
						if sig ~= lastViewSig then
							lastViewSig = sig;
							SendBatch();
						end
					end);
					Log("AdvancedSetup hooks installed");
				end
			end);
			local vis = true;
			pcall(function() vis = not ContextPtr:IsHidden(); end);
			if vis and (frames == 2 or (frames % 15 == 0 and layerHandle == nil)) then pcall(EnsureLayer); end
			if (installed and layerHandle ~= nil and vis) or frames > 9000 then
				pcall(function() ContextPtr:ClearUpdate(); end);
			end
		end);

	elseif cid == "HostGame" then

		local function EnsureHostLayer()
			if layerHandle ~= nil then return true; end
			if Controls == nil or Controls.MainWindow == nil then return false; end
			layerHandle = TryLoadLayerContext(Controls.MainWindow);
			if layerHandle ~= nil then
				SendRefsAndBind({
					Kind = "HostGame",
					RootWindow = Controls.MainWindow,
					MainWindow = Controls.MainWindow,
					PrimaryParametersStack = Controls.PrimaryParametersStack,
					SecondaryParametersStack = Controls.SecondaryParametersStack,
					SortingMap = (type(g_SortingMap) == "table") and g_SortingMap or nil,
				});
			end
			return layerHandle ~= nil;
		end

		EV("QueryRows").Add(function() end);
		EV("ParentTimer").Add(function() end);

		local hgFrames = 0;
		ContextPtr:SetUpdate(function()
			hgFrames = hgFrames + 1;
			local vis = true;
			pcall(function() vis = not ContextPtr:IsHidden(); end);
			if vis and (hgFrames == 2 or hgFrames % 15 == 0) then pcall(EnsureHostLayer); end
			if layerHandle ~= nil or hgFrames > 3600 then
				pcall(function() ContextPtr:ClearUpdate(); end);
			end
		end);
	end
end

local okBoot, errBoot = pcall(POCD_BootstrapRun);
if not okBoot then print("[POCD] bootstrap outer error: " .. tostring(errBoot)); end

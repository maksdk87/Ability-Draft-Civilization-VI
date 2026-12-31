-------------------------------------------------------------------------------
-- Ability Draft 0.2.0: external UI layer (own XML/Lua context loaded via LoadNewContext).
-- Draws the 5 draft menus into player rows of vanilla or Multiplayer Helper's StagingRoom
-- and of single-player AdvancedSetup, plus one "Bans" button opening a 6-tab ban window.
-- Never replaces StagingRoom.lua/xml; MPH buttons and controls stay untouched.
-------------------------------------------------------------------------------

include( "InstanceManager" );
include( "PlayerSetupLogic" );	-- brings POCD_Common, GetPlayerInfo, DisplayCivLeaderToolTip, parameters helpers

local HOST_CID = nil;
pcall(function()
	HOST_CID = GameConfiguration.GetValue("POCD_LAYER_CH");
	GameConfiguration.SetValue("POCD_LAYER_CH", nil);
end);
HOST_CID = (type(HOST_CID) == "string" and HOST_CID ~= "") and HOST_CID or "StagingRoom";
local function EV(name) return LuaEvents["POCD_" .. name .. "_" .. HOST_CID]; end
local TAG = "[POCD][Layer:" .. tostring(HOST_CID) .. "] ";
local function Log(m) print(TAG .. tostring(m)); end
local function Try(label, f, ...)
	local ok, err = pcall(f, ...);
	if not ok then Log(label .. " failed: " .. tostring(err)); end
	return ok;
end

local function ScreenSize()
	local w, h = 1920, 1080;
	pcall(function() w, h = UIManager:GetScreenSizeVal(); end);
	return (type(w) == "number" and w or 1920), (type(h) == "number" and h or 1080);
end

local function SetIcon(image, icon, fallback)
	if image == nil then return; end
	local ok, res = pcall(function() return image:SetIcon(icon or fallback); end);
	if (not ok or res == false) and fallback ~= nil then pcall(function() image:SetIcon(fallback); end); end
end

local function Origin(control)
	local sx, sy = control:GetScreenOffset();
	return sx - control:GetOffsetX(), sy - control:GetOffsetY();
end

local function FindChildById(ctrl, wantId, depth)
	if ctrl == nil or (depth or 0) > 6 then return nil; end
	local ok, kids = pcall(function() return ctrl:GetChildren(); end);
	if not ok or type(kids) ~= "table" then return nil; end
	for _, k in ipairs(kids) do
		local okId, kid = pcall(function() return k:GetID(); end);
		if okId and kid == wantId then return k; end
	end
	for _, k in ipairs(kids) do
		local r = FindChildById(k, wantId, (depth or 0) + 1);
		if r ~= nil then return r; end
	end
	return nil;
end

local function SetButtonLabel(btn, tag)
	if btn == nil then return; end
	local ok = pcall(function() btn:LocalizeAndSetText(tag); end);
	if not ok then pcall(function() btn:SetText(Locale.Lookup(tag)); end); end
end

local function LocText(s)
	if s == nil then return ""; end
	s = tostring(s);
	if string.sub(s, 1, 4) == "LOC_" then
		local ok, r = pcall(Locale.Lookup, s);
		if ok and r then return r; end
	end
	return s;
end

-------------------------------------------------------------------------------
-- Info flyout (same layout/measure logic proven in 0.1.x)
-------------------------------------------------------------------------------
local m_CivTooltip = {};
ContextPtr:BuildInstanceForControl("CivToolTip", m_CivTooltip, Controls.PocdTipContainer);
m_CivTooltip.UniqueIconIM = InstanceManager:new("IconInfoInstance", "Top", m_CivTooltip.InfoStack);
m_CivTooltip.HeaderIconIM = InstanceManager:new("IconInstance", "Top", m_CivTooltip.InfoStack);
m_CivTooltip.CivHeaderIconIM = InstanceManager:new("CivIconInstance", "Top", m_CivTooltip.InfoStack);
m_CivTooltip.HeaderIM = InstanceManager:new("HeaderInstance", "Top", m_CivTooltip.InfoStack);

local m_pocdTipToken = nil;
local m_pocdTipAnchors = nil;
local m_pocdTipFrames = 0;

local function PocdTipMeasure()
	for _, im in ipairs({ m_CivTooltip.UniqueIconIM, m_CivTooltip.HeaderIconIM, m_CivTooltip.CivHeaderIconIM }) do
		for _, inst in ipairs((im and im.m_AllocatedInstances) or {}) do
			if inst.TextStack ~= nil and inst.Top ~= nil then
				inst.TextStack:CalculateSize();
				inst.Top:SetSizeY(math.max(50, inst.TextStack:GetSizeY() + 2));
			end
		end
	end
	m_CivTooltip.InfoStack:CalculateSize();
	m_CivTooltip.InfoStack:ReprocessAnchoring();
	return m_CivTooltip.InfoStack:GetSizeY();
end

local function PocdTipPlace(xAnchor, yAnchor)
	local tip = Controls.PocdTipContainer;
	local sw, sh = ScreenSize();
	local h = math.floor(PocdTipMeasure() + 70);
	h = math.max(80, math.min(h, sh - 40));
	local w = 420;
	tip:SetSizeVal(w, h);
	if m_CivTooltip.CivToolTipAlpha then m_CivTooltip.CivToolTipAlpha:SetSizeVal(w, h); end
	if m_CivTooltip.CivToolTipSlide then m_CivTooltip.CivToolTipSlide:SetSizeVal(w, h); end
	if m_CivTooltip.PocdTipGrid then m_CivTooltip.PocdTipGrid:SetSizeVal(w, h); end
	m_CivTooltip.InfoScrollPanel:SetSizeVal(w - 12, h - 25);
	m_CivTooltip.InfoScrollPanel:CalculateSize();

	local ox, oy = Origin(tip);
	local ax, ay = xAnchor:GetScreenOffset();
	local aw = xAnchor:GetSizeX();
	local _, by = yAnchor:GetScreenOffset();
	local x = ax + aw + 4;
	if x + w > sw - 4 then x = ax - w - 4; end
	if x < 4 then x = 4; end
	local y = by - 4;
	if y + h > sh - 8 then y = sh - h - 8; end
	if y < 8 then y = 8; end
	tip:SetOffsetVal(x - ox, y - oy);
end

local function PocdTipTick()
	m_pocdTipFrames = m_pocdTipFrames - 1;
	if m_pocdTipAnchors ~= nil and Controls.PocdTipContainer ~= nil and not Controls.PocdTipContainer:IsHidden() then
		Try("flyout", PocdTipPlace, m_pocdTipAnchors[1], m_pocdTipAnchors[2]);
	end
	if m_pocdTipFrames <= 0 and Controls.PocdTipTicker ~= nil then
		Controls.PocdTipTicker:ClearAnimCallback();
	end
end

local function PocdTipShow(token, info, tooltipControls, xAnchor, yAnchor)
	if info == nil or Controls.PocdTipContainer == nil then return; end
	tooltipControls = tooltipControls or m_CivTooltip;
	m_pocdTipToken = token;
	m_pocdTipAnchors = { xAnchor, yAnchor or xAnchor };
	Controls.PocdTipContainer:SetHide(false);
	DisplayCivLeaderToolTip(info, tooltipControls, false);
	Try("flyout", PocdTipPlace, xAnchor, yAnchor or xAnchor);
	if Controls.PocdTipTicker ~= nil then
		m_pocdTipFrames = 4;
		Controls.PocdTipTicker:RegisterAnimCallback(PocdTipTick);
	end
end

local function PocdTipHide(token, tooltipControls)
	if token ~= nil and m_pocdTipToken ~= token then return; end
	m_pocdTipToken = nil;
	m_pocdTipAnchors = nil;
	pcall(DisplayCivLeaderToolTip, {}, tooltipControls or m_CivTooltip, true);
	if Controls.PocdTipContainer ~= nil then Controls.PocdTipContainer:SetHide(true); end
	if Controls.PocdTipTicker ~= nil then Controls.PocdTipTicker:ClearAnimCallback(); end
end

-------------------------------------------------------------------------------
-- Shared picker list
-------------------------------------------------------------------------------
local m_pocdPickerIM = nil;
local m_pocdPickerOpen = false;

local function PocdPickerClose()
	if Controls.PocdPickerRoot == nil then return; end
	if m_pocdPickerOpen then Log("picker closed"); PocdTipHide(nil); end
	m_pocdPickerOpen = false;
	Controls.PocdPickerRoot:SetHide(true);
	if m_pocdPickerIM ~= nil then m_pocdPickerIM:ResetInstances(); end
end

local function PocdPickerOpen(anchor, items)
	PocdPickerClose();
	if Controls.PocdPickerRoot == nil or #items == 0 then return; end
	if m_pocdPickerIM == nil then
		m_pocdPickerIM = InstanceManager:new("PocdPickerEntry", "Button", Controls.PocdPickerStack);
	end
	Controls.PocdPickerRoot:SetHide(false);
	m_pocdPickerOpen = true;

	local maxText, selectedIndex = 0, nil;
	local insts = {};
	for i, item in ipairs(items) do
		local inst = m_pocdPickerIM:GetInstance();
		insts[i] = inst;
		if item.Icon ~= nil then
			inst.IconBox:SetHide(false);
			inst.Icon:SetSizeVal(item.IconSize or 34, item.IconSize or 34);
			SetIcon(inst.Icon, item.Icon, "ICON_CIVILIZATION_UNKNOWN");
			inst.Text:SetOffsetX(46);
		else
			inst.IconBox:SetHide(true);
			inst.Text:SetOffsetX(12);
		end
		inst.Text:SetText(item.Text or "");
		pcall(function() inst.Text:SetAlpha(item.Disabled and 0.45 or 1); end);
		maxText = math.max(maxText, inst.Text:GetOffsetX() + inst.Text:GetSizeX());
		inst.Button:SetDisabled(item.Disabled == true);
		inst.Button:SetToolTipString(item.ToolTip);
		pcall(function() inst.Button:SetSelected(item.Selected == true); end);
		if item.Selected then selectedIndex = i; end

		local token = {};
		inst.Button:RegisterCallback(Mouse.eMouseEnter, function()
			if item.Tip == nil and item.MakeTip ~= nil then item.Tip = item.MakeTip(); end
			if item.Tip ~= nil then PocdTipShow(token, item.Tip, m_CivTooltip, Controls.PocdPickerPanel, inst.Button); end
		end);
		inst.Button:RegisterCallback(Mouse.eMouseExit, function() PocdTipHide(token); end);
		inst.Button:RegisterCallback(Mouse.eLClick, function()
			if item.Disabled then return; end
			PocdPickerClose();
			if item.OnPick ~= nil then Try("pick", item.OnPick); end
		end);
	end

	local sw, sh = ScreenSize();
	local entryW = math.max(180, math.min(maxText + 22, 500));
	for _, inst in ipairs(insts) do inst.Button:SetSizeX(entryW); end
	Controls.PocdPickerStack:CalculateSize();
	local stackH = Controls.PocdPickerStack:GetSizeY();
	local maxH = math.max(200, math.min(math.floor(sh * 0.62), 540));
	local visibleH = math.min(stackH, maxH);
	local scrollW = entryW + ((stackH > visibleH) and 18 or 0);
	Controls.PocdPickerScroll:SetSizeVal(scrollW, visibleH);
	pcall(function() Controls.PocdPickerBar:SetSizeY(visibleH); end);
	Controls.PocdPickerPanel:SetSizeVal(scrollW + 10, visibleH + 14);
	Controls.PocdPickerScroll:CalculateSize();

	local panelW, panelH = scrollW + 10, visibleH + 14;
	local rx, ry = Origin(Controls.PocdPickerPanel);
	local ax, ay = anchor:GetScreenOffset();
	local ah = anchor:GetSizeY();
	local x = ax;
	if x + panelW > sw - 6 then x = sw - 6 - panelW; end
	if x < 6 then x = 6; end
	local y = ay + ah + 2;
	if y + panelH > sh - 6 then
		local above = ay - panelH - 2;
		if above >= 6 then y = above; else y = math.max(6, sh - 6 - panelH); end
	end
	Controls.PocdPickerPanel:SetOffsetVal(x - rx, y - ry);
	Log("picker opened items=" .. tostring(#items) .. " screenXY=" .. tostring(math.floor(x)) .. "," .. tostring(math.floor(y)) .. " size=" .. tostring(math.floor(panelW)) .. "x" .. tostring(math.floor(panelH)));

	pcall(function()
		local ratio = 0;
		if selectedIndex ~= nil and stackH > visibleH then
			local target = (selectedIndex - 1) * 45 - visibleH / 2 + 22;
			ratio = math.max(0, math.min(1, target / (stackH - visibleH)));
		end
		Controls.PocdPickerScroll:SetScrollValue(ratio);
	end);
end

if Controls.PocdPickerCatcher ~= nil then
	Controls.PocdPickerCatcher:RegisterCallback(Mouse.eLClick, PocdPickerClose);
	Controls.PocdPickerCatcher:RegisterCallback(Mouse.eRClick, PocdPickerClose);
end

-------------------------------------------------------------------------------
-- Parameters & opening one menu for a slot
-------------------------------------------------------------------------------
local function OpenMenuPickerFor(playerId, menu, anchorButton)
	local cfg = PlayerConfigurations[playerId];
	if cfg == nil then return; end
	local choices = PocdMenuChoicesFromDb(menu.Cat);
	local curVal = PocdReadPlayerValue(cfg, menu.Key);
	local items = {};
	for _, c in ipairs(choices) do
		local isRand = (c.IsRandom == true) or PocdIsRandomValue(c.Value);
		local val = c.Value;
		local selected = (curVal == val) or (isRand and (curVal == nil or curVal == "" or PocdIsRandomValue(curVal)));
		table.insert(items, {
			Icon = isRand and "ICON_CIVILIZATION_UNKNOWN" or (c.Icon or "ICON_CIVILIZATION_UNKNOWN"),
			IconSize = 32,
			Text = isRand and Locale.Lookup(menu.Random) or LocText(c.Caption or c.Name),
			IsRandom = isRand,
			MakeTip = (not isRand) and function() return PocdValueInfo(menu.Cat, { Value = val, Name = c.Caption or c.Name, Icon = c.Icon }).Tip; end or nil,
			Selected = selected,
			OnPick = function()
				pcall(function() EV("ParentPick")(playerId, menu.Cat, val); end);
				m_allDirty = true;
				pcall(function() EV("LayerRowsDirty")(); end);
			end,
		});
	end
	table.sort(items, function(a, b)
		if a.IsRandom ~= b.IsRandom then return a.IsRandom; end
		return tostring(a.Text) < tostring(b.Text);
	end);
	if #items == 0 then
		items = { { Icon = "ICON_CIVILIZATION_UNKNOWN", Text = Locale.Lookup(menu.Random), IsRandom = true, Selected = true, OnPick = function() end } };
	end
	PocdPickerOpen(anchorButton, items);
end

-------------------------------------------------------------------------------
-- Row widgets for the 5 menus
-------------------------------------------------------------------------------
local POCD_CATS_ORDER = { "C", "D", "B", "I", "U" };
local menuByCat = {};
for _, m in ipairs(POCD_MENUS) do menuByCat[m.Cat] = m; end

local m_rows = {};			-- keyed by playerId (latest entry per slot from host)
local m_setsByPD = {};		-- keyed by tostring(PlayerPullDown): at most ONE widget set per pulldown control
local m_banBtnInst = nil;	-- single ban row in settings stack after LeaderPool2 (HostGame / SP Advanced)
local m_refs = nil;
local m_kind = nil;
local m_isBasicView = true;

local function IsChainVisible(ctrl)
	if ctrl == nil then return false; end
	local cur, depth = ctrl, 0;
	while cur ~= nil and depth < 24 do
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

local function NewWidgetSet(parentControl)
	local ws = {};
	for _, cat in ipairs(POCD_CATS_ORDER) do
		local w = {};
		ContextPtr:BuildInstanceForControl("POCD_MenuButton", w, parentControl);
		w.Cat = cat;
		local menu = menuByCat[cat];
		w.Button:RegisterCallback(Mouse.eLClick, function()
			local pid = w.PocdPlayerId;
			Log("menu click player=" .. tostring(pid) .. " cat=" .. tostring(menu.Cat));
			if pid ~= nil and pid ~= -1 and w.Button ~= nil then
				Try("open menu", OpenMenuPickerFor, pid, menu, w.Button);
			end
		end);
		w.Button:RegisterCallback(Mouse.eMouseEnter, function()
			local pid = w.PocdPlayerId;
			if pid == nil or pid == -1 then return; end
			local disp = PocdCurrentMenuDisplay(pid, menu);
			if disp ~= nil and not disp.Random and disp.Tip ~= nil then
				PocdTipShow(w, disp.Tip, m_CivTooltip, w.Button, w.Button);
			end
		end);
		w.Button:RegisterCallback(Mouse.eMouseExit, function() PocdTipHide(w); end);
		table.insert(ws, w);
	end
	return ws;
end

local function HideWidgetSet(ws)
	if ws == nil then return; end
	for _, w in ipairs(ws) do
		w.PocdPlayerId = -1;
		pcall(function() if w.Button then w.Button:SetHide(true); end end);
	end
end

local function DestroyWidgetSet(ws)
	if ws == nil then return; end
	for _, w in ipairs(ws) do
		w.PocdPlayerId = -1;
		pcall(function() if w.Button then ContextPtr:DestroyChild(w.Button); end end);
	end
end

local function GetSetForPD(pd, parentControl)
	if pd == nil or parentControl == nil then return nil; end
	local key = tostring(pd);
	local set = m_setsByPD[key];
	if set ~= nil and set.parent ~= parentControl then
		DestroyWidgetSet(set.ws);
		m_setsByPD[key] = nil;
		set = nil;
	end
	if set == nil then
		set = { pd = pd, parent = parentControl, ws = NewWidgetSet(parentControl) };
		m_setsByPD[key] = set;
	end
	return set;
end

local m_origCtrlLayout = {};
local function RememberOrig(ctrl)
	if ctrl == nil then return; end
	local k = tostring(ctrl);
	if m_origCtrlLayout[k] == nil then
		local ok, x, y, sx, sy, h = pcall(function() return ctrl:GetOffsetX(), ctrl:GetOffsetY(), ctrl:GetSizeX(), ctrl:GetSizeY(), ctrl:IsHidden(); end);
		if ok and x ~= nil then m_origCtrlLayout[k] = { x = x, y = y, sx = sx, sy = sy, hidden = h }; end
	end
end

local function RestoreCtrl(ctrl)
	if ctrl == nil then return; end
	local o = m_origCtrlLayout[tostring(ctrl)];
	if o then pcall(function()
		ctrl:SetOffsetVal(o.x, o.y);
		ctrl:SetSizeVal(o.sx, o.sy);
		if o.hidden ~= nil then ctrl:SetHide(o.hidden); end
	end); end
end

local function RestorePosSizeOnly(ctrl)
	if ctrl == nil then return; end
	local o = m_origCtrlLayout[tostring(ctrl)];
	if o then pcall(function() ctrl:SetOffsetVal(o.x, o.y); ctrl:SetSizeVal(o.sx, o.sy); end); end
end

local function SetPulldownTextHidden(pd, hidden)
	if pd == nil then return; end
	-- Search both pd and its internal GridButton (ButtonData children live under GetButton())
	local seen = {};
	local function visit(root)
		if root == nil or seen[root] then return end;
		seen[root] = true;
		local ok, kids = pcall(function() return root:GetChildren(); end);
		if not ok or type(kids) ~= "table" then return end;
		for _, k in ipairs(kids) do
			local okId, kid = pcall(function() return k:GetID(); end);
			if okId and type(kid) == "string" and string.find(kid, "ScrollText", 1, true) then
				RememberOrig(k);
				pcall(function() k:SetHide(hidden); end);
			else
				visit(k);
			end
		end
	end
	visit(pd);
	pcall(function() visit(pd:GetButton()); end);
	if hidden then
		pcall(function() local b = pd:GetButton(); if b then b:LocalizeAndSetText(""); end end);
	end
end

local BTN_SIZE = 42

local function SetBasicPulldownNarrow(pd, narrow)
	if pd == nil then return; end
	local function findInPd(id)
		local c = FindChildById(pd, id, 0);
		if c == nil then
			local ok, b = pcall(function() return pd:GetButton(); end);
			if ok and b ~= nil then c = FindChildById(b, id, 0); end
		end
		return c;
	end
	local leaderIco = findInPd("Basic_LocalPlayerLeaderIcon");
	local civIco = findInPd("Basic_LocalPlayerCivIcon");
	local lCont = leaderIco ~= nil and leaderIco:GetParent() or nil;
	local cCont = civIco ~= nil and civIco:GetParent() or nil;
	if lCont ~= nil then RememberOrig(lCont); end
	if cCont ~= nil then RememberOrig(cCont); end
	if narrow then
		if cCont ~= nil and cCont ~= lCont then pcall(function() cCont:SetHide(true); end); end
		if lCont ~= nil then pcall(function() lCont:SetHide(false); lCont:SetOffsetVal(2, 2); end); end
		pcall(function() pd:SetSizeVal(50, pd:GetSizeY()); local b = pd:GetButton(); if b then b:SetSizeX(50); end end);
		SetPulldownTextHidden(pd, true);
	else
		if lCont ~= nil then RestoreCtrl(lCont); end
		if cCont ~= nil then RestoreCtrl(cCont); end
		SetPulldownTextHidden(pd, false);
	end
end;

local function DrawMenuIcons(ws, playerId, show, size, xs, y)
	for i, w in ipairs(ws) do
		w.PocdPlayerId = playerId;
		local menu = menuByCat[w.Cat];
		if w.Button then
			w.Button:SetHide(not show);
			if show then
				w.Button:SetSizeVal(size, size);
				w.Button:SetOffsetVal(xs[i] or 0, y or 0);
				w.Icon:SetSizeVal(size - 4, size - 4);
			end
		end
		if show then
			local disp = PocdCurrentMenuDisplay(playerId, menu);
			SetIcon(w.Icon, disp.Icon, "ICON_CIVILIZATION_UNKNOWN");
			if disp.Random then
				w.Button:SetToolTipString(LocText(menu.Title) .. ": " .. Locale.Lookup(menu.Random));
			else
				w.Button:SetToolTipString(nil);
			end
		end
	end
end

local function LayoutStagingNative(entry, active)
	if entry == nil or entry.PlayerPullDown == nil then return; end
	local pd = entry.PlayerPullDown;
	RememberOrig(pd);
	local origY = 1;
	local o = m_origCtrlLayout[tostring(pd)];
	if o then origY = o.y; end
	if not active then
		RestoreCtrl(pd);
		SetPulldownTextHidden(pd, false);
		RestorePosSizeOnly(entry.HandicapPullDown);
		return;
	end
	pcall(function()
		pd:SetOffsetVal(349, origY);
		pd:SetSizeVal(50, 46);
		local b = pd:GetButton();
		if b then b:SetSizeX(50); end
	end);
	SetPulldownTextHidden(pd, true);
	if entry.HandicapPullDown then
		local hp = entry.HandicapPullDown;
		RememberOrig(hp);
		local hpOrig = m_origCtrlLayout[tostring(hp)];
		local hpY = (hpOrig and hpOrig.y) or 7;
		pcall(function()
			hp:SetOffsetVal(624, hpY);
			hp:SetSizeVal(124, 34);
			local hb = hp:GetButton();
			if hb then hb:SetSizeX(124); end
		end);
	end
end

local function SyncStagingRow(rec, active)
	local entry = rec.entry;
	if entry == nil then return false; end
	local pd = entry.PlayerPullDown;
	if pd == nil then return false; end
	local parent = nil;
	pcall(function() parent = pd:GetParent(); end);
	if parent == nil then parent = entry.Root; end
	if parent == nil then return false; end
	local set = GetSetForPD(pd, parent);
	if set == nil then return false; end
	if not active then
		LayoutStagingNative(entry, false);
		HideWidgetSet(set.ws);
		return false;
	end
	LayoutStagingNative(entry, true);
	local show = true;
	local pdX, pdY = 349, 1;
	pcall(function() pdX = pd:GetOffsetX(); pdY = pd:GetOffsetY(); end);
	local bx = pdX + 56;	-- 50px pulldown + 6px gap
	local xs = { bx, bx + 43, bx + 86, bx + 129, bx + 172 };
	local y = pdY + 2;
	DrawMenuIcons(set.ws, rec.id, show, BTN_SIZE, xs, y);
	return show;
end

local function IsBasicPD(pd)
	if pd == nil then return false; end
	if m_refs and m_refs.LocalPulldownBasic and pd == m_refs.LocalPulldownBasic then return true; end
	local ok, id = pcall(function() return pd:GetID(); end);
	return ok and id == "Basic_LocalPlayerPulldown";
end

local function SyncSPRecord(rec, active)
	local pd = rec.pulldown;
	if pd == nil then return false; end
	local parent = nil;
	pcall(function() parent = pd:GetParent(); end);
	if parent == nil then return false; end
	RememberOrig(pd);
	local isBasic = (rec.isBasic == true);
	if not active then
		if IsBasicPD(pd) then SetBasicPulldownNarrow(pd, false); end
		RestorePosSizeOnly(pd);
		SetPulldownTextHidden(pd, false);
		local s = m_setsByPD[tostring(pd)];
		if s ~= nil then HideWidgetSet(s.ws); end
		return false;
	end
	local setParent = (isBasic and m_refs and m_refs.MainWindow) or parent;
	local set = GetSetForPD(pd, setParent);
	if set == nil then return false; end
	local pdX, pdY, pdW, pdH = 0, 0, 50, 50;
	pcall(function() pdX = pd:GetOffsetX(); pdY = pd:GetOffsetY(); pdW = pd:GetSizeX(); pdH = pd:GetSizeY(); end);
	local show = true;
	local xs = {};
	if isBasic then
		local o = m_origCtrlLayout[tostring(pd)];
		if o ~= nil then
			pcall(function() pd:SetOffsetVal(o.x, o.y); pd:SetSizeVal(o.sx, o.sy); local b = pd:GetButton(); if b then b:SetSizeX(o.sx); end end);
		end
		SetBasicPulldownNarrow(pd, true);
		local sx1 = pd:GetScreenOffset();
		local curW = pd:GetSizeX();
		local groupW = 50 + 6 + 4 * 43 + BTN_SIZE;
		local targetPdSX = (sx1 + curW / 2) - groupW / 2;
		pcall(function() pd:SetOffsetX(pd:GetOffsetX() + (targetPdSX - sx1)); end);
		local sx2, sy2 = pd:GetScreenOffset();
		pcall(function() pdH = pd:GetSizeY(); end);
		local ox, oy = Origin(setParent);
		for i = 0, 4 do xs[i + 1] = (sx2 + 56 + i * 43) - ox; end
		local y = (sy2 + math.max(0, math.floor((pdH - BTN_SIZE) / 2))) - oy;
		DrawMenuIcons(set.ws, rec.id, show, BTN_SIZE, xs, y);
	else
		pcall(function()
			pd:SetSizeVal(50, pd:GetSizeY());
			local b = pd:GetButton(); if b then b:SetSizeX(50); end
		end);
		SetPulldownTextHidden(pd, true);
		local bx = pdX + 56;
		for i = 0, 4 do xs[i + 1] = bx + i * 43; end
		local y = pdY + math.max(0, math.floor((pdH - BTN_SIZE) / 2));
		DrawMenuIcons(set.ws, rec.id, show, BTN_SIZE, xs, y);
	end
	return show;
end

local function SyncAllRows()
	local active = PocdDraftActive();
	local activeKeys = {};
	for id, rec in pairs(m_rows) do
		local pd = nil;
		if rec.kind == "SP" then
			pd = rec.pulldown;
		else
			pd = rec.entry and rec.entry.PlayerPullDown;
		end
		if pd ~= nil then
			activeKeys[tostring(pd)] = true;
			if active then
				if rec.kind == "SP" then Try("sync sp", SyncSPRecord, rec, true); else Try("sync sr", SyncStagingRow, rec, true); end
			else
				if rec.kind == "SP" then Try("sync sp off", SyncSPRecord, rec, false); else Try("sync sr off", SyncStagingRow, rec, false); end
			end
		end
	end
	-- Hide and restore widget sets belonging to pulldowns that are not active in this view right now
	for k, set in pairs(m_setsByPD) do
		if not activeKeys[k] or not active then
			HideWidgetSet(set.ws);
			if set.pd ~= nil then
				if IsBasicPD(set.pd) then pcall(SetBasicPulldownNarrow, set.pd, false); end
				pcall(function() RestorePosSizeOnly(set.pd); end);
				pcall(function() SetPulldownTextHidden(set.pd, false); end);
			end
		end
	end
end

-------------------------------------------------------------------------------
-- Ban window (6 tabs with checkboxes; check = enabled in draft, like vanilla wonder ban)
-------------------------------------------------------------------------------
local m_banOpen = false;
local m_banTab = "L";
local m_banEdit = {};			-- [cat][entity] = true when BANNED (unchecked)
local m_tabBtns = nil;
local m_banItemsIM = nil;
local m_catalogCache = {};

local BAN_TABS = { "L", "C", "D", "B", "I", "U" };

local function BuildBanCatalog(cat)
	if m_catalogCache[cat] ~= nil then return m_catalogCache[cat]; end
	local out = {};
	local seen = {};
	local nIdx, nSkipAvail = 0, 0;
	for _, r in ipairs(PocdQueryConfig("SELECT Cat, Entity FROM POCD_Index WHERE Cat = ? ORDER BY Entity", cat)) do
		nIdx = nIdx + 1;
		local e = r.Entity;
		local mech = (cat ~= "L" and cat ~= "C") and PocdIsMechanicItem(e) or false;
		if e and not seen[e] and not mech and PocdIsEntityAvailable(cat, e) then
			seen[e] = true;
			local item = { Entity = e, Name = e, Desc = "", Icon = "ICON_CIVILIZATION_UNKNOWN" };
			if cat == "L" then
				local pr = PocdQueryConfigOne("SELECT LeaderName AS Name, LeaderIcon AS Icon, CivilizationName AS CivName, LeaderAbilityDescription AS Desc FROM Players WHERE LeaderType = ? ORDER BY CASE Domain WHEN 'Players:Expansion2_Players' THEN 0 ELSE 1 END LIMIT 1", e);
				if pr then
					item.Name = LocText(pr.Name);
					item.Icon = pr.Icon or item.Icon;
					item.Desc = LocText(pr.Desc) .. "\n\n" .. LocText(pr.CivName);
				end
			elseif cat == "C" then
				local pr = PocdQueryConfigOne("SELECT CivilizationName AS Name, CivilizationIcon AS Icon, CivilizationAbilityDescription AS Desc FROM Players WHERE CivilizationType = ? ORDER BY CASE Domain WHEN 'Players:Expansion2_Players' THEN 0 ELSE 1 END LIMIT 1", e);
				if pr then
					item.Name = LocText(pr.Name);
					item.Icon = pr.Icon or item.Icon;
					item.Desc = LocText(pr.Desc);
				end
			else
				local pr = PocdQueryConfigOne("SELECT Name, Icon, Description AS Desc FROM PlayerItems WHERE Type = ? AND Domain = 'Players:Expansion2_Players' LIMIT 1", e)
					or PocdQueryConfigOne("SELECT Name, Icon, Description AS Desc FROM PlayerItems WHERE Type = ? LIMIT 1", e);
				if pr then
					item.Name = LocText(pr.Name);
					item.Icon = pr.Icon or item.Icon;
					item.Desc = LocText(pr.Desc);
				end
			end
			table.insert(out, item);
		elseif e and not mech then
			nSkipAvail = nSkipAvail + 1;
		end
	end
	table.sort(out, function(a, b) return string.lower(tostring(a.Name)) < string.lower(tostring(b.Name)); end);
	m_catalogCache[cat] = out;
	Log("ban catalog " .. tostring(cat) .. ": index=" .. tostring(nIdx) .. " shown=" .. tostring(#out) .. " skippedAvail=" .. tostring(nSkipAvail));
	return out;
end

local function CountBannedInTab(cat)
	local set = m_banEdit[cat] or {};
	local c = 0;
	for _, it in ipairs(BuildBanCatalog(cat)) do if set[it.Entity] then c = c + 1; end end
	return c;
end

local function UpdateBanHeader()
	if m_tabBtns ~= nil then
		for _, tb in ipairs(m_tabBtns) do
			local t = LocText("LOC_POCD_BAN_TAB_" .. tb.Cat);
			local tbTotal = #BuildBanCatalog(tb.Cat); local tbAvail = math.max(0, tbTotal - CountBannedInTab(tb.Cat)); tb.Inst.Text:SetText(t .. " (" .. tostring(tbAvail) .. ")");
			pcall(function() tb.Inst.Button:SetSelected(tb.Cat == m_banTab); end);
		end
	end
	local totalB = 0;
	for _, cat in ipairs(BAN_TABS) do totalB = totalB + CountBannedInTab(cat); end
	local summary = LocText("LOC_POCD_BAN_TOTAL"):gsub("{TOTAL}", tostring(totalB));
	pcall(function() Controls.BanSummary:SetText(summary); end);
	local cat = m_banTab;
	local total = #BuildBanCatalog(cat);
	local cnt = CountBannedInTab(cat);
	pcall(function() Controls.BanCountLabel:SetText(LocText("LOC_POCD_BAN_TAB_SUMMARY"):gsub("{B}", tostring(cnt)):gsub("{N}", tostring(total - cnt)):gsub("{T}", tostring(total))); end);
end

local function FocusBanItem(it)
	if it == nil then return; end
	pcall(function()
		SetIcon(Controls.BanInfoIcon, it.Icon, "ICON_CIVILIZATION_UNKNOWN");
		Controls.BanInfoIcon:SetSizeVal(64, 64);
		Controls.BanInfoName:SetText(it.Name);
		Controls.BanInfoDesc:LocalizeAndSetText(it.Desc or "");
		Controls.BanInfoDescScroll:CalculateSize();
	end);
end

local function RenderBanTab()
	m_banTab = m_banTab or "L";
	if m_banItemsIM == nil then
		m_banItemsIM = InstanceManager:new("POCD_BanItemInstance", "Button", Controls.BanItemsStack);
	end
	m_banItemsIM:ResetInstances();
	local cat = m_banTab;
	local set = m_banEdit[cat] or {};
	local items = BuildBanCatalog(cat);
	local canEdit = PocdIsHostOrSolo();
	for _, it in ipairs(items) do
		local inst = m_banItemsIM:GetInstance();
		local enabled = not (set[it.Entity] == true);
		inst.Name:SetText(it.Name);
		SetIcon(inst.Icon, it.Icon, "ICON_CIVILIZATION_UNKNOWN");
		pcall(function() inst.Selected:SetCheck(enabled); end);
		pcall(function() inst.Name:SetAlpha(enabled and 1 or 0.5); end);
		local function toggleItem()
			if not canEdit then FocusBanItem(it); return; end
			set[it.Entity] = not (set[it.Entity] == true);
			local nowEnabled = not (set[it.Entity] == true);
			pcall(function() inst.Selected:SetCheck(nowEnabled); end);
			pcall(function() inst.Name:SetAlpha(nowEnabled and 1 or 0.5); end);
			FocusBanItem(it);
			UpdateBanHeader();
		end
		inst.Button:RegisterCallback(Mouse.eLClick, toggleItem);
		inst.Selected:RegisterCallback(Mouse.eLClick, toggleItem);
		inst.Button:RegisterCallback(Mouse.eMouseEnter, function() FocusBanItem(it); end);
	end
	Controls.BanScroll:CalculateSize();
	FocusBanItem(items[1]);
	UpdateBanHeader();
end

local function CloseBanWindow()
	m_banOpen = false;
	Controls.POCD_BanRoot:SetHide(true);
end

local function OpenBanWindow()
	if not PocdDraftActive() then return; end
	PocdPickerClose();
	m_banOpen = true;
	pcall(PocdInvalidatePoolCache);
	m_catalogCache = {};
	SetButtonLabel(Controls.BanAllowAllBtn, "LOC_POCD_BAN_ALLOW_ALL");
	SetButtonLabel(Controls.BanBanAllBtn, "LOC_POCD_BAN_BAN_ALL");
	SetButtonLabel(Controls.BanCancelBtn, "LOC_POCD_BAN_CANCEL");
	m_banEdit = {};
	for _, cat in ipairs(BAN_TABS) do
		m_banEdit[cat] = {};
		for _, e in ipairs(PocdGetBannedList(cat)) do m_banEdit[cat][e] = true; end
	end
	local canEdit = PocdIsHostOrSolo();
	pcall(function()
		Controls.BanReadOnlyLabel:SetHide(canEdit);
		Controls.BanOkBtn:SetDisabled(not canEdit);
		Controls.BanAllowAllBtn:SetDisabled(not canEdit);
		Controls.BanBanAllBtn:SetDisabled(not canEdit);
	end);
	local sw, sh = ScreenSize();
	local ox, oy = Origin(Controls.POCD_BanWindow);
	local w, h = 1200, 780;
	local x = math.floor((sw - w) / 2);
	local y = math.floor((sh - h) / 2);
	if x < 4 then x = 4; end
	if y < 4 then y = 4; end
	Controls.POCD_BanWindow:SetOffsetVal(x - ox, y - oy);
	Controls.POCD_BanRoot:SetHide(false);
	RenderBanTab();
end

local function ApplyBanWindow()
	if not PocdIsHostOrSolo() then CloseBanWindow(); return; end
	for _, cat in ipairs(BAN_TABS) do
		local arr = {};
		local set = m_banEdit[cat] or {};
		for e, flag in pairs(set) do if flag then table.insert(arr, e); end end
		table.sort(arr);
		PocdSetBannedList(cat, arr);
	end
	PocdBroadcastConfig();
	pcall(function() EV("ParentApplyBans")(); end);
	Log("bans applied");
	CloseBanWindow();
	pcall(function() EV("LayerRowsDirty")(); end);
	pcall(function() EV("ParentTimer")(); end);
end

local function InitBanWindowControls()
	local function click(ctrl, fn) if ctrl then ctrl:RegisterCallback(Mouse.eLClick, fn); end end
	click(Controls.BanOkBtn, ApplyBanWindow);
	click(Controls.BanCancelBtn, CloseBanWindow);
	click(Controls.BanAllowAllBtn, function()
		if not PocdIsHostOrSolo() then return; end
		m_banEdit[m_banTab] = {};
		RenderBanTab();
	end);
	click(Controls.BanBanAllBtn, function()
		if not PocdIsHostOrSolo() then return; end
		local cat = m_banTab;
		local set = {};
		for _, it in ipairs(BuildBanCatalog(cat)) do set[it.Entity] = true; end
		m_banEdit[cat] = set;
		RenderBanTab();
	end);
end

local function BuildTabButtons()
	if m_tabBtns ~= nil then return; end
	m_tabBtns = {};
	for _, cat in ipairs(BAN_TABS) do
		local inst = {};
		ContextPtr:BuildInstanceForControl("POCD_BanTabButton", inst, Controls.BanTabStack);
		inst.Cat = cat;
		inst.Button:RegisterCallback(Mouse.eLClick, function()
			m_banTab = cat;
			RenderBanTab();
		end);
		table.insert(m_tabBtns, { Cat = cat, Inst = inst });
	end
	Controls.BanTabStack:CalculateSize();
end

-------------------------------------------------------------------------------
-- One lobby ban button + layer bind
-------------------------------------------------------------------------------
local function SortBanRowInSettings(btn, stack, smap)
	if btn == nil or stack == nil then return; end
	pcall(function() EV("ParentSortBanRow")(btn, stack, smap); end);
end

local function FindBanTargetStack()
	if m_refs == nil then return nil; end
	local smap = m_refs.SortingMap;
	local stacks = { m_refs.PrimaryParametersStack, m_refs.SecondaryParametersStack, m_refs.OptionsStack };
	for _, st in ipairs(stacks) do
		if st ~= nil then
			local ok, kids = pcall(function() return st:GetChildren(); end);
			if ok and type(kids) == "table" then
				for _, c in ipairs(kids) do
					local p = smap and smap[tostring(c)] or nil;
					if p ~= nil and p.ParameterId == "LeaderPool2" then return st, c; end
				end
			end
		end
	end
	return nil;
end

local function AlignBanRowToLP2(st, lp2, row, btn)
	Try("align ban row", function()
		local pd = FindChildById(lp2, "PullDown", 4) or FindChildById(lp2, "Button", 4);
		local rowH = lp2:GetSizeY() or 24;
		local sw = st:GetSizeX() or 0;
		if sw > 0 then row:SetSizeX(sw); end
		row:SetSizeY(rowH);
		pcall(function() row:CalculateSize(); end);
		local ox = Origin(row);
		if pd ~= nil then
			local pdW, pdH = pd:GetSizeX(), pd:GetSizeY();
			local pdSX = pd:GetScreenOffset();
			btn:SetSizeVal(pdW, pdH);
			btn:SetOffsetX(pdSX - ox);
			btn:SetOffsetY(math.max(0, math.floor((rowH - pdH) / 2)));
		else
			btn:SetSizeVal(300, 24);
			btn:SetOffsetX(math.max(0, math.floor((sw - 300) / 2)));
			btn:SetOffsetY(math.max(0, math.floor((rowH - 24) / 2)));
		end
	end);
end

local function EnsureBanButton()
	if m_refs == nil then return; end
	if m_kind == "StagingRoom" then
		if m_banBtnInst ~= nil then
			local r = m_banBtnInst._row or m_banBtnInst.RowRoot or m_banBtnInst.Button;
			if r ~= nil then pcall(function() r:SetHide(true); end); end
		end
		return;
	end
	local active = PocdDraftActive();
	local wantShow = active and (m_kind == "HostGame" or (m_kind == "AdvancedSetup" and m_isBasicView ~= true));
	local st, lp2 = FindBanTargetStack();
	if st == nil then
		if m_banBtnInst ~= nil then
			local r = m_banBtnInst._row or m_banBtnInst.Button;
			if r ~= nil then pcall(function() r:SetHide(true); end); end
		end
		return;
	end
	if m_banBtnInst == nil then
		local inst = {};
		ContextPtr:BuildInstanceForControl("POCD_LobbyBanButton", inst, st);
		m_banBtnInst = inst;
		inst._row = inst.RowRoot or inst.Button;
		inst._parentStack = st;
		inst.Button:RegisterCallback(Mouse.eLClick, function() Try("open bans", OpenBanWindow); end);
	elseif m_banBtnInst._parentStack ~= st then
		local oldRow = m_banBtnInst._row or m_banBtnInst.Button;
		pcall(function() oldRow:ChangeParent(st); end);
		m_banBtnInst._parentStack = st;
	end
	local row = m_banBtnInst._row or m_banBtnInst.Button;
	m_banBtnInst.Text:SetText(LocText("LOC_POCD_BAN_BUTTON"));
	if m_banBtnInst.BtnText ~= nil then m_banBtnInst.BtnText:SetText(LocText("LOC_POCD_BAN_CHOOSE")); end
	row:SetHide(not wantShow);
	if wantShow then
		AlignBanRowToLP2(st, lp2, row, m_banBtnInst.Button);
		SortBanRowInSettings(row, st, m_refs.SortingMap);
		AlignBanRowToLP2(st, lp2, row, m_banBtnInst.Button);
	end
end

local function BindRefs(refs)
	if refs == nil then return; end
	if refs.Kind ~= HOST_CID then return; end
	m_refs = refs;
	m_kind = refs.Kind or "StagingRoom";
	if m_kind ~= "StagingRoom" then m_rows = {}; end
	pcall(function()
		local ovParent = refs.RootWindow or refs.MainWindow;
		if ovParent ~= nil and Controls.OverlayHolder ~= nil and Controls.OverlayHolder:GetParent() ~= ovParent then
			Controls.OverlayHolder:ChangeParent(ovParent);
			Controls.OverlayHolder:SetOffsetVal(0, 0);
			Controls.OverlayHolder:SetSizeVal(4000, 4000);
		end
		if Controls.OverlayHolder ~= nil then Controls.OverlayHolder:SetHide(false); end
	end);
	EnsureBanButton();
	m_allDirty = true;
	Log("layer bound to " .. tostring(m_kind));
	pcall(function() EV("QueryRows")(); end);
	SyncAllRows();
end

EV("LayerBind").Add(function(refs) Try("bind", BindRefs, refs); end);

local function OnSingleRowReady(playerId, entry)
	if m_kind ~= "StagingRoom" or playerId == nil or type(entry) ~= "table" then return; end
	local rec = m_rows[playerId];
	if rec == nil then rec = { id = playerId, kind = "SR" }; end
	rec.entry = entry;
	rec.kind = "SR";
	m_rows[playerId] = rec;
	m_allDirty = true;
end

EV("LayerRowReady").Add(function(playerId, entry) Try("row ready", OnSingleRowReady, playerId, entry); end);

local function OnBatchRows(data)
	if m_kind == "HostGame" then return; end
	if m_kind == "StagingRoom" then
		local rows = (type(data) == "table" and (data.Rows or data)) or {};
		if type(rows) ~= "table" then return; end
		local seen = {};
		for _, r in ipairs(rows) do
			if type(r) == "table" and r.Id ~= nil and type(r.Entry) == "table" then
				seen[r.Id] = true;
				local rec = m_rows[r.Id];
				if rec == nil or rec.kind ~= "SR" then rec = { id = r.Id, kind = "SR" }; end
				rec.entry = r.Entry;
				m_rows[r.Id] = rec;
			end
		end
		-- Drop slot records that are no longer in the lobby (their widget sets are hidden by SyncAllRows)
		for id, rec in pairs(m_rows) do
			if rec.kind == "SR" and not seen[id] then m_rows[id] = nil; end
		end
		SyncAllRows();
		EnsureBanButton();
	else
		if type(data) ~= "table" or data.Kind ~= "AdvancedSetup" or m_refs == nil then return; end
		local isBasicView = (data.IsBasicView == true);
		m_isBasicView = isBasicView;
		local nr, nb = #(data.Rows or {}), isBasicView and 1 or 0;
		if nr ~= m_spLastCount or nb ~= m_spLastBasic then
			m_spLastCount, m_spLastBasic = nr, nb;
			Log("SP rows updated: count=" .. tostring(nr) .. " basic=" .. tostring(isBasicView));
		end
		local seen = {};
		for _, r in ipairs(data.Rows or {}) do
			if r.Id ~= nil then
				local pd = nil;
				if r.IsLocalHuman then
					pd = isBasicView and m_refs.LocalPulldownBasic or m_refs.LocalPulldownAdv;
					if pd == nil then pd = isBasicView and m_refs.LocalPulldownAdv or m_refs.LocalPulldownBasic; end
				else
					pd = r.PullDown;
				end
				if pd ~= nil then
					seen[r.Id] = true;
					local rec = m_rows[r.Id];
					if rec == nil or rec.kind ~= "SP" then rec = { id = r.Id, kind = "SP" }; end
					rec.pulldown = pd;
					rec.isBasic = r.IsLocalHuman and isBasicView or false;
					m_rows[r.Id] = rec;
				end
			end
		end
		for id, rec in pairs(m_rows) do
			if rec.kind == "SP" and not seen[id] then m_rows[id] = nil; end
		end
		SyncAllRows();
		EnsureBanButton();
	end
end

EV("LayerBatchRows").Add(function(data) Try("batch rows", OnBatchRows, data); end);
EV("LayerRowsDirty").Add(function() SyncAllRows(); end);

Events.GameConfigChanged.Add(function() m_allDirty = true; end);
Events.PlayerInfoChanged.Add(function() m_allDirty = true; end);

InitBanWindowControls();
SetButtonLabel(Controls.BanAllowAllBtn, "LOC_POCD_BAN_ALLOW_ALL");
SetButtonLabel(Controls.BanBanAllBtn, "LOC_POCD_BAN_BAN_ALL");
SetButtonLabel(Controls.BanCancelBtn, "LOC_POCD_BAN_CANCEL");
BuildTabButtons();
pcall(function()
	for _, m in ipairs(POCD_MENUS) do PocdMenuChoicesFromDb(m.Cat); end
	PocdLeaderChoicesDb();
end);
Controls.PocdTipContainer:SetHide(true)
if Controls.PocdPickerRoot ~= nil then Controls.PocdPickerRoot:SetHide(true); end
if Controls.POCD_BanRoot ~= nil then Controls.POCD_BanRoot:SetHide(true); end;

-------------------------------------------------------------------------------
-- Continuous lightweight ticker (AlphaAnim ticks even when hidden)
-------------------------------------------------------------------------------
local m_lastParentTick = 0;
local m_lastRowQuery = 0;
local m_lastSyncClock = 0;
local function MainTick()
	local ok, err = pcall(function()
		local now = os.clock();
		if (now - m_lastParentTick) > 0.2 then
			m_lastParentTick = now;
			EV("ParentTimer")();
		end
		if (now - m_lastRowQuery) > 1.0 then
			m_lastRowQuery = now;
			EV("QueryRows")();
			pcall(EnsureBanButton);
		end
		if m_allDirty and (now - m_lastSyncClock) > 0.08 then
			m_lastSyncClock = now;
			m_allDirty = false;
			SyncAllRows();
		end
	end);
	if not ok then Log("tick error: " .. tostring(err)); end
	if Controls.POCD_MainTicker ~= nil then Controls.POCD_MainTicker:RegisterAnimCallback(MainTick); end
end
Controls.POCD_MainTicker:RegisterAnimCallback(MainTick);
Log("0.2.0 UI layer script loaded");

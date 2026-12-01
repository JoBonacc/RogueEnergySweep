-- Unified intent-based settings. Only this module creates the normal settings UI.
-- Native, nonsecure controls; no runtime energy sampling in the options window.
local _,ns=...
local O={}; ns.Options=O
local api,window,content,scroll,preview,previewRecords,launcher
local pools,used,nav={},{},{}
local page,sub="overview","home"
local busy,rendering,playing=false,false,false
local energy,start=15,15
local folds={}
local draft={}
local previewPaused=false
local menuRefreshPending=false
local pausePreviewButton
local draggingSlider,sliderRefreshPending
local sliderGesture=0
local GOLD={1,.79,.35}
local WHITE={.93,.90,.84}
local MUTED={.70,.68,.63}
local BG={.12,.12,.13}
local W=512
local y=0
local function DB() return api.db() end
local function HidePreview()
    playing=false; pausePreviewButton=nil
    if window then window:SetScript("OnUpdate",nil) end
    if preview then preview:Hide(); if previewRecords then api.previewClear(previewRecords) end end
end
local function Take(kind,create)
    used[kind]=(used[kind] or 0)+1
    local i=used[kind]; pools[kind]=pools[kind] or {}
    local f=pools[kind][i]
    if not f then f=create(); pools[kind][i]=f end
    f:ClearAllPoints(); f:Show(); return f
end
local function Reset()
    HidePreview()
    for _,d in ipairs(pools.dropdown or {}) do if d.CloseMenu and d.IsMenuOpen and d:IsMenuOpen() then d:CloseMenu() end end
    for _,list in pairs(pools) do for _,f in ipairs(list) do f:Hide() end end
    used={}; y=12
end
local function At(f,x,top) f:SetPoint("TOPLEFT",content,"TOPLEFT",x,-top) end
local function Text(text,x,top,width,color,font)
    local f=Take("text",function() return content:CreateFontString(nil,"OVERLAY","GameFontHighlight") end)
    if f.SetFontObject then f:SetFontObject(font or GameFontHighlight) end
    f:SetTextColor(unpack(color or WHITE)); f:SetWidth(width or W-x); f:SetJustifyH("LEFT")
    if f.SetJustifyV then f:SetJustifyV("TOP") end
    f:SetText(text); At(f,x,top)
    return f
end
local function Rect(x,top,w,h,r,g,b,a)
    local f=Take("rect",function() return content:CreateTexture(nil,"ARTWORK") end)
    f:SetSize(w,h); At(f,x,top); f:SetColorTexture(r,g,b,a or 1); return f
end
local function Paragraph(text,color)
    local f=Text(text,0,y,W,color or MUTED)
    local h=f.GetStringHeight and f:GetStringHeight() or 18
    y=y+math.max(18,h)+9
end
local function Heading(title,desc)
    Text(title,0,y,W,GOLD,GameFontNormalLarge); y=y+27
    if desc then Paragraph(desc) end
end
local function Section(title,desc)
    y=y+8; Rect(0,y,W,1,.36,.30,.21,.8); y=y+12
    Text(title,0,y,W,GOLD,GameFontNormal); y=y+22
    if desc then Paragraph(desc) end
end
local Render
local function Commit(fn,rebuild,kind)
    if busy or rendering then return end
    busy=true
    local ok,err=pcall(function() fn(); api.apply(kind) end)
    busy=false
    if not ok then api.say("Settings change failed: "..tostring(err)) end
    if rebuild then O.Refresh() elseif page=="bars" and preview and preview:IsShown() then api.previewPaint(previewRecords,energy,start) end
end
local function Go(p,s)
    page=p=="setup" and "overview" or p; sub=s or "home"; if scroll then scroll:SetVerticalScroll(0) end
    O.Refresh()
end
local function Button(label,x,top,width,fn,selected,disabled)
    local b=Take("button",function() return CreateFrame("Button",nil,content,"UIPanelButtonTemplate") end)
    b:SetSize(width,25); At(b,x,top); b:SetText(label); b:SetScript("OnClick",fn)
    b:SetScript("OnEnter",nil); b:SetScript("OnLeave",nil)
    if b.resSwatch then b.resSwatch:Hide() end
    if b.LockHighlight and b.UnlockHighlight then if selected then b:LockHighlight() else b:UnlockHighlight() end end
    if disabled then b:Disable() else b:Enable() end
    return b
end
local function Link(label,fn)
    Button(label,0,y,W,fn); y=y+32
end
local function Check(label,value,fn,desc)
    local b=Take("check",function() return CreateFrame("CheckButton",nil,content,"UICheckButtonTemplate") end)
    b:SetSize(24,24); At(b,0,y); b:SetChecked(value==true); b:Enable()
    local l=Text(label,30,y+5,W-30,WHITE)
    b:SetScript("OnClick",function(self) Commit(function() fn(self:GetChecked() and true or false) end,true) end)
    local hit=Take("hit",function() return CreateFrame("Button",nil,content) end)
    hit:SetPoint("TOPLEFT",l,"TOPLEFT",-2,3); hit:SetPoint("BOTTOMRIGHT",l,"BOTTOMRIGHT",2,-3)
    hit:SetScript("OnClick",function() b:Click() end)
    y=y+27
    if desc then local t=Text(desc,30,y,W-30,MUTED); y=y+math.max(16,t.GetStringHeight and t:GetStringHeight() or 16)+7 end
end
local function Tooltip(control,description)
    if not description then return end
    control:SetScript("OnEnter",function(self)
        if GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetText(description,1,1,1,true); GameTooltip:Show() end
    end)
    control:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
end
local function EndSliderDrag(slider)
    if draggingSlider~=slider then return end
    draggingSlider=nil
    local gesture=sliderGesture
    -- Never hide/recycle a slider inside its own native mouse-up handler.
    local function Finish()
        if gesture~=sliderGesture or draggingSlider then return end
        if sliderRefreshPending then sliderRefreshPending=false; O.Refresh() end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0,Finish) else Finish() end
end
local function CancelSliderDrag()
    draggingSlider=nil; sliderRefreshPending=false; sliderGesture=sliderGesture+1
end
local function Slider(label,v,lo,hi,step,fn,unit,previewOnly)
    local l=Text(label..": "..v..(unit or ""),0,y+5,246,WHITE)
    local b=Take("slider",function()
        local name="RogueEnergySweepUnifiedSlider"..used.slider
        local slider=CreateFrame("Slider",name,content,"OptionsSliderTemplate")
        slider:HookScript("OnMouseDown",function(self,button)
            if button=="LeftButton" then sliderGesture=sliderGesture+1; draggingSlider=self end
        end)
        slider:HookScript("OnMouseUp",function(self,button)
            if button=="LeftButton" then EndSliderDrag(self) end
        end)
        for _,suffix in ipairs({"Text","Low","High"}) do local t=_G[name..suffix]; if t then t:SetText("") end end
        return slider
    end)
    b:SetScript("OnValueChanged",nil); b:SetSize(244,16); At(b,W-250,y+5)
    b:SetMinMaxValues(lo,hi); b:SetValueStep(step); if b.SetObeyStepOnDrag then b:SetObeyStepOnDrag(true) end
    b:SetValue(v); b:Enable()
    b:SetScript("OnValueChanged",function(_,value)
        local n=math.floor(value/step+.5)*step
        l:SetText(label..": "..string.format("%g",n)..(unit or ""))
        if previewOnly then fn(n); if previewPaused and pausePreviewButton then pausePreviewButton:SetText("Play preview") end; api.previewPaint(previewRecords,energy,start) else Commit(function() fn(n) end,false,"slider") end
    end)
    y=y+30
    return b,l
end
local function Dropdown(label,items,current,fn,description,localOnly,disabled)
    Text(label,0,y+6,246,WHITE)
    local d=Take("dropdown",function()
        -- Forever's shared Blizzard_Menu/MenuTemplates.xml declares Style2;
        -- Style1 is family-specific and not assumed to be available.
        local control=CreateFrame("DropdownButton",nil,content,"WowStyle2DropdownTemplate")
        if control.HookScript then
            control:HookScript("OnEnter",function(self)
                if self.resDescription and GameTooltip then
                    GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetText(self.resDescription,1,1,1,true); GameTooltip:Show()
                end
            end)
            control:HookScript("OnLeave",function(self)
                if self.Arrow then self.Arrow:Show() end
                if self.resDescription and GameTooltip then GameTooltip:Hide() end
            end)
            control:HookScript("OnMouseUp",function(self) if self.Arrow then self.Arrow:Show() end end)
        end
        return control
    end)
    d:SetSize(250,26); At(d,W-250,y)
    d:Enable()
    if disabled or #items==0 then d:Disable() end
    if d.SetDefaultText then d:SetDefaultText("Select...") end
    local selected=current
    d:SetupMenu(function(_,rootDescription)
        if #items>12 and rootDescription.SetScrollMode then rootDescription:SetScrollMode(300) end
        for _,e in ipairs(items) do
            local key,title=e[1],e[2]
            rootDescription:CreateRadio(title,function() return selected==key end,function()
                selected=key
                if localOnly then fn(key) else Commit(function() fn(key) end,false) end
                -- Recycle controls only after the native menu response finishes.
                if not menuRefreshPending then
                    menuRefreshPending=true
                    local function Finish() menuRefreshPending=false; O.Refresh() end
                    if C_Timer and C_Timer.After then C_Timer.After(0,Finish) else Finish() end
                end
            end)
        end
    end)
    d.resDescription=description; d.resLabel=label
    if d.Arrow then d.Arrow:Show() end
    y=y+33
    return d
end
local function Fold(key,label,body)
    Button((folds[key] and "- " or "+ ")..label,0,y,W,function() folds[key]=not folds[key]; O.Refresh() end)
    y=y+32
    if folds[key] then body(); y=y+5 end
end
local function SetEnabled() DB().enabled=true; api.scan() end
local function Preview()
    if not preview then
        preview=CreateFrame("Frame",nil,content); preview:SetSize(W,68)
        previewRecords=api.previewMake(preview)
    end
    preview:ClearAllPoints(); At(preview,0,y); preview:Show()
    api.previewPaint(previewRecords,energy,start)
    pausePreviewButton=Button(previewPaused and "Play preview" or "Pause preview",350,y+6,150,function()
        previewPaused=not previewPaused; pausePreviewButton:SetText(previewPaused and "Play preview" or "Pause preview")
    end)
    Button("Test on my bars",350,y+36,150,function() api.command("demo") end)
    y=y+73
    local energyLabel=Text("Preview energy: "..math.floor(energy+.5),0,y,W,MUTED)
    y=y+22
    local acc,hold=0,0
    window:SetScript("OnUpdate",function(_,elapsed)
        if previewPaused then return end
        acc=acc+elapsed
        if acc<.04 then return end
        if energy>=100 then
            hold=hold+acc
            if hold>=.8 then energy=DB().progress=="countdown" and start or 0; hold=0 end
        else energy=math.min(100,energy+10*acc) end
        acc=0
        api.previewPaint(previewRecords,energy,start)
        energyLabel:SetText("Preview energy: "..math.floor(energy+.5))
    end)
end
local function Colors(current,entries,palette,set,custom)
    local cols=8; local width=math.floor((W-7*5)/cols)
    for i,e in ipairs(entries) do
        local key,label=e[1],e[2]
        local b=Button(current==key and "*" or "",(i-1)*(width+5),y,width,function() Commit(function() set(key) end,true) end,current==key)
        if not b.resSwatch then b.resSwatch=b:CreateTexture(nil,"OVERLAY") end
        local tex=b.resSwatch; tex:ClearAllPoints(); tex:SetSize(width-14,12); tex:SetPoint("CENTER",b,"CENTER"); local c=palette[key]
        tex:SetColorTexture(c[1],c[2],c[3],1); tex:Show()
        if b.SetScript then
            b:SetScript("OnEnter",function(self) if GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_TOP"); GameTooltip:SetText(label); GameTooltip:Show() end end)
            b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        end
    end
    y=y+32
    if custom then Link("Custom color...",function() if not api.custom() then api.say("Use /resweep color #RRGGBB.") end end) end
end
local indicatorStyles={{"rising","Rising line"},{"bar","Bottom bar"},{"perimeter","Perimeter"},{"radial","Radial sweep"}}
local readyEffects={{"none","None"},{"burst","Burst"},{"flash","Flash"},{"proc","Proc glow"},{"halo","Halo"},{"border","Border"},{"pulse","Pulse"},{"softflash","Soft flash"}}
local function Feature(name,description,enabled,change,destination)
    Check(name,enabled,change)
    local detail=Text(description,30,y+4,W-182,MUTED)
    Button("Configure",W-140,y,140,function() Go(destination) end)
    y=y+math.max(30,(detail.GetStringHeight and detail:GetStringHeight() or 18)+10)+5
end
local function Overview()
    local d=DB()
    Heading("Overview","Choose what you want to see while playing your Rogue.")
    Check("Enable Rogue Energy Sweep",d.enabled,function(v) d.enabled=v; if v then api.scan() end end)
    Check("Only show in combat",d.combatOnly,function(v) d.combatOnly=v end)
    Section("Your features")
    Feature("Energy indicators","Energy progress on your action buttons.",d.tracker.actionBars,function(v) d.tracker.actionBars=v end,"bars")
    Feature("Ability planning","Repeat casts, follow-ups and energy reservations.",d.chains.enabled,function(v) d.chains.enabled=v; if v then api.scan() end end,"planning")
    Feature("Energy HUD","A separate, movable energy display.",d.tracker.enabled,function(v) d.tracker.enabled=v end,"hud")
    if not d.enabled then Paragraph("The addon is disabled. Your individual feature choices are saved.") end
    Section("Getting started")
    Paragraph("Start with energy indicators. Add planning when you want to see what you can cast afterward, or a HUD if you prefer a central display.")
    Link("Help & troubleshooting",function() Go("advanced") end)
end
local function SharedFilters()
    local d=DB()
    Fold("barFilters","Choose abilities (all features)",function()
        Paragraph("These filters apply to action bars, HUD and planning.")
        for _,e in ipairs({{"builder","Builders"},{"finisher","Finishers"},{"other","Utility and other"}}) do
            local key=e[1]; Check(e[2],d.showCategories[key],function(v) d.showCategories[key]=v end)
        end
        for _,e in ipairs(api.filters()) do
            local id=e.id; Check(e.name,not d.excludedSpells[id],function(v) d.excludedSpells[id]=not v and true or nil end,e.tracked and nil or "Not on current action bars")
        end
    end)
end
local function Bars()
    local d=DB()
    Heading("Energy indicators","See energy progress directly on your action buttons.")
    Check("Show energy indicators",d.tracker.actionBars,function(v) d.tracker.actionBars=v; if v then SetEnabled() end end)
    if not d.tracker.actionBars then SharedFilters(); return end
    Preview()
    Dropdown("Indicator style",indicatorStyles,d.mode,api.style)
    Dropdown("Ready effect",readyEffects,d.readyEffect,function(v) d.readyEffect=v end,"Optional feedback when energy is sufficient.")
    if d.readyEffect=="burst" or d.readyEffect=="flash" or d.readyEffect=="softflash" then
        Paragraph("One-shot effects require readable energy transitions; Forever normally protects energy. The preview is simulated.")
    end
    if api.issues then local issue=api.issues(); if issue~="" then Paragraph(issue,GOLD) end end
    Text("Color",0,y,W,GOLD); y=y+20
    Colors(d.color,api.presets,api.colors,function(v) d.color=v end,true)
    Slider("Opacity",math.floor(d.opacity*100+.5),15,100,5,function(v) d.opacity=v/100 end,"%")
    Check("Hide finishers without combo points",d.finisherComboOnly,function(v) d.finisherComboOnly=v end)
    Check("Hide abilities on cooldown",d.hideCooldowns,function(v) d.hideCooldowns=v end)
    SharedFilters()
    Fold("barAdvanced","Advanced customization",function()
        Dropdown("Progress mode",{{"energy","Current energy"},{"countdown","Since last spend"}},d.progress,api.progress,"Current energy shows the fraction of the ability cost accumulated. Since last spend shows progress since your most recent energy spend.")
        if d.mode~="radial" then Slider("Thickness",d.thickness,2,8,1,function(v) d.thickness=v end," px") end
        Check("Reverse direction",d.reverse,function(v) d.reverse=v end)
        if d.mode=="rising" then
            Check("Tint filled area",d.tint,function(v) d.tint=v end)
            if d.tint then
                Slider("Tint opacity",math.floor(d.tintOpacity*100+.5),0,100,5,function(v) d.tintOpacity=v/100 end,"%")
                Dropdown("Fill effect",{{"solid","Solid"},{"gradient","Gradient"},{"luminous","Luminous"}},d.fillEffect,function(v) d.fillEffect=v end)
            end
        end
        if d.readyEffect~="none" then
            Slider("Ready effect intensity",math.floor(d.readyOpacity*100+.5),15,100,5,function(v) d.readyOpacity=v/100 end,"%")
            Check("Match ready effect to indicator color",d.readyMatchColor,function(v) d.readyMatchColor=v end)
        end
        Slider("Preview energy",math.floor(energy+.5),0,100,1,function(v) energy=v; previewPaused=true end,nil,true)
        if d.progress=="countdown" then Slider("Preview post-spend energy",start,0,100,1,function(v) start=v; previewPaused=true end,nil,true) end
        Link("Reset this style",function() Commit(api.resetStyle,true) end)
    end)
end
local layouts={
    {"arsenal","Available casts","How many casts can I afford?",{{"arsenal","Cast counts"}}},
    {"segments","Energy bar / gauge","What can I afford next?",{{"segments","Segmented bar"},{"dial","Energy dial"},{"staircase","Staircase"},{"lights","Threshold lights"},{"arc","Arc"}}},
    {"icons","Ability indicators","When will each ability have enough energy?",{{"icons","Icons"},{"bars","Bars"},{"rings","Rings"},{"freeform","Freeform"}}},
}
local function Family(layout)
    for _,e in ipairs(layouts) do for _,v in ipairs(e[4]) do if layout==v[1] then return e end end end
    return layouts[2]
end
O.Family=Family
local function Mini(layout,x,top)
    local gold={.93,.68,.25}; local colors={{.75,.53,1},{.76,.51,.29},{.3,.85,.48}}
    local function R(dx,dy,w,h,c,a) Rect(x+dx,top+dy,w,h,c[1],c[2],c[3],a or 1) end
    if layout=="arsenal" then
        for i,c in ipairs(colors) do for j=1,4-i do R((j-1)*15,(i-1)*12,12,9,c) end end
    elseif layout=="segments" or layout=="staircase" or layout=="lights" or layout=="arc" then
        if layout=="arc" then
            for i=0,10 do local a=math.pi+i*math.pi/10; R(26+20*math.cos(a),24+20*math.sin(a),5,5,gold,i<8 and 1 or .23) end
        else
            R(0,17,62,5,gold,.23)
            for i=1,4 do
                if layout=="lights" then R((i-1)*17,13,8,12,gold,i<4 and 1 or .25)
                else local h=layout=="staircase" and 7+i*4 or 10; R((i-1)*16,22-h,14,h,gold,i<4 and 1 or .25) end
            end
        end
    elseif layout=="dial" or layout=="rings" then
        for i=0,14 do local a=i*math.pi*1.5/14; R(30+18*math.cos(a),19+18*math.sin(a),4,4,gold,i<10 and 1 or .23) end
        if layout=="rings" then for i=0,9 do local a=i*math.pi*2/9; R(30+10*math.cos(a),19+10*math.sin(a),3,3,colors[1]) end end
    else
        for i=0,2 do
            if layout=="bars" then R(0,i*12,10,9,colors[i+1]); R(14,i*12,42,9,gold,.2); R(14,i*12,12+i*9,9,gold)
            else R(i*20,6+(layout=="freeform" and (i%2)*9 or 0),17,24,colors[i+1],.45); R(i*20,20+(layout=="freeform" and (i%2)*9 or 0),17,10,gold) end
        end
    end
end
local function HUD()
    local t=DB().tracker
    Heading("Energy HUD","A separate display you can move near your character.")
    Check("Enable energy HUD",t.enabled,function(v) t.enabled=v; if v then SetEnabled() end end)
    if not t.enabled then return end
    local family=Family(t.layout)
    local options={}; for _,e in ipairs(layouts) do options[#options+1]={e[1],e[2]} end
    Dropdown("Display type",options,family[1],function(v)
        if v~=family[1] then
            draft.hudLayouts=draft.hudLayouts or {}; draft.hudLayouts[family[1]]=t.layout
            local previous=draft.hudLayouts[v]; t.layout=previous or v
        end
    end)
    if #family[4]>1 then Dropdown("Layout",family[4],t.layout,function(v) t.layout=v end) end
    Mini(t.layout,8,y); Text(family[3],85,y+9,W-85,MUTED); y=y+48
    if family[1]=="arsenal" then
        Dropdown("Cast-count style",{{"circle","Circles"},{"diamond","Diamonds"},{"charge","Charges"},{"count","Counts"}},t.arsenalStyle,function(v) t.arsenalStyle=v end)
        if t.arsenalStyle=="count" then Paragraph("Numeric counts require readable energy. They are hidden when energy is protected; choose a pip style for native protected rendering.",GOLD) end
    end
    if ns.Tracker.Status then local state=ns.Tracker.Status(); if state:find("unavailable",1,true) or not state:find("last error none",1,true) then Paragraph(state,GOLD) end end
    Button(t.locked and "Move HUD" or "Lock HUD",0,y,245,function() Commit(function() t.locked=not t.locked end,true) end)
    Button("Reset position",W-245,y,245,function() Commit(ns.Tracker.ResetPosition,true) end); y=y+32
    if not t.locked then
        Paragraph("Drag the HUD in the game, then click Lock HUD.")
        if DB().combatOnly then Paragraph("If the HUD is hidden outside combat, temporarily turn off Only show in combat on Overview.") end
    end
    Slider("Scale",math.floor(t.scale*100+.5),50,200,5,function(v) t.scale=v/100 end,"%")
    Slider("Opacity",math.floor(t.opacity*100+.5),15,100,5,function(v) t.opacity=v/100 end,"%")
    Fold("hudAbilities","Choose HUD abilities",function()
        Check("Automatically track current bar abilities",t.auto,function(v)
            if not v and t.auto then for _,e in ipairs(ns.Tracker.OptionsEntries()) do if e.current then t.selected[e.spellID]=true end end end
            t.auto=v
        end)
        if not t.auto then
            for _,e in ipairs(ns.Tracker.OptionsEntries()) do local id=e.spellID; Check(e.name.." ("..e.cost..")",t.selected[id],function(v) t.selected[id]=v and true or nil end,e.current and nil or "Previously discovered / manually selected") end
        end
    end)
    Fold("hudAdvanced","Advanced customization",function()
        local group=family[1]
        if group=="arsenal" or group=="icons" or t.layout=="dial" then Slider(group=="arsenal" and "Pip / icon size" or "Icon size",t.iconSize,24,64,2,function(v) t.iconSize=v end," px") end
        if t.layout=="bars" or (group=="segments" and t.layout~="arc" and t.layout~="dial") then
            Slider("Width",t.barWidth,100,320,10,function(v) t.barWidth=v end," px")
            Slider("Height",t.barHeight,12,32,2,function(v) t.barHeight=v end," px")
        end
        if group=="arsenal" or group=="icons" or t.layout=="dial" then Slider("Spacing",t.spacing,2,24,1,function(v) t.spacing=v end," px") end
        if group=="arsenal" then
            Check("Vertical stacks",t.vertical,function(v) t.vertical=v end)
            Check("Show ability icons",t.arsenalIcons,function(v) t.arsenalIcons=v end)
            Check("Show ability names",t.showNames,function(v) t.showNames=v end)
            Check("Show energy costs",t.showCosts,function(v) t.showCosts=v end)
            Check("Repeat all abilities (energy only)",t.arsenalAllRepeats,function(v) t.arsenalAllRepeats=v end)
            Link("Shared cast-count appearance",function() folds.planAppearance=true; Go("planning") end)
        else
            local palette={amber={1,.78,.16},white={1,1,1},cyan={.22,.85,1},green={.3,1,.35},red={1,.24,.24},purple={.72,.42,1},orange={1,.48,.12}}
            Colors(t.color,{{"amber","Gold"},{"white","White"},{"cyan","Cyan"},{"green","Green"},{"red","Red"},{"purple","Purple"},{"orange","Orange"}},palette,function(v) t.color=v end)
            Check("Show energy costs / thresholds",t.showCosts,function(v) t.showCosts=v end)
            if t.layout=="bars" or t.layout=="rings" then Check("Show ability names",t.showNames,function(v) t.showNames=v end) end
            if t.layout=="icons" then Check("Vertical icons",t.vertical,function(v) t.vertical=v end) end
            if t.layout=="icons" or t.layout=="freeform" then Dropdown("Indicator style",indicatorStyles,t.iconMode,function(v) t.iconMode=v end) end
            if group=="icons" or t.layout=="dial" then
                if t.layout~="dial" then Check("Hide affordable abilities",t.hideReady,function(v) t.hideReady=v end) end
                Check("Show ready effects",t.readyEffects,function(v) t.readyEffects=v end)
            end
        end
    end)
end
local function Cycle(mode)
    return mode=="opportunity" and "warning" or mode=="warning" and "off" or "opportunity"
end
O.Cycle=Cycle -- retained for older callers
local relationModes={{"opportunity","Show when affordable"},{"warning","Warn when unaffordable"}}
local templateModes={{"minimal","Builders: repeat only"},{"builders","Builder combinations"},{"pvp","PvP combinations"},{"finishers","Finisher combinations"},{"custom","No automatic rules"}}
local function Planning()
    local d=DB(); local c=d.chains; local C=ns.Chains
    local entries=C.OptionsEntries()
    local byID,options={},{}
    for _,e in ipairs(entries) do byID[e.id]=e; options[#options+1]={e.id,e.name.." ("..e.cost..")"} end
    Heading("Ability planning","See what you can do after spending energy.")
    Check("Enable ability planning",c.enabled,function(v) c.enabled=v; if v then SetEnabled() end end)
    -- Shared appearance remains accessible when the cast-count HUD is enabled
    -- even if action-button planning is turned off.
    local sharedHUD=d.tracker.enabled and d.tracker.layout=="arsenal"
    if not c.enabled and not sharedHUD then return end
    if c.enabled then
        Section("Can I use this ability again?")
        Check("Show repeat cast pips",c.repeatEnabled,function(v) c.repeatEnabled=v end)
        if c.repeatEnabled then
            Dropdown("Count",{{"additional","Additional casts"},{"total","Total casts"}},c.repeatCount,function(v) c.repeatCount=v end)
            Fold("planRepeat","Choose repeat abilities",function()
                for _,e in ipairs(entries) do local id=e.id; Check(e.name,C.OptionsRule(id).repeatPips,function(v) C.SetRepeat(id,v) end) end
                if #entries==0 then Paragraph("Put energy abilities on your action bars first.") end
            end)
        end
        Section("What can I use afterward?")
        local count,unavailable=0,0
        for _,source in ipairs(entries) do
            local sid=source.id; local rule=C.OptionsRule(sid)
            for _,tid in ipairs(rule.follow) do
                local target=byID[tid]
                if target then
                    count=count+1
                    local key="rel:"..sid..":"..tid
                    local overridden=c.globalFollow[tid]~=nil
                    local mode=(rule.conditions or {})[tid] or "opportunity"
                    Text(source.name.." > "..target.name,0,y+5,W-180,WHITE)
                    Button(folds[key] and "Done" or "Edit",W-174,y,84,function() folds[key]=not folds[key]; O.Refresh() end,false,overridden)
                    Button("Remove",W-84,y,84,function() Commit(function() C.SetLocal(sid,tid,"off") end,true) end,false,overridden)
                    y=y+30
                    local timing,seconds,reason,supported=C.OptionsTiming(sid,tid)
                    local summary=mode=="warning" and "Warn if unaffordable" or "Show if affordable"
                    if overridden then summary="Overridden by a global rule"
                    else summary=summary.." | "..(timing=="control" and "Before control expires" or timing=="custom" and "Custom window" or "Next GCD") end
                    Text(summary,12,y,W-12,MUTED); y=y+23
                    if folds[key] and not overridden then
                        Dropdown("Follow-up indicator",relationModes,mode,function(v) C.SetLocal(sid,tid,v) end)
                        local timings={{"gcd","Next global cooldown"},{"custom","Custom window"}}
                        if supported then table.insert(timings,2,{"control","Before control expires"}) end
                        Dropdown("Timing",timings,timing,function(v) C.SetTiming(sid,tid,v,seconds or 1) end)
                        if timing=="custom" then Slider("Custom window",seconds or 1,1,10,.5,function(v) C.SetTiming(sid,tid,"custom",v) end," sec")
                        elseif timing=="control" then Paragraph(seconds and string.format("Budget: %.2f sec (%s).",seconds,reason) or "Unavailable: "..reason) end
                    end
                else unavailable=unavailable+1 end
            end
        end
        if count==0 then Paragraph("No follow-ups configured. Add a combination such as Gouge > Backstab.") end
        if unavailable>0 then Paragraph(unavailable.." saved follow-up(s) refer to abilities not on the current bars.") end
        if #entries>=2 then
            Fold("planAdd","Add ability combination",function()
                if not byID[draft.source] then draft.source=entries[1].id end
                Dropdown("After using",options,draft.source,function(v) draft.source=v; draft.target=nil end,nil,true)
                local targets={}
                local existing={}; for _,id in ipairs(C.OptionsRule(draft.source).follow) do existing[id]=true end
                for _,e in ipairs(entries) do if e.id~=draft.source and not existing[e.id] and not c.globalFollow[e.id] then targets[#targets+1]={e.id,e.name.." ("..e.cost..")"} end end
                local valid=false; for _,e in ipairs(targets) do if draft.target==e[1] then valid=true end end
                if not valid then draft.target=targets[1] and targets[1][1] or nil end
                Dropdown("Follow with",targets,draft.target,function(v) draft.target=v end,nil,true)
                Dropdown("New combination indicator",relationModes,draft.mode or "opportunity",function(v) draft.mode=v end,nil,true)
                Link("Add combination",function()
                    if not draft.target then api.say("Choose an available follow-up ability."); return end
                    Commit(function()
                        if C.SetLocal(draft.source,draft.target,draft.mode or "opportunity") then folds.planAdd=false; draft.target=nil
                        else api.say("At most three follow-ups per source.") end
                    end,true)
                end)
            end)
        else Paragraph("Put at least two energy abilities on your action bars to add a combination.") end
        Section("What should I save energy for?")
        local globalCount=0
        local globals={}
        for id,mode in pairs(c.globalFollow) do globals[#globals+1]={id,mode} end
        table.sort(globals,function(a,b) return a[1]<b[1] end)
        for _,g in ipairs(globals) do
            local id,mode=g[1],g[2]; globalCount=globalCount+1
            Text((byID[id] and byID[id].name or ("Spell "..id.." (not on bars)")).." - "..(mode=="warning" and "Reserve energy" or "Show opportunity"),0,y+5,W-90,WHITE)
            Button("Remove",W-84,y,84,function() Commit(function() C.SetGlobal(id,"off") end,true) end)
            y=y+30
            if byID[id] then Dropdown("Reservation indicator",relationModes,mode,function(v) C.SetGlobal(id,v) end) end
        end
        if globalCount==0 then Paragraph("No reservations configured. Add Kick to protect your next interrupt.") end
        if globalCount<3 and #entries>0 then
            Fold("planReserve","Add energy reservation",function()
                local choices={}; local kick
                for _,e in ipairs(entries) do if not c.globalFollow[e.id] then choices[#choices+1]={e.id,e.name}; if e.name=="Kick" then kick=e.id end end end
                local valid=false; for _,e in ipairs(choices) do if draft.reserve==e[1] then valid=true end end
                if not valid then draft.reserve=kick or (choices[1] and choices[1][1]) end
                Dropdown("Ability",choices,draft.reserve,function(v) draft.reserve=v end,nil,true)
                Dropdown("New reservation indicator",relationModes,draft.globalMode or "warning",function(v) draft.globalMode=v end,nil,true)
                Link("Add reservation",function()
                    if not draft.reserve then return end
                    Commit(function() if C.SetGlobal(draft.reserve,draft.globalMode or "warning") then folds.planReserve=false; draft.reserve=nil end end,true)
                end)
            end)
        end
    end
    Fold("planAppearance","Indicator appearance",function()
        Dropdown("Placement",{{"inside","Inside buttons"},{"outside","Outside buttons"}},c.placement,function(v) c.placement=v end)
        Dropdown("Alignment",{{"left","Left"},{"center","Center"},{"right","Right"}},c.align,function(v) c.align=v end)
        Dropdown("Repeat pip shape",{{"circle","Circle"},{"square","Square"},{"diamond","Diamond"}},c.repeatShape,function(v) c.repeatShape=v end)
        Slider("Pip size",c.size,4,24,1,function(v) c.size=v end," px")
        Slider("Spacing",c.spacing,0,10,1,function(v) c.spacing=v end," px")
        Slider("Opacity",math.floor(c.opacity*100+.5),20,100,5,function(v) c.opacity=v/100 end,"%")
        Fold("planDetail","More appearance settings",function()
            Slider("Outline",c.outline,0,3,1,function(v) c.outline=v end," px")
            Slider("Brightness",math.floor(c.brightness*100+.5),0,100,5,function(v) c.brightness=v/100 end,"%")
            Slider("Inactive pip opacity",math.floor(c.inactiveOpacity*100+.5),0,100,5,function(v) c.inactiveOpacity=v/100 end,"%")
            Slider("Vertical offset",c.offset,-24,24,1,function(v) c.offset=v end," px")
            Check("Pulse warning indicators",c.pulseWarnings,function(v) c.pulseWarnings=v end)
            Check("Show partial repeat pips",c.fraction,function(v) c.fraction=v end)
            Check("Hide inactive pips",c.hideInactive,function(v) c.hideInactive=v end)
            Slider("Maximum repeat pips",c.maxPips,1,6,1,function(v) c.maxPips=v end)
            Check("Separate follow-up appearance",c.separateFollow,function(v) c.separateFollow=v end)
            if c.separateFollow then
                local v=c.followStyle
                Dropdown("Follow-up placement",{{"inside","Inside buttons"},{"outside","Outside buttons"}},v.placement,function(x) v.placement=x end)
                Dropdown("Follow-up alignment",{{"left","Left"},{"center","Center"},{"right","Right"}},v.align,function(x) v.align=x end)
                Dropdown("Follow-up shape",{{"circle","Circle"},{"square","Square"},{"diamond","Diamond"}},v.shape,function(x) v.shape=x end)
                Slider("Follow-up size",v.size,4,24,1,function(x) v.size=x end," px")
                Slider("Follow-up spacing",v.spacing,0,10,1,function(x) v.spacing=x end," px")
                Slider("Follow-up outline",v.outline,0,3,1,function(x) v.outline=x end," px")
                Slider("Follow-up brightness",math.floor(v.brightness*100+.5),0,100,5,function(x) v.brightness=x/100 end,"%")
                Slider("Inactive follow-up opacity",math.floor(v.inactiveOpacity*100+.5),0,100,5,function(x) v.inactiveOpacity=x/100 end,"%")
                Slider("Follow-up vertical offset",v.offset,-24,24,1,function(x) v.offset=x end," px")
            end
        end)
        Fold("planColors","Ability colors",function()
            local names={"Purple","Brown","Red","Gold","Green","Blue","Pink","White"}
            for _,e in ipairs(entries) do
                local id=e.id; local _,selected=C.OptionsColor(id)
                Text(e.name,0,y+5,200,WHITE)
                for idx,color in ipairs(C.OptionsPalette()) do
                    local n=idx; local x=204+(idx-1)*38
                    local b=Button(idx==selected and "*" or "",x,y,34,function() Commit(function() C.SetColor(id,n) end,true) end,idx==selected)
                    if not b.resSwatch then b.resSwatch=b:CreateTexture(nil,"OVERLAY") end
                    b.resSwatch:ClearAllPoints(); b.resSwatch:SetSize(22,12); b.resSwatch:SetPoint("CENTER",b,"CENTER"); b.resSwatch:SetColorTexture(color[1],color[2],color[3],1); b.resSwatch:Show()
                    Tooltip(b,names[idx])
                end
                y=y+30
            end
        end)
    end)
    if c.enabled then
        Fold("planAdvanced","Advanced planning",function()
            Check("Respect follow-up cooldowns",c.followCooldowns~=false,function(v) c.followCooldowns=v end)
            Slider("Control-window safety margin",c.controlMargin,0,2,.1,function(v) c.controlMargin=v end," sec")
            Paragraph("Follow-ups use the selected time window. Repeat pips and cast counts estimate energy only, not full cast eligibility.")
            Dropdown("Starting template",templateModes,draft.template or c.template,function(v) draft.template=v end,nil,true)
            Paragraph("Applying a template replaces local rules, but keeps global reservations.")
            Link("Apply selected template",function()
                local v=draft.template or c.template
                if StaticPopupDialogs and StaticPopup_Show then
                    StaticPopupDialogs.ROGUEENERGYSWEEP_TEMPLATE={text="Replace local planning rules with this template?",button1="Apply",button2="Cancel",OnAccept=function() Commit(function() C.Command(v); SetEnabled(); draft.template=nil end,true) end,timeout=0,whileDead=true,hideOnEscape=true}
                    StaticPopup_Show("ROGUEENERGYSWEEP_TEMPLATE")
                else api.say("Use /resweep chains "..v.." to replace local rules.") end
            end)
        end)
    end
end
local function Advanced()
    local d=DB(); local c=d.chains
    Heading("Help & troubleshooting","Tools for testing the addon and reporting issues.")
    Section("Diagnostics")
    Check("Profile update performance",api.profiling(),function(v) api.profile(v) end)
    Link("API diagnostics and combat recording",function() api.command("api") end)
    Link("Diagnostics report",api.diagnostic)
    Link("Rescan action buttons",function() api.command("rescan") end)
    Link("Test on action bars",function() api.command("demo") end)
    Link("Legacy settings (fallback)",function() window:Hide(); api.command("legacy") end)
    Fold("developer","Developer settings",function()
        Slider("Assumed energy per second",c.regen,0,30,1,function(v) c.regen=v end)
        Paragraph("Used only for repeat and follow-up budgets. The live energy indicator reads the native energy curve.")
    end)
    Section("Reset settings")
    Link("Reset all settings...",function()
        if StaticPopupDialogs and StaticPopup_Show then
            StaticPopupDialogs.ROGUEENERGYSWEEP_UNIFIED_RESET={text="Reset all Rogue Energy Sweep settings?",button1="Reset",button2="Cancel",OnAccept=function() api.command("reset"); Go("overview") end,timeout=0,whileDead=true,hideOnEscape=true}
            StaticPopup_Show("ROGUEENERGYSWEEP_UNIFIED_RESET")
        else api.say("Use /resweep reset to confirm resetting all settings.") end
    end)
end
local pages={overview=Overview,bars=Bars,hud=HUD,planning=Planning,advanced=Advanced}
Render=function()
    Reset()
    for key,b in pairs(nav) do if key==page then b:LockHighlight() else b:UnlockHighlight() end end
    (pages[page] or Overview)()
    content:SetHeight(math.max(y+20,scroll:GetHeight()))
    if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
end
function O.Refresh()
    if not window or not window:IsShown() or busy or rendering then return end
    -- A delayed action-bar scan or other game event may request a full
    -- refresh during a drag. Keep the native slider alive until release.
    if draggingSlider then sliderRefreshPending=true; return end
    sliderRefreshPending=false
    for _,d in ipairs(pools.dropdown or {}) do if d.IsMenuOpen and d:IsMenuOpen() then return end end
    rendering=true
    local ok,err=pcall(Render)
    rendering=false
    if not ok then window:Hide(); api.say("Unified settings error: "..tostring(err)..". Use /resweep legacy.") end
end
local function Create()
    window=CreateFrame("Frame","RogueEnergySweepUnifiedOptions",UIParent,"BasicFrameTemplateWithInset")
    window:SetSize(760,620); window:SetPoint("CENTER"); window:SetFrameStrata("DIALOG"); window:EnableMouse(true)
    if UIParent.GetWidth and UIParent.GetHeight then window:SetScale(math.min(1,UIParent:GetWidth()/780,UIParent:GetHeight()/640)) end
    window:SetMovable(true); window:SetClampedToScreen(true); window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart",function(self) self:StartMoving() end); window:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
    if window.TitleText then window.TitleText:SetText("Rogue Energy Sweep") end
    if UISpecialFrames then table.insert(UISpecialFrames,window:GetName()) end
    window:SetScript("OnHide",function() CancelSliderDrag(); HidePreview() end)
    local divider=window:CreateTexture(nil,"ARTWORK"); divider:SetSize(1,520); divider:SetPoint("TOPLEFT",window,"TOPLEFT",184,-50); divider:SetColorTexture(.4,.34,.24,.8)
    for i,e in ipairs({{"overview","Overview"},{"bars","Energy indicators"},{"planning","Ability planning"},{"hud","Energy HUD"},{"advanced","Troubleshooting"}}) do
        local key=e[1]; local b=CreateFrame("Button",nil,window,"UIPanelButtonTemplate")
        b:SetSize(158,34); b:SetPoint("TOPLEFT",window,"TOPLEFT",16,-51-(i-1)*42); b:SetText(e[2]); b:SetScript("OnClick",function() Go(key) end); nav[key]=b
    end
    local footer=window:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); footer:SetPoint("BOTTOMLEFT",window,"BOTTOMLEFT",16,23); footer:SetText("Settings saved automatically.")
    scroll=CreateFrame("ScrollFrame","RogueEnergySweepUnifiedScroll",window,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",window,"TOPLEFT",202,-45); scroll:SetPoint("BOTTOMRIGHT",window,"BOTTOMRIGHT",-36,36)
    content=CreateFrame("Frame",nil,scroll); content:SetSize(W,540); scroll:SetScrollChild(content)
    window:Hide()
end
function O.Configure(a) api=a end
function O.Open(p,s)
    if not api or not DB() then return false end
    local ok,err=pcall(function()
        if not window then Create() end
        CancelSliderDrag()
        page=(p=="setup" and "overview") or p or "overview"; sub=s or "home"
        -- Compatibility aliases for prior slash-command entry points.
        local aliases={bars={filters={"barFilters"},appearance={"barAdvanced"},behavior={"barAdvanced"},ready={"barAdvanced"}},hud={abilities={"hudAbilities"},position={"hudAdvanced"},appearance={"hudAdvanced"}},planning={rules={"planRepeat","planAdd"},global={"planReserve"},appearance={"planAppearance"},followappearance={"planAppearance","planDetail"},templates={"planAdvanced"}}}
        local expanded=aliases[page] and aliases[page][sub]
        if expanded then for _,key in ipairs(expanded) do folds[key]=true end end
        window:Show(); scroll:SetVerticalScroll(0)
        rendering=true; Render(); rendering=false
    end)
    rendering=false
    if not ok then if window then window:Hide() end; api.say("Unified settings unavailable: "..tostring(err)); return false end
    return true
end
function O.Register()
    if launcher then return end
    launcher=CreateFrame("Frame","RogueEnergySweepSettingsLauncher")
    local title=launcher:CreateFontString(nil,"ARTWORK","GameFontNormalLarge"); title:SetPoint("TOPLEFT",16,-16); title:SetText("Rogue Energy Sweep")
    local desc=launcher:CreateFontString(nil,"ARTWORK","GameFontHighlight"); desc:SetPoint("TOPLEFT",title,"BOTTOMLEFT",0,-12); desc:SetWidth(420); desc:SetJustifyH("LEFT"); desc:SetText("Manage energy readiness, HUD layouts and ability planning in one window.")
    local open=CreateFrame("Button",nil,launcher,"UIPanelButtonTemplate"); open:SetSize(240,28); open:SetPoint("TOPLEFT",desc,"BOTTOMLEFT",0,-18); open:SetText("Open Rogue Energy Sweep settings"); open:SetScript("OnClick",function() O.Open("overview") end)
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category=Settings.RegisterCanvasLayoutCategory(launcher,"Rogue Energy Sweep"); Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then launcher.name="Rogue Energy Sweep"; InterfaceOptions_AddCategory(launcher) end
end

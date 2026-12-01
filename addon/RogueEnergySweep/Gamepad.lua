-- Forever native gamepad action bars. Read-only integration with Blizzard UI.
local _,ns=...
local G={}; ns.Gamepad=G
local api,root
local buttons,hooked={},{}
local rootHooked={}
local found,hookErrors=0,0
local function PublicCall(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...)
    if not ok or api.secret(a) or api.secret(b) then return nil end
    return a,b
end
local function Notify(button)
    if api then api.changed(button) end
end
function G.Configure(a) api=a end
function G.IsButton(button) return buttons[button]==true end
function G.Active()
    return root and PublicCall(root.IsShown,root)==true
end
function G.Spell(button)
    if not G.Active() or not G.IsButton(button) then return nil end
    -- Native standard button GetID is the absolute storage slot (actionpage=1).
    -- Blizzard's ActionBindingUtil documents GetActionInfo for those slots.
    local slot=api.safe(PublicCall(button.GetID,button))
    if not slot or slot<=0 or slot~=math.floor(slot) then return nil end
    local kind,id=PublicCall(GetActionInfo,slot)
    if kind=="spell" then
        id=api.safe(id)
        if id and id>0 and id==math.floor(id) then return id end
    end
    -- Targeting/utility actions, flyouts and macros are not direct spell slots.
end
local function HookScript(object,script,callback)
    if type(object.HookScript)~="function" or not pcall(object.HookScript,object,script,callback) then hookErrors=hookErrors+1 end
end
local function Hook(object,method,callback)
    if type(hooksecurefunc)~="function" or type(object[method])~="function" then hookErrors=hookErrors+1; return end
    if not pcall(hooksecurefunc,object,method,callback) then hookErrors=hookErrors+1 end
end
function G.Collect(add)
    root=GamepadMainActionBarFrame
    found=0
    if not root then return end
    if not rootHooked[root] then
        rootHooked[root]=true
        HookScript(root,"OnShow",function() api.scan() end)
        HookScript(root,"OnHide",function() Notify() end)
        local page=root.PageUnit
        if page then
            Hook(page,"OnPageChange",function() Notify() end)
            Hook(page,"SetActiveActionBar",function() Notify() end)
        else hookErrors=hookErrors+1 end
    end
    if not G.Active() then return end
    local page=root.PageUnit
    local bars=page and PublicCall(page.GetPageableActionBarsInIndexOrder,page)
    if type(bars)~="table" then return end
    -- All four bars, including hidden/compact modifier groups; no edit-mode,
    -- pet, targeting, possess, stance, or utility-only controls.
    for _,bar in ipairs(bars) do
        local list=bar.actionButtons
        if not api.secret(list) and type(list)=="table" then
            for _,button in ipairs(list) do
                if not api.secret(button) and button and type(button.GetID)=="function" and type(button.UpdateWithStorageId)=="function" then
                    buttons[button]=true
                    found=found+1; add(button)
                    if not hooked[button] then
                        hooked[button]=true
                        Hook(button,"UpdateWithStorageId",function(self) Notify(self) end)
                        Hook(button,"SetShapeToCircle",function() Notify() end)
                        Hook(button,"SetShapeToSquare",function() Notify() end)
                        HookScript(button,"OnSizeChanged",function() Notify() end)
                    end
                end
            end
        end
    end
end
-- Own mask only: never modify Blizzard's icon, masks or secure attributes.
function G.MaskTexture(record,texture)
    if not record.gamepadMask or not texture then return false end
    local ok=pcall(texture.AddMaskTexture,texture,record.gamepadMask)
    if not ok then record.gamepadMaskError="Native controller icon mask unavailable" end
    return ok
end
function G.Prepare(record)
    local ok=pcall(function()
        local mask=record.frame:CreateMaskTexture(nil,"ARTWORK")
        mask:SetAllPoints(record.frame)
        mask:SetAtlas("SquareMask",false)
        record.gamepadMask=mask
        if not G.MaskTexture(record,record.radial)
            or not G.MaskTexture(record,record.riseTint:GetStatusBarTexture())
            or not G.MaskTexture(record,record.rising:GetStatusBarTexture()) then error("Mask rejected") end
        if record.riseGradient then G.MaskTexture(record,record.riseGradient) end
        if record.line then G.MaskTexture(record,record.line) end
    end)
    if not ok then record.gamepadMaskError="Native controller icon mask unavailable" end
    G.RefreshShape(record)
end
function G.RefreshShape(record)
    local shape=record.button.activeButtonShape
    if api.secret(shape) or (shape~="Circle" and shape~="Square") then
        record.gamepadShape="unknown"; return
    end
    if record.gamepadShape==shape then return end
    record.gamepadShape=shape
    if record.gamepadMask then
        local ok=pcall(record.gamepadMask.SetAtlas,record.gamepadMask,shape=="Circle" and "CircleMask" or "SquareMask",false)
        if not ok then record.gamepadMaskError="Native controller icon mask unavailable" end
    end
end
function G.ShapeError(record,mode)
    if mode~="rising" and mode~="radial" then return nil end
    if record.gamepadShape=="unknown" then return "Native controller button shape unavailable" end
    return record.gamepadMaskError
end
function G.Status()
    return (G.Active() and "active" or "inactive").." | "..found.." native buttons discovered | "..hookErrors.." hook errors"
end

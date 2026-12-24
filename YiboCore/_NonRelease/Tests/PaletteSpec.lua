local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
for _,target in ipairs({"Mists","Forever","Retail"}) do
    local env,core,event,flush = Boot(target)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    assert(core:IsInitialized() and core:HasCapability("ui-theme",1))
    local theme = core.UITheme
    local bg = theme.Colors.bg
    local old = bg[1]
    local palette = {bg={.02,.08,.1,.96}}
    local count=0
    core.Events:Register("UI_THEME_CHANGED",{},function() count=count+1 end)
    assert(not theme:RegisterPalette("provider","air",2,palette))
    assert(not theme:RegisterPalette("provider","air",1,{bg={2,0,0,1}}))
    assert(theme:RegisterPalette("provider","air",1,palette))
    assert(not theme:RegisterPalette("other","air",1,palette))
    core.AccountView:ShowSettings("general")
    local frame=assert(core.AccountView.frame)
    local options=theme:PaletteOptions()
    assert(#options==3 and options[3].value=="air")
    local paint
    frame.SetBackdropColor=function(_,r) paint=r end
    palette.bg[1]=.4
    assert(theme:FollowPalette("provider","air") and paint==.02 and bg[1]==.02)
    assert(theme:RegisterPalette("provider","air",1,palette) and count==1)
    assert(theme:SelectPalette("ink") and paint==old)
    assert(theme:SelectPalette("air") and paint==.02)
    assert(not theme:UnregisterPalette("other","air"))
    assert(theme:UnregisterPalette("provider","air") and paint==old)
    local choice,actual=theme:GetSelection()
    assert(choice=="air" and actual=="ink")
    local _,new,fire,finish=Boot(target,core.Database:GetDB())
    fire("ADDON_LOADED");fire("PLAYER_LOGIN");fire("PLAYER_ENTERING_WORLD");finish()
    local preferred,visible=new.UITheme:GetSelection()
    assert(preferred=="air" and visible=="ink")
    assert(new.UITheme:RegisterPalette("provider","air",1,palette))
    assert(select(2,new.UITheme:GetSelection())=="air")
    assert(theme:RegisterPalette("provider","air",1,palette) and paint==.4)
    assert(theme:FollowPalette("provider",nil) and paint==.4)
    assert(theme:SelectPalette("follow") and paint==old)
    assert(frame==core.AccountView.frame and bg==theme.Colors.bg)
    print(target.." palette PASS")
end

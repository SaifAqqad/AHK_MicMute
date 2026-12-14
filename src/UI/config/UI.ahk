global ui_obj, about_obj, current_profile, hotkey_panels, current_hp, action_editor
    , onExitCallback, UI_scale:= A_ScreenDPI/96, UI_profileIsDirty:= 0
    , input_hook, input_hook_timer, key_set, modifier_set, is_multiple_mics:=0
    , overlay_recording_target:="", overlay_hotkey_helper:=new HotkeyPanel()

UI_create(p_onExitCallback){
    util_log("[UI] Creating 'config' window")
    features:= {"FEATURE_GPU_RENDERING": 0x1
        ,"FEATURE_BROWSER_EMULATION": 0x2AF8
        ,"FEATURE_96DPI_PIXEL": 0x1}
    UI_setIeFeatures(features, true)
    ui_obj:= new NeutronWindow()
    ui_obj.load(resources_obj.htmlFile.UI)
    UI_setIeFeatures(features, false)
    UI_loadCss(ui_obj)
    OnMessage(WM_SETTINGCHANGE, Func("UI_updateTheme"))
    onExitCallback:= p_onExitCallback
    UI_createAbout()
}

UI_Show(p_profile, setPos:=1){
    Thread, NoTimers
    util_log("[UI] Showing 'config' window")
    UI_updateTheme()
    UI_reset()
    UI_setProfile("", p_profile)
    UI_switchToTab("", ".main-tabs", "profiles_tab")
    UI_addTooltips()
    tray_defaults()
    ui_obj.Gui(Format("+LabelUI_ +MinSize{:i}x{:i} +OwnDialogs",785*UI_scale,500*UI_scale))
    ui_obj.Show(Format("{} w{:i} h{:i}", setPos? "Center" : "",820*UI_scale,650*UI_scale),"MicMute")
    ui_obj.doc.focus()
    if(Arg_isDebug || A_DebuggerName)
        Hotkey, ^F10, UI_HotReload
}

UI_HotReload(){
    ui_obj.load(resources_obj.htmlFile.UI)
    UI_setIeFeatures(features, false)
    UI_loadCss(ui_obj)
    UI_Show(current_profile.ProfileName, 0)
}

UI_setIeFeatures(f_obj, enabled){
    static reg_dir:= "SOFTWARE\Microsoft\Internet Explorer\Main\FeatureControl\"
        , executable:= A_IsCompiled? A_ScriptName : util_splitPath(A_AhkPath).fileName
    for feature, value in f_obj
        if(enabled)
            RegWrite, REG_DWORD, % "HKCU\" reg_dir feature, % executable, % value
        else
            RegDelete, % "HKCU\" reg_dir feature, % executable

}

UI_setProfile(_neutron, p_profile){
    if(UI_profileIsDirty)
        UI_warnProfileIsDirty()
    current_profile:= config_obj.getProfile(p_profile)
    ui_obj.doc.getElementById("profile_" p_profile).checked:= 1
    innerCont:= ui_obj.doc.getElementById("profile")
    innerCont.classList.add("hidden")
    sleep, 200
    hotkey_panels:= {}
    for _i, mic in current_profile.Microphone {
        if(mic.Name = "capture" || !ui_obj.doc.getElementById("mic_" mic.Name))
            mic.Name:= "Default"
        if(mic.MuteHotkey != mic.UnmuteHotkey)
            htype:= 0
        else if(mic.Inverted)
            htype:= 3
        else if(mic.PushToTalk)
            htype:= 2
        else
            htype:= 1
        hotkey_panels[mic.Name]:= new HotkeyPanel(mic.MuteHotkey, mic.UnmuteHotkey, htype)
        hotkey_panels[mic.Name].hybrid_ptt:= mic.HybridPTT
    }
    ui_obj.doc.getElementById("multiple_mics").checked:= is_multiple_mics:= current_profile.Microphone.Length()>1
    UI_onToggleMultiple()
    ui_obj.doc.getElementById("profile_name_field").value:= current_profile.ProfileName
    ui_obj.doc.getElementById("microphone").value:= current_profile.Microphone[1].Name
    UI_setHotkeyPanel(hotkey_panels[current_profile.Microphone[1].Name])
    ui_obj.doc.getElementById("SoundFeedback").checked:= current_profile.SoundFeedback
    ui_obj.doc.getElementById("UseCustomSounds").checked:= current_profile.SoundFeedbackUseCustomSounds
    UI_onRefreshOutputDeviceList("")
    ui_obj.doc.getElementById("output_device").value:= current_profile.SoundFeedbackDevice
    ui_obj.doc.getElementById("OnscreenFeedback").checked:= current_profile.OnscreenFeedback
    overlayConfig := current_profile.OnscreenOverlay
    overlayMode := overlayConfig.HasKey("Mode") ? overlayConfig.Mode : 1
    overlaySize := overlayConfig.HasKey("Size") ? overlayConfig.Size : 48
    overlayOpacity := overlayConfig.HasKey("Opacity") ? overlayConfig.Opacity : 88

    ui_obj.doc.getElementById("OnscreenOverlay").checked:= overlayConfig.Enabled
    ui_obj.doc.getElementById("OverlayMode").value:= overlayMode
    ui_obj.doc.getElementById("OverlayShow").value:= overlayConfig.ShowOnState
    ui_obj.doc.getElementById("OverlayShowActivityIndicator").checked:= overlayConfig.ShowActivityIndicator
    ui_obj.doc.getElementById("OverlayActivityIndicatorThreshold").value:= overlayConfig.HasKey("ActivityIndicatorThreshold") ? overlayConfig.ActivityIndicatorThreshold : 0
    ui_obj.doc.getElementById("OverlayUseCustomIcons").checked:= overlayConfig.UseCustomIcons
    ui_obj.doc.getElementById("OverlayTheme").value:= overlayConfig.Theme
    ui_obj.doc.getElementById("OverlaySize").value:= overlaySize
    ui_obj.doc.getElementById("OverlayOpacity").value:= overlayOpacity
    ui_obj.doc.getElementById("OverlayLockOnStartup").checked:= overlayConfig.LockOnStartup == "" ? 1 : overlayConfig.LockOnStartup
    ui_obj.doc.getElementById("OverlayAllowResizeWithWheel").checked:= overlayConfig.AllowResizeWithWheel == "" ? 1 : overlayConfig.AllowResizeWithWheel
    ui_obj.doc.getElementById("OverlayKeepTopMost").checked:= overlayConfig.KeepTopMost == "" ? 1 : overlayConfig.KeepTopMost
    ui_obj.doc.getElementById("OverlayClickThroughWhenLocked").checked:= overlayConfig.ClickThroughWhenLocked == "" ? 1 : overlayConfig.ClickThroughWhenLocked
    ui_obj.doc.getElementById("OverlayActiveColor").value:= UI_normalizeHexColor(overlayConfig.ActiveColor, "#2ECC71")
    ui_obj.doc.getElementById("OverlayIdleColor").value:= UI_normalizeHexColor(overlayConfig.IdleColor, "#8E8E93")
    ui_obj.doc.getElementById("OverlayMutedColor").value:= UI_normalizeHexColor(overlayConfig.MutedColor, "#E53935")
    UI_onUpdateOverlaySize(overlaySize)
    UI_onUpdateOverlayOpacity(overlayOpacity)
    UI_onUpdateOverlayMode(overlayMode)

    overlayLockHotkey := overlayConfig.HasKey("LockToggleHotkey") ? overlayConfig.LockToggleHotkey : "^!F10"
    overlayFindHotkey := overlayConfig.HasKey("FindHotkey") ? overlayConfig.FindHotkey : "^!F11"
    UI_setOverlayHotkeyField("OverlayLockToggleHotkey_input", overlayLockHotkey)
    UI_setOverlayHotkeyField("OverlayFindHotkey_input", overlayFindHotkey)
    ui_obj.doc.getElementById("VolumeLock").value:= current_profile.MicrophoneVolumeLock
    UI_onUpdateVolumeLock(current_profile.MicrophoneVolumeLock)
    ui_obj.doc.getElementById("ExcludeFullscreen").checked:= current_profile.ExcludeFullscreen
    ui_obj.doc.getElementById("OSDPos_x").value:= current_profile.OSDPos.x==-1? "" : current_profile.OSDPos.x
    ui_obj.doc.getElementById("OSDPos_y").value:= current_profile.OSDPos.y==-1? "" : current_profile.OSDPos.y
    ui_obj.doc.getElementById("ForegroundAppsOnly").checked := current_profile.ForegroundAppsOnly
    UI_onRefreshAppsList("")
    UI_setAfkTimeoutValue(current_profile.afkTimeout)
    ui_obj.doc.getElementById("PTTDelay").value:= current_profile.PTTDelay
    UI_onUpdateDelay(current_profile.PTTDelay)
    UI_onUpdateActivityIndicatorThreshold(current_profile.OnscreenOverlay.ActivityIndicatorThreshold)
    UI_onRefreshMicActions("")
    innerCont.classList.remove("hidden")
    UI_profileIsDirty:= 0
}

UI_reset(){
    UI_resetMicSelect()
    profiles:= ui_obj.doc.getElementById("profiles")
    defaultProfile:= ui_obj.doc.getElementById("default_profile")
    profiles.innerHTML:=""
    defaultProfile.innerHTML:=""
    for _i, profile in config_obj.Profiles {
        profiles.insertAdjacentHTML("beforeend",Format(template_profile_tag,profile.ProfileName))
        selected:= profile.ProfileName == config_obj.DefaultProfile? "selected" : ""
        defaultProfile.insertAdjacentHTML("beforeend",Format(template_default_profile, profile.ProfileName, selected))
    }
    config_obj.DefaultProfile:= ui_obj.doc.getElementById("default_profile").value
    if(config_obj.MuteOnStartup)
        ui_obj.doc.getElementById("MuteOnStartup").setAttribute("checked", 1)
    else
        ui_obj.doc.getElementById("MuteOnStartup").removeAttribute("checked")
    if(config_obj.ForceMicrophoneState)
        ui_obj.doc.getElementById("ForceMicrophoneState").setAttribute("checked", 1)
    else
        ui_obj.doc.getElementById("ForceMicrophoneState").removeAttribute("checked")
    if(config_obj.SwitchProfileOSD)
        ui_obj.doc.getElementById("SwitchProfileOSD").setAttribute("checked", 1)
    else
        ui_obj.doc.getElementById("SwitchProfileOSD").removeAttribute("checked")
    if(config_obj.AllowUpdateChecker)
        ui_obj.doc.getElementById("AllowUpdateChecker").setAttribute("checked", 1)
    else
        ui_obj.doc.getElementById("AllowUpdateChecker").removeAttribute("checked")
    if(config_obj.VoicemeeterIntegration)
        ui_obj.doc.getElementById("VoicemeeterIntegration").setAttribute("checked", 1)
    else
        ui_obj.doc.getElementById("VoicemeeterIntegration").removeAttribute("checked")
    if(config_obj.NotifyForAdminApps)
        ui_obj.doc.getElementById("NotifyForAdminApps").setAttribute("checked", 1)
    else
        ui_obj.doc.getElementById("NotifyForAdminApps").removeAttribute("checked")
    ui_obj.doc.getElementById("PreferTheme").value:= config_obj.PreferTheme
}

UI_onChange(_neutron, funcName, params*){
    if(fn:=Func(funcName))
        fn.call(params*)
    UI_profileIsDirty:= 1
}

UI_resetMicSelect(){
    if(config_obj.VoicemeeterIntegration && VoicemeeterController.isVoicemeeterInstalled(config_obj.VoicemeeterPath))
        vm:= VoicemeeterController.initVoicemeeter(config_obj.VoicemeeterPath)
    select:= ui_obj.doc.getElementById("microphone")
    select.innerHTML:=""
    devices:= UI_getMicrophonesList()
    for _i, device in devices {
        if(InStr(device, "VMR_") && vm){
            deviceInfo:=""
            RegExMatch(device, VoicemeeterController.BUS_STRIP_REGEX, deviceInfo)
            deviceName:= "Voicemeeter - " (vm[deviceInfo.type][deviceInfo.index]).name
            select.insertAdjacentHTML("beforeend", Format(template_mic, device, "", deviceName))
        }else{
            select.insertAdjacentHTML("beforeend", Format(template_mic, device, "", device))
        }
    }
    select.value:= "Default"
}

UI_setHotkeyPanel(hotkey_panel, delay:=0){
    innerCont:= ui_obj.doc.getElementById("hotkeys_panel")
    innerCont.classList.add("hidden")
    if(delay)
        sleep, %delay%
    current_hp:= hotkey_panel
    ; hotkey type
    ui_obj.doc.getElementById("hktype_" . current_hp.hotkeyType).checked:=1
    UI_onHotkeyType(current_hp.hotkeyType)
    ; mute panel
    ui_obj.doc.getElementById("mute_input").value:= current_hp.mute.hotkey_h
    ui_obj.doc.getElementById("mute_wildcard").checked:= current_hp.mute.wildcard
    ui_obj.doc.getElementById("mute_passthrough").checked:= current_hp.mute.passthrough
    ui_obj.doc.getElementById("mute_nt").checked:= current_hp.mute.nt
    ; unmute panel
    ui_obj.doc.getElementById("unmute_input").value:= current_hp.unmute.hotkey_h
    ui_obj.doc.getElementById("unmute_wildcard").checked:= current_hp.unmute.wildcard
    ui_obj.doc.getElementById("unmute_passthrough").checked:= current_hp.unmute.passthrough
    ui_obj.doc.getElementById("unmute_nt").checked:= current_hp.unmute.nt
    ui_obj.doc.getElementById("hybrid_ptt").checked:= current_hp.hybrid_ptt
    innerCont.classList.remove("hidden")
    UI_checkMicOptions()
}

UI_setAfkTimeoutValue(value){
    valueInput := ui_obj.doc.getElementById("afkTimeout")
    unitSelect := ui_obj.doc.getElementById("afkTimeoutUnit")

    if (!value){
        valueInput.value := ""
        unitSelect.value := "m"
        return
    }

    if (value >= 60000 && Mod(value, 60000) == 0){
        valueInput.value := value / 60000
        unitSelect.value := "m"
        return
    }

    valueInput.value := value / 1000
    unitSelect.value := "s"
}

UI_getAfkTimeoutValue(){
    valueInput := ui_obj.doc.getElementById("afkTimeout")
    unitSelect := ui_obj.doc.getElementById("afkTimeoutUnit")

    if (!valueInput.value)
        return 0

    if (unitSelect.value == "m")
        return valueInput.value * 60000

    return valueInput.value * 1000
}

UI_updateHotkeyOption(option, isRootValue:=0){
    elem:= ui_obj.doc.getElementById(option)
    if(isRootValue){
        current_hp[option]:= elem.checked? 1 : 0
        return
    }
    option:= StrSplit(option, "_")
    current_hp.updateOption(option[1], option[2], elem.checked? 1 : 0)
    util_log(Format("[UI] {} hotkey set to: {}", option[1], current_hp[option[1]].hotkey))
}

UI_onSaveProfile(neutron, noReset:=0){
    UI_profileIsDirty:= 0
    current_profile.SoundFeedback:= ui_obj.doc.getElementById("SoundFeedback").checked? 1 : 0
    current_profile.SoundFeedbackUseCustomSounds:= ui_obj.doc.getElementById("UseCustomSounds").checked? 1 : 0
    current_profile.SoundFeedbackDevice:= ui_obj.doc.getElementById("output_device").value
    current_profile.OnscreenFeedback:= ui_obj.doc.getElementById("OnscreenFeedback").checked? 1 : 0
    current_profile.OnscreenOverlay.Enabled:= ui_obj.doc.getElementById("OnscreenOverlay").checked? 1 : 0
    current_profile.ExcludeFullscreen:= ui_obj.doc.getElementById("ExcludeFullscreen").checked? 1 : 0
    current_profile.OnscreenOverlay.ShowOnState:= ui_obj.doc.getElementById("OverlayShow").value+0
    current_profile.OnscreenOverlay.Mode:= ui_obj.doc.getElementById("OverlayMode").value+0
    current_profile.OnscreenOverlay.ShowActivityIndicator:= ui_obj.doc.getElementById("OverlayShowActivityIndicator").checked? 1 : 0
    current_profile.OnscreenOverlay.UseCustomIcons:= ui_obj.doc.getElementById("OverlayUseCustomIcons").checked? 1 : 0
    current_profile.OnscreenOverlay.ActivityIndicatorThreshold:= ui_obj.doc.getElementById("OverlayActivityIndicatorThreshold").value+0
    current_profile.OnscreenOverlay.Theme:= ui_obj.doc.getElementById("OverlayTheme").value+0
    current_profile.OnscreenOverlay.Size:= ui_obj.doc.getElementById("OverlaySize").value+0
    current_profile.OnscreenOverlay.Opacity:= ui_obj.doc.getElementById("OverlayOpacity").value+0
    current_profile.OnscreenOverlay.ActiveColor:= UI_normalizeHexColor(ui_obj.doc.getElementById("OverlayActiveColor").value, "#2ECC71")
    current_profile.OnscreenOverlay.IdleColor:= UI_normalizeHexColor(ui_obj.doc.getElementById("OverlayIdleColor").value, "#8E8E93")
    current_profile.OnscreenOverlay.MutedColor:= UI_normalizeHexColor(ui_obj.doc.getElementById("OverlayMutedColor").value, "#E53935")
    current_profile.OnscreenOverlay.LockOnStartup:= ui_obj.doc.getElementById("OverlayLockOnStartup").checked? 1 : 0
    current_profile.OnscreenOverlay.AllowResizeWithWheel:= ui_obj.doc.getElementById("OverlayAllowResizeWithWheel").checked? 1 : 0
    current_profile.OnscreenOverlay.KeepTopMost:= ui_obj.doc.getElementById("OverlayKeepTopMost").checked? 1 : 0
    current_profile.OnscreenOverlay.ClickThroughWhenLocked:= ui_obj.doc.getElementById("OverlayClickThroughWhenLocked").checked? 1 : 0
    current_profile.OnscreenOverlay.LockToggleHotkey:= UI_getOverlayHotkeyField("OverlayLockToggleHotkey_input")
    current_profile.OnscreenOverlay.FindHotkey:= UI_getOverlayHotkeyField("OverlayFindHotkey_input")
    current_profile.afkTimeout:= UI_getAfkTimeoutValue()
    current_profile.LinkedApp:= ui_obj.doc.getElementById("LinkedApp").value
    current_profile.ForegroundAppsOnly:= ui_obj.doc.getElementById("ForegroundAppsOnly").checked? 1 : 0
    current_profile.PTTDelay:= ui_obj.doc.getElementById("PTTDelay").value+0
    current_profile.OSDPos.x:= (val:= ui_obj.doc.getElementById("OSDPos_x").value)? val : -1
    current_profile.OSDPos.y:= (val:= ui_obj.doc.getElementById("OSDPos_y").value)? val : -1
    current_profile.MicrophoneVolumeLock:= ui_obj.doc.getElementById("VolumeLock").value+0
    current_profile.Microphone:= Array()
    for mic, hp in hotkey_panels {
        if(!hp.mute.hotkey && !hp.unmute.hotkey)
            Continue
        if(hp.hotkeyType)
            hp.unmute:= hp.mute
        if(!hp.isTypeValid())
            Continue
        current_profile.Microphone.Push(new MicrophoneTemplate(mic
            , hp.mute.hotkey
            , hp.unmute.hotkey
            , (hp.hotkeyType >= 2? 1 : 0)
            , hp.hybrid_ptt
            , (hp.hotkeyType == 3? 1 : 0)))
    }
    if(!current_profile.Microphone.Length()){
        current_profile.Microphone.Push(new MicrophoneTemplate("Default", "", ""))
    }
    config_obj.exportConfig()
    if(!noReset){
        UI_reset()
        UI_setProfile(neutron, current_profile.ProfileName)
    }
    UI_notify("Profile saved")
}

UI_onDeleteProfile(neutron){
    if(current_profile.ProfileName == config_obj.DefaultProfile){
        UI_notify("Cannot delete default profile")
        return
    }
    config_obj.deleteProfile(current_profile.ProfileName)
    UI_profileIsDirty:= 0
    UI_reset()
    UI_setProfile(neutron, config_obj.DefaultProfile)
    UI_notify("Profile deleted")
}

UI_onCreateProfile(neutron){
    static profileIndex:= 0
    if(!profileIndex)
        profileIndex:= config_obj.Profiles.Length()+1
    Try config_obj.getProfile("Profile " . profileIndex)
    catch {
        config_obj.createProfile("Profile " . profileIndex)
        UI_reset()
        UI_setProfile(neutron, "Profile " . profileIndex++)
        UI_notify("Profile created")
        return
    }
    ;if no error is thrown -> Profile %num% already exists
    profileIndex++
    UI_onCreateProfile(neutron)
}

UI_onRecord(type){
    ;stop any other input hook
    if(input_hook.InProgress){
        input_hook.Stop()
        sleep, 30
    }
    ;reset hotkey stackset
    key_set:= new StackSet()
    modifier_set:= new StackSet()
    ;hide record button and show stop button
    UI_hideElemID(type . "_record")
    UI_showElemID(type . "_stop")
    ;setup stop button timer
    input_hook_timer:= Func("UI_updateStopTimer").Bind(type . "_stop")
    input_hook_timer.Call()
    SetTimer, % input_hook_timer, 1000
    ;reset textbox content
    inputElem:= ui_obj.doc.getElementByID(type . "_input")
    inputElem.value:=""
    inputElem.placeholder:="Recording"
    ;setup a new input hook
    input_hook:= InputHook("L0 T3","{Enter}{Escape}")
    input_hook.KeyOpt("{ALL}", "NI")
    input_hook.VisibleText:= false
    input_hook.VisibleNonText:= false
    input_hook.OnKeyDown:= Func("UI_addKey").Bind(type)
    input_hook.OnEnd:= Func("UI_onStop").Bind(type)
    input_hook.Start()
    ;setup workaround for mouse back and forward buttons
    funcObj:= Func("UI_addKey").Bind(type,"",0x5, 0x0)
    Hotkey, *XButton1, % funcObj, On UseErrorLevel
    funcObj:= Func("UI_addKey").Bind(type,"",0x6, 0x0)
    Hotkey, *XButton2, % funcObj, On UseErrorLevel
}

UI_addKey(type, _InputHook, VK, SC){
    key_name:= GetKeyName(Format("vk{:x}sc{:x}", VK, SC))
        , inputElem:= ui_obj.doc.getElementByID(type "_input")
        , unq:=""
    if(StrLen(key_name) == 1)
        key_name:= Format("{:U}", key_name)
    key_name:= current_hp[type].nt? current_hp.modifierToNeutral(key_name) : key_name
    if(current_hp.isModifier(key_name))
        unq:= modifier_set.push(key_name)
    else
        unq:= key_set.push(key_name)

    if(unq)
        inputElem.value := inputElem.value . key_name . " + "
}

UI_onStop(type, _InputHook:=""){
    ;if the func is not called by the input hook -> stop the input hook
    if(input_hook.InProgress){
        input_hook.Stop()
        return
    }
    inputElem:= ui_obj.doc.getElementByID(type "_input")
    stopElem:= ui_obj.doc.getElementById(type "_stop").firstElementChild
    hp:= current_hp[type]
    tempSet:= new StackSet()

    inputElem.placeholder:="Click Record"
    stopElem.value:= 3
    stopElem.innerText:="Stop"

    SetTimer, % input_hook_timer, Off
    UI_hideElemID(type "_stop")
    UI_showElemID(type "_record")
    ;turn off the extra hotkeys for mouse buttons workaround
    Hotkey, *XButton1, Off, UseErrorLevel
    Hotkey, *XButton2, Off, UseErrorLevel

    loop % modifier_set.data.Length()
        tempSet.push(modifier_set.dequeue())
    loop % key_set.data.Length()
        tempSet.push(key_set.dequeue())
    try current_hp.setFromKeySet(type, tempSet, hp.wildcard, hp.passthrough, hp.nt)
    catch err{
        UI_notify(err)
        hp.hotkey:= hp.hotkey_h:= ""
    }
    UI_setHotkeyPanel(current_hp)
    util_log(Format("[UI] {} hotkey set to: {}", type, current_hp[type].hotkey))
}

UI_getOverlayHotkeyDefault(settingKey){
    switch settingKey {
        case "OverlayLockToggleHotkey":
            return "^!F10"
        case "OverlayFindHotkey":
            return "^!F11"
    }
    return ""
}

UI_hotkeyToDisplay(hotkey){
    if(!hotkey)
        return ""
    return overlay_hotkey_helper.hotkeyToKeys(hotkey)
}

UI_setOverlayHotkeyField(inputId, hotkey){
    inputElem:= ui_obj.doc.getElementById(inputId)
    if(!inputElem)
        return

    hotkey:= Trim(hotkey)
    inputElem.value:= UI_hotkeyToDisplay(hotkey)
    inputElem.setAttribute("data-hotkey", hotkey)
}

UI_getOverlayHotkeyField(inputId){
    inputElem:= ui_obj.doc.getElementById(inputId)
    if(!inputElem)
        return ""

    hotkey:= Trim(inputElem.getAttribute("data-hotkey"))
    return hotkey
}

UI_onRecordOverlayHotkey(settingKey){
    if(input_hook.InProgress){
        input_hook.Stop()
        Sleep, 30
    }

    key_set:= new StackSet()
    modifier_set:= new StackSet()
    overlay_recording_target:= settingKey

    UI_hideElemID(settingKey . "_record")
    UI_showElemID(settingKey . "_stop")

    input_hook_timer:= Func("UI_updateStopTimer").Bind(settingKey . "_stop")
    input_hook_timer.Call()
    SetTimer, % input_hook_timer, 1000

    inputElem:= ui_obj.doc.getElementByID(settingKey . "_input")
    inputElem.value:= ""
    inputElem.placeholder:= "Recording"

    input_hook:= InputHook("L0 T3","{Enter}{Escape}")
    input_hook.KeyOpt("{ALL}", "NI")
    input_hook.VisibleText:= false
    input_hook.VisibleNonText:= false
    input_hook.OnKeyDown:= Func("UI_addOverlayHotkeyKey")
    input_hook.OnEnd:= Func("UI_onStopOverlayHotkey").Bind(settingKey)
    input_hook.Start()

    funcObj:= Func("UI_addOverlayHotkeyKey").Bind("", 0x5, 0x0)
    Hotkey, *XButton1, % funcObj, On UseErrorLevel
    funcObj:= Func("UI_addOverlayHotkeyKey").Bind("", 0x6, 0x0)
    Hotkey, *XButton2, % funcObj, On UseErrorLevel
}

UI_addOverlayHotkeyKey(_InputHook, VK, SC){
    if(!overlay_recording_target)
        return

    key_name:= GetKeyName(Format("vk{:x}sc{:x}", VK, SC))
    if(StrLen(key_name) == 1)
        key_name:= Format("{:U}", key_name)

    key_name:= overlay_hotkey_helper.modifierToNeutral(key_name)
    if(overlay_hotkey_helper.isModifier(key_name))
        unq:= modifier_set.push(key_name)
    else
        unq:= key_set.push(key_name)

    if(unq){
        inputElem:= ui_obj.doc.getElementByID(overlay_recording_target . "_input")
        inputElem.value:= inputElem.value . key_name . " + "
    }
}

UI_onStopOverlayHotkey(settingKey, _InputHook:=""){
    if(input_hook.InProgress){
        input_hook.Stop()
        return
    }

    inputElem:= ui_obj.doc.getElementByID(settingKey . "_input")
    stopElem:= ui_obj.doc.getElementById(settingKey . "_stop").firstElementChild
    tempSet:= new StackSet()

    inputElem.placeholder:= "Click Record"
    stopElem.value:= 3
    stopElem.innerText:= "Stop"

    SetTimer, % input_hook_timer, Off
    UI_hideElemID(settingKey . "_stop")
    UI_showElemID(settingKey . "_record")

    Hotkey, *XButton1, Off, UseErrorLevel
    Hotkey, *XButton2, Off, UseErrorLevel

    loop % modifier_set.data.Length()
        tempSet.push(modifier_set.dequeue())
    loop % key_set.data.Length()
        tempSet.push(key_set.dequeue())

    overlayHotkey:= ""
    try {
        overlay_hotkey_helper.setFromKeySet("mute", tempSet, 0, 0, 1)
        overlayHotkey:= overlay_hotkey_helper.mute.hotkey
    } catch err {
        UI_notify(err)
    }

    UI_setOverlayHotkeyField(settingKey . "_input", overlayHotkey)
    overlay_recording_target:= ""
    UI_profileIsDirty:= 1
    util_log("[UI] Overlay hotkey '" settingKey "' set to: " (overlayHotkey ? overlayHotkey : "<disabled>"))
}
UI_onClearHotkey(_neutron:=""){
    mic:= ui_obj.doc.getElementById("microphone").value
    hotkey_panels[mic]:= new HotkeyPanel("","",1)
    UI_setHotkeyPanel(hotkey_panels[mic], 200)
    UI_profileIsDirty:=1
}

UI_onRefreshDeviceList(neutron){
    UI_resetMicSelect()
    UI_checkMicOptions()
    if(current_profile.Microphone[1].Name)
        ui_obj.doc.getElementById("microphone").value:= current_profile.Microphone[1].Name
    UI_onSetMicrophone(ui_obj.doc.getElementById("microphone").value)
    if(neutron)
        UI_notify("Refreshed devices")
}

UI_onRefreshOutputDeviceList(neutron){
    select:= ui_obj.doc.getElementById("output_device")
    select.innerHTML:= ""
    devices:= new SoundPlayer().devices
    for _i, device in devices {
        select.insertAdjacentHTML("beforeend", Format(template_output, device, device = current_profile.SoundFeedbackDevice? "selected":""))
    }
    if(current_profile.SoundFeedbackDevice != select.value)
        select.insertAdjacentHTML("beforeend", Format(template_output, current_profile.SoundFeedbackDevice, "selected"))
    if(neutron)
        UI_notify("Refreshed devices")
}

UI_checkMicOptions(){
    devices:= UI_getMicrophonesList(), numPanels:=0
    for _i, device in devices {
        micOption:= ui_obj.doc.getElementById("mic_" device)
        if(hotkey_panels[device].mute.hotkey_h){
            micOption.innerText:= (InStr(micOption.innerText, "*")? "" : "* ") . micOption.innerText
            numPanels++
        }else{
            micOption.innerText:= StrReplace(micOption.innerText, "* ")
        }
    }
}

; returns a list of all microphones, even if they are not currently available
UI_getMicrophonesList(){
    inputDevices:= new StackSet("Default", "All Microphones", VA_GetDeviceList("capture")*)
    inputDevices.pushAll(VMR_GetDeviceList()*)
    for _i, mic in current_profile.Microphone {
        inputDevices.push(mic.Name)
    }
    return inputDevices.data
}

VMR_GetDeviceList(){
    deviceList:= Array()
    if(config_obj.VoicemeeterIntegration && VoicemeeterController.isVoicemeeterInstalled(config_obj.VoicemeeterPath)){
        vm:= VoicemeeterController.initVoicemeeter(config_obj.VoicemeeterPath)
        for i, bus in vm.bus {
            if(!bus.isPhysical())
                deviceList.push("VMR_Bus[" i "]")
        }
        for i, _strip in vm.strip {
            deviceList.push("VMR_Strip[" i "]")
        }
    }
    return deviceList
}

UI_onUpdateDelay(delay){
    ui_obj.doc.getElementByID("PTTDelay_text").value:= delay . " ms"
}

UI_onUpdateOverlaySize(size){
    ui_obj.doc.getElementByID("OverlaySize_text").value:= size . " px"
}

UI_onUpdateOverlayOpacity(opacity){
    ui_obj.doc.getElementByID("OverlayOpacity_text").value:= (opacity ? opacity : 0) . "%"
}

UI_onUpdateOverlayMode(mode:=""){
    if(mode = "")
        mode:= ui_obj.doc.getElementById("OverlayMode").value+0

    iconModeOnlyGroup:= ui_obj.doc.getElementById("overlay_icon_only_group")
    if(iconModeOnlyGroup){
        if(mode == 1)
            iconModeOnlyGroup.classList.add("row-hidden")
        else
            iconModeOnlyGroup.classList.remove("row-hidden")
    }
}

UI_onResetOverlayPosition(){
    current_profile.OnscreenOverlay.Position:= [ { x: -1, y: -1 } ]
    UI_notify("Overlay position will reset after saving")
}

UI_onFindOverlayNow(_neutron:=""){
    UI_onSaveProfile("", 1)

    prevMouseCoordMode:= A_CoordModeMouse
    CoordMode, Mouse, Screen
    MouseGetPos, mouseX, mouseY
    if(prevMouseCoordMode != "")
        CoordMode, Mouse, % prevMouseCoordMode
    util_log("[UI] Overlay find requested with mouse(screen)=[" mouseX ", " mouseY "]")

    display:= DisplayDevices.getByPosition(mouseX, mouseY)
    if(!display)
        display:= DisplayDevices.getPrimary()

    if(!display){
        UI_notify("Could not determine display for overlay", -5000)
        return
    }

    overlaySize:= current_profile.OnscreenOverlay.Size ? current_profile.OnscreenOverlay.Size : 48
    targetX:= Round(mouseX - (overlaySize / 2))
    targetY:= Round(mouseY - (overlaySize / 2))

    minX:= display.Bounds.Left
    minY:= display.Bounds.Top
    maxX:= display.Bounds.Right - overlaySize
    maxY:= display.Bounds.Bottom - overlaySize

    if(maxX < minX)
        maxX:= minX
    if(maxY < minY)
        maxY:= minY

    targetX:= targetX < minX ? minX : (targetX > maxX ? maxX : targetX)
    targetY:= targetY < minY ? minY : (targetY > maxY ? maxY : targetY)

    current_profile.OnscreenOverlay.Position:= [ { x: targetX, y: targetY, DisplayId: display.Id } ]
    current_profile.OnscreenOverlay.Enabled:= 1
    current_profile.OnscreenOverlay.ShowOnState:= 2
    current_profile.OnscreenOverlay.LockOnStartup:= 0

    util_log("[UI] Requesting overlay relocation near cursor at [" Round(targetX) ", " Round(targetY) "] on display " display.Id)
    config_obj.exportConfig()

    UI_notify("Repositioning overlay near cursor... reloading in 1 second")
    SetTimer, UI_close, -1000
}

UI_normalizeHexColor(color, fallback := "#FFFFFF"){
    color:= Trim(color)
    if(!color)
        return fallback

    if(SubStr(color, 1, 1) != "#")
        color:= "#" color

    if(RegExMatch(color, "i)^#([0-9a-f]{3}|[0-9a-f]{6})$"))
        return color

    return fallback
}

UI_onUpdateVolumeLock(volume){
    if(volume == 0)
        ui_obj.doc.getElementByID("VolumeLock_text").value:= "Disabled"
    else
        ui_obj.doc.getElementByID("VolumeLock_text").value:= volume . " %"
}

UI_onHotkeyType(type, delay:=0){
    static hideElemFunc:= Func("UI_hideElemID").Bind("unmute_box")
    innerCont:= ui_obj.doc.getElementById("hotkey_panels_group")
    innerCont.classList.add("hidden")
    if(delay)
        sleep, %delay%
    u_box:= ui_obj.doc.getElementById("unmute_box")
    afk_row:= ui_obj.doc.getElementById("afkTimeout_group")
    delay_row:= ui_obj.doc.getElementById("PTTDelay_group")
    hybrid_ptt_tag:= ui_obj.doc.getElementById("hybrid_ptt_tag")
    current_hp.hotkeyType:= type
    if(type == 0){
        u_box.classList.remove("is-hidden")
        u_box.classList.remove("box-hidden")
        afk_row.classList.remove("is-hidden")
        delay_row.classList.add("is-hidden")
        hybrid_ptt_tag.classList.add("is-hidden")
        ui_obj.doc.getElementByID("mute_label").innerText:= "Mute hotkey"
    }else if(type == 1){
        u_box.classList.add("box-hidden")
        afk_row.classList.remove("is-hidden")
        delay_row.classList.add("is-hidden")
        hybrid_ptt_tag.classList.add("is-hidden")
        ui_obj.doc.getElementByID("mute_label").innerText:= "Toggle hotkey"
        SetTimer, % hideElemFunc, -100
    }else if(type == 2){
        u_box.classList.add("box-hidden")
        afk_row.classList.add("is-hidden")
        delay_row.classList.remove("is-hidden")
        hybrid_ptt_tag.classList.remove("is-hidden")
        ui_obj.doc.getElementByID("mute_label").innerText:= "Push-to-talk hotkey"
        SetTimer, % hideElemFunc, -100
    }else if(type == 3){
        u_box.classList.add("box-hidden")
        afk_row.classList.add("is-hidden")
        delay_row.classList.remove("is-hidden")
        hybrid_ptt_tag.classList.remove("is-hidden")
        ui_obj.doc.getElementByID("mute_label").innerText:= "Push-to-mute hotkey"
        SetTimer, % hideElemFunc, -100
    }
    if(delay)
        Sleep, 40
    innerCont.classList.remove("hidden")
}

UI_onSetMicrophone(mic_name){
    ui_obj.doc.getElementById("hotkeys_panel").classList.add("hidden")
    func:= Func("UI_asyncOnSetMicrophone").Bind(mic_name)
    SetTimer, % func, -200
}

UI_asyncOnSetMicrophone(mic_name){
    if(!hotkey_panels[mic_name]){
        hotkey_panels[mic_name]:= new HotkeyPanel("","",1)
    }
    if(is_multiple_mics){
        UI_setHotkeyPanel(hotkey_panels[mic_name])
    }else{
        hotkey_panels:= {}
        hotkey_panels[mic_name]:= current_hp
        UI_setHotkeyPanel(hotkey_panels[mic_name])
    }
    ui_obj.doc.getElementById("hotkeys_panel").classList.remove("hidden")
}

UI_onGlobalOption(_neutron, option, setState){
    elem:= ui_obj.doc.getElementById(option)
    if(setState)
        elem.checked:= !elem.checked
    config_obj[option]:= elem.checked? 1 : 0
    config_obj.exportConfig()
    UI_notify("Configuration saved")
}

UI_onOSDset(){
    ui_obj.Gui("+OwnDialogs")
    pox_x:= ui_obj.doc.getElementByID("OSDPos_x")
    pox_y:= ui_obj.doc.getElementByID("OSDPos_y")
    MsgBox, 65, MicMute, Click OK then drag the OSD to the `nwanted position and right click it`nor click Cancel to reset.
    IfMsgBox, Cancel
        Goto, _reset
    ui_obj.Minimize()
    editor_osd:= new OSD(current_profile.OSDPos,,Func("UI_onConfirmOSDPos"))
    editor_osd.setTheme(util_getSystemTheme().Apps)
    editor_osd.showPosEditor()
    return
    _reset:
        pox_x.value:=""
        pox_y.value:=""
    return
}

UI_onConfirmOSDPos(x,y){
    ui_obj.doc.getElementByID("OSDPos_x").value:= x
    ui_obj.doc.getElementByID("OSDPos_y").value:= y
    Gui, % ui_obj.hWnd ":Restore"
}

UI_onUpdateActivityIndicatorThreshold(sensitivity){
    ui_obj.doc.getElementByID("OverlayActivityIndicatorThreshold_text").value:= (sensitivity ? sensitivity : 0) . "%"
}

UI_onChangeProfileName(neutron, event){
    str:= event.target.value:= StrReplace(Trim(event.target.value), "\")
    Try{
        if(!str || str == current_profile.ProfileName){
            event.target.value:= current_profile.ProfileName
            return
        }else{
            config_obj.getProfile(str) ;if this fails then str is unique, otherwise user gets notified
            UI_notify(Format("Profile '{}' already exists",str))
            event.target.value:= current_profile.ProfileName ; reset changes
            return
        }
    }
    if(current_profile.ProfileName == config_obj.DefaultProfile){
        config_obj.DefaultProfile:= str
    }
    current_profile.ProfileName:= str
    ui_obj.doc.getElementById("profile").classList.add("hidden")
    Sleep, 100
    config_obj.exportConfig()
    UI_reset()
    UI_setProfile(neutron,str)
    UI_notify("Profile name saved")
}

UI_onToggleMultiple(){
    is_multiple_mics:= ui_obj.doc.getElementById("multiple_mics").checked
    overlayTab:= ui_obj.doc.getElementById("overlay_tab")
    overlayContent:= ui_obj.doc.getElementById("overlay_tab_content")
    activeProfileTab:= ui_obj.qs(".profile-tabs li.is-active")

    if(is_multiple_mics){
        if(overlayTab)
            overlayTab.classList.add("hidden")

        if(overlayContent){
            overlayContent.classList.add("tab-hidden")
            overlayContent.classList.add("hidden")
        }

        if(activeProfileTab && activeProfileTab.id == "overlay_tab")
            UI_switchToTab("", ".profile-tabs", "hotkeys_tab")
    }else{
        if(overlayTab)
            overlayTab.classList.remove("hidden")

        if(hotkey_panels.Count()>1)
            for mic, panel in hotkey_panels
                if(panel!= current_hp)
                    hotkey_panels.Delete(mic)
    }

    UI_checkMicOptions()
}

UI_updateStopTimer(id){
    buttonElem:= ui_obj.doc.getElementById(id).firstElementChild
    buttonElem.innerText:= Format("Stop ({})", buttonElem.value)
    buttonElem.value := buttonElem.value - 1
    if(buttonElem.value = 0){
        Try SetTimer,, Off
        buttonElem.value := 3
    }

}

UI_onToggleForegroundApps(){
    current_profile.ForegroundAppsOnly:= ui_obj.doc.getElementById("ForegroundAppsOnly").checked? 1 : 0
    UI_onRefreshAppsList("")
}

UI_onRefreshAppsList(neutron){
    processes := util_getRunningProcesses(!current_profile.ForegroundAppsOnly)

    ; Add existing linked app to list if it's not running
    if(current_profile.LinkedApp && !processes.HasKey(current_profile.LinkedApp)){
        processes[current_profile.LinkedApp] := { name: current_profile.LinkedApp }
    }

    select:= ui_obj.doc.getElementById("LinkedApp")
    select.innerHTML:=""
    select.insertAdjacentHTML("beforeend", Format(template_app, "", "Select an app", "selected"))

    for _i, proc in processes {
        isSelected:= proc.name = current_profile.LinkedApp
        titleValue:= util_firstNonEmpty(proc.description, proc.title)

        label:= titleValue ? Format("{} ({})", titleValue, proc.name) : proc.name
        select.insertAdjacentHTML("beforeend", Format(template_app, proc.name, label, isSelected? "selected" : ""))
    }

    if(neutron)
        UI_notify("Refreshed running apps")
}

UI_displayProfileRename(neutron, p_profile){
    if(current_profile.ProfileName != p_profile)
        UI_setProfile(neutron,p_profile)
    ui_obj.qs("#profileRenameModal > .page-mask").classList.remove("hidden")
    ui_obj.qs("#profileRenameModal > .modal-contents").classList.remove("hidden")
    ui_obj.qs(".main").classList.add("is-clipped")
    field:= ui_obj.doc.getElementById("profile_name_field")
    field.focus()
    field.setSelectionRange(ln:=StrLen(field.value),ln)
}

UI_hideProfileRename(_neutron, event:=""){
    maskElem:= ui_obj.qs("#profileRenameModal > .page-mask")
    pElem:= ui_obj.qs("#profileRenameModal > .modal-contents")
    if(!event){
        maskElem.classList.add("hidden")
        pElem.classList.add("hidden")
        ui_obj.qs(".main").classList.remove("is-clipped")
        return
    }
    switch event.keyCode {
        case 0x1B,0x0D:
            pElem.firstElementChild.blur()
            maskElem.classList.add("hidden")
            pElem.classList.add("hidden")
            ui_obj.qs(".main").classList.remove("is-clipped")
    }
}

UI_showHelpModal(_neutron, title){
    ui_obj.qs("#helpModal .modal-card-title").innerText:= title
    ui_obj.qs("#helpModal .content").innerHTML:= UI_helpText[title]
    ui_obj.qs("#helpModal > .page-mask").classList.remove("hidden")
    ui_obj.qs("#helpModal > .modal-contents").classList.remove("hidden")
    ui_obj.qs(".main").classList.add("is-clipped")
    ui_obj.qs("#helpModal .card").focus()
}

UI_hideHelpModal(_neutron, event:=""){
    maskElem:= ui_obj.qs("#helpModal > .page-mask")
    pElem:= ui_obj.qs("#helpModal > .modal-contents")
    if(!event || event.keyCode = 0x1B || event.keyCode = 0x0D){
        maskElem.classList.add("hidden")
        pElem.classList.add("hidden")
        ui_obj.qs(".main").classList.remove("is-clipped")
    }
}

UI_switchToTab(neutron, rootSelector, tabID){
    activeTab:= ui_obj.qs(rootSelector " li.is-active")
    activeTabContent:= ui_obj.doc.getElementById(activeTab.id "_content")

    wantedTab:= ui_obj.doc.getElementById(tabID)
    wantedTabContent:= ui_obj.doc.getElementById(tabID "_content")

    if(neutron && activeTab.id == wantedTab.id)
        return

    activeTab.classList.remove("is-active")
    wantedTab.classList.add("is-active")
    activeTabContent.classList.add("hidden")
    if(neutron)
        sleep, 200
    activeTabContent.classList.add("tab-hidden")
    wantedTabContent.classList.remove("tab-hidden")
    wantedTabContent.classList.remove("hidden")
    if(tabID == "profiles_tab")
        UI_switchToTab(neutron, ".profile-tabs", "hotkeys_tab")
}

UI_SetMicActionsDropdown(neutron:="", state:=0, checkFocus:=0){
    if(checkFocus && ui_obj.doc.activeElement.msMatchesSelector("#mic_actions_dropdown *"))
        return

    dropdown:= ui_obj.doc.getElementById("mic_actions_dropdown")
    if(state == 1)
        dropdown.classList.add("is-active")
    else if(state == -1)
        dropdown.classList.toggle("is-active")
    else
        dropdown.classList.remove("is-active")
}

UI_onCreateMicAction(neutron:="", actionType:=""){
    UI_SetMicActionsDropdown(neutron, 0)
    actionIndex:= current_profile.MicrophoneActions.Length() + 1
    exitCallback:= Func("UI_onSaveMicAction").Bind(actionIndex)

    switch actionType {
        case PowershellAction.TypeName:
            actionConfig:= PowershellAction.getConfig()
            action_editor:= new PowershellActionEditor(actionConfig, exitCallback)

        case ProgramAction.TypeName:
            actionConfig:= ProgramAction.getConfig()
            action_editor:= new ProgramActionEditor(actionConfig, exitCallback)

        case AuraSyncAction.TypeName:
            ; Check if Aura Sync is installed
            if(!AuraSync.isInstalled()){
                UI_notify("Aura Sync is either not installed or has been disabled.", -5000)
                return
            }

            ; Check if there is already an Aura Sync action
            for _i, action in current_profile.MicrophoneActions {
                if(action.Type == AuraSyncAction.TypeName){
                    UI_notify("You can only use one Aura Sync action per profile.", -5000)
                    return
                }
            }

            actionConfig:= AuraSyncAction.getConfig()
            action_editor:= new AuraSyncActionEditor(actionConfig, exitCallback)
    }

    Sleep, 200
    ui_obj.Gui("+Disabled")
    action_editor.show(ui_obj.hWnd)
}

UI_onEditMicAction(neutron:="", actionIndex:=""){
    action:= current_profile.MicrophoneActions[actionIndex]
    if(!action)
        return

    exitCallback:= Func("UI_onSaveMicAction").Bind(actionIndex)

    switch action.Type {
        case PowershellAction.TypeName:
            action_editor:= new PowershellActionEditor(action.Clone(), exitCallback)

        case ProgramAction.TypeName:
            action_editor:= new ProgramActionEditor(action.Clone(), exitCallback)

        case AuraSyncAction.TypeName:
            action_editor:= new AuraSyncActionEditor(action.Clone(), exitCallback)
    }
    Sleep, 200
    ui_obj.Gui("+Disabled")
    action_editor.show(ui_obj.hWnd)
}

UI_onSaveMicAction(actionIndex, actionConfig){
    action_editor:= ""
    ui_obj.Gui("-Disabled")
    WinActivate, % "ahk_id " ui_obj.hWnd

    if(!actionConfig)
        return

    if(actionConfig == -1){
        current_profile.MicrophoneActions.RemoveAt(actionIndex)
    }else{
        current_profile.MicrophoneActions[actionIndex]:= actionConfig
    }
    UI_onRefreshMicActions()
}

UI_onRefreshMicActions(neutron:=""){
    actionsContainer:= ui_obj.doc.getElementById("MicActions")
    actionsContainer.innerHTML:= ""

    for i, action in current_profile.MicrophoneActions {
        actionLabel:= Format(template_action_label[action.Type], UI_getActionText(action))
        actionTag:= Format(template_action_tag, i, action.Type "Action", actionLabel)

        actionsContainer.insertAdjacentHTML("beforeend", actionTag)
    }
}

UI_getActionText(action){
    switch action.Type {
        case "Powershell":
            script:= B64.decode(action.Script)
            script:= Trim(StrReplace(script, "`r`n"))
            if(StrLen(script) >= 11)
                return SubStr(script, 1, 12) . "&#x2026;"
            else
                return script
        case "Program":
            return util_splitPath(action.Program).fileName
        case "AuraSync":
            return Format(template_aura_action, action.MuteColor, action.UnmuteColor)
    }
}

UI_updateThemeOption(_neutron:=""){
    config_obj.PreferTheme:= ui_obj.doc.getElementById("PreferTheme").value+0
    updateSysTheme()
    config_obj.exportConfig()
    UI_notify("Configuration saved")
}

UI_updateDefaultProfile(_neutron){
    config_obj.DefaultProfile:= ui_obj.doc.getElementById("default_profile").value
    config_obj.exportConfig()
    UI_notify("Configuration saved")
}

UI_loadCss(neutron){
    neutron.doc.getElementById("MicMute_icon").setAttribute("src", resources_obj.pngIcon)
    neutron.doc.getElementById("version").innerText:= A_Version
    for _i, css in resources_obj.cssFile {
        if(!neutron.doc.getElementById("css_" css.name))
            neutron.doc.head.insertAdjacentHTML("beforeend",Format(template_link, css.name, css.file))
    }
}

UI_addTooltips(){
    for _i, tt in UI_tooltips {
        elemList:= ui_obj.qsa(tt.selector)
        for _i, element in ui_obj.Each(elemList)
            element.setAttribute("data-title",tt.string)
    }
}

UI_flipVal(_neutron, elemId){
    elem:= ui_obj.doc.getElementById(elemId)
    elem.checked := !elem.checked
    elem.setAttribute("aria-pressed", elem.checked? "true" : "false")
}

UI_hideElemID(elemId){
    elem:= ui_obj.doc.getElementByID(elemId)
    elem.classList.add("is-hidden")
}

UI_showElemID(elemId){
    elem:= ui_obj.doc.getElementByID(elemId)
    elem.classList.remove("is-hidden")
}

UI_warnProfileIsDirty(){
    ui_obj.Gui("+OwnDialogs")
    MsgBox, 52, MicMute, % Format("You have unsaved changes in profile '{}'`nDo you want to save them before continuing?",current_profile.ProfileName)
    IfMsgBox, Yes
        UI_onSaveProfile("", 1)
}

UI_notify(txt, delay := -2000){
    ui_obj.doc.getElementById("notification_content").innerText:= txt
    ui_obj.doc.getElementById("notification").classList.remove("hidden")
    SetTimer, UI_dismissNotif, % delay
}

UI_dismissNotif(_neutron:=""){
    ui_obj.doc.getElementById("notification").classList.add("hidden")
}

UI_close(_neutron:=""){
    if(UI_profileIsDirty)
        UI_warnProfileIsDirty()
    ui_obj.Hide()
    onExitCallback.Call(current_profile.ProfileName)
    ui_obj.Close()
}

UI_updateTheme(_wParam:="", lParam:=""){
    if(lParam && StrGet(lParam) != "ImmersiveColorSet")
        return

    theme := util_getSystemTheme()
    if(theme.Apps){
        ui_obj.doc.getElementById("css_dark").removeAttribute("disabled")
        ui_obj.SetWindowFillColor(0x272727)
        about_obj.doc.getElementById("css_dark").removeAttribute("disabled")
    }else{
        ui_obj.doc.getElementById("css_dark").setAttribute("disabled","1")
        ui_obj.SetWindowFillColor(0xF3F3F3)
        about_obj.doc.getElementById("css_dark").setAttribute("disabled","1")
    }
}

UI_createAbout(){
    util_log("[UI] Creating 'about' window")
    about_obj:= new NeutronWindow()
    about_obj.load(resources_obj.htmlFile.about)
    UI_loadCss(about_obj)
    updateSysTheme()
    about_obj.Gui("-Resize")
}

UI_showAbout(neutron:="", isCheckingForUpdates:=0){
    util_log("[UI] Showing 'about' window")
    tray_defaults()
    if(isCheckingForUpdates)
        UI_checkForUpdates(neutron)
    about_obj.show(Format("Center w{:i} h{:i}", 500*UI_scale, 300*UI_scale), "About MicMute")
    about_obj.doc.focus()
    about_obj.Gui("+OwnDialogs")
}

UI_exitAbout(_neutron){
    about_obj.Close()
    about_obj.Destroy()
    UI_createAbout()
}

UI_checkForUpdates(_neutron:=""){
    refreshButton:= about_obj.doc.getElementById("refresh_button")
    refreshButton.classList.add("is-loading")
    Try latestVersion:= updater_obj.getLatestVersion()
    if(latestVersion){
        about_obj.doc.getElementById("latest_version").innerText:= latestVersion
        refreshButton.classList.add("push-right")
        if(VerCompare(latestVersion, A_Version) > 0){
            about_obj.doc.getElementById("update_button").classList.remove("is-hidden")
        }
    }
    refreshButton.classList.remove("is-loading")
    refreshButton.blur()
}

UI_launchUpdater(_neutron:=""){
    about_obj.Gui("+OwnDialogs")
    MsgBox, 65, MicMute, % "This will restart MicMute in updater mode"
    IfMsgBox, OK
        runUpdater()
    about_obj.doc.getElementById("update_button").blur()
}

UI_launchURL(_neutron:="", url:="", isFullUrl:=0){
    repoUrl:= "https://github.com/SaifAqqad/AHK_MicMute/blob/" A_Version "/"
    if(!isFullUrl)
        url:= repoUrl . url
    Run, %url%, %A_Desktop%
}

UI_launchReleasePage(_neutron:="", version:=""){
    url:= "https://github.com/SaifAqqad/AHK_MicMute/releases/tag/" . (version? version : A_Version)
    Run, %url%, %A_Desktop%
}













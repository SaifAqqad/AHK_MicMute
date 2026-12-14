class ProfileTemplate {
    __New(p_name_Obj) {
        this.ProfileName := p_name_Obj
        this.Microphone := Array(new MicrophoneTemplate("Default", "", ""))
        this.MicrophoneActions := Array()
        this.MicrophoneVolumeLock := 0

        this.SoundFeedback := 0
        this.SoundFeedbackDevice := "Default"
        this.SoundFeedbackUseCustomSounds := 0

        this.OnscreenFeedback := 0
        this.ExcludeFullscreen := 0
        this.OSDPos := { x: -1, y: -1 }

        this.afkTimeout := 0
        this.PTTDelay := 100

        this.LinkedApp := ""
        this.ForegroundAppsOnly := 1
        this.AutoExitApps := []

        this.OnscreenOverlay := { Enabled: 0
            , Position: [ { x: -1, y: -1 } ]
            , ShowOnState: 2
            , Theme: 0
            , Size: 48
            , ShowActivityIndicator: 1
            , ActivityIndicatorThreshold: 20
            , UseCustomIcons: 0
            , Mode: 1
            , Opacity: 88
            , ActiveColor: "#2ECC71"
            , IdleColor: "#8E8E93"
            , MutedColor: "#E53935"
            , LockOnStartup: 1
            , AllowResizeWithWheel: 1
            , KeepTopMost: 1
            , ClickThroughWhenLocked: 1
            , LockToggleHotkey: "^!F10"
            , FindHotkey: "^!F11" }

        if (IsObject(p_name_Obj)) {
            for prop, val in p_name_Obj {
                this[prop] := val
            }

            if (!this.OnscreenOverlay.HasKey("ActivityIndicatorThreshold")) {
                this.OnscreenOverlay.ActivityIndicatorThreshold := 20
                this.OnscreenOverlay.ShowActivityIndicator := 1
            }

            if (!this.OnscreenOverlay.HasKey("Enabled"))
                this.OnscreenOverlay.Enabled := 0

            if (!this.OnscreenOverlay.HasKey("Position") || !IsObject(this.OnscreenOverlay.Position))
                this.OnscreenOverlay.Position := [ { x: -1, y: -1 } ]
            else if (!this.OnscreenOverlay.Position.Length()) {
                legacyPosX := this.OnscreenOverlay.Position.HasKey("X") ? this.OnscreenOverlay.Position.X : this.OnscreenOverlay.Position.x
                legacyPosY := this.OnscreenOverlay.Position.HasKey("Y") ? this.OnscreenOverlay.Position.Y : this.OnscreenOverlay.Position.y
                legacyDisplayId := this.OnscreenOverlay.Position.HasKey("DisplayId") ? this.OnscreenOverlay.Position.DisplayId : this.OnscreenOverlay.Position.displayId

                this.OnscreenOverlay.Position := [ { x: (legacyPosX == "" ? -1 : legacyPosX)
                    , y: (legacyPosY == "" ? -1 : legacyPosY)
                    , DisplayId: legacyDisplayId } ]
            }

            if (!this.OnscreenOverlay.HasKey("ShowOnState"))
                this.OnscreenOverlay.ShowOnState := 2

            if (!this.OnscreenOverlay.HasKey("Theme"))
                this.OnscreenOverlay.Theme := 0

            if (!this.OnscreenOverlay.HasKey("Size"))
                this.OnscreenOverlay.Size := 48

            if (!this.OnscreenOverlay.HasKey("UseCustomIcons"))
                this.OnscreenOverlay.UseCustomIcons := 0
            if (!this.OnscreenOverlay.HasKey("Mode"))
                this.OnscreenOverlay.Mode := 1

            if (!this.OnscreenOverlay.HasKey("Opacity"))
                this.OnscreenOverlay.Opacity := 88

            if (!this.OnscreenOverlay.HasKey("ActiveColor"))
                this.OnscreenOverlay.ActiveColor := "#2ECC71"

            if (!this.OnscreenOverlay.HasKey("IdleColor"))
                this.OnscreenOverlay.IdleColor := "#8E8E93"

            if (!this.OnscreenOverlay.HasKey("MutedColor"))
                this.OnscreenOverlay.MutedColor := "#E53935"

            if (!this.OnscreenOverlay.HasKey("LockOnStartup"))
                this.OnscreenOverlay.LockOnStartup := 1

            if (!this.OnscreenOverlay.HasKey("AllowResizeWithWheel"))
                this.OnscreenOverlay.AllowResizeWithWheel := 1

            if (!this.OnscreenOverlay.HasKey("KeepTopMost"))
                this.OnscreenOverlay.KeepTopMost := 1

            if (!this.OnscreenOverlay.HasKey("ClickThroughWhenLocked"))
                this.OnscreenOverlay.ClickThroughWhenLocked := 1

            if (!this.OnscreenOverlay.HasKey("LockToggleHotkey"))
                this.OnscreenOverlay.LockToggleHotkey := "^!F10"

            if (!this.OnscreenOverlay.HasKey("FindHotkey"))
                this.OnscreenOverlay.FindHotkey := "^!F11"

            ; Ensure compatibility with old versions
            ; AFK timeout was stored in minutes, now in ms
            ; if it's less than 1000, it's most likely an old value
            if (A_AfterUpdate && p_name_Obj.afkTimeout < 1000)
                this.afkTimeout := p_name_Obj.afkTimeout * 60000
        }
    }
}

class Overlay {
static GDI_TOKEN := 0
, BACKGROUND_COLOR := 0x232323
, PADDING_SIZE := 5
, DEFAULT_POSITION := { X: 0.96, Y: 0.05 }
, MIN_SIZE := 20
, MAX_SIZE := 260
, SIZE_STEP := 4
, DEFAULT_LOCK_TOGGLE_HOTKEY := "^!F10"
, DEFAULT_FIND_HOTKEY := "^!F11"
, DEFAULT_VISIBILITY_TOGGLE_HOTKEY := "^!F9"
__New(options := "", initialState := 0) {
this.options := IsObject(options) ? options.Clone() : {}
this.options.pos := this._normalizePositionList(this._getOption("pos", ""))
this.profileObj := IsObject(this.options.profile) ? this.options.profile : ""
this.state := initialState
this.shown := 0
this.micActive := 0
this.lastSpeechTick := 0
this.prevPeakLevel := 0
this.changedPos := ""
this.lastChangedPos := ""
this.options.mode := this._normalizeMode(this._getOption("mode", 1))
this.useSimpleCircleWindow := (this.options.mode == 1) ? 1 : 0
this.options.showOn := this._clamp(this._getOption("showOn", 2), 0, 2)
this.options.opacity := this._clamp(this._getOption("opacity", 88), 20, 100)
this.options.activityIndicatorThreshold := this._clamp(this._getOption("activityIndicatorThreshold", 20), 0, 100)
this.options.showActivityIndicator := this._getOption("showActivityIndicator", 1) ? 1 : 0
this.options.useCustomIcons := this._getOption("useCustomIcons", 0) ? 1 : 0
this.options.theme := this._getOption("theme", 0) ? 1 : 0
this.options.allowResizeWithWheel := this._getOption("allowResizeWithWheel", 1) ? 1 : 0
this.options.keepTopMost := this._getOption("keepTopMost", 1) ? 1 : 0
this.options.clickThroughWhenLocked := this._getOption("clickThroughWhenLocked", 1) ? 1 : 0
this.options.lockToggleHotkey := this._normalizeHotkey(this._getOption("lockToggleHotkey", Overlay.DEFAULT_LOCK_TOGGLE_HOTKEY))
this.options.findHotkey := this._normalizeHotkey(this._getOption("findHotkey", Overlay.DEFAULT_FIND_HOTKEY))
this.options.activeColor := this._normalizeHexColor(this._getOption("activeColor", "#2ECC71"), "#2ECC71")
this.options.idleColor := this._normalizeHexColor(this._getOption("idleColor", "#8E8E93"), "#8E8E93")
this.options.mutedColor := this._normalizeHexColor(this._getOption("mutedColor", "#E53935"), "#E53935")
this.locked := this._getOption("lockOnStartup", 1) ? 1 : 0
this.onDragFunc := ObjBindMethod(this, "_onDrag")
this.onPosChangeFunc := ObjBindMethod(this, "_onPosChange")
this.onDisplayChangeFunc := ObjBindMethod(this, "_onDisplayChange")
this.onMouseWheelFunc := ObjBindMethod(this, "_onMouseWheel")
this.onRClickFunc := ObjBindMethod(this, "_onRClick")
this.calculatePosFunc := ObjBindMethod(this, "_calculatePos")
this.drawFunc := ObjBindMethod(this, "draw")
this.persistStateFunc := ObjBindMethod(this, "_persistOverlayState")
this.enforceTopMostFunc := ObjBindMethod(this, "_enforceTopMost")
this.registeredHotkeys := {}
this._applySize(this._getOption("size", 48))
this._calculatePos()
util_log(Format("[Overlay] Initializing mode={}, showOn={}, size={}px, opacity={}%, locked={}"
, this.options.mode, this.options.showOn, this.options.size, this.options.opacity, this.locked))
this.icons := { 0: "", 1: "" }
this.iconsLoaded := 0
if (!this.useSimpleCircleWindow) {
this._setupGdip()
if (this.options.mode == 0)
this._loadIcons()
} else {
util_log("[Overlay] Using simple circle rendering backend")
}
this._createWindow()
this._setupHotkeys()
this.draw()
if (this.options.mode == 1)
this.setShow(1)
else
this.setShow(this.options.showOn == 2 || this.state == this.options.showOn)
this._enforceTopMost()
topmostFunc := this.enforceTopMostFunc
SetTimer, % topmostFunc, % this.options.keepTopMost ? 500 : "Off"
this._persistOverlayState()
}
_getOption(key, fallback := "") {
return this.options.HasKey(key) ? this.options[key] : fallback
}
_clamp(val, min, max) {
if (val < min)
return min
if (val > max)
return max
return val
}
_normalizeMode(mode) {
return (mode == 0) ? 0 : 1
}
_normalizePositionList(posConfig) {
normalized := []
if (IsObject(posConfig)) {
if (posConfig.Length()) {
for _, position in posConfig {
if (normalizedPos := this._normalizePosition(position))
normalized.Push(normalizedPos)
}
} else if (normalizedPos := this._normalizePosition(posConfig)) {
normalized.Push(normalizedPos)
}
}
if (!normalized.Length())
normalized.Push({ X: -1, Y: -1 })
return normalized
}
_normalizePosition(positionConfig) {
if (!IsObject(positionConfig))
return ""
posX := positionConfig.HasKey("X") ? positionConfig.X : positionConfig.x
posY := positionConfig.HasKey("Y") ? positionConfig.Y : positionConfig.y
posDisplayId := positionConfig.HasKey("DisplayId") ? positionConfig.DisplayId : positionConfig.displayId
if (posX = "")
posX := -1
if (posY = "")
posY := -1
normalized := { X: posX, Y: posY }
if (posDisplayId != "")
normalized.DisplayId := posDisplayId
return normalized
}
_isUnsetPosition(positionConfig) {
if (!IsObject(positionConfig))
return true
posX := positionConfig.HasKey("X") ? positionConfig.X : positionConfig.x
posY := positionConfig.HasKey("Y") ? positionConfig.Y : positionConfig.y
if (posX = "" || posY = "")
return true
if (posX = -1 && posY = -1)
return true
; legacy/buggy persisted values around -1,-1 should be treated as unset
if (Abs((posX + 0) + 1) < 0.02 && Abs((posY + 0) + 1) < 0.02)
return true
return false
}
_normalizeHexColor(color, fallback := "#FFFFFF") {
color := Trim(color)
if (!color)
return fallback
if (SubStr(color, 1, 1) != "#")
color := "#" color
if RegExMatch(color, "i)^#([0-9a-f]{3}|[0-9a-f]{6})$")
return color
return fallback
}
_normalizeHotkey(hotkey, fallback := "") {
hotkey := Trim(hotkey)
if (!hotkey)
return fallback
return hotkey
}
_setupHotkeys() {
if (this.options.showOn == 2) {
toggleFunc := ObjBindMethod(this, "setShow")
this._registerHotkey(Overlay.DEFAULT_VISIBILITY_TOGGLE_HOTKEY, toggleFunc, "toggle visibility")
}

lockFunc := ObjBindMethod(this, "toggleLock", 1)
if (!this._registerHotkey(this.options.lockToggleHotkey, lockFunc, "toggle lock") && !this.options.lockToggleHotkey)
util_log("[Overlay] Lock hotkey is disabled")

resetFunc := ObjBindMethod(this, "resetToPrimary")
if (this.options.findHotkey && this.options.findHotkey = this.options.lockToggleHotkey) {
util_log("[Overlay] Find hotkey matches lock hotkey, skipping find hotkey registration")
} else if (!this._registerHotkey(this.options.findHotkey, resetFunc, "find overlay") && !this.options.findHotkey) {
util_log("[Overlay] Find overlay hotkey is disabled")
}
}
_registerHotkey(hotkey, callbackObj, label := "") {
hotkey := this._normalizeHotkey(hotkey)
if (!hotkey)
return false
Try Hotkey, % hotkey, % callbackObj, On UseErrorLevel
if (ErrorLevel) {
util_log("[Overlay] Failed to register hotkey '" hotkey "' for " label)
return false
}
this.registeredHotkeys[hotkey] := 1
util_log("[Overlay] Registered " label " hotkey: " hotkey)
return true
}
_unregisterHotkeys() {
for hotkey, _ in this.registeredHotkeys {
Try Hotkey, % hotkey, Off, UseErrorLevel
}
this.registeredHotkeys := {}
}
_onDisplayChange() {
util_log("[Overlay] Detected a display change, recalculating overlay position")
cFunc := this.calculatePosFunc
SetTimer, % cFunc, -1000
}
_calculatePos() {
this.changedPos := ""
for i, positionConfig in this.options.pos {
if (this._isUnsetPosition(positionConfig))
Continue
if (!this._setPosConfig(positionConfig))
Continue
this.options.pos[i] := this.relativePosition
Goto, _positionSet
}
positionConfig := this.options.pos[1]
primaryDisplay := DisplayDevices.getPrimary()
positionX := positionConfig.HasKey("X") ? positionConfig.X : positionConfig.x
positionY := positionConfig.HasKey("Y") ? positionConfig.Y : positionConfig.y
if (this._isUnsetPosition(positionConfig)) {
this._setDefaultPos(primaryDisplay, this.options.pos.Length() > 1)
Goto, _positionSet
}
if (this._setPosConfig(positionConfig, primaryDisplay)) {
this.options.pos.InsertAt(1, this.relativePosition)
Goto, _positionSet
}
this._setDefaultPos(primaryDisplay, true)
_positionSet:
util_log("[Overlay] Calculated overlay position: [" this.absolutePosition.X ", " this.absolutePosition.Y "] on display '" this.absolutePosition.DisplayId "'")
if (this.hwnd && this.shown && this.absolutePosition.X != "" && this.absolutePosition.Y != "")
WinMove, % "ahk_id " this.hwnd, , % Round(this.absolutePosition.X), % Round(this.absolutePosition.Y)
}
_setPosConfig(positionConfig, display := "") {
posX := positionConfig.HasKey("X") ? positionConfig.X : positionConfig.x
posY := positionConfig.HasKey("Y") ? positionConfig.Y : positionConfig.y
posDisplayId := positionConfig.HasKey("DisplayId") ? positionConfig.DisplayId : positionConfig.displayId
if (this._isUnsetPosition(positionConfig))
return false
if ((Abs(posX + 0) < 1.5 && Abs(posY + 0) < 1.5) && !DisplayDevices.isRelativePosition(posX, posY) && (InStr(posX, ".") || InStr(posY, "."))) {
util_log("[Overlay] Ignoring malformed overlay position [" posX ", " posY "]")
return false
}
if (!display && posDisplayId)
display := DisplayDevices.getById(posDisplayId)
if (!display && !DisplayDevices.isRelativePosition(posX, posY)) {
this.absolutePosition := { X: posX + 0, Y: posY + 0, DisplayId: "" }
fallbackDisplay := DisplayDevices.getByPosition(this.absolutePosition.X, this.absolutePosition.Y)
if (!fallbackDisplay)
fallbackDisplay := DisplayDevices.getPrimary()
if (fallbackDisplay) {
this.absolutePosition := this._clampAbsolutePosition(fallbackDisplay, this.absolutePosition)
this.relativePosition := fallbackDisplay.getRelativePosition(this.absolutePosition.X, this.absolutePosition.Y)
} else {
this.relativePosition := { X: Overlay.DEFAULT_POSITION.X, Y: Overlay.DEFAULT_POSITION.Y }
}
util_log("[Overlay] Using absolute fallback position [" this.absolutePosition.X ", " this.absolutePosition.Y "]")
return true
}
if (!display)
display := DisplayDevices.getByPosition(posX, posY)
if (!display)
return false
this.absolutePosition := display.getAbsolutePosition(posX, posY)
if (!this.absolutePosition)
return false
this.absolutePosition := this._clampAbsolutePosition(display, this.absolutePosition)
this.relativePosition := display.getRelativePosition(this.absolutePosition.X, this.absolutePosition.Y)
return true
}
_setDefaultPos(display, appendDisplay := false) {
if (!display)
return false
this.relativePosition := Overlay.DEFAULT_POSITION.Clone()
this.relativePosition.DisplayId := display.Id
this.absolutePosition := display.getAbsolutePosition(this.relativePosition.X, this.relativePosition.Y)
if (!this.absolutePosition)
return false
this.absolutePosition := this._clampAbsolutePosition(display, this.absolutePosition)
this.relativePosition := display.getRelativePosition(this.absolutePosition.X, this.absolutePosition.Y)
if (appendDisplay)
this.options.pos.InsertAt(1, this.relativePosition)
else
this.options.pos[1] := this.relativePosition
return true
}
_clampAbsolutePosition(display, absolutePosition := "") {
if (!display)
return absolutePosition
if (!IsObject(absolutePosition))
absolutePosition := this.absolutePosition
if (!IsObject(absolutePosition))
return absolutePosition
minX := display.Bounds.Left
minY := display.Bounds.Top
maxX := display.Bounds.Right - this.options.size
maxY := display.Bounds.Bottom - this.options.size
if (maxX < minX)
maxX := minX
if (maxY < minY)
maxY := minY
originalX := Round(absolutePosition.X)
originalY := Round(absolutePosition.Y)
clampedX := this._clamp(originalX, minX, maxX)
clampedY := this._clamp(originalY, minY, maxY)
if (clampedX != originalX || clampedY != originalY)
util_log("[Overlay] Clamped overlay position to [" clampedX ", " clampedY "] within display " display.Id)
absolutePosition.X := clampedX
absolutePosition.Y := clampedY
absolutePosition.DisplayId := display.Id
return absolutePosition
}
_createWindow() {
util_log("[Overlay] Creating overlay window")
guiOptions := this.useSimpleCircleWindow
? "+Hwndui_hwnd -Caption +AlwaysOnTop +ToolWindow -SysMenu"
: "+Hwndui_hwnd -Caption +E0x80000 +AlwaysOnTop +ToolWindow -SysMenu"
Gui, New, % guiOptions, MicMute overlay
this.hwnd := ui_hwnd
OnMessage(0x201, this.onDragFunc)
OnMessage(0x46, this.onPosChangeFunc)
OnMessage(0x20A, this.onMouseWheelFunc)
OnMessage(0x205, this.onRClickFunc)
this.onDisplayChangeFuncIndex := DisplayDevices.AddListener(this.onDisplayChangeFunc)
if (this.useSimpleCircleWindow)
Gui, Color, % StrReplace(this.options.idleColor, "#")
this._applyLockStyles()
}
_applyLockStyles() {
Try {
Gui, % this.hwnd ":Default"
if (this.locked && this.options.clickThroughWhenLocked)
Gui, +E0x20
else
Gui, -E0x20
}
}
_loadIcons() {
if (this.iconsLoaded)
return true
this.icons := { 0: "", 1: "" }
Try {
iconColor := this.options.theme ? ICON_ID_BLACK : ICON_ID_WHITE
this.icons[0] := resources_obj.getIcon(ICON_ID_OVERLAY + ICON_ID_UNMUTE + iconColor)
this.icons[1] := resources_obj.getIcon(ICON_ID_OVERLAY + ICON_ID_MUTE + iconColor)
if (this.options.useCustomIcons) {
Loop, Files, overlay_unmute.*
{
this.icons[0].file := A_LoopFileLongPath
this.icons[0].group := 1
break
}
Loop, Files, overlay_mute.*
{
this.icons[1].file := A_LoopFileLongPath
this.icons[1].group := 1
break
}
}
if (this.icons[0].group != 1)
this.icons[0].group := util_indexOfIconResource(A_ScriptFullPath, Abs(this.icons[0].group))
this.icons[0].bitmap := Gdip_CreateBitmapFromFile(this.icons[0].file, this.icons[0].group, this.options.IconSize)
this.icons[0].width := Gdip_GetImageWidth(this.icons[0].bitmap)
this.icons[0].height := Gdip_GetImageHeight(this.icons[0].bitmap)
if (this.icons[1].group != 1)
this.icons[1].group := util_indexOfIconResource(A_ScriptFullPath, Abs(this.icons[1].group))
this.icons[1].bitmap := Gdip_CreateBitmapFromFile(this.icons[1].file, this.icons[1].group, this.options.IconSize)
this.icons[1].width := Gdip_GetImageWidth(this.icons[1].bitmap)
this.icons[1].height := Gdip_GetImageHeight(this.icons[1].bitmap)
this.iconsLoaded := 1
return true
} Catch, err {
this.iconsLoaded := 0
this.icons := { 0: "", 1: "" }
util_log("[Overlay] Failed to load overlay icons: " err.Message)
return false
}
}
_ensureIconsLoaded() {
return this.iconsLoaded ? true : this._loadIcons()
}
_setupGdip() {
if (Overlay.GDI_TOKEN = 0) {
Overlay.GDI_TOKEN := Gdip_Startup()
OnExit(Func("Gdip_Shutdown").Bind(Overlay.GDI_TOKEN))
}
this.deviceContext := CreateCompatibleDC()
this._createCanvas(this.options.size)
}
_createCanvas(size) {
if (this.canvas) {
Try SelectObject(this.deviceContext, this.originalBitmap)
Try DeleteObject(this.canvas)
this.canvas := ""
this.originalBitmap := ""
}
if (this.graphics) {
Try Gdip_DeleteGraphics(this.graphics)
this.graphics := ""
}
this.canvas := CreateDIBSection(size, size)
this.originalBitmap := SelectObject(this.deviceContext, this.canvas)
this.graphics := Gdip_GraphicsFromHDC(this.deviceContext)
Gdip_SetSmoothingMode(this.graphics, 6)
Gdip_SetInterpolationMode(this.graphics, 7)
this._rebuildBrushes()
}
_rebuildBrushes() {
this._disposeBrushes()
bgColor := this.options.theme ? 0xF3F3F3 : Overlay.BACKGROUND_COLOR
this.backgroundBrush := Gdip_BrushCreateSolid(this._rgbToArgb(bgColor, this.options.opacity))
this.activeCircleBrush := Gdip_BrushCreateSolid(this._hexToArgb(this.options.activeColor, this.options.opacity))
this.idleCircleBrush := Gdip_BrushCreateSolid(this._hexToArgb(this.options.idleColor, this.options.opacity))
this.mutedCircleBrush := Gdip_BrushCreateSolid(this._hexToArgb(this.options.mutedColor, this.options.opacity))
this.activityBrush := Gdip_BrushCreateSolid(this._hexToArgb(this.options.activeColor, 100))
this.editPen := Gdip_CreatePen(this._hexToArgb("#FFFFFF", 100), 2.4)
}
_disposeBrushes() {
brushKeys := ["backgroundBrush", "activeCircleBrush", "idleCircleBrush", "mutedCircleBrush", "activityBrush"]
for _, brushKey in brushKeys {
brush := this[brushKey]
if (brush)
Try Gdip_DeleteBrush(brush)
this[brushKey] := ""
}
if (this.editPen)
Try Gdip_DeletePen(this.editPen)
this.editPen := ""
}
_updateLayeredWindow() {
if (this.useSimpleCircleWindow) {
alpha := Round(255 * this._clamp(this.options.opacity, 0, 100) / 100)
Try WinSet, Region, % "0-0 w" this.options.size " h" this.options.size " E", % "ahk_id " this.hwnd
Try WinSet, Transparent, % alpha, % "ahk_id " this.hwnd
return 1
}
return UpdateLayeredWindow(this.hwnd, this.deviceContext, this.absolutePosition.X, this.absolutePosition.Y, this.options.size, this.options.size)
}
_clear() {
Gdip_GraphicsClear(this.graphics)
}
_fillBackground() {
radius := Max(5, Round(this.options.size * 0.1))
Gdip_FillRoundedRectangle(this.graphics, this.backgroundBrush, 0, 0, this.options.size, this.options.size, radius)
}
_drawIcon(iconObj) {
if (!iconObj || !iconObj.bitmap)
return
Gdip_DrawImage(this.graphics, iconObj.bitmap
, this.options.IconPos, this.options.IconPos, this.options.IconSize, this.options.IconSize
, 0, 0, iconObj.width, iconObj.height)
}
_drawCircle() {
padding := this.locked ? 0 : 2
diameter := this.options.size - (padding * 2)
if (diameter < 8)
return
circleBrush := this._getCircleBrush()
if (circleBrush)
Gdip_FillEllipse(this.graphics, circleBrush, padding, padding, diameter, diameter)
if (this.editPen)
Gdip_DrawEllipse(this.graphics, this.editPen, padding + 0.5, padding + 0.5, diameter - 1, diameter - 1)
}
_drawSimpleCircle() {
if (!this.hwnd)
return
Gui, % this.hwnd ":Default"
circleColor := this.state ? this.options.mutedColor : (this.micActive ? this.options.activeColor : this.options.idleColor)
Gui, Color, % StrReplace(circleColor, "#")
this._updateLayeredWindow()
}
_getCircleBrush() {
if (this.state)
return this.mutedCircleBrush
return this.micActive ? this.activeCircleBrush : this.idleCircleBrush
}
_drawActivityIndicator() {
if (!this.options.showActivityIndicator || !this.micActive || this.state || this.options.mode == 1)
return
indicatorSize := Max(Round(this.options.size / 6), 5)
Gdip_FillEllipse(this.graphics
, this.activityBrush
, this.options.size - indicatorSize - Overlay.PADDING_SIZE
, indicatorSize - Overlay.PADDING_SIZE
, indicatorSize
, indicatorSize)
}
_onDrag(_wParam, _lParam, _msg, hwnd) {
if (hwnd = this.hwnd && !this.locked)
PostMessage, 0xA1, 2, , , % "ahk_id " this.hwnd
}
_onMouseWheel(wParam, _lParam, _msg, hwnd) {
if (hwnd != this.hwnd || this.locked || !this.options.allowResizeWithWheel)
return
delta := (wParam >> 16) & 0xFFFF
if (delta > 0x7FFF)
delta -= 0x10000
sizeStep := delta > 0 ? Overlay.SIZE_STEP : -Overlay.SIZE_STEP
if (!sizeStep)
return
if (!this._applySize(this.options.size + sizeStep, 1))
return
this.draw()
this._schedulePersist()
}
_onRClick(_wParam, _lParam, _msg, hwnd) {
if (hwnd = this.hwnd && !this.locked)
this.toggleLock()
}
_applySize(size, keepCenter := 0) {
size := this._clamp(Round(size), Overlay.MIN_SIZE, Overlay.MAX_SIZE)
oldSize := this.options.size ? this.options.size : 0
this.options.size := size
if (this.options.mode == 1)
this.options.IconSize := Max(Round(size * 0.58), 12)
else
this.options.IconSize := Max(size - (2 * Overlay.PADDING_SIZE), 12)
this.options.IconPos := Floor((size - this.options.IconSize) / 2)
if (oldSize = size && this.canvas)
return false
if (oldSize > 0 && keepCenter && this.absolutePosition) {
centerX := this.absolutePosition.X + (oldSize / 2)
centerY := this.absolutePosition.Y + (oldSize / 2)
this.absolutePosition.X := Round(centerX - (size / 2))
this.absolutePosition.Y := Round(centerY - (size / 2))
this.changedPos := { X: this.absolutePosition.X, Y: this.absolutePosition.Y }
this._onPosChanged()
}
if (this.deviceContext)
this._createCanvas(size)
if (this.shown && this.hwnd && this.absolutePosition)
WinMove, % "ahk_id " this.hwnd, , % Round(this.absolutePosition.X), % Round(this.absolutePosition.Y), % size, % size
return true
}
_onPosChange(_wParam, _lParam, _msg, hwnd) {
if (hwnd != this.hwnd || this.locked)
return
WinGetPos, xPos, yPos, , , % "ahk_id " this.hwnd
if (xPos == "" || yPos == "" || (this.lastChangedPos && this.lastChangedPos.X == xPos && this.lastChangedPos.Y == yPos))
return
this.lastChangedPos := this.changedPos := { X: xPos, Y: yPos }
}
_onPosChanged() {
if (!this.changedPos)
return
this.absolutePosition.X := xPos := this.changedPos.X
this.absolutePosition.Y := yPos := this.changedPos.Y
this.changedPos := ""
newPosDisplay := DisplayDevices.getByPosition(xPos, yPos)
if (!newPosDisplay)
return
util_log("[Overlay] Overlay position changed to [" xPos ", " yPos "] on display '" newPosDisplay.Id "'")
if (this.relativePosition && newPosDisplay.Id == this.relativePosition.DisplayId) {
relativePos := newPosDisplay.getRelativePosition(xPos, yPos)
if (relativePos) {
this.relativePosition.X := relativePos.X
this.relativePosition.Y := relativePos.Y
this.options.pos[1] := this.relativePosition
this._schedulePersist()
}
return
}
existingConfigIndex := 0
for i, positionConfig in this.options.pos {
if (positionConfig.DisplayId = newPosDisplay.Id) {
existingConfigIndex := i
break
}
}
if (existingConfigIndex) {
this.relativePosition := existingConfig := this.options.pos[existingConfigIndex]
this.options.pos.Delete(existingConfigIndex)
this.options.pos.InsertAt(1, existingConfig)
relativePos := newPosDisplay.getRelativePosition(xPos, yPos)
if (relativePos) {
existingConfig.X := relativePos.X
existingConfig.Y := relativePos.Y
}
this.absolutePosition.DisplayId := newPosDisplay.Id
this._schedulePersist()
return
}
this.relativePosition := newPosDisplay.getRelativePosition(xPos, yPos)
if (this.relativePosition) {
this.options.pos.InsertAt(1, this.relativePosition)
this.absolutePosition.DisplayId := newPosDisplay.Id
this._schedulePersist()
}
}
_schedulePersist() {
pFunc := this.persistStateFunc
SetTimer, % pFunc, -150
}
_persistOverlayState() {
Try {
if (IsObject(this.profileObj)) {
this.profileObj.Position := this.options.pos
this.profileObj.Size := this.options.size
this.profileObj.LockOnStartup := this.locked ? 1 : 0
this.profileObj.Mode := this.options.mode
this.profileObj.Opacity := this.options.opacity
this.profileObj.ActiveColor := this.options.activeColor
this.profileObj.IdleColor := this.options.idleColor
this.profileObj.MutedColor := this.options.mutedColor
this.profileObj.AllowResizeWithWheel := this.options.allowResizeWithWheel
this.profileObj.KeepTopMost := this.options.keepTopMost
this.profileObj.ClickThroughWhenLocked := this.options.clickThroughWhenLocked
this.profileObj.LockToggleHotkey := this.options.lockToggleHotkey
this.profileObj.FindHotkey := this.options.findHotkey
}
config_obj.exportConfig()
}
}
_enforceTopMost() {
if (!this.options.keepTopMost || !this.hwnd || !this.shown)
return
Try WinSet, AlwaysOnTop, On, % "ahk_id " this.hwnd
}
_hexToArgb(hexColor, opacity := 100) {
hexColor := this._normalizeHexColor(hexColor)
hexColor := StrReplace(hexColor, "#")
if (StrLen(hexColor) = 3) {
hexColor := SubStr(hexColor, 1, 1) SubStr(hexColor, 1, 1)
. SubStr(hexColor, 2, 1) SubStr(hexColor, 2, 1)
. SubStr(hexColor, 3, 1) SubStr(hexColor, 3, 1)
}
rgb := ("0x" hexColor) + 0
alpha := Round(255 * this._clamp(opacity, 0, 100) / 100)
return (alpha << 24) | rgb
}
_rgbToArgb(rgb, opacity := 100) {
alpha := Round(255 * this._clamp(opacity, 0, 100) / 100)
return (alpha << 24) | (rgb & 0xFFFFFF)
}
draw() {
if (this.useSimpleCircleWindow) {
this._drawSimpleCircle()
return this
}
this._clear()
if (this.options.mode == 1) {
this._drawCircle()
} else {
if (!this._ensureIconsLoaded()) {
this._drawCircle()
this._updateLayeredWindow()
return this
}
if (!this.locked)
this._fillBackground()
iconObj := this.icons.HasKey(this.state) ? this.icons[this.state] : this.icons[1]
this._drawIcon(iconObj)
this._drawActivityIndicator()
}
this._updateLayeredWindow()
return this
}
show() {
Gui, % this.hwnd ":Default"
util_log("[Overlay] Showing overlay at [" Round(this.absolutePosition.X) ", " Round(this.absolutePosition.Y) "] size=" this.options.size ", mode=" this.options.mode)
Gui, Show, % Format("w{} h{} x{} y{} NA"
, this.options.size, this.options.size
, Round(this.absolutePosition.X), Round(this.absolutePosition.Y))
this._updateLayeredWindow()
this._applyLockStyles()
this._enforceTopMost()
this.shown := 1
}
hide() {
Gui, Hide
this.shown := 0
}
setShow(showHide := -1) {
Try {
Gui, % this.hwnd ":Default"
if (showHide == this.shown)
return
_setShowHide:
switch showHide {
case -1:
showHide := !this.shown
Goto, _setShowHide
case 0:
this.hide()
case 1:
this.show()
}
}
return this
}
setState(state) {
if (state == this.state)
return
this.state := state
this.draw()
if (this.options.mode == 1)
this.setShow(1)
else if (this.options.showOn != 2 && (state == 0 || state == 1))
this.setShow(state == this.options.showOn)
return this
}
resetToPrimary(unlock := 1) {
prevMouseCoordMode := A_CoordModeMouse
CoordMode, Mouse, Screen
MouseGetPos, mouseX, mouseY
if (prevMouseCoordMode != "")
CoordMode, Mouse, % prevMouseCoordMode

targetDisplay := DisplayDevices.getByPosition(mouseX, mouseY)
if (!targetDisplay)
targetDisplay := DisplayDevices.getPrimary()
if (!targetDisplay)
return this

util_log("[Overlay] resetToPrimary mouse(screen)=[" mouseX ", " mouseY "] display=" targetDisplay.Id)

this.absolutePosition := { X: Round(mouseX - (this.options.size / 2))
, Y: Round(mouseY - (this.options.size / 2))
, DisplayId: targetDisplay.Id }
this.absolutePosition := this._clampAbsolutePosition(targetDisplay, this.absolutePosition)
this.relativePosition := targetDisplay.getRelativePosition(this.absolutePosition.X, this.absolutePosition.Y)
this.options.pos[1] := { X: this.absolutePosition.X, Y: this.absolutePosition.Y, DisplayId: targetDisplay.Id }
if (unlock)
this.locked := 0
if (this.hwnd)
WinMove, % "ahk_id " this.hwnd, , % Round(this.absolutePosition.X), % Round(this.absolutePosition.Y), % this.options.size, % this.options.size
this._applyLockStyles()
this.draw()
this.setShow(1)
this._schedulePersist()
util_log("[Overlay] Overlay moved near cursor at [" Round(this.absolutePosition.X) ", " Round(this.absolutePosition.Y) "] on display " targetDisplay.Id)
return this
}
toggleLock(notify := 0) {
Try {
Gui, % this.hwnd ":Default"
this.locked := !this.locked
if (this.locked)
this._onPosChanged()
this._applyLockStyles()
this.draw()
this._schedulePersist()
if (!this.shown)
this.setShow(1)
if (notify)
this._showLockToggleNotification()
}
return this
}
_showLockToggleNotification() {
global osd_wnd
message := this.locked ? "Overlay Locked" : "Overlay Unlocked"
accent := this.locked ? 0 : 1
Try {
if (IsObject(osd_wnd))
osd_wnd.showAndHide(message, accent)
}
util_log("[Overlay] " message)
}
micLevelUpdated(level) {
noiseDiffThreshold := 3
, voiceHoldMs := 180
if (level == "")
return
if (this.options.mode != 1 && !this.options.showActivityIndicator)
return
micActive := level >= this.options.activityIndicatorThreshold || Abs(level - this.prevPeakLevel) >= noiseDiffThreshold
this.prevPeakLevel := level + 0
if (micActive)
this.lastSpeechTick := A_TickCount
micActive := (A_TickCount - this.lastSpeechTick) <= voiceHoldMs
if (micActive != this.micActive) {
this.micActive := micActive
_drawFunc := this.drawFunc
SetTimer, % _drawFunc, -20
}
}
destroy() {
Try {
pFunc := this.persistStateFunc
SetTimer, % pFunc, Off
topFunc := this.enforceTopMostFunc
SetTimer, % topFunc, Off
this._unregisterHotkeys()
Gui, % this.hwnd ":Default"
Gui, Destroy
OnMessage(0x201, this.onDragFunc, 0)
OnMessage(0x46, this.onPosChangeFunc, 0)
OnMessage(0x20A, this.onMouseWheelFunc, 0)
OnMessage(0x205, this.onRClickFunc, 0)
DisplayDevices.RemoveListener(this.onDisplayChangeFuncIndex)
for _i, iconObj in this.icons {
if (iconObj.bitmap)
Gdip_DisposeImage(iconObj.bitmap)
}
this._disposeBrushes()
if (this.graphics)
Gdip_DeleteGraphics(this.graphics)
if (this.canvas) {
Try SelectObject(this.deviceContext, this.originalBitmap)
Try DeleteObject(this.canvas)
}
if (this.deviceContext)
DeleteDC(this.deviceContext)
}
}
}
















#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent

; ============================================================
;  Key Rebinder — dark-themed AHK v2 GUI
;  Save / Load bindings to KeyRebinder.json
; ============================================================

global APP_NAME      := "Key Rebinder"
global CONFIG_FILE   := A_ScriptDir "\KeyRebinder.json"
global Bindings      := []          ; [{from: key, to: key, enabled: true}, …]
global IsGlobalOn    := true        ; master toggle
global CapturingFor  := ""          ; "from" | "to" | ""
global MainGui       := ""
global LV            := ""
global StatusText    := ""
global FromEdit      := ""
global ToEdit        := ""
global BtnCapFrom    := ""
global BtnCapTo      := ""

; — Colours ——————————————————————————————————
global C_BG        := "1e1e2e"
global C_BG2       := "2a2a3c"
global C_ACCENT    := "7c3aed"
global C_ACCENT_HI := "9f67ff"
global C_TEXT       := "cdd6f4"
global C_GREEN      := "a6e3a1"
global C_RED        := "f38ba8"
global C_BORDER     := "45475a"

; ============================================================
;  BUILD GUI
; ============================================================
BuildGui() {
    global MainGui, LV, StatusText, FromEdit, ToEdit, BtnCapFrom, BtnCapTo

    MainGui := Gui("+Resize -MaximizeBox", APP_NAME)
    MainGui.BackColor := C_BG
    MainGui.MarginX := 16
    MainGui.MarginY := 12
    MainGui.SetFont("s10 c" C_TEXT, "Segoe UI")

    ; — Title bar area —
    MainGui.SetFont("s16 Bold c" C_ACCENT_HI)
    MainGui.Add("Text", "xm ym w500", "⌨  Key Rebinder")
    MainGui.SetFont("s10 Norm c" C_TEXT)

    ; — Status indicator —
    StatusText := MainGui.Add("Text", "x+10 yp+4 w140 Right c" C_GREEN, "● Active")
    StatusText.SetFont("s10 Bold")

    ; ─── Capture section ─────────────────────────────────
    MainGui.Add("Text", "xm y+16 Section", "From Key:")
    FromEdit := MainGui.Add("Edit", "x+8 yp-3 w180 ReadOnly Background" C_BG2)
    BtnCapFrom := MainGui.Add("Button", "x+6 yp w130 h26", "Press to capture")
    BtnCapFrom.OnEvent("Click", (*) => StartCapture("from"))

    MainGui.Add("Text", "xm y+10", "  To Key:")
    ToEdit := MainGui.Add("Edit", "x+14 yp-3 w180 ReadOnly Background" C_BG2)
    BtnCapTo := MainGui.Add("Button", "x+6 yp w130 h26", "Press to capture")
    BtnCapTo.OnEvent("Click", (*) => StartCapture("to"))

    ; ─── Action buttons row ──────────────────────────────
    MainGui.SetFont("s10 Bold")
    btnAdd := MainGui.Add("Button", "xm y+14 w100 h32", "Add")
    btnAdd.OnEvent("Click", (*) => AddBinding())

    btnRemove := MainGui.Add("Button", "x+8 yp w100 h32", "Remove")
    btnRemove.OnEvent("Click", (*) => RemoveBinding())

    btnToggle := MainGui.Add("Button", "x+8 yp w130 h32", "Enable / Disable")
    btnToggle.OnEvent("Click", (*) => ToggleBinding())

    btnMaster := MainGui.Add("Button", "x+8 yp w140 h32", "⏸  Pause All")
    btnMaster.OnEvent("Click", (*) => ToggleMaster())
    MainGui.SetFont("s10 Norm")

    ; ─── ListView ────────────────────────────────────────
    LV := MainGui.Add("ListView", "xm y+12 w620 h260 Background" C_BG2 " Grid -Multi", ["#", "From", "→", "To", "Status"])
    LV.ModifyCol(1, 35)
    LV.ModifyCol(2, 160)
    LV.ModifyCol(3, 30)
    LV.ModifyCol(4, 160)
    LV.ModifyCol(5, 80)

    ; ─── Save / Load row ─────────────────────────────────
    MainGui.SetFont("s10 Bold")
    btnSave := MainGui.Add("Button", "xm y+10 w100 h32", "💾  Save")
    btnSave.OnEvent("Click", (*) => SaveConfig())

    btnLoad := MainGui.Add("Button", "x+8 yp w100 h32", "📂  Load")
    btnLoad.OnEvent("Click", (*) => LoadConfig())

    MainGui.SetFont("s9 Norm c" C_BORDER)
    MainGui.Add("Text", "x+20 yp+7", "Config: " CONFIG_FILE)
    MainGui.SetFont("s10 Norm c" C_TEXT)

    ; — Events —
    MainGui.OnEvent("Close", (*) => ExitApp())

    ; — System tray menu —
    tray := A_TrayMenu
    tray.Delete()
    tray.Add(APP_NAME, (*) => MainGui.Show())
    tray.Default := APP_NAME
    tray.Add()
    tray.Add("Toggle Enable", (*) => ToggleMaster())
    tray.Add("Save Config", (*) => SaveConfig())
    tray.Add()
    tray.Add("Exit", (*) => ExitApp())

    MainGui.Show("w660")
}

; ============================================================
;  KEY CAPTURE — uses Input-hook for a single key press
; ============================================================
StartCapture(which) {
    global CapturingFor, BtnCapFrom, BtnCapTo

    if (CapturingFor != "") {
        return  ; already capturing
    }
    CapturingFor := which

    if (which = "from") {
        BtnCapFrom.Text := "⏳ Waiting…"
    } else {
        BtnCapTo.Text := "⏳ Waiting…"
    }

    ; Use an InputHook to catch the very next physical key
    ih := InputHook("L1 T5")  ; 1 char, 5-second timeout
    ih.KeyOpt("{All}", "E")    ; end on any key
    ih.OnEnd := CaptureEnd
    ih.Start()
}

CaptureEnd(ih) {
    global CapturingFor, FromEdit, ToEdit, BtnCapFrom, BtnCapTo

    keyName := ih.EndKey
    if (keyName = "") {
        keyName := ""  ; timeout
    }

    if (CapturingFor = "from" && keyName != "") {
        FromEdit.Value := keyName
    } else if (CapturingFor = "to" && keyName != "") {
        ToEdit.Value := keyName
    }

    BtnCapFrom.Text := "Press to capture"
    BtnCapTo.Text   := "Press to capture"
    CapturingFor := ""
}

; ============================================================
;  BINDING MANAGEMENT
; ============================================================
AddBinding() {
    global Bindings, FromEdit, ToEdit
    fromKey := Trim(FromEdit.Value)
    toKey   := Trim(ToEdit.Value)
    if (fromKey = "" || toKey = "") {
        MsgBox("Please capture both a From key and a To key.", APP_NAME, "Icon!")
        return
    }
    ; check duplicate from key
    for b in Bindings {
        if (b["from"] = fromKey) {
            MsgBox("A binding for '" fromKey "' already exists.`nRemove it first.", APP_NAME, "Icon!")
            return
        }
    }
    binding := Map("from", fromKey, "to", toKey, "enabled", true)
    Bindings.Push(binding)
    ApplyHotkey(fromKey, toKey, true)
    RefreshLV()
    FromEdit.Value := ""
    ToEdit.Value   := ""
}

RemoveBinding() {
    global Bindings, LV
    row := LV.GetNext(0)
    if (!row) {
        MsgBox("Select a row to remove.", APP_NAME, "Icon!")
        return
    }
    b := Bindings[row]
    RemoveHotkey(b["from"])
    Bindings.RemoveAt(row)
    RefreshLV()
}

ToggleBinding() {
    global Bindings, LV
    row := LV.GetNext(0)
    if (!row) {
        MsgBox("Select a row to toggle.", APP_NAME, "Icon!")
        return
    }
    b := Bindings[row]
    b["enabled"] := !b["enabled"]
    if (b["enabled"] && IsGlobalOn) {
        ApplyHotkey(b["from"], b["to"], true)
    } else {
        RemoveHotkey(b["from"])
    }
    RefreshLV()
}

ToggleMaster() {
    global IsGlobalOn, StatusText, Bindings
    IsGlobalOn := !IsGlobalOn
    if (IsGlobalOn) {
        StatusText.Value := "● Active"
        StatusText.SetFont("c" C_GREEN)
        for b in Bindings {
            if (b["enabled"]) {
                ApplyHotkey(b["from"], b["to"], true)
            }
        }
    } else {
        StatusText.Value := "■ Paused"
        StatusText.SetFont("c" C_RED)
        for b in Bindings {
            RemoveHotkey(b["from"])
        }
    }
}

; ============================================================
;  HOTKEY HELPERS  (dynamic Hotkey command)
; ============================================================
ApplyHotkey(from, to, enable) {
    if (!enable || !IsGlobalOn) {
        return
    }
    try {
        keyFrom := "*" from       ; pass-through modifiers
        Hotkey(keyFrom, (k) => SendInput("{Blind}{" to "}"), "On")
    } catch as e {
        MsgBox("Failed to set hotkey for '" from "':`n" e.Message, APP_NAME, "Icon!")
    }
}

RemoveHotkey(from) {
    try {
        Hotkey("*" from, "Off")
    }
}

; ============================================================
;  LISTVIEW REFRESH
; ============================================================
RefreshLV() {
    global LV, Bindings
    LV.Delete()
    idx := 0
    for b in Bindings {
        idx++
        status := b["enabled"] ? "Enabled" : "Disabled"
        LV.Add("", idx, b["from"], "→", b["to"], status)
    }
}

; ============================================================
;  SAVE / LOAD — simple JSON-like format
; ============================================================
SaveConfig() {
    global Bindings
    txt := "["
    first := true
    for b in Bindings {
        if (!first) {
            txt .= ","
        }
        en := b["enabled"] ? "true" : "false"
        txt .= '`n  {"from": "' EscJson(b["from"]) '", "to": "' EscJson(b["to"]) '", "enabled": ' en '}'
        first := false
    }
    txt .= "`n]"
    try {
        f := FileOpen(CONFIG_FILE, "w", "UTF-8")
        f.Write(txt)
        f.Close()
        ToolTip("Config saved ✓")
        SetTimer () => ToolTip(), -1500
    } catch as e {
        MsgBox("Save failed:`n" e.Message, APP_NAME, "Icon!")
    }
}

LoadConfig() {
    global Bindings
    if !FileExist(CONFIG_FILE) {
        MsgBox("No config file found.", APP_NAME, "Iconi")
        return
    }

    ; remove existing hotkeys
    for b in Bindings {
        RemoveHotkey(b["from"])
    }
    Bindings := []

    raw := FileRead(CONFIG_FILE, "UTF-8")
    ; Minimal JSON array parser for our known format
    pos := 1
    while (pos := InStr(raw, "{", , pos)) {
        endPos := InStr(raw, "}", , pos)
        if (!endPos) {
            break
        }
        chunk := SubStr(raw, pos, endPos - pos + 1)
        fromVal := ExtractJsonStr(chunk, "from")
        toVal   := ExtractJsonStr(chunk, "to")
        enVal   := ExtractJsonBool(chunk, "enabled")

        if (fromVal != "" && toVal != "") {
            binding := Map("from", fromVal, "to", toVal, "enabled", enVal)
            Bindings.Push(binding)
            if (enVal && IsGlobalOn) {
                ApplyHotkey(fromVal, toVal, true)
            }
        }
        pos := endPos + 1
    }
    RefreshLV()
    ToolTip("Config loaded ✓  (" Bindings.Length " bindings)")
    SetTimer () => ToolTip(), -1500
}

; — tiny JSON helpers —
EscJson(s) {
    s := StrReplace(s, "\", "\\")
    s := StrReplace(s, '"', '\"')
    return s
}

ExtractJsonStr(chunk, key) {
    needle := '"' key '": "'
    p := InStr(chunk, needle)
    if (!p) {
        return ""
    }
    start := p + StrLen(needle)
    endQ := InStr(chunk, '"', , start)
    if (!endQ) {
        return ""
    }
    val := SubStr(chunk, start, endQ - start)
    val := StrReplace(val, '\"', '"')
    val := StrReplace(val, "\\", "\")
    return val
}

ExtractJsonBool(chunk, key) {
    needle := '"' key '": '
    p := InStr(chunk, needle)
    if (!p) {
        return true
    }
    start := p + StrLen(needle)
    rest := SubStr(chunk, start, 10)
    return InStr(rest, "true") = 1
}

; ============================================================
;  STARTUP
; ============================================================
BuildGui()

; Auto-load config on start if it exists
if FileExist(CONFIG_FILE) {
    LoadConfig()
}

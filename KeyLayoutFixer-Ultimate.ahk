#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn All, Off

; ════════════════════════════════════════════════════════════
; SECTION 1: اطلاعات سازنده و تنظیمات اولیه
; ════════════════════════════════════════════════════════════

global DEV_INFO := Map(
    "name", "terminal88project",
    "email", "https://github.com/terminal88project",
    "version", "3.0",
    "date", "2025/11/12"
)

; ════════════════════════════════════════════════════════════
; SECTION 2: نقشه کیبورد (Keyboard Mapping)
; ════════════════════════════════════════════════════════════

global enToFa := Map(
    "q", "ض", "w", "ص", "e", "ث", "r", "ق", "t", "ف", 
    "y", "غ", "u", "ع", "i", "ه", "o", "خ", "p", "ح",
    "a", "ش", "s", "س", "d", "ی", "f", "ب", "g", "ل", 
    "h", "ا", "j", "ت", "k", "ن", "l", "م",
    "z", "ظ", "x", "ط", "c", "ز", "v", "ر", "b", "ذ", 
    "n", "د", "m", "پ",
    "[", "ج", "]", "چ", ";", "ک", "'", "گ", ",", "و",
    "Q", "ْ", "W", "ٌ", "E", "ٍ", "R", "ً", "T", "ُ", 
    "Y", "ِ", "U", "َ", "A", "ژ",
    "1", "۱", "2", "۲", "3", "۳", "4", "۴", "5", "۵", 
    "6", "۶", "7", "۷", "8", "۸", "9", "۹", "0", "۰"
)

global faToEn := Map()
for key, value in enToFa
    faToEn[value] := key

; ════════════════════════════════════════════════════════════
; SECTION 3: متغیرهای سراسری (Global Variables)
; ════════════════════════════════════════════════════════════

global cfg := Map("hotkey", "^+k", "undoHotkey", "^+z", "active", true, "keepHistory", true, "sound", true)
global history := []
global lastConverted := Map("original", "", "converted", "")
global readyText := ""
global iniPath := A_ScriptDir . "\KeyLayoutFixer.ini"
global historyPath := A_ScriptDir . "\History.json"
global mainWindow := ""
global historyGui := ""

; ════════════════════════════════════════════════════════════
; SECTION 4: راه‌اندازی اولیه برنامه (Initialization)
; ════════════════════════════════════════════════════════════

LoadSettings()
LoadHistory()

iconFile := A_ScriptDir . "\icon.ico"
if FileExist(iconFile)
    TraySetIcon(iconFile)
else
    TraySetIcon("shell32.dll", 70)

A_IconTip := "KeyLayout Fixer - Press " . PrettyHotkey(cfg["hotkey"])

BuildTrayMenu()

try {
    RegisterHotkey(cfg["hotkey"])
} catch {
    cfg["hotkey"] := "^+k"
    cfg["undoHotkey"] := "^+z"
    RegisterHotkey(cfg["hotkey"])
}

OnClipboardChange(ClipboardMonitor)

; ════════════════════════════════════════════════════════════
; SECTION 5: مانیتور کلیپبورد (Clipboard Monitor)
; ════════════════════════════════════════════════════════════

ClipboardMonitor(dataType) {
    if dataType = 1 {
        global readyText := A_Clipboard
    }
}

; ════════════════════════════════════════════════════════════
; SECTION 6: تابع اصلی تبدیل متن (Main Conversion Function)
; ════════════════════════════════════════════════════════════

ConvertText() {
    if !cfg["active"]
        return
    
    clipBackup := ClipboardAll()
    A_Clipboard := ""
    Send("^c")
    
    if !ClipWait(2) {
        A_Clipboard := clipBackup
        return
    }
    
    text := A_Clipboard
    if StrLen(Trim(text)) = 0 {
        A_Clipboard := clipBackup
        return
    }
    
    result := ProcessConversion(text)
    
    A_Clipboard := result
    Send("^v")
    Sleep(300)
    
    WaitForClipboard()
    A_Clipboard := clipBackup
    
    if cfg["sound"]
        SoundBeep(800, 100)
}

; ════════════════════════════════════════════════════════════
; SECTION 7: پردازش و تشخیص زبان (Language Detection & Processing)
; ════════════════════════════════════════════════════════════

ProcessConversion(text) {
    persianCount := 0
    englishCount := 0
    
    Loop Parse text {
        code := Ord(A_LoopField)
        if (code >= 1536 && code <= 1791)
            persianCount++
        else if ((code >= 65 && code <= 90) || (code >= 97 && code <= 122))
            englishCount++
    }
    
    isPersian := persianCount > englishCount
    useMap := isPersian ? faToEn : enToFa
    
    result := ""
    Loop Parse text {
        ch := A_LoopField
        result .= useMap.Has(ch) ? useMap[ch] : ch
    }
    
    global lastConverted
    lastConverted["original"] := text
    lastConverted["converted"] := result
    
    if cfg["keepHistory"]
        SaveToHistory(text, result, isPersian ? "faToEn" : "enToFa")
    
    return result
}

; ════════════════════════════════════════════════════════════
; SECTION 8: تبدیل از دکمه GUI (GUI Button Conversion)
; ════════════════════════════════════════════════════════════

ConvertReady() {
    global readyText
    
    if readyText = "" || StrLen(Trim(readyText)) = 0 {
        ToolTip("Copy some text first (Ctrl+C)", A_ScreenWidth - 250, A_ScreenHeight - 100)
        SetTimer(() => ToolTip(), -2000)
        return
    }
    
    result := ProcessConversion(readyText)
    A_Clipboard := result
    
    if cfg["sound"]
        SoundBeep(800, 100)
    
    ToolTip("✓ Converted! Press Ctrl+V to paste", A_ScreenWidth - 250, A_ScreenHeight - 100)
    SetTimer(() => ToolTip(), -1500)
}

; ════════════════════════════════════════════════════════════
; SECTION 9: قابلیت Undo (Undo Functionality)
; ════════════════════════════════════════════════════════════

UndoLast() {
    global lastConverted
    
    if lastConverted["original"] = ""
        return
    
    clipBackup := ClipboardAll()
    A_Clipboard := ""
    Send("^c")
    
    if !ClipWait(1) {
        A_Clipboard := clipBackup
        return
    }
    
    currentText := A_Clipboard
    
    if (currentText = lastConverted["converted"]) {
        A_Clipboard := lastConverted["original"]
        Send("^v")
        Sleep(200)
        
        if cfg["sound"]
            SoundBeep(600, 100)
    }
    
    WaitForClipboard()
    A_Clipboard := clipBackup
}

UndoReady() {
    global lastConverted
    
    if lastConverted["original"] = "" {
        ToolTip("Nothing to undo!", A_ScreenWidth - 200, A_ScreenHeight - 100)
        SetTimer(() => ToolTip(), -1500)
        return
    }
    
    A_Clipboard := lastConverted["original"]
    
    if cfg["sound"]
        SoundBeep(600, 100)
    
    ToolTip("✓ Original restored! Press Ctrl+V", A_ScreenWidth - 250, A_ScreenHeight - 100)
    SetTimer(() => ToolTip(), -1500)
}

; ════════════════════════════════════════════════════════════
; SECTION 10: کمکی‌های کلیپبورد (Clipboard Helpers)
; ════════════════════════════════════════════════════════════

WaitForClipboard() {
    timeout := A_TickCount + 3000
    while (DllCall("user32\GetOpenClipboardWindow", "Ptr") && A_TickCount < timeout)
        Sleep(50)
}

; ════════════════════════════════════════════════════════════
; SECTION 11: پنجره اصلی برنامه (Main Window)
; ════════════════════════════════════════════════════════════

ShowMainWindow() {
    global mainWindow, readyText
    
    if IsObject(mainWindow) {
        try {
            mainWindow.Show()
            UpdateWindowStatus()
        }
        return
    }
    
    mainWindow := Gui("+Resize +AlwaysOnTop", "KeyLayout Fixer")
    mainWindow.SetFont("s10", "Segoe UI")
    mainWindow.BackColor := "FFFFFF"
    
    mainWindow.SetFont("s12 Bold cBlue")
    mainWindow.Add("Text", "x20 y20 w360", "KeyLayout Fixer")
    
    mainWindow.SetFont("s10 cBlack")
    statusColor := cfg["active"] ? "Green" : "Red"
    statusText := cfg["active"] ? "● Active" : "● Paused"
    mainWindow.SetFont("s10 c" . statusColor)
    mainWindow.Add("Text", "x20 y50 w360 vStatusText", statusText)
    
    mainWindow.SetFont("s9 c666666")
    mainWindow.Add("Text", "x20 y75 w360", "Hotkey: " . PrettyHotkey(cfg["hotkey"]))
    mainWindow.Add("Text", "x20 y95 w360", "Undo: " . PrettyHotkey(cfg["undoHotkey"]))
    
    mainWindow.Add("Text", "x20 y115 w360 h1 0x10")
    
    mainWindow.SetFont("s9 c666666")
    mainWindow.Add("Text", "x20 y125 w360 vClipStatus", "Ready: Copy text with Ctrl+C")
    
    mainWindow.SetFont("s10 cBlack")
    convertBtn := mainWindow.Add("Button", "x20 y150 w360 h45", "Convert Ready Text")
    convertBtn.OnEvent("Click", (*) => ConvertReady())
    
    undoBtn := mainWindow.Add("Button", "x20 y205 w360 h45", "↶ Undo Last")
    undoBtn.OnEvent("Click", (*) => UndoReady())
    
    mainWindow.Add("Text", "x20 y260 w360 h1 0x10")
    
    historyBtn := mainWindow.Add("Button", "x20 y275 w175 h45", "History")
    historyBtn.OnEvent("Click", (*) => ShowHistory())
    
    settingsBtn := mainWindow.Add("Button", "x205 y275 w175 h45", "Settings")
    settingsBtn.OnEvent("Click", (*) => ShowSettings())
    
    aboutBtn := mainWindow.Add("Button", "x20 y330 w175 h40", "About")
    aboutBtn.OnEvent("Click", (*) => ShowAbout())
    
    helpBtn := mainWindow.Add("Button", "x205 y330 w175 h40", "Help")
    helpBtn.OnEvent("Click", (*) => ShowHelp())
    
    mainWindow.OnEvent("Size", ResizeMainWindow)
    mainWindow.OnEvent("Close", (*) => mainWindow.Hide())
    
    SetTimer(UpdateWindowStatus, 500)
    
    mainWindow.Show("w400 h400")
}

UpdateWindowStatus() {
    global mainWindow, readyText
    
    if !IsObject(mainWindow)
        return
    
    try {
        if readyText != "" && StrLen(Trim(readyText)) > 0 {
            preview := StrLen(readyText) > 30 ? SubStr(readyText, 1, 30) . "..." : readyText
            mainWindow["ClipStatus"].Text := "Ready: " . preview
        } else {
            mainWindow["ClipStatus"].Text := "Ready: Copy text with Ctrl+C"
        }
    }
}

ResizeMainWindow(gui, minMax, width, height) {
    if minMax = -1
        return
    
    try {
        gui["Button1"].Move(20, 150, width - 40)
        gui["Button2"].Move(20, 205, width - 40)
        gui["Button3"].Move(20, 275, (width - 50) / 2)
        gui["Button4"].Move(20 + (width - 50) / 2 + 10, 275, (width - 50) / 2)
        gui["Button5"].Move(20, 330, (width - 50) / 2)
        gui["Button6"].Move(20 + (width - 50) / 2 + 10, 330, (width - 50) / 2)
    }
}

; ════════════════════════════════════════════════════════════
; SECTION 12: پنجره تاریخچه (History Window)
; ════════════════════════════════════════════════════════════

ShowHistory() {
    global historyGui, history
    
    if history.Length = 0 {
        MsgBox("No history yet!`n`nConvert some text to build history.", "History", "Icon!")
        return
    }
    
    historyGui := Gui("+Resize", "History")
    historyGui.SetFont("s10", "Segoe UI")
    historyGui.BackColor := "F5F5F5"
    
    ; Header with search
    historyGui.SetFont("s10 Bold c333333", "Segoe UI")
    historyGui.Add("Text", "x15 y15", "🔍 Search:")
    historyGui.SetFont("s9", "Segoe UI")
    searchBox := historyGui.Add("Edit", "x90 y12 w300 h25 vSearchBox")
    searchBox.OnEvent("Change", FilterHistorySearch)
    
    historyGui.SetFont("s9 c666666", "Segoe UI")
    historyGui.Add("Text", "x15 y42 vTotalText", "Total: " . history.Length . " items")
    
    ; ListView
    historyGui.SetFont("s9", "Consolas")
    histLv := historyGui.Add("ListView", "x15 y65 w670 h365 Grid vHistLv", 
        ["#", "Time", "Original", "Converted", "Direction"])
    
    PopulateHistory(histLv, history)
    
    ; Buttons with emoji
    historyGui.SetFont("s9", "Segoe UI")
    exportBtn := historyGui.Add("Button", "x15 y440 w120 h35", "📤 Export CSV")
    exportBtn.OnEvent("Click", (*) => ExportHistory())
    
    clearBtn := historyGui.Add("Button", "x145 y440 w120 h35", "🗑 Clear All")
    clearBtn.OnEvent("Click", (*) => ClearHistory())
    
    closeBtn := historyGui.Add("Button", "x565 y440 w120 h35", "✖ Close")
    closeBtn.OnEvent("Click", (*) => historyGui.Destroy())
    
    historyGui.OnEvent("Size", ResizeHistory)
    historyGui.Show("w700 h485")
}

FilterHistorySearch(*) {
    global historyGui, history
    
    try {
        searchText := StrLower(Trim(historyGui["SearchBox"].Value))
        histLv := historyGui["HistLv"]
        
        if searchText = "" {
            PopulateHistory(histLv, history)
            historyGui["TotalText"].Text := "Total: " . history.Length . " items"
            return
        }
        
        filtered := []
        for item in history {
            if (InStr(StrLower(item["orig"]), searchText) || InStr(StrLower(item["conv"]), searchText))
                filtered.Push(item)
        }
        
        PopulateHistory(histLv, filtered)
        historyGui["TotalText"].Text := "Found: " . filtered.Length . " items"
    }
}

PopulateHistory(lvControl, items) {
    loop lvControl.GetCount()
        lvControl.Delete(1)
    
    idx := 1
    for item in items {
        dirText := item["dir"] = "enToFa" ? "EN→FA" : "FA→EN"
        
        origPreview := StrLen(item["orig"]) > 30 ? SubStr(item["orig"], 1, 30) . "..." : item["orig"]
        convPreview := StrLen(item["conv"]) > 30 ? SubStr(item["conv"], 1, 30) . "..." : item["conv"]
        
        lvControl.Add("", idx, item["time"], origPreview, convPreview, dirText)
        idx++
    }
    
    lvControl.ModifyCol(1, 40)
    lvControl.ModifyCol(2, 120)
    lvControl.ModifyCol(3, 230)
    lvControl.ModifyCol(4, 230)
    lvControl.ModifyCol(5, 70)
}

ResizeHistory(gui, minMax, width, height) {
    if minMax = -1
        return
    
    try {
        gui["HistLv"].Move(15, 65, width - 30, height - 120)
        btnY := height - 45
        gui["Button1"].Move(15, btnY)
        gui["Button2"].Move(145, btnY)
        gui["Button3"].Move(width - 135, btnY)
    }
}

; ════════════════════════════════════════════════════════════
; SECTION 13: مدیریت تاریخچه (History Management)
; ════════════════════════════════════════════════════════════

SaveToHistory(orig, conv, dir) {
    global history
    
    item := Map(
        "time", FormatTime(, "HH:mm:ss"),
        "orig", orig,
        "conv", conv,
        "dir", dir
    )
    
    history.Push(item)
    if history.Length > 100
        history.RemoveAt(1)
    
    SaveHistory()
}

SaveHistory() {
    global history, historyPath
    
    try {
        data := "["
        
        for idx, item in history {
            if idx > 1
                data .= ","
            
            timeEsc := EscapeJSON(item["time"])
            origEsc := EscapeJSON(item["orig"])
            convEsc := EscapeJSON(item["conv"])
            
            data .= '{"time":"' . timeEsc . '","orig":"' . origEsc . '","conv":"' . convEsc . '","dir":"' . item["dir"] . '"}'
        }
        
        data .= "]"
        
        if FileExist(historyPath)
            FileDelete(historyPath)
        
        FileAppend(data, historyPath, "UTF-8")
    }
}

LoadHistory() {
    global history, historyPath
    
    if !FileExist(historyPath)
        return
    
    try {
        content := FileRead(historyPath, "UTF-8")
        content := Trim(content)
        
        if (SubStr(content, 1, 1) = "[")
            content := SubStr(content, 2, -1)
        
        items := StrSplit(content, "},{")
        
        for itemStr in items {
            itemStr := Trim(itemStr)
            itemStr := StrReplace(itemStr, "{", "")
            itemStr := StrReplace(itemStr, "}", "")
            
            timeVal := ExtractField(itemStr, "time")
            origVal := UnescapeJSON(ExtractField(itemStr, "orig"))
            convVal := UnescapeJSON(ExtractField(itemStr, "conv"))
            dirVal := ExtractField(itemStr, "dir")
            
            if (timeVal != "" && origVal != "") {
                item := Map(
                    "time", timeVal,
                    "orig", origVal,
                    "conv", convVal,
                    "dir", dirVal
                )
                history.Push(item)
            }
        }
    }
}

; ════════════════════════════════════════════════════════════
; SECTION 14: توابع کمکی JSON (JSON Helper Functions)
; ════════════════════════════════════════════════════════════

EscapeJSON(str) {
    str := StrReplace(str, "\", "\\")
    str := StrReplace(str, '"', '\"')
    str := StrReplace(str, "`n", "\n")
    str := StrReplace(str, "`r", "\r")
    str := StrReplace(str, "`t", "\t")
    return str
}

UnescapeJSON(str) {
    str := StrReplace(str, "\n", "`n")
    str := StrReplace(str, "\r", "`r")
    str := StrReplace(str, "\t", "`t")
    str := StrReplace(str, '\"', '"')
    str := StrReplace(str, "\\", "\")
    return str
}

ExtractField(jsonStr, field) {
    pattern := '"' . field . '":"([^"]*(?:\\.[^"]*)*)"'
    if RegExMatch(jsonStr, pattern, &match)
        return match[1]
    return ""
}

; ════════════════════════════════════════════════════════════
; SECTION 15: حذف و اکسپورت تاریخچه (Clear & Export History)
; ════════════════════════════════════════════════════════════

ClearHistory() {
    global history, historyGui
    
    result := MsgBox("Clear all history?`n`nThis cannot be undone.", "Confirm", "YesNo Icon?")
    
    if result = "Yes" {
        history := []
        SaveHistory()
        if IsObject(historyGui)
            historyGui.Destroy()
        
        ToolTip("✓ History cleared")
        SetTimer(() => ToolTip(), -1500)
    }
}

ExportHistory() {
    global history
    
    if history.Length = 0 {
        MsgBox("No history to export!", "Export", "Icon!")
        return
    }
    
    csv := Chr(0xFEFF)
    csv .= "Index,Time,Original,Converted,Direction`n"
    
    idx := 1
    for item in history {
        dirLabel := item["dir"] = "enToFa" ? "English to Persian" : "Persian to English"
        
        orig := EscapeCSV(item["orig"])
        conv := EscapeCSV(item["conv"])
        
        csv .= idx . "," . item["time"] . "," . orig . "," . conv . "," . dirLabel . "`n"
        idx++
    }
    
    fileName := A_ScriptDir . "\History_" . FormatTime(, "yyyyMMdd_HHmmss") . ".csv"
    
    try {
        FileAppend(csv, fileName, "UTF-8")
        Run(fileName)
        
        ToolTip("✓ Exported to CSV")
        SetTimer(() => ToolTip(), -1500)
    }
}

EscapeCSV(str) {
    str := StrReplace(str, "`n", " ")
    str := StrReplace(str, "`r", " ")
    str := StrReplace(str, "`t", " ")
    
    if (InStr(str, ",") || InStr(str, '"')) {
        str := StrReplace(str, '"', '""')
        str := '"' . str . '"'
    }
    
    return str
}

; ════════════════════════════════════════════════════════════
; SECTION 16: پنجره تنظیمات (Settings Window)
; ════════════════════════════════════════════════════════════

ShowSettings() {
    settingsGui := Gui("+AlwaysOnTop", "Settings")
    settingsGui.SetFont("s10", "Segoe UI")
    settingsGui.BackColor := "F5F5F5"
    
    ; Title
    settingsGui.SetFont("s11 Bold c333333", "Segoe UI")
    settingsGui.Add("Text", "x15 y15", "⚙ Settings")
    
    settingsGui.SetFont("s10", "Segoe UI")
    settingsGui.Add("GroupBox", "x10 y45 w360 h80", "Options")
    histChk := settingsGui.Add("Checkbox", "x25 y70 Checked" . cfg["keepHistory"], "💾 Save history")
    soundChk := settingsGui.Add("Checkbox", "x25 y95 Checked" . cfg["sound"], "🔊 Sound effects")
    
    settingsGui.Add("GroupBox", "x10 y135 w360 h130", "Hotkeys")
    
    settingsGui.Add("Text", "x25 y160", "Convert:")
    settingsGui.SetFont("s9 Bold cBlue")
    settingsGui.Add("Text", "x100 y160", PrettyHotkey(cfg["hotkey"]))
    settingsGui.SetFont("s10", "Segoe UI")
    changeConvertBtn := settingsGui.Add("Button", "x240 y155 w110 h25", "Change...")
    changeConvertBtn.OnEvent("Click", (*) => ChangeConvertHotkey())
    
    settingsGui.Add("Text", "x25 y195", "Undo:")
    settingsGui.SetFont("s9 Bold cBlue")
    settingsGui.Add("Text", "x100 y195", PrettyHotkey(cfg["undoHotkey"]))
    settingsGui.SetFont("s10", "Segoe UI")
    changeUndoBtn := settingsGui.Add("Button", "x240 y190 w110 h25", "Change...")
    changeUndoBtn.OnEvent("Click", (*) => ChangeUndoHotkey())
    
    settingsGui.SetFont("s8 c666666", "Segoe UI")
    settingsGui.Add("Text", "x25 y230", "⚠ Note: Restart required for hotkey changes")
    
    settingsGui.SetFont("s10", "Segoe UI")
    saveBtn := settingsGui.Add("Button", "x10 y280 w175 h40", "💾 Save")
    saveBtn.OnEvent("Click", (*) => ApplySettings())
    
    cancelBtn := settingsGui.Add("Button", "x195 y280 w175 h40", "✖ Cancel")
    cancelBtn.OnEvent("Click", (*) => settingsGui.Destroy())
    
    ApplySettings() {
        cfg["keepHistory"] := histChk.Value
        cfg["sound"] := soundChk.Value
        SaveSettings()
        settingsGui.Destroy()
        
        ToolTip("✓ Settings saved!")
        SetTimer(() => ToolTip(), -1500)
    }
    
    settingsGui.Show("w380 h330")
}

; ════════════════════════════════════════════════════════════
; SECTION 17: تغییر هات‌کی‌ها (Change Hotkeys)
; ════════════════════════════════════════════════════════════

ChangeConvertHotkey() {
    hkGui := Gui("+AlwaysOnTop", "Change Convert Hotkey")
    hkGui.SetFont("s10", "Segoe UI")
    hkGui.BackColor := "F5F5F5"
    
    hkGui.Add("Text", "x20 y20 w360", "Select new convert hotkey:")
    
    hkCtrl := hkGui.Add("Hotkey", "x20 y50 w360 h35")
    hkCtrl.Value := cfg["hotkey"]
    
    hkGui.Add("Text", "x20 y95", "Presets:")
    
    p1 := hkGui.Add("Button", "x20 y120 w115 h35", "Ctrl+Shift+K")
    p2 := hkGui.Add("Button", "x145 y120 w115 h35", "Ctrl+Shift+J")
    p3 := hkGui.Add("Button", "x270 y120 w110 h35", "Ctrl+Alt+L")
    
    p1.OnEvent("Click", (*) => hkCtrl.Value := "^+k")
    p2.OnEvent("Click", (*) => hkCtrl.Value := "^+j")
    p3.OnEvent("Click", (*) => hkCtrl.Value := "^!l")
    
    saveBtn := hkGui.Add("Button", "x20 y170 w175 h45", "Apply")
    cancelBtn := hkGui.Add("Button", "x205 y170 w175 h45", "Cancel")
    
    saveBtn.OnEvent("Click", (*) => ApplyConvertHotkey())
    cancelBtn.OnEvent("Click", (*) => hkGui.Destroy())
    
    ApplyConvertHotkey() {
        newHk := hkCtrl.Value
        
        if (newHk = "") {
            MsgBox("Please select a hotkey!", "Error", "Icon!")
            return
        }
        
        try {
            try Hotkey(cfg["hotkey"], "Off")
            
            cfg["hotkey"] := newHk
            Hotkey(newHk, (*) => ConvertText())
            BuildTrayMenu()
            A_IconTip := "KeyLayout Fixer - Press " . PrettyHotkey(newHk)
            SaveSettings()
            hkGui.Destroy()
        } catch {
            MsgBox("Failed! Try another combination.", "Error", "Icon!")
        }
    }
    
    hkGui.Show("w400 h235")
}

ChangeUndoHotkey() {
    hkGui := Gui("+AlwaysOnTop", "Change Undo Hotkey")
    hkGui.SetFont("s10", "Segoe UI")
    hkGui.BackColor := "F5F5F5"
    
    hkGui.Add("Text", "x20 y20 w360", "Select new undo hotkey:")
    
    hkCtrl := hkGui.Add("Hotkey", "x20 y50 w360 h35")
    hkCtrl.Value := cfg["undoHotkey"]
    
    hkGui.Add("Text", "x20 y95", "Presets:")
    
    p1 := hkGui.Add("Button", "x20 y120 w115 h35", "Ctrl+Shift+Z")
    p2 := hkGui.Add("Button", "x145 y120 w115 h35", "Ctrl+Alt+Z")
    p3 := hkGui.Add("Button", "x270 y120 w110 h35", "Ctrl+Shift+U")
    
    p1.OnEvent("Click", (*) => hkCtrl.Value := "^+z")
    p2.OnEvent("Click", (*) => hkCtrl.Value := "^!z")
    p3.OnEvent("Click", (*) => hkCtrl.Value := "^+u")
    
    saveBtn := hkGui.Add("Button", "x20 y170 w175 h45", "Apply")
    cancelBtn := hkGui.Add("Button", "x205 y170 w175 h45", "Cancel")
    
    saveBtn.OnEvent("Click", (*) => ApplyUndoHotkey())
    cancelBtn.OnEvent("Click", (*) => hkGui.Destroy())
    
    ApplyUndoHotkey() {
        newHk := hkCtrl.Value
        
        if (newHk = "") {
            MsgBox("Please select a hotkey!", "Error", "Icon!")
            return
        }
        
        try {
            try Hotkey(cfg["undoHotkey"], "Off")
            
            cfg["undoHotkey"] := newHk
            Hotkey(newHk, (*) => UndoLast())
            SaveSettings()
            hkGui.Destroy()
        } catch {
            MsgBox("Failed! Try another combination.", "Error", "Icon!")
        }
    }
    
    hkGui.Show("w400 h235")
}

; ════════════════════════════════════════════════════════════
; SECTION 18: پنجره‌های About و Help
; ════════════════════════════════════════════════════════════

ShowAbout() {
    aboutGui := Gui("+AlwaysOnTop", "About")
    aboutGui.SetFont("s10", "Segoe UI")
    aboutGui.BackColor := "F5F5F5"
    
    ; Title
    aboutGui.SetFont("s14 Bold cBlue", "Segoe UI")
    aboutGui.Add("Text", "x20 y20 w360 Center", "ℹ KeyLayout Fixer")
    
    aboutGui.SetFont("s10 c666666", "Segoe UI")
    aboutGui.Add("Text", "x20 y55 w360 Center", "GUI Edition")
    
    aboutGui.Add("Text", "x20 y80 w360 h1 0x10")
    
    ; Version
    aboutGui.SetFont("s9 Bold c333333", "Segoe UI")
    aboutGui.Add("Text", "x20 y95", "Version:")
    aboutGui.SetFont("s9 c666666", "Segoe UI")
    aboutGui.Add("Text", "x90 y95", DEV_INFO["version"] . " (" . DEV_INFO["date"] . ")")
    
    ; Developer
    aboutGui.SetFont("s9 Bold c333333", "Segoe UI")
    aboutGui.Add("Text", "x20 y120", "Developer:")
    aboutGui.SetFont("s9 c666666", "Segoe UI")
    aboutGui.Add("Text", "x90 y120", DEV_INFO["name"])
    
    if DEV_INFO["email"] != "email@example.com" && DEV_INFO["email"] != "" {
        aboutGui.SetFont("s9 Bold c333333", "Segoe UI")
        aboutGui.Add("Text", "x20 y145", "Email:")
        aboutGui.SetFont("s9 c666666", "Segoe UI")
        aboutGui.Add("Link", "x90 y145", '<a href="mailto:' . DEV_INFO["email"] . '">' . DEV_INFO["email"] . '</a>')
    }
    
    aboutGui.Add("Text", "x20 y175 w360 h1 0x10")
    
    ; Description
    aboutGui.SetFont("s9 c666666", "Segoe UI")
    aboutGui.Add("Text", "x20 y190 w360", 
        "Fast Persian ↔ English keyboard layout`n" .
        "converter with hotkey support.`n`n" .
        "Runs with minimal system resources.")
    
    aboutGui.Add("Text", "x20 y270 w360 h1 0x10")
    
    ; License
    aboutGui.SetFont("s9 Bold c333333", "Segoe UI")
    aboutGui.Add("Text", "x20 y285", "License:")
    aboutGui.SetFont("s9 c666666", "Segoe UI")
    aboutGui.Add("Text", "x90 y285", "MIT License - Free & Open Source")
    
    closeBtn := aboutGui.Add("Button", "x20 y320 w360 h40", "✖ Close")
    closeBtn.OnEvent("Click", (*) => aboutGui.Destroy())
    
    aboutGui.Show("w400 h375")
}

ShowHelp() {
    helpGui := Gui("+Resize", "Help")
    helpGui.SetFont("s10", "Segoe UI")
    helpGui.BackColor := "FFFFFF"
    
    ; Title
    helpGui.SetFont("s13 Bold cBlue", "Segoe UI")
    helpGui.Add("Text", "x20 y20 w560 Center", "❓ KeyLayout Fixer - Quick Guide")
    
    ; HOW TO USE
    helpGui.SetFont("s10 Bold c333333", "Segoe UI")
    helpGui.Add("Text", "x20 y60", "HOW TO USE (RECOMMENDED):")
    helpGui.SetFont("s9 c666666", "Segoe UI")
    helpGui.Add("Text", "x20 y85", 
        "1. Select any text`n" .
        "2. Press: " . PrettyHotkey(cfg["hotkey"]) . "`n" .
        "3. Done!")
    
    helpGui.Add("Text", "x20 y145 w560 h1 0x10")
    
    ; GUI METHOD
    helpGui.SetFont("s10 Bold c333333", "Segoe UI")
    helpGui.Add("Text", "x20 y155", "USING PROGRAM WINDOW:")
    helpGui.SetFont("s9 c666666", "Segoe UI")
    helpGui.Add("Text", "x20 y180", 
        "1. Copy text with Ctrl+C`n" .
        "2. Open program window`n" .
        "3. Click 'Convert Ready Text'`n" .
        "4. Press Ctrl+V to paste")
    
    helpGui.Add("Text", "x20 y270 w560 h1 0x10")
    
    ; UNDO
    helpGui.SetFont("s10 Bold c333333", "Segoe UI")
    helpGui.Add("Text", "x20 y280", "UNDO:")
    helpGui.SetFont("s9 c666666", "Segoe UI")
    helpGui.Add("Text", "x20 y305", 
        "Keep text selected and press: " . PrettyHotkey(cfg["undoHotkey"]))
    
    helpGui.Add("Text", "x20 y350 w560 h1 0x10")
    
    ; EXAMPLES
    helpGui.SetFont("s10 Bold c333333", "Segoe UI")
    helpGui.Add("Text", "x20 y360", "EXAMPLES:")
    helpGui.SetFont("s9 c666666", "Segoe UI")
    helpGui.Add("Text", "x20 y385", 
        "• sghl  →  سلام`n" .
        "• سلام  →  salam")
    
    closeBtn := helpGui.Add("Button", "x20 y435 w560 h40", "✖ Close")
    closeBtn.OnEvent("Click", (*) => helpGui.Destroy())
    
    helpGui.OnEvent("Size", ResizeHelp)
    helpGui.Show("w600 h490")
}

ResizeHelp(gui, minMax, width, height) {
    if minMax = -1
        return
    
    try {
        gui["Button1"].Move(20, height - 55, width - 40)
    }
}

; ════════════════════════════════════════════════════════════
; SECTION 19: مدیریت تنظیمات (Settings Management)
; ════════════════════════════════════════════════════════════

LoadSettings() {
    global cfg, iniPath
    
    if FileExist(iniPath) {
        cfg["hotkey"] := IniRead(iniPath, "Settings", "Hotkey", "^+k")
        cfg["undoHotkey"] := IniRead(iniPath, "Settings", "UndoHotkey", "^+z")
        cfg["active"] := Integer(IniRead(iniPath, "Settings", "Active", "1"))
        cfg["keepHistory"] := Integer(IniRead(iniPath, "Settings", "KeepHistory", "1"))
        cfg["sound"] := Integer(IniRead(iniPath, "Settings", "Sound", "1"))
    }
}

SaveSettings() {
    global cfg, iniPath
    
    try {
        IniWrite(cfg["hotkey"], iniPath, "Settings", "Hotkey")
        IniWrite(cfg["undoHotkey"], iniPath, "Settings", "UndoHotkey")
        IniWrite(cfg["active"], iniPath, "Settings", "Active")
        IniWrite(cfg["keepHistory"], iniPath, "Settings", "KeepHistory")
        IniWrite(cfg["sound"], iniPath, "Settings", "Sound")
    }
}

; ════════════════════════════════════════════════════════════
; SECTION 20: Tray Menu و توابع عمومی
; ════════════════════════════════════════════════════════════

BuildTrayMenu() {
    A_TrayMenu.Delete()
    
    A_TrayMenu.Add("Convert (" . PrettyHotkey(cfg["hotkey"]) . ")", (*) => ConvertText())
    A_TrayMenu.Default := "Convert (" . PrettyHotkey(cfg["hotkey"]) . ")"
    A_TrayMenu.Add()
    
    A_TrayMenu.Add("🪟 Show Window", (*) => ShowMainWindow())
    A_TrayMenu.Add("↶ Undo (" . PrettyHotkey(cfg["undoHotkey"]) . ")", (*) => UndoLast())
    A_TrayMenu.Add()
    
    A_TrayMenu.Add("📋 History", (*) => ShowHistory())
    A_TrayMenu.Add("⚙ Settings", (*) => ShowSettings())
    A_TrayMenu.Add()
    
    A_TrayMenu.Add("❓ Help", (*) => ShowHelp())
    A_TrayMenu.Add("ℹ About", (*) => ShowAbout())
    A_TrayMenu.Add()
    
    soundText := cfg["sound"] ? "🔊 Sound: ON" : "🔇 Sound: OFF"
    A_TrayMenu.Add(soundText, (*) => ToggleSound())
    A_TrayMenu.Add()
    
    statusText := cfg["active"] ? "⏸ Pause" : "▶ Resume"
    A_TrayMenu.Add(statusText, (*) => ToggleActive())
    A_TrayMenu.Add("❌ Exit", (*) => ExitApp())
}

ToggleActive() {
    global cfg
    
    cfg["active"] := !cfg["active"]
    
    if cfg["active"] {
        iconFile := A_ScriptDir . "\icon.ico"
        if FileExist(iconFile)
            TraySetIcon(iconFile)
        else
            TraySetIcon("shell32.dll", 70)
        A_IconTip := "KeyLayout Fixer - Press " . PrettyHotkey(cfg["hotkey"])
    } else {
        TraySetIcon("shell32.dll", 110)
        A_IconTip := "KeyLayout Fixer - Paused"
    }
    
    BuildTrayMenu()
    SaveSettings()
}

ToggleSound() {
    global cfg
    cfg["sound"] := !cfg["sound"]
    SaveConfig()
    BuildTrayMenu()
    
    msg := cfg["sound"] ? "🔊 Sound ON" : "🔇 Sound OFF"
    ToolTip(msg)
    SetTimer(() => ToolTip(), -1500)
}

RegisterHotkey(hk) {
    Hotkey(hk, (*) => ConvertText())
    Hotkey(cfg["undoHotkey"], (*) => UndoLast())
}

PrettyHotkey(hk) {
    hk := StrReplace(hk, "^", "Ctrl+")
    hk := StrReplace(hk, "+", "Shift+")
    hk := StrReplace(hk, "!", "Alt+")
    hk := StrReplace(hk, "#", "Win+")
    return hk
}

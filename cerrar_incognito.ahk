#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
#UseHook
Persistent

; Cambia esta tecla antes de compilar si quieres otra.
; Ejemplos:
; Tecla para cerrar ventanas privadas/incognito.
; CapsLock queda a la mano y normalmente las paginas web no la capturan.
; No usa "~", asi que no activa/desactiva mayusculas al presionarla.
CLOSE_KEYS := ["CapsLock"]

; Atajo de emergencia para cerrar este programa oculto.
EXIT_KEY := "|"

privateTitleMarkers := [
    "incognito",
    "incognito mode",
    "modo incognito",
    "incognito window",
    "inprivate",
    "private browsing",
    "private window",
    "navegacion privada",
    "ventana privada",
    "modo privado",
    "private tab"
]

browserClasses := Map(
    "Chrome_WidgetWin_1", true,
    "MozillaWindowClass", true,
    "ApplicationFrameWindow", true,
    "OpWindow", true,
    "IEFrame", true
)

for closeKey in CLOSE_KEYS
    Hotkey(closeKey, ClosePrivateBrowserWindows)
Hotkey(EXIT_KEY, (*) => ExitApp())

ClosePrivateBrowserWindows(*) {
    global privateTitleMarkers, browserClasses

    activeHwnd := WinExist("A")
    if activeHwnd && IsBrowserWindow(activeHwnd)
        WinClose("ahk_id " activeHwnd)

    Sleep(40)

    hwnds := WinGetList()

    for hwnd in hwnds {
        if !WinExist("ahk_id " hwnd)
            continue

        title := WinGetTitle("ahk_id " hwnd)

        if !IsBrowserWindow(hwnd)
            continue

        if !LooksPrivate(title)
            continue

        WinClose("ahk_id " hwnd)
    }

    ; Segunda pasada corta para ventanas que tardan un instante en exponer/cerrar.
    Sleep(80)

    hwnds := WinGetList()

    for hwnd in hwnds {
        if !WinExist("ahk_id " hwnd)
            continue

        title := WinGetTitle("ahk_id " hwnd)

        if IsBrowserWindow(hwnd) && LooksPrivate(title)
            WinClose("ahk_id " hwnd)
    }
}

IsBrowserWindow(hwnd) {
    global browserClasses

    try className := WinGetClass("ahk_id " hwnd)
    catch
        return false

    if browserClasses.Has(className)
        return true

    try processName := StrLower(WinGetProcessName("ahk_id " hwnd))
    catch
        return false

    return processName = "chrome.exe"
        || processName = "msedge.exe"
        || processName = "firefox.exe"
        || processName = "brave.exe"
        || processName = "opera.exe"
        || processName = "opera_gx.exe"
        || processName = "vivaldi.exe"
}

LooksPrivate(title) {
    global privateTitleMarkers

    normalized := NormalizeTitle(title)

    for marker in privateTitleMarkers {
        if InStr(normalized, marker)
            return true
    }

    return false
}

NormalizeTitle(text) {
    text := StrLower(text)
    text := StrReplace(text, Chr(0x00E1), "a")
    text := StrReplace(text, Chr(0x00E9), "e")
    text := StrReplace(text, Chr(0x00ED), "i")
    text := StrReplace(text, Chr(0x00F3), "o")
    text := StrReplace(text, Chr(0x00FA), "u")
    text := StrReplace(text, Chr(0x00FC), "u")
    text := StrReplace(text, Chr(0x00F1), "n")
    return text
}

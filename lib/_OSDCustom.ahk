/************************************************************************
 * @description OSDCustom (Dynamic Styling & Multi-Column Grid Engine)
 * @author Melo (melo@meloprofessional.com)
 * @date 2026/12/10
 * @version 6.25.0
 ***********************************************************************/

#Requires AutoHotkey v2.0

class OSDCustom {
    static pToken := 0

    static __New() {
        si := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
        NumPut("UInt", 1, si, 0)
        pToken := 0
        DllCall("gdiplus\GdiplusStartup", "Ptr*", &pToken, "Ptr", si, "Ptr", 0)
        OSDCustom.pToken := pToken
    }

    static DWMMinVer := "10.0.22000"
    static UseOSD := true
    static Monitor := "Auto"
    static MinWidth := 50
    static MaxWidth := 1600
    static FontSize := 11
    static TimeOut := 1800
    static Speed := 4
    static Position := "x0.50 y0.50" ; options: "x-300 y500" (absolute coordinates accepting negative values) || "x0.5 y0.5" (between 0 and 1 for percentage of the monitor) || "mouse" for current mouse position
    static SlideDistance := 30
    static FontName := "Segoe UI"
    static FontWeight := 400
    static MarginX := 24
    static MarginY := 16
    static Opacity := 245
    static RoundedCorners := 2	; (0 | 1 = Square, 2 = Smooth Standard ~10px, 3 = Smooth Small ~4px, Other Custom Values = no anti-aliasing)
    static ProgressMaxValue := 100
    static ProgressBarWidth := 100
    static ProgressBarHeight := 6

    ; Backward-compat: used only when no SetCellProgress cell is defined
    static ProgressBarRow := 4
    static RowGap := 8
    static Theme := "Auto"

    static TextDefaultLight := "5a5555"
    static BgColorLight := "F5F9FB"
    static BorderColorLight := "ffffff"
    static ProgressFgLight := "0067C0"
;    static ProgressBgLight := "EDF1F2"
    static ProgressBgLight := "E5E5E5"
    static ProgressOver100Light := "FF5555"

    static TextDefaultDark := "d8d8d8"
    static BgColorDark := "272525"
    static BorderColorDark := "272525"
    static ProgressFgDark := "4CC2FF"
    static ProgressBgDark := "333333"
    static ProgressOver100Dark := "FF5555"

	static HandCursor := DllCall("LoadCursor", "Ptr", 0, "Ptr", 32649, "Ptr")
	static HoverTextLight := "0067C0"
	static HoverTextDark := "4CC2FF"
	static HoverUnderline := false

    static DWMCompatible {
        get => (VerCompare(A_OSVersion, OSDCustom.DWMMinVer) >= 0)
    }

	static DPIScale(val) => Round(val * (A_ScreenDPI / 96))

    __Get(name, args) {
        if OSDCustom.HasProp(name)
            return OSDCustom.%name%
    }

    __New(title := "Custom OSD", options := "-Caption +AlwaysOnTop +ToolWindow +E0x20 +E0x08000000 -DPIScale") {
        this.Title := title
        this.Options := options " +Owner"
        this.MyGui := ""
        this.ProgressCtrl := ""
        this.ProgressValue := ""
        
        this.ProgressMin := 0
        this.ProgressMax := OSDCustom.ProgressMaxValue

        this.Cells := []
        this.CellCtrls := Map()


		; Events Control
		this.ClickableCtrls := Map()
		this.HoveredHwnd := 0

		if IsSet(MessageManager) {
			MessageManager.Register(0x001A, ObjBindMethod(this, "OnSettingChange"))
			MessageManager.Register(0x0020, ObjBindMethod(this, "OnSetCursor"))
			MessageManager.Register(0x0200, ObjBindMethod(this, "OnMouseMove"))
			MessageManager.Register(0x02A3, ObjBindMethod(this, "OnMouseLeave"))
		} else {
			OnMessage(0x001A, ObjBindMethod(this, "OnSettingChange"))
			OnMessage(0x0020, ObjBindMethod(this, "OnSetCursor"))
			OnMessage(0x0200, ObjBindMethod(this, "OnMouseMove"))
			OnMessage(0x02A3, ObjBindMethod(this, "OnMouseLeave"))
		}

        this.State := "Hidden"
        this.PosX := 0
        this.CurrentY := 0
        this.StartY := 0
        this.FinalY := 0
        this.CurrentAlpha := 0
        this.AlphaStep := 0
        this.InternalState := "Ready"

        this.SlideInCb := ObjBindMethod(this, "AnimateSlideIn")
        this.SlideOutCb := ObjBindMethod(this, "AnimateSlideOut")
        this.DestroyCb := ObjBindMethod(this, "Destroy")

;        if IsSet(MessageManager) {
;            MessageManager.Register(0x001A, ObjBindMethod(this, "OnSettingChange"))
;        } else {
;            OnMessage(0x001A, ObjBindMethod(this, "OnSettingChange"))
;        }
    }

    ; --- Cell definition methods ---
	/**
	* @description {`SetCellText()`}
	* Set a cell as a text with positioning, styling, hover, and click-action options.
	* @param {(Integer)} [column]
	* @param {(Integer)} [row]
	* @param {(String)} [text]
	* @param {(String)} [aligment]
	* @param {(Object)} [style] Optional style object supporting FontName, FontSize, FontColor, ColorLight, ColorDark, FontWeight, HoverColor, HoverColorLight, HoverColorDark, and HoverUnderline.
	* @param {(Integer)} [columnSpan]
	* @param {(Integer)} [rowSpan]
	* @param {(Func|BoundFunc|Object)} [onClick] Optional callback invoked on click; receives `()` (0 params), `(cell)` (1 param), or `(cell, osd)` (2 params).
	* @returns {(Object)}
	* @example <caption>Set cell text at column 2 row 1 with styling, hover highlight, and a click action.</caption>
	* MyOSD.SetCellText(2, 1, "message", "Center", { FontName: "Consolas", FontSize: 12, FontColor: "CCCCCC", FontWeight: 100, HoverColor: "4CC2FF", HoverUnderline: false }, 1, 3, () => Run("notepad.exe"))
	*/
	SetCellText(col, row, text, alignment := "Left", styleObj := "", colSpan := 1, rowSpan := 1, onClick := "") {
		textObj := { Type: "Text", Col: col, Row: row, Text: text, Align: alignment, Style: styleObj, ColSpan: colSpan, RowSpan: rowSpan, OnClick: onClick }
		this.Cells.Push(textObj)
		return textObj
	}


	/**
	* @description {`SetCellImage()`}
	* Set a cell as an image (file path, icon resource, or HBITMAP) with positioning, sizing, and click-action options.
	* @param {(Integer)} [column]
	* @param {(Integer)} [row]
	* @param {(String)} [imagePath] Path to an image/icon file, `"exeOrDll, index/id"`, or `"HBITMAP:<handle>"`.
	* @param {(String)} [alignment] Horizontal alignment (`"Left"`, `"Center"`, or `"Right"`).
	* @param {(Integer)} [targetHeight] Target height in pixels (scaled by DPI) while preserving aspect ratio.
	* @param {(Integer)} [columnSpan]
	* @param {(Integer)} [rowSpan]
	* @param {(Func|BoundFunc|Object)} [onClick] Optional callback invoked on click (shows pointer hand cursor on hover); receives `()` (0 params), `(cell)` (1 param), or `(cell, osd)` (2 params).
	* @returns {(Object)}
	* @example <caption>Set a clickable image at column 2 row 2 with 64px height spanning 2 rows.</caption>
	* MyOSD.SetCellImage(2, 2, A_ScriptDir "\shield.png", "Center", 64, 1, 2, () => MsgBox("Shield clicked!"))
	*/
	SetCellImage(col, row, imagePath, alignment := "Center", targetHeight := 54, colSpan := 1, rowSpan := 1, onClick := "") {
		if (!InStr(imagePath, "HBITMAP:")) {
			cleanPath := RegExReplace(imagePath, ",\s*-?\d+$", "")
			if (!FileExist(cleanPath))
				throw Error("Image file or resource not found: " cleanPath)
		}
		imageObj := { Type: "Image", Col: col, Row: row, Path: imagePath, TargetH: targetHeight, Align: alignment, Style: "", ColSpan: colSpan, RowSpan: rowSpan, OnClick: onClick }
        this.Cells.Push(imageObj)
        return imageObj
    }

	/**
	* @description {`SetCellProgress()`}
	* Set a cell a a progress bar with positioning and styling options.
	* @param {(Integer)} [column]
	* @param {(Integer)} [row]
	* @param {(Integer)} [value]
	* initial value set to the progress bar
	* @param {(String)} [aligment]
	* @param {(String)} [range]
	* range can be:
	* "-50-100",
	* [-50, 100],
	* {Min:-50, Max:100},
	* or just 500 (meaning 0 to 500)
	* @param {(Integer)} [columnSpan]
	* @param {(Integer)} [rowSpan]
	* @param {(Object)} [style]
	* @returns {(Object)}
	* @example <caption>Set cell progress bar with animated Marquee style at column 1 row 6 and spanning by 1 row.</caption>
	* MyOSD..SetCellProgress(1, 6,,,,, 1, {Marquee: true })
	*/
	SetCellProgress(col := 1, row := this.ProgressBarRow, value := 0, alignment := "Center", range := "", colSpan := 999, rowSpan := 1, styleObj := "") {
		rng := OSDCustom.ParseRange(range, this.ProgressMaxValue)
		progressObj := { Type: "Progress", Col: col, Row: row, Value: value, ColSpan: colSpan, RowSpan: rowSpan, Style: styleObj, Align: alignment, Min: rng.Min, Max: rng.Max }
		this.Cells.Push(progressObj)
		return progressObj
	}


    ClearCells() {
        this.Cells := []
        this.ProgressValue := ""
    }

    ; --- Theme helpers ---

    IsLightMode() {
        if (StrLower(this.Theme) != "auto")
            return (StrLower(this.Theme) == "light")
        try {
            return RegRead("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme")
        } catch {
            return true
        }
    }

    GetCurrentThemeColor(propName) {
        suffix := this.IsLightMode() ? "Light" : "Dark"
        fullPropName := propName suffix
        
        ; 1. Check if this specific instance has a custom override
        if (this.HasProp(fullPropName))
            return this.%fullPropName%
            
        ; 2. Otherwise, fall back to the global class default
        return OSDCustom.%fullPropName%
    }

    ApplyThemeColors() {
        if (this.InternalState != "Ready" || !this.MyGui)
            return

        try {
            resolvedBg := this.GetCurrentThemeColor("BgColor")
            this.MyGui.BackColor := resolvedBg
            isLight := this.IsLightMode()

            for idx, ctrl in this.CellCtrls {
                if (idx < 1 || idx > this.Cells.Length)
                    continue
                info := this.Cells[idx]
                
                ; Handle text cell styling
                if (info.Type == "Text") {
                    textColor := this.GetCurrentThemeColor("TextDefault")
                    if (IsObject(info.Style)) {
                        if (isLight && info.Style.HasProp("ColorLight"))
                            textColor := info.Style.ColorLight
                        else if (!isLight && info.Style.HasProp("ColorDark"))
                            textColor := info.Style.ColorDark
                        else if (info.Style.HasProp("FontColor"))
                            textColor := info.Style.FontColor
                    }
                    try ctrl.SetFont("c" textColor)
                }
                
                ; Handle progress bar cell styling dynamically for ALL bars
                else if (info.Type == "Progress") {
                    resolvedFg := this.GetCurrentThemeColor("ProgressFg")
                    pMax := info.HasProp("Max") ? info.Max : this.ProgressMaxValue
                    
                    if (IsNumber(info.Value) && info.Value > pMax)
                        resolvedFg := this.GetCurrentThemeColor("ProgressOver100")
                        
                    resolvedPbBg := this.GetCurrentThemeColor("ProgressBg")
                    if (resolvedPbBg = "transparent")
                        resolvedPbBg := resolvedBg

                    try ctrl.Opt("c" resolvedFg " Background" resolvedPbBg)
                }
            }
        }
    }

    OnSettingChange(wParam, lParam, msg, hwnd) {
        if (StrLower(this.Theme) == "auto" && this.InternalState == "Ready")
            try this.ApplyThemeColors()
    }

	static ResolveResource(imagePath) {
        if RegExMatch(imagePath, "^(.*?),\s*(-?\d+)$", &m) {
            cleanPath := Trim(m[1])
            resID := Abs(Integer(m[2]))

            isCurrentExe := (cleanPath == "" || StrLower(cleanPath) == StrLower(A_ScriptFullPath) || StrLower(cleanPath) == StrLower(A_ScriptName))
            
            hModule := 0
            needFree := false
            
            if (isCurrentExe) {
                hModule := DllCall("GetModuleHandle", "Ptr", 0, "Ptr")
            } else if FileExist(cleanPath) {
                hModule := DllCall("LoadLibraryEx", "Str", cleanPath, "Ptr", 0, "UInt", 2, "Ptr") ; LOAD_LIBRARY_AS_DATAFILE
                needFree := true
            }

            if (hModule) {
                ; Search for RT_RCDATA (Type 10) for PNGs embedded via AddResource
                hRes := DllCall("FindResource", "Ptr", hModule, "Ptr", resID, "Ptr", 10, "Ptr")
                if (hRes) {
                    hData := DllCall("LoadResource", "Ptr", hModule, "Ptr", hRes, "Ptr")
                    pData := DllCall("LockResource", "Ptr", hData, "Ptr")
                    sz := DllCall("SizeofResource", "Ptr", hModule, "Ptr", hRes, "UInt")

                    if (pData && sz) {
                        pStream := DllCall("shlwapi\SHCreateMemStream", "Ptr", pData, "UInt", sz, "Ptr")
                        if (pStream) {
                            pBitmap := 0
                            DllCall("gdiplus\GdipCreateBitmapFromStream", "Ptr", pStream, "Ptr*", &pBitmap)
                            ObjRelease(pStream)

                            if (pBitmap) {
                                hBitmap := 0
                                DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap, "UInt", 0xFF000000)
                                DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)

                                if (needFree)
                                    DllCall("FreeLibrary", "Ptr", hModule)

                                return { Type: "BitmapHandle", Value: "HBITMAP:" hBitmap }
                            }
                        }
                    }
                }
                if (needFree)
                    DllCall("FreeLibrary", "Ptr", hModule)
            }
            return { Type: "IconResource", Path: cleanPath, Index: m[2] }
        }
        return { Type: "File", Value: imagePath }
    }

    ; --- Main Show method ---

    Show(Text?, Position := "", TimeOut := "", Progress := "") {
        Critical("On")
        this.InternalState := "Assembling"

        SetTimer(this.DestroyCb, 0)
        SetTimer(this.SlideInCb, 0)
        SetTimer(this.SlideOutCb, 0)

        if (Position == "")
            Position := this.Position
        if (TimeOut == "")
            TimeOut := this.TimeOut
        if (Progress !== "")
            this.ProgressValue := Progress

        if !IsSet(Text) && (this.Cells.Length == 0) {
            this.SetCellText(2, 1, A_LineFile, "Center")
        }

        if IsSet(Text) {
			if this.Cells.Length == 1
				this.ClearCells()
            this.SetCellText(2, 1, Text, "Center")
        }

        if (this.MyGui) {
            try this.MyGui.Destroy()
        }
        this.CellCtrls.Clear()

		this.ClickableCtrls.Clear()
		this.HoveredHwnd := 0

        this.ProgressCtrl := ""
        ; this.MyGui := Gui(this.Options, this.Title)



		hasClickable := false
		for cell in this.Cells {
			if (cell.HasProp("OnClick") && cell.OnClick) {
				hasClickable := true
				break
			}
		}

		guiOpts := hasClickable ? RegExReplace(this.Options, "i)\+E0x20\b", "") : this.Options
		this.MyGui := Gui(guiOpts, this.Title)



        this.MyGui.OnEvent("Close", (*) => this.Destroy())

        ; --- APPLY DPI SCALING TO BASE LAYOUT VARIABLES ---
        scaledMarginX  := OSDCustom.DPIScale(this.MarginX)
        scaledMarginY  := OSDCustom.DPIScale(this.MarginY)
        scaledRowGap   := OSDCustom.DPIScale(this.RowGap)
        scaledMaxWidth := OSDCustom.DPIScale(this.MaxWidth)
        scaledMinWidth := OSDCustom.DPIScale(this.HasProp("MinWidth") ? this.MinWidth : OSDCustom.MinWidth)
        
        this.MyGui.MarginX := scaledMarginX
        this.MyGui.MarginY := scaledMarginY

        hasProgressCell := false
        for cell in this.Cells {
            if (cell.Type == "Progress") {
                hasProgressCell := true
                if (this.ProgressValue !== "")
                    cell.Value := this.ProgressValue
                break
            }
        }

        autoInsertedProgress := false
        if (!hasProgressCell && this.ProgressValue !== "") {
            initVal := IsNumber(this.ProgressValue) ? Integer(this.ProgressValue) : 0
            this.Cells.Push({ Type: "Progress", Col: 1, Row: this.ProgressBarRow, Value: initVal, ColSpan: 999, RowSpan: 1, Style: "", Align: "Center", Min: 0, Max: this.ProgressMaxValue })
            autoInsertedProgress := true
        }

        maxRow := 0
        maxCol := 1
        for cell in this.Cells {
            if (cell.Row > maxRow)
                maxRow := cell.Row
            if (cell.Type != "Progress" && cell.Col > maxCol)
                maxCol := cell.Col
        }
        if (maxRow < 1)
            maxRow := 1

        reqColW := Map()
        loop maxCol
            reqColW[A_Index] := 0

        for cell in this.Cells {
            ;if (cell.Type == "Progress" || cell.ColSpan > 1)
			if (cell.ColSpan > 1)
                continue

            w := 0
			if (cell.Type == "Progress") {
		        ;w := OSDCustom.DPIScale(100) ; Default pixel width for single-column progress bars
		        w := OSDCustom.DPIScale(this.ProgressBarWidth) ; Default pixel width for single-column progress bars
            } else if (cell.Type == "Image") {
                dims := this.GetImageDims(cell.Path, OSDCustom.DPIScale(cell.TargetH))
                ;w := dims.W + OSDCustom.DPIScale(8)
                w := dims.W + OSDCustom.DPIScale(this.RowGap)
            } else {
                fName := (IsObject(cell.Style) && cell.Style.HasProp("FontName")) ? cell.Style.FontName : this.FontName
                fSize := (IsObject(cell.Style) && cell.Style.HasProp("FontSize")) ? cell.Style.FontSize : this.FontSize
                fColor := (IsObject(cell.Style) && cell.Style.HasProp("FontColor")) ? cell.Style.FontColor : this.GetCurrentThemeColor("TextDefault")
                FWeight := (IsObject(cell.Style) && cell.Style.HasProp("FontWeight")) ? cell.Style.FontWeight : this.FontWeight
                bounds := this.CalculateTextSize(cell.Text, fName, fSize, FWeight, scaledMaxWidth)
                ;w := bounds.W + OSDCustom.DPIScale(8)
                w := bounds.W + OSDCustom.DPIScale(this.RowGap)
            }
            if (w > reqColW[cell.Col])
                reqColW[cell.Col] := w
        }

        totalReqW := 0
        loop maxCol
            totalReqW += reqColW[A_Index]

        if (totalReqW == 0) {
            loop maxCol {
                reqColW[A_Index] := OSDCustom.DPIScale(10)
                totalReqW += OSDCustom.DPIScale(10)
            }
        }

        for cell in this.Cells {
            if (cell.Type != "Progress" && cell.ColSpan > 1) {
                w := 0
                if (cell.Type == "Image") {
                    ;w := this.GetImageDims(cell.Path, OSDCustom.DPIScale(cell.TargetH)).W + OSDCustom.DPIScale(16)
                    w := this.GetImageDims(cell.Path, OSDCustom.DPIScale(cell.TargetH)).W + OSDCustom.DPIScale(this.RowGap)
                } else {
                    fName := (IsObject(cell.Style) && cell.Style.HasProp("FontName")) ? cell.Style.FontName : this.FontName
                    fSize := (IsObject(cell.Style) && cell.Style.HasProp("FontSize")) ? cell.Style.FontSize : this.FontSize
					fColor := (IsObject(cell.Style) && cell.Style.HasProp("FontColor")) ? cell.Style.FontColor : this.GetCurrentThemeColor("TextDefault")
                    FWeight := (IsObject(cell.Style) && cell.Style.HasProp("FontWeight")) ? cell.Style.FontWeight : this.FontWeight
                    ;w := this.CalculateTextSize(cell.Text, fName, fSize, FWeight, scaledMaxWidth).W + OSDCustom.DPIScale(8)
                    w := this.CalculateTextSize(cell.Text, fName, fSize, FWeight, scaledMaxWidth).W + OSDCustom.DPIScale(this.RowGap)
                }
                if (w > totalReqW) {
                    extraNeeded := w - totalReqW
                    addPerCol := Ceil(extraNeeded / maxCol)
                    loop maxCol
                        reqColW[A_Index] += addPerCol
                    totalReqW += addPerCol * maxCol
                }
            }
        }

        finalGuiWidth := totalReqW + (scaledMarginX * 2)
        if (finalGuiWidth < scaledMinWidth)
            finalGuiWidth := scaledMinWidth
        if (finalGuiWidth > scaledMaxWidth)
            finalGuiWidth := scaledMaxWidth

        contentWidth := finalGuiWidth - (scaledMarginX * 2)

        colWidths := Map()
        distributedW := 0
        loop maxCol {
            if (A_Index == maxCol) {
                colWidths[A_Index] := contentWidth - distributedW
            } else {
                cw := Integer(contentWidth * (reqColW[A_Index] / totalReqW))
                colWidths[A_Index] := cw
                distributedW += cw
            }
        }

        rowHeights := Map()
        loop maxRow
            rowHeights[A_Index] := 0

        progressBarH := OSDCustom.DPIScale(this.ProgressBarHeight)

        for cell in this.Cells {
            colKey := colWidths.Has(cell.Col) ? cell.Col : 1
            cellW := (cell.ColSpan >= maxCol) ? contentWidth : colWidths[colKey]

            if (cell.Type == "Image") {
                dims := this.GetImageDims(cell.Path, OSDCustom.DPIScale(cell.TargetH))
                cell.ComputedW := dims.W
                cell.ComputedH := dims.H
                if (cell.RowSpan == 1 && rowHeights.Has(cell.Row) && dims.H > rowHeights[cell.Row])
                    rowHeights[cell.Row] := dims.H

            } else if (cell.Type == "Progress") {
                cell.ComputedW := cellW
                cell.ComputedH := progressBarH
                if (rowHeights.Has(cell.Row) && progressBarH > rowHeights[cell.Row])
                    rowHeights[cell.Row] := progressBarH

            } else { 
                fName := (IsObject(cell.Style) && cell.Style.HasProp("FontName")) ? cell.Style.FontName : this.FontName
                fSize := (IsObject(cell.Style) && cell.Style.HasProp("FontSize")) ? cell.Style.FontSize : this.FontSize
				fColor := (IsObject(cell.Style) && cell.Style.HasProp("FontColor")) ? cell.Style.FontColor : this.GetCurrentThemeColor("TextDefault")
                FWeight := (IsObject(cell.Style) && cell.Style.HasProp("FontWeight")) ? cell.Style.FontWeight : this.FontWeight
                bounds := this.CalculateTextSize(cell.Text, fName, fSize, FWeight, cellW)
                cell.ComputedW := bounds.W
                cell.ComputedH := bounds.H
                if (rowHeights.Has(cell.Row) && bounds.H > rowHeights[cell.Row])
                    rowHeights[cell.Row] := bounds.H
            }
        }

        for cell in this.Cells {
            if (cell.Type == "Image" && cell.RowSpan > 1) {
                totalRowsH := 0
                loop cell.RowSpan {
                    r := cell.Row + A_Index - 1
                    if (rowHeights.Has(r))
                        totalRowsH += rowHeights[r]
                }
                if (totalRowsH < cell.ComputedH) {
                    addPerRow := Ceil((cell.ComputedH - totalRowsH) / cell.RowSpan)
                    loop cell.RowSpan {
                        r := cell.Row + A_Index - 1
                        if (rowHeights.Has(r))
                            rowHeights[r] += addPerRow
                    }
                }
            }
        }

        rowY := Map()
        currentY := scaledMarginY
        loop maxRow {
            r := A_Index
            rowY[r] := currentY
            if (rowHeights.Has(r))
                currentY += rowHeights[r] + scaledRowGap
        }

        for idx, cell in this.Cells {
            colKey := colWidths.Has(cell.Col) ? cell.Col : 1

            if (cell.ColSpan >= maxCol) {
                cellX := scaledMarginX
                cellW := contentWidth
            } else {
                currentOffsetX := 0
                loop cell.Col - 1 {
                    if (colWidths.Has(A_Index))
                        currentOffsetX += colWidths[A_Index]
                }
                cellX := scaledMarginX + currentOffsetX
                cellW := colWidths[colKey]
            }

            if (!rowY.Has(cell.Row))
                continue
            cellY := rowY[cell.Row]

            if (cell.RowSpan > 1) {
                cellH := 0
                loop cell.RowSpan {
                    r := cell.Row + A_Index - 1
                    if (rowHeights.Has(r))
                        cellH += rowHeights[r] + (A_Index < cell.RowSpan ? scaledRowGap : 0)
                }
            } else {
                cellH := rowHeights.Has(cell.Row) ? rowHeights[cell.Row] : OSDCustom.DPIScale(20)
            }
            if (cellH < 1)
                cellH := OSDCustom.DPIScale(20)

            alignOpt := cell.Align == "Right" ? "Right" : (cell.Align == "Center" ? "Center" : "Left")

            if (cell.Type == "Image") {
                imgX := cellX
                if (alignOpt == "Center") {
                    imgX := cellX + (cellW - cell.ComputedW) / 2
                } else if (alignOpt == "Right") {
                    imgX := cellX + cellW - cell.ComputedW
                }
                imgY := cellY + (cellH - cell.ComputedH) / 2
                
                if (cell.ComputedW > 0 && cell.ComputedH > 0) {
                    picOpts := "x" imgX " y" imgY " w" cell.ComputedW " h" cell.ComputedH " +BackgroundTrans"
                    
                    res := OSDCustom.ResolveResource(cell.Path)
                    if (res.Type == "BitmapHandle") {
                        picPath := res.Value
                    } else if (res.Type == "IconResource") {
                        picOpts .= " Icon" res.Index
                        picPath := res.Path
                    } else {
                        picPath := res.Value
                    }

                    try {
                        ctrl := this.MyGui.AddPic(picOpts, picPath)
                        this.CellCtrls[idx] := ctrl
                    }
                }
            } else if (cell.Type == "Progress") {
                pMin := cell.HasProp("Min") ? cell.Min : 0
                pMax := cell.HasProp("Max") ? cell.Max : this.ProgressMaxValue
                this.ProgressMin := pMin
                this.ProgressMax := pMax

                initVal := IsNumber(cell.Value) ? Integer(cell.Value) : pMin
                initVal := Max(pMin, Min(pMax, initVal))

                ; Apply scaling to custom progress bar heights
                barH := OSDCustom.DPIScale((this.HasProp("ProgressBarHeight") && this.ProgressBarHeight > 0) ? this.ProgressBarHeight : 6)
                barY := (cellY + (cellH - barH) / 2) + 1

                ; --- MARQUEE ANIMATION CHECK ---
                ; Check if the user passed {Marquee: true} in the style object
                isMarquee := IsObject(cell.Style) && cell.Style.HasProp("Marquee") && cell.Style.Marquee
                extraStyle := isMarquee ? " +0x08" : ""

                ctrl := this.MyGui.AddProgress(
                    "x" cellX " y" barY " w" cellW " h" barH
                    " Smooth Range" pMin "-" pMax extraStyle,
                    initVal)
                
                ; Send PBM_SETMARQUEE (0x040A) to start the animation
                if (isMarquee) {
                    SendMessage(0x040A, 1, 20, ctrl.Hwnd)
                }

                this.ProgressCtrl := ctrl
                this.CellCtrls[idx] := ctrl

            } else {  
                fName := (IsObject(cell.Style) && cell.Style.HasProp("FontName")) ? cell.Style.FontName : this.FontName
                fSize := (IsObject(cell.Style) && cell.Style.HasProp("FontSize")) ? cell.Style.FontSize : this.FontSize
				fColor := (IsObject(cell.Style) && cell.Style.HasProp("FontColor")) ? cell.Style.FontColor : this.GetCurrentThemeColor("TextDefault")
                FWeight := (IsObject(cell.Style) && cell.Style.HasProp("FontWeight")) ? cell.Style.FontWeight : this.FontWeight
                this.MyGui.SetFont("s" fSize " c" fColor " w" FWeight, fName)
                
                ; --- CUSTOM TEXT VERTICAL CENTERING ---
                ; Calculate centered vertical offset relative to the row's total height
                textY := cellY + (cellH - cell.ComputedH) / 2
                ; --------------------------------------

                ctrl := this.MyGui.AddText("x" cellX " y" textY " w" cellW " h" cell.ComputedH " +BackgroundTrans " alignOpt, cell.Text)
                this.CellCtrls[idx] := ctrl
            }

			if (this.CellCtrls.Has(idx) && cell.Type != "Progress" && cell.HasProp("OnClick") && cell.OnClick) {
				ctrl := this.CellCtrls[idx]
				try ctrl.Opt("+0x0100") ; SS_NOTIFY
				ctrl.OnEvent("Click", ObjBindMethod(this, "InvokeCellClick", cell))
				this.ClickableCtrls[ctrl.Hwnd] := { Ctrl: ctrl, Cell: cell }
			}		
        }

        if (autoInsertedProgress)
            this.Cells.Pop()

        finalGuiHeight := currentY - scaledRowGap + scaledMarginY

        this.InternalState := "Ready"
        this.ApplyThemeColors()

        try this.MyGui.Show("w" finalGuiWidth " h" finalGuiHeight " Hide")

        guiWidth := finalGuiWidth
        guiHeight := finalGuiHeight
        try this.MyGui.GetPos(, , &guiWidth, &guiHeight)

        ; --- DYNAMIC ROUNDING ENGINE ---
        val := this.RoundedCorners

        if (OSDCustom.DWMCompatible && val >= 0 && val <= 3) {
            ; MODE 1: Native Windows DWM (Anti-Aliased + Native Drop Shadow)
            ; Clear GDI region mask so DWM can anti-alias edges
            WinSetRegion("", this.MyGui.Hwnd)
            try {
                ncPolicy := Buffer(4, 0), NumPut("Int", 2, ncPolicy, 0)
                DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", this.MyGui.Hwnd, "UInt", 2, "Ptr", ncPolicy, "UInt", 4)
                
                ; Map 0/1 -> DONOTROUND (1), 2 -> ROUND (2), 3 -> ROUNDSMALL (3)
                dwmPrefVal := (val <= 1) ? 1 : val
                cornerPreference := Buffer(4, 0), NumPut("Int", dwmPrefVal, cornerPreference, 0)
                DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", this.MyGui.Hwnd, "UInt", 33, "Ptr", cornerPreference, "UInt", 4)
                
                margins := Buffer(16, 0)
                NumPut("Int", 1, margins, 0), NumPut("Int", 1, margins, 4)
                NumPut("Int", 1, margins, 8), NumPut("Int", 1, margins, 12)
                DllCall("dwmapi\DwmExtendFrameIntoClientArea", "Ptr", this.MyGui.Hwnd, "Ptr", margins)
            } catch {
            }
        } else if (val > 3) {
            ; MODE 2: Custom Pixel Radius (e.g. 60, 100, Pill Shapes)
            ; Calculate DPI scale ONLY here when GDI region clipping is actually needed
            scaledRadius := OSDCustom.DPIScale(val)

            if OSDCustom.DWMCompatible {
                try {
                    cornerPreference := Buffer(4, 0), NumPut("Int", 1, cornerPreference, 0) ; Disable DWM rounding override
                    DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", this.MyGui.Hwnd, "UInt", 33, "Ptr", cornerPreference, "UInt", 4)
                }
            }
            WinSetRegion("0-0 w" guiWidth " h" guiHeight " r" scaledRadius "-" scaledRadius, this.MyGui.Hwnd)
        } else {
            ; MODE 3: Square / Windows 10 Fallback
            WinSetRegion("", this.MyGui.Hwnd)
        }

        monLeft := 0, monTop := 0, monRight := 0, monBottom := 0
        targetMonIndex := 1
		isAbsoluteX := false
        isAbsoluteY := false

        ; Check if Position is explicitly set to "Mouse"
        if (StrLower(Position) == "mouse") {
            MouseGetPos(&mX, &mY)
            loop MonitorGetCount() {
                MonitorGet(A_Index, &mLeft, &mTop, &mRight, &mBottom)
                if (mX >= mLeft && mX < mRight && mY >= mTop && mY < mBottom) {
                    targetMonIndex := A_Index
                    break
                }
            }
            targetX := mX + OSDCustom.DPIScale(56)
            targetY := mY + OSDCustom.DPIScale(26)
        } else if (StrLower(this.Monitor) == "auto") {
            activeWin := WinExist("A")
            if (activeWin)
                try targetMonIndex := this.GetMonitorFromWindow(activeWin)
        } else if (IsInteger(this.Monitor) && this.Monitor > 0 && this.Monitor <= MonitorGetCount()) {
            targetMonIndex := this.Monitor
        }

        try {
            MonitorGet(targetMonIndex, &monLeft, &monTop, &monRight, &monBottom)
        } catch {
            MonitorGet(1, &monLeft, &monTop, &monRight, &monBottom)
        }

        monWidth := monRight - monLeft
        monHeight := monBottom - monTop

        if (StrLower(Position) != "mouse") {
            targetX := monLeft + (monWidth * 0.5)
            targetY := monTop + (monHeight * 0.5)

            if RegExMatch(Position, "i)x([-\d\.]+)", &matchX) {
                valX := Float(matchX[1])
                if (valX >= 0 && valX <= 1) {
                    targetX := monLeft + (monWidth * valX)
                } else {
                    targetX := valX
                    isAbsoluteX := true
                }
            }

            if RegExMatch(Position, "i)y([-\d\.]+)", &matchY) {
                valY := Float(matchY[1])
                if (valY >= 0 && valY <= 1) {
                    targetY := monTop + (monHeight * valY)
                } else {
                    targetY := valY
                    isAbsoluteY := true
                }
            }

            ; --- If absolute coordinates were given, locate the correct monitor for bounds/animations ---
            if (isAbsoluteX || isAbsoluteY) {
                loop MonitorGetCount() {
                    MonitorGet(A_Index, &mLeft, &mTop, &mRight, &mBottom)
                    if (targetX >= mLeft && targetX < mRight && targetY >= mTop && targetY < mBottom) {
                        targetMonIndex := A_Index
                        monLeft := mLeft, monTop := mTop, monRight := mRight, monBottom := mBottom
                        monWidth := monRight - monLeft
                        monHeight := monBottom - monTop
                        break
                    }
                }
            }
        }

        ; Calculate slide distance properly for DPI
        scaledSlide := OSDCustom.DPIScale(this.SlideDistance)
        this.ActualSpeed := OSDCustom.DPIScale(this.Speed)

        ; --- Only clamp if using relative percentages; allow absolute coords to escape boundaries ---
		if (isAbsoluteX) {
            this.PosX := Integer(targetX - (guiWidth / 2))
        } else {
            this.PosX := Max(monLeft, Min(targetX - Integer(guiWidth / 2), monRight - guiWidth))
        }

        if (isAbsoluteY) {
            this.FinalY := Integer(targetY - (guiHeight / 2))
        } else {
            this.FinalY := Max(monTop, Min(targetY - Integer(guiHeight / 2), monBottom - guiHeight))
        }

        this.IsBottomHalf := (this.FinalY >= (monTop + (monHeight / 2) - guiHeight / 2))
        this.StartY := this.IsBottomHalf ? (this.FinalY + scaledSlide) : (this.FinalY - scaledSlide)
        this.AlphaStep := (scaledSlide > 0) ? (this.Opacity / (scaledSlide / this.ActualSpeed)) : this.Opacity

        hwnd := this.MyGui.Hwnd
        if (this.State == "Hidden" || this.State == "SlidingOut") {
            this.CurrentY := this.StartY
            this.CurrentAlpha := 0
            try WinSetTransparent(0, hwnd)
            try DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", -1, "Int", this.PosX, "Int", this.CurrentY, "Int", 0, "Int", 0, "UInt", 0x0051)
            this.State := "SlidingIn"
            this.TargetDuration := TimeOut
            SetTimer(this.SlideInCb, 5)
        } else {
            this.CurrentY := this.FinalY
            this.CurrentAlpha := this.Opacity
            try WinSetTransparent(Integer(this.Opacity), hwnd)
            try DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", -1, "Int", this.PosX, "Int", this.CurrentY, "Int", 0, "Int", 0, "UInt", 0x0051)
            this.State := "Visible"
            if (TimeOut > 0)
                SetTimer(this.DestroyCb, -TimeOut)
        }
        Critical("Off")
    }

    ; --- Update methods ---

    UpdateProgress(newValue, TimeOut := "") {
        if (this.InternalState != "Ready")
            return

        this.ProgressValue := newValue
        if (TimeOut == "")
            TimeOut := this.TimeOut

        try {
            if (this.MyGui && this.ProgressCtrl && (this.State == "Visible" || this.State == "SlidingIn")) {
                SetTimer(this.DestroyCb, 0)
                this.ProgressCtrl.Value := newValue

                if (IsNumber(newValue)) {
                    resolvedFg := this.GetCurrentThemeColor("ProgressFg")
                    pMax := this.HasProp("ProgressMax") ? this.ProgressMax : this.ProgressMaxValue
                    
                    if (newValue > pMax)
                        resolvedFg := this.GetCurrentThemeColor("ProgressOver100")

                    if (!this.HasProp("LastProgressFg") || this.LastProgressFg != resolvedFg) {
                        this.LastProgressFg := resolvedFg
                        try this.ProgressCtrl.Opt("c" resolvedFg)
                    }
                }

                if (TimeOut > 0)
                    SetTimer(this.DestroyCb, -TimeOut)
            }
        } catch {
        }
    }

    UpdateProgressObject(progressObj, newValue, TimeOut := "") {
        if (this.InternalState != "Ready")
            return

        progressObj.Value := newValue

        if (TimeOut == "")
            TimeOut := this.TimeOut

        for idx, cell in this.Cells {
            if (cell == progressObj) {
                try {
                    if (this.MyGui && this.CellCtrls.Has(idx) && (this.State == "Visible" || this.State == "SlidingIn")) {
                        SetTimer(this.DestroyCb, 0)
                        
                        this.CellCtrls[idx].Value := newValue

                        if (IsNumber(newValue)) {
                            resolvedFg := this.GetCurrentThemeColor("ProgressFg")
                            pMax := progressObj.Max
                            
                            if (newValue > pMax)
                                resolvedFg := this.GetCurrentThemeColor("ProgressOver100")

                            if (!this.HasProp("LastProgressFg") || this.LastProgressFg != resolvedFg) {
                                this.LastProgressFg := resolvedFg
                                try this.CellCtrls[idx].Opt("c" resolvedFg)
                            }
                        }

                        if (TimeOut > 0)
                            SetTimer(this.DestroyCb, -TimeOut)
                    }
                } catch {
                }
                break
            }
        }
    }

    UpdateImageObject(imageObj, newImagePath, TimeOut := "") {
        if (this.InternalState != "Ready")
            return
            
        if (!InStr(newImagePath, "HBITMAP:")) {
            cleanPath := RegExReplace(newImagePath, ",\s*-?\d+$", "")
            if (!FileExist(cleanPath))
                throw Error("Image file or resource not found: " cleanPath)
        }
            
        imageObj.Path := newImagePath
        if (TimeOut == "")
            TimeOut := this.TimeOut

        for idx, cell in this.Cells {
            if (cell == imageObj) {
                try {
                    if (this.MyGui && this.CellCtrls.Has(idx) && (this.State == "Visible" || this.State == "SlidingIn")) {
                        SetTimer(this.DestroyCb, 0)
                        
                        res := OSDCustom.ResolveResource(newImagePath)
                        if (res.Type == "BitmapHandle") {
                            this.CellCtrls[idx].Value := res.Value
                        } else if (res.Type == "IconResource") {
                            this.CellCtrls[idx].Value := "*Icon" res.Index " " res.Path
                        } else {
                            this.CellCtrls[idx].Value := res.Value
                        }
                        
                        if (TimeOut > 0)
                            SetTimer(this.DestroyCb, -TimeOut)
                    }
                } catch {
                }
                break
            }
        }
    }

    UpdateTextObject(cellObj, newText, TimeOut := "") {
        if (this.InternalState != "Ready")
            return

        ; Update the internal object's text property automatically
        cellObj.Text := newText

        if (TimeOut == "")
            TimeOut := this.TimeOut

        for idx, cell in this.Cells {
            if (cell == cellObj) {
                try {
                    if (this.MyGui && this.CellCtrls.Has(idx) && (this.State == "Visible" || this.State == "SlidingIn")) {
                        SetTimer(this.DestroyCb, 0)
                        
                        ; Push the text directly into the Win32 control
                        this.CellCtrls[idx].Value := newText
                        
                        if (TimeOut !== "")
                            SetTimer(this.DestroyCb, -TimeOut)
                    }
                } catch {
                }
                break
            }
        }
    }

    UpdateText(col, row, newText, TimeOut := "") {
        if (this.InternalState != "Ready")
            return

        for idx, cell in this.Cells {
            if (cell.Row == row && cell.Col == col) {
                cell.Text := newText
                try {
                    if (this.MyGui && this.CellCtrls.Has(idx) && (this.State == "Visible" || this.State == "SlidingIn")) {
                        SetTimer(this.DestroyCb, 0)
                        this.CellCtrls[idx].Value := newText
                        if (TimeOut !== "")
                            SetTimer(this.DestroyCb, -TimeOut)
                    }
                } catch {
                }
                break
            }
        }
    }

    ; --- Helpers & Parsers ---

    static ParseRange(input, fallbackMax := 100) {
        minV := 0, maxV := fallbackMax
        if IsObject(input) {
            if (input.HasProp("Min") && input.HasProp("Max"))
                minV := Integer(input.Min), maxV := Integer(input.Max)
            else if (input.Has(1) && input.Has(2))
                minV := Integer(input[1]), maxV := Integer(input[2])
        } else if (input !== "") {
            if RegExMatch(String(input), "^\s*(-?\d+)\s*-\s*(-?\d+)\s*$", &m) {
                minV := Integer(m[1]), maxV := Integer(m[2])
            } else if IsNumber(input) {
                maxV := Integer(input)
            }
        }
        return { Min: Min(minV, maxV), Max: Max(minV, maxV) }
    }

    GetMonitorFromWindow(hwnd) {
        if (!hwnd)
            return 1
        try {
            hMonitor := DllCall("User32.dll\MonitorFromWindow", "Ptr", hwnd, "UInt", 2, "Ptr")
            if (!hMonitor)
                return 1
            loop MonitorGetCount() {
                if (this.GetMonitorHandle(A_Index) == hMonitor)
                    return A_Index
            }
        } catch {
            return 1
        }
        return 1
    }

    GetMonitorHandle(monitorIndex) {
        try {
            MonitorGet(monitorIndex, &mLeft, &mTop, &mRight, &mBottom)
            rc := Buffer(16, 0)
            NumPut("Int", mLeft, rc, 0), NumPut("Int", mTop, rc, 4)
            NumPut("Int", mRight, rc, 8), NumPut("Int", mBottom, rc, 12)
            return DllCall("User32.dll\MonitorFromRect", "Ptr", rc, "UInt", 1, "Ptr")
        } catch {
            return 0
        }
    }

    CalculateTextSize(text, fontName, fontSize, fontWeight, maxW) {
        try {
            hdc := DllCall("GetDC", "Ptr", 0, "Ptr")
            if (!hdc)
                return { W: maxW, H: OSDCustom.DPIScale(20) }

            logPixelsY := DllCall("GetDeviceCaps", "Ptr", hdc, "Int", 90)
            if (!logPixelsY)
                logPixelsY := 96

            hFont := DllCall("CreateFont",
                "Int", -DllCall("MulDiv", "Int", fontSize, "Int", logPixelsY, "Int", 72),
                "Int", 0, "Int", 0, "Int", 0, "Int", fontWeight,
                "UInt", 0, "UInt", 0, "UInt", 0,
                "UInt", 0, "UInt", 0, "UInt", 0, "UInt", 0, "UInt", 0,
                "Str", fontName, "Ptr")

            if (!hFont) {
                DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdc)
                return { W: maxW, H: OSDCustom.DPIScale(20) }
            }

            obm := DllCall("SelectObject", "Ptr", hdc, "Ptr", hFont, "Ptr")
            RECT := Buffer(16, 0), NumPut("Int", maxW, RECT, 8)
            DllCall("User32.dll\DrawText", "Ptr", hdc, "Str", text, "Int", -1, "Ptr", RECT, "UInt", 0x450)
            DllCall("SelectObject", "Ptr", hdc, "Ptr", obm)
            DllCall("DeleteObject", "Ptr", hFont)
            DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdc)
            return { W: NumGet(RECT, 8, "Int") - NumGet(RECT, 0, "Int"),
                H: NumGet(RECT, 12, "Int") - NumGet(RECT, 4, "Int") }
        } catch {
            return { W: maxW, H: OSDCustom.DPIScale(20) }
        }
    }

    GetImageDims(imagePath, targetH) {
        if (InStr(imagePath, "HBITMAP:") || RegExMatch(imagePath, ",\s*-?\d+$"))
            return { W: targetH, H: targetH }

        try {
            if (!OSDCustom.pToken)
                return { W: targetH, H: targetH }

            pImage := 0
            DllCall("gdiplus\GdipLoadImageFromFile", "Str", imagePath, "Ptr*", &pImage)
            if (!pImage)
                return { W: targetH, H: targetH }

            imgW := 0, imgH := 0
            DllCall("gdiplus\GdipGetImageWidth", "Ptr", pImage, "UInt*", &imgW)
            DllCall("gdiplus\GdipGetImageHeight", "Ptr", pImage, "UInt*", &imgH)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", pImage)

            if (imgW > 0 && imgH > 0)
                return { W: Round(targetH * (imgW / imgH)), H: targetH }
        } catch {
            return { W: targetH, H: targetH }
        }
        return { W: targetH, H: targetH }
    }

    AnimateSlideIn() {
        Critical("On")
        if (this.InternalState != "Ready")
            return
        try {
            if (!this.MyGui) {
                SetTimer(this.SlideInCb, 0)
                return
            }
            hwnd := this.MyGui.Hwnd
            if (!hwnd) {
                SetTimer(this.SlideInCb, 0)
                return
            }

            reachedTarget := false
            if (this.IsBottomHalf) {
                this.CurrentY -= this.Speed
                if (this.CurrentY <= this.FinalY) {
                    this.CurrentY := this.FinalY
                    reachedTarget := true
                }
            } else {
                this.CurrentY += this.Speed
                if (this.CurrentY >= this.FinalY) {
                    this.CurrentY := this.FinalY
                    reachedTarget := true
                }
            }

            this.CurrentAlpha := Min(this.Opacity, this.CurrentAlpha + this.AlphaStep)
            WinSetTransparent(Integer(this.CurrentAlpha), hwnd)
            DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", -1, "Int", this.PosX, "Int", this.CurrentY, "Int", 0, "Int", 0, "UInt", 0x0051)

            if (reachedTarget) {
                SetTimer(this.SlideInCb, 0)
                this.State := "Visible"
                WinSetTransparent(Integer(this.Opacity), hwnd)
                if (this.TargetDuration > 0)
                    SetTimer(this.DestroyCb, -this.TargetDuration)
            }
        } catch {
            SetTimer(this.SlideInCb, 0)
        }
    }

    AnimateSlideOut() {
        Critical("On")
        if (this.InternalState != "Ready")
            return
        try {
            if (!this.MyGui) {
                SetTimer(this.SlideOutCb, 0)
                return
            }
            hwnd := this.MyGui.Hwnd
            if (!hwnd) {
                SetTimer(this.SlideOutCb, 0)
                return
            }

            reachedTarget := false
            if (this.IsBottomHalf) {
                this.CurrentY += this.Speed
                if (this.CurrentY >= this.StartY) {
                    this.CurrentY := this.StartY
                    reachedTarget := true
                }
            } else {
                this.CurrentY -= this.Speed
                if (this.CurrentY <= this.StartY) {
                    this.CurrentY := this.StartY
                    reachedTarget := true
                }
            }

            this.CurrentAlpha := Max(0, this.CurrentAlpha - this.AlphaStep)
            WinSetTransparent(Integer(this.CurrentAlpha), hwnd)
            DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", -1, "Int", this.PosX, "Int", this.CurrentY, "Int", 0, "Int", 0, "UInt", 0x0051)

            if (reachedTarget) {
                SetTimer(this.SlideOutCb, 0)
                this.MyGui.Hide()
                this.State := "Hidden"
            }
        } catch {
            SetTimer(this.SlideOutCb, 0)
        }
    }

    IsVisible {
        get => (this.State == "Visible" || this.State == "SlidingIn")
    }

    Destroy() {
        Critical("On")
        this.InternalState := "Destroying"

        SetTimer(this.DestroyCb, 0)
        SetTimer(this.SlideInCb, 0)
        SetTimer(this.SlideOutCb, 0)

        if (this.State == "Visible" || this.State == "SlidingIn") {
            this.State := "SlidingOut"
            this.InternalState := "Ready"
            SetTimer(this.SlideOutCb, 5)
        } else if (this.State == "Hidden" && this.MyGui) {
            try this.MyGui.Hide()
            this.InternalState := "Ready"
        } else {
            this.InternalState := "Ready"
        }
        Critical("Off")
    }

	InvokeCellClick(cell, *) {
		cb := cell.OnClick
		if !cb
			return
		if (cb is Func && !cb.IsVariadic) {
			switch cb.MaxParams {
				case 0: cb.Call()
				case 1: cb.Call(cell)
				default: cb.Call(cell, this)
			}
		} else {
			cb.Call(cell, this)
		}
	}

	OnSetCursor(wParam, lParam, msg, hwnd) {
		if (this.InternalState == "Ready" && this.ClickableCtrls.Has(wParam)) {
			DllCall("SetCursor", "Ptr", OSDCustom.HandCursor)
			return true
		}
	}

	OnMouseMove(wParam, lParam, msg, hwnd) {
		if (this.InternalState != "Ready" || !this.MyGui)
			return

		if (this.ClickableCtrls.Has(hwnd)) {
			if (this.HoveredHwnd != hwnd) {
				if (this.HoveredHwnd && this.ClickableCtrls.Has(this.HoveredHwnd))
					this.ApplyHoverStyle(this.ClickableCtrls[this.HoveredHwnd], false)

				this.HoveredHwnd := hwnd
				this.ApplyHoverStyle(this.ClickableCtrls[hwnd], true)

				; Request WM_MOUSELEAVE for this control so hover resets if cursor exits the OSD
				tme := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
				NumPut("UInt", tme.Size, tme, 0)
				NumPut("UInt", 0x00000002, tme, 4) ; TME_LEAVE
				NumPut("Ptr", hwnd, tme, 8)
				DllCall("TrackMouseEvent", "Ptr", tme)
			}
		} else if (hwnd == this.MyGui.Hwnd && this.HoveredHwnd) {
			if (this.ClickableCtrls.Has(this.HoveredHwnd))
				this.ApplyHoverStyle(this.ClickableCtrls[this.HoveredHwnd], false)
			this.HoveredHwnd := 0
		}
	}

	OnMouseLeave(wParam, lParam, msg, hwnd) {
		if (this.HoveredHwnd && this.HoveredHwnd == hwnd) {
			if (this.ClickableCtrls.Has(hwnd))
				this.ApplyHoverStyle(this.ClickableCtrls[hwnd], false)
			this.HoveredHwnd := 0
		}
	}

	ApplyHoverStyle(entry, isHovered) {
		cell := entry.Cell
		if (cell.Type != "Text")
			return

		ctrl := entry.Ctrl
		isLight := this.IsLightMode()
		fWeight := (IsObject(cell.Style) && cell.Style.HasProp("FontWeight")) ? cell.Style.FontWeight : this.FontWeight

		if (isHovered) {
			hoverColor := this.GetCurrentThemeColor("HoverText")
			useUnderline := this.HasProp("HoverUnderline") ? this.HoverUnderline : OSDCustom.HoverUnderline
			if (IsObject(cell.Style)) {
				if (isLight && cell.Style.HasProp("HoverColorLight"))
					hoverColor := cell.Style.HoverColorLight
				else if (!isLight && cell.Style.HasProp("HoverColorDark"))
					hoverColor := cell.Style.HoverColorDark
				else if (cell.Style.HasProp("HoverColor"))
					hoverColor := cell.Style.HoverColor

				if (cell.Style.HasProp("HoverUnderline"))
					useUnderline := cell.Style.HoverUnderline
			}
			try ctrl.SetFont("w" fWeight " c" hoverColor (useUnderline ? " Underline" : ""))
		} else {
			normalColor := this.GetCurrentThemeColor("TextDefault")
			if (IsObject(cell.Style)) {
				if (isLight && cell.Style.HasProp("ColorLight"))
					normalColor := cell.Style.ColorLight
				else if (!isLight && cell.Style.HasProp("ColorDark"))
					normalColor := cell.Style.ColorDark
				else if (cell.Style.HasProp("FontColor"))
					normalColor := cell.Style.FontColor
			}
			try ctrl.SetFont("Norm w" fWeight " c" normalColor)
		}
		try ctrl.Redraw()
	}
}


; ------------------------------------------------------------------------------
; HOW TO USE
; ------------------------------------------------------------------------------

; _HOWTOUSEOSDCUSTOM()

_HOWTOUSEOSDCUSTOM() {
	; First create an object (ie MYOSD) initiating the Class
		MYOSD := OSDCustom()

	; Now lets create a text cell with SetCellText(col, row, text, alignment := "Left", styleObj := "", colSpan := 1, rowSpan := 1)
		MYOSD.SetCellText(1, 1, "My text to show")	; text cell at column 1, row 1

	; Lets also create a text cell that can be updated 'on-the-fly' later.
	; First assign a cell to an object (ie myText1)
	; Later we will be updating it's content
		myText1 := MYOSD.SetCellText(1, 2, "This text will be updated later")	; text cell at column 1, row 2

	; Lets create a image cell with SetCellImage(col, row, imagePath, alignment := "Center", targetHeight := 54, colSpan := 1, rowSpan := 1)
		MYOSD.SetCellImage(2, 2, A_ScriptDir "\shield.png", , 64)	; at column 2, row 2, image from file imagePath and 256 px size

	; Lets create a ProgressBar with SetCellProgress(col := 1, row := this.ProgressBarRow, value := 0, alignment := "Center", range := "", colSpan := 999, rowSpan := 1)
		; range can be: "-50-100", [-50, 100], {Min:-50, Max:100}, or just 500 (meaning 0 to 500)
		MYOSD.SetCellProgress(1, 3, 100, , [-500, 500])	; Progress bar at column 1 and row 3, with value 100 and range from -500 to +500

	; Now lets show the OSD with Show(Text?, Position := "", TimeOut := "", Progress := "")
		MYOSD.Show(, Position := "x0.5 y0.9")	; show current cells at X 50% and Y 90% of the screen

	; A little sleep to later update the cell myText1
	Sleep(1000)

	; Now lets update that text cell 'on-the-fly',
	; with UpdateTextObject(cellObj, newText, TimeOut := "")
		MYOSD.UpdateTextObject(myText1, "New Text")

	; The same update technique applies to Images and ProgressBar
		; MYOSD.UpdateProgressObject(progressObj, newValue, TimeOut := "")
		; MYOSD.UpdateImageObject(imageObj, newImagePath, TimeOut := "")

	; If you need anytime to cleanup cells
		; MYOSD.ClearCells()
	; If you need instant Destroy, not waiting default timeout, you can
		; MYOSD.Destroy()
}



/* 
; ------------------------------------------------------------------------------
; EXAMPLES
; ------------------------------------------------------------------------------


; ------------------------------------------------------------------------------
; SIMPLE
; ------------------------------------------------------------------------------

Simple := OSDCustom()	; initiate OSD instance
Simple.Show("Simple OSD!")


; ------------------------------------------------------------------------------
; TOOLTIP AT MOUSE POSITION
; ------------------------------------------------------------------------------


;	TOOLTIP USING OSD CUSTOM
tt := OSDCustom()	; initiate OSD instance

; Tooltip Preset - lets customize it!
tt.Opacity			:= 255
tt.MinWidth			:= 0
tt.SlideDistance	:= 0
tt.FontSize			:= 9
tt.MarginX			:= 7
tt.MarginY			:= 3
tt.TimeOut			:= 3500
tt.RoundedCorners	:= 3
tt.RowGap			:= 0
tt.Position			:= "Mouse"
tt.Theme			:= "Light"

; Show a tooltip at mouse position
tt.Show("OSD Tooltip!")


; ------------------------------------------------------------------------------
; 3 OSDs at same time with different presets and contents
; ------------------------------------------------------------------------------

ThemeIcon := A_ScriptDir "\key.ico"
ShieldIcon := A_ScriptDir "\shield.png"

MyOSD1 := OSDCustom()
MyOSD1.Theme := "Light"

MyOSD2 := OSDCustom()
MyOSD2.Opacity := 200

MyOSD3 := OSDCustom()


#F4:: {
    MyOSD1.ClearCells()
    MyOSD2.ClearCells()
    MyOSD3.ClearCells()

    MyOSD1.SetCellImage(1, 1, ThemeIcon, "Left", 80,1,3)
    MyOSD1.SetCellText(2, 1, "`nThis is Title 1", "Left",{ FontSize: 13, FontWeight: 1000 })
    MyOSD1.SetCellText(2, 2, "This is a description`nArtist:`tBethoven`nTrack:`tMoonlight Sonata", "Left",,,)
    MyOSD1.SetCellText(2, 3, " ", "Left",{ FontSize: 1})



    MyOSD2.SetCellImage(1, 1, ThemeIcon, "Left", 80,1,4)
    MyOSD2.SetCellText(2, 1, "  ", "Left",{ FontSize: 1})
    MyOSD2.SetCellText(2, 2, "This is Title 2", "Left",{ FontSize: 13, FontWeight: 700 })
    MyOSD2.SetCellText(2, 3, "This is a description`nArtist:`tBethoven`nTrack:`tMoonlight Sonata", "Left", { FontSize: 11},,)
    MyOSD2.SetCellText(2, 4, " ", "Left",{ FontSize: 1})
 

    MyOSD3.SetCellImage(1, 1, ThemeIcon, "Left", 80,1,4)
    MyOSD3.SetCellText(2, 2, "This is Title 3", "Left", {FontSize: 16, FontWeight: 500 })
    MyOSD3.SetCellText(2, 3, "This is a description`nArtist:`tBethoven`nTrack:`tMoonlight Sonata", "Left", { FontSize: 11},,)
    MyOSD3.SetCellText(2, 4, " ", "Left", {FontSize: 1})



    MyOSD1.Show(,"x0.75 y0.35", 5000)
    MyOSD2.Show(,"x0.75 y0.5", 5000)
    MyOSD3.Show(,"x0.75 y0.65", 5000)
}


; ------------------------------------------------------------------------------
; HOTKEY: Win + F5 -> Example 1: Basic Modern Handshake Notification
; ------------------------------------------------------------------------------
#f5:: {
    secondstocount := 3000
    starttime := A_TickCount
    
    MyOSD2.ClearCells()
    MyOSD2.SetCellText(1, 1, "SYSTEM SERVICE INITIALIZED", "Center", { FontSize: 13, FontName: "Segoe UI", FontWeight: 700, ColorLight: "aa00c0", ColorDark: "ea4cff" })
    MyOSD2.SetCellText(1, 2, "Verifying local security handshake...", "Center", { FontSize: 10 })

    MyProgress1 := MyOSD2.SetCellProgress(1, 3, 0,, secondstocount)
    TimeElapsed := MyOSD2.SetCellText(1, 4, "Time elapsed: 0s",, { FontSize: 7 })
    MyProgress2 := MyOSD2.SetCellProgress(1, 6, 2500,, secondstocount)
    
    MyOSD2.Show(, , 0)
    
    While (A_TickCount < starttime + secondstocount) {
        CurrentProgress := (A_TickCount - starttime)
        
        ; Both follow the uniform structure: (object, newValue, timeOut)
        MyOSD2.UpdateProgressObject(MyProgress1, CurrentProgress, 0)
        MyOSD2.UpdateProgressObject(MyProgress2, 500, 0)
        MyOSD2.UpdateTextObject(TimeElapsed, "Time elapsed: " . (CurrentProgress // 1000) . " seconds", 0)
        
        Sleep(100)
    }
    
    MyOSD2.UpdateText(1, 2, "Verification done.")
    MyOSD2.UpdateTextObject(TimeElapsed, "Time elapsed: " . (secondstocount // 1000) . " seconds", 2000)
    MyOSD2.UpdateProgressObject(MyProgress1, secondstocount)
    MyOSD2.UpdateProgressObject(MyProgress2, secondstocount, 2000)
}


; ------------------------------------------------------------------------------
; HOTKEY: Win + F6 -> Example 2: Fixed 3-Column Asset Download (No wrapping!)
; ------------------------------------------------------------------------------
#f6:: {
    MyOSD2.ClearCells() ; brand new, not keeping previous cells

    ; Column 1: Primary Action Status Labels
    MyOSD2.SetCellText(1, 1, "DOWNLOADING ASSETS", "Left", { FontSize: 13, FontName: "Segoe UI Semibold" }, 3)

    ; Column 2: File Cache Details (Placed adjacent to column 1 to prevent text wrap)
    MyOSD2.SetCellText(1, 2, "File:", "Left", { FontSize: 10, ColorLight: "0067C0", ColorDark: "4CC2FF" })
    MyOSD2.SetCellText(2, 2, "shaders_compiled.cache", "Left", { FontSize: 10, ColorLight: "0067C0", ColorDark: "4CC2FF" })

    ; Column 3: Graphic icon spanning rows 1-2
    if FileExist(ShieldIcon) {
        MyOSD2.SetCellImage(3, 1, ShieldIcon, "Right", 56, 1, 2)
    }

    ; Row 3: Pre-defined status cells so UpdateCellText works during the loop
    MyOSD2.SetCellText(1, 3, "Speed: -- MB/s", "Left", { FontSize: 10 })
    MyOSD2.SetCellText(2, 3, "Progress: 0%", "Right", { FontSize: 10 }, 3)

    ; Progress bar at row 4, spanning all 3 columns
    MyOSD2.SetCellProgress(1, 4, 0, 3)

    MyOSD2.Show(, "x0.50 y0.80", 0)

    Loop 10 {
        CurrentProgress := A_Index * 10
        CurrentSpeed := Round(50 + Random(-5.0, 5.0), 1)

        MyOSD2.UpdateText(1, 3, "Speed: " CurrentSpeed " MB/s", 0)
        MyOSD2.UpdateText(2, 3, "Progress: " CurrentProgress "%", 0)
        MyOSD2.UpdateProgress(CurrentProgress, 0)
        Sleep(400)
    }

    MyOSD2.UpdateText(1, 3, "Assets synced successfully.", 2000)
    MyOSD2.UpdateText(2, 3, "", 2000)
    MyOSD2.UpdateProgress(100, 3000)
}


; ------------------------------------------------------------------------------
; HOTKEY: Win + F7 -> Example 3: Wide Split Layout Layout
; ------------------------------------------------------------------------------
#f7:: {
    MyOSD1.ClearCells()

    if FileExist(ShieldIcon) {
        MyOSD1.SetCellImage(1, 1, ShieldIcon, "Left", 54, 1, 3)
    }

    MyOSD1.SetCellText(2, 1, "SECURE DOWNLOAD ACTIVE", "Left", { FontSize: 11, FontName: "Segoe UI Semibold" })
    MyOSD1.SetCellText(2, 2, "File: shaders_compiled.cache", "Left", { FontSize: 10 })
    MyOSD1.SetCellText(2, 3, "Speed: 14.2 MB/s", "Left", { FontSize: 10 })

    ; Progress bar at row 4, between text and footer (spans both columns)
    MyOSD1.SetCellProgress(1, 4, 79, 2)

    MyOSD1.SetCellText(1, 5, "Press [Esc] to cancel background sync operations", "Center", { FontSize: 10 }, 2)
    MyOSD1.Show(, "x0.50 y0.30", 1500)
}


; ------------------------------------------------------------------------------
; HOTKEY: Win + F8 -> Example 4: Graphical HUD
; ------------------------------------------------------------------------------
#f8:: {
    MyOSD1.ClearCells()

    if FileExist(ThemeIcon) {
        MyOSD1.SetCellImage(1, 1, ThemeIcon, "Left", 24, 1, 1)
    }

;    MyOSD1.SetCellText(2, 1, "                                      ", "Left", { FontSize: 9 })
    MyOSD1.SetCellText(2, 1, "WINDOWS SECURITY COMPLIANCE", "Center", { FontSize: 11, FontWeight: 1000 })
    MyOSD1.SetCellText(3, 1, "Verified SEC-ID", "Right", { FontSize: 7 })
    MyOSD1.SetCellText(1, 2, "Environment state matches all DWM kernel policies.", "Left", { FontSize: 10 }, 4)
    MyOSD1.Show(, "x0.85 y1", 3000)
}


; ------------------------------------------------------------------------------
; HOTKEY: Volume Up / Down -> Example 5: Windows OSD for Audio Volume
; ------------------------------------------------------------------------------
VolumeOSD := OSDCustom()
VolumeOSD.MinWidth := 195
VolumeOSD.Speed := 2.3
VolumeOSD.MarginX := 16
VolumeOSD.MarginY := 14
VolumeOSD.TextDefaultLight  := "000000"
VolumeOSD.ProgressFgLight := "0067C0"
VolumeOSD.ProgressBgLight := "89898A"
VolumeOSD.TextDefaultDark  := "FFFFFF"
VolumeOSD.ProgressFgDark  := "4CC2FF"
VolumeOSD.ProgressBgDark  := "9F9F9F"
VolumeOSD.ProgressBarHeight := 5
VolumeOSD.Opacity := 255
VolumeOSD.Position := "x0.50 y0.91"
VolumeOSD.TimeOut := 1775

; Start the controls
VolIconObj :=       VolumeOSD.SetCellText(1, 1, " ", "Left", { FontSize: 14, FontWeight: 500 })
VolProgressObj :=   VolumeOSD.SetCellProgress(2, 1, 100,,,1)
VolTextObj :=       VolumeOSD.SetCellText(3, 1, " ", "Right", { FontSize: 10, FontWeight: 500 })

e66 := "🔊"
e33 := "🔉"
e0 := "🔈"
em := "🔇"

; 2. Bind the volume hotkeys
~Volume_Up::UpdateVolumeOSD()
~Volume_Down::UpdateVolumeOSD()
~Volume_Mute::UpdateVolumeOSD()

UpdateVolumeOSD() {
    sleep(10)
    currentVol := Round(SoundGetVolume())
    
    switch {
        case (currentVol >= 66):
            VolumeOSD.UpdateTextObject(VolIconObj, e66)
        case (currentVol >= 33):
            VolumeOSD.UpdateTextObject(VolIconObj, e33)
        case (currentVol > 0):
            VolumeOSD.UpdateTextObject(VolIconObj, e0)
        default:
            VolumeOSD.UpdateTextObject(VolIconObj, em)
    }
    
    VolumeOSD.UpdateProgressObject(VolProgressObj, currentVol)
    VolumeOSD.UpdateTextObject(VolTextObj, currentVol, 2000)

    if !(VolumeOSD.IsVisible) {
        VolumeOSD.Show()
    }
}


; ------------------------------------------------------------------------------
; HOTKEY: #F3 -> Example 6: Update image
; ------------------------------------------------------------------------------
; Initialize OSD Layout structure once at script startup
Global StatusOSD := OSDCustom()
StatusOSD.Theme := "Dark"

; Pre-build a layout grid:
; Column 1, Row 1, Spanning 1 Column and 2 Rows
Global MyImageObj := StatusOSD.SetCellImage(1, 1, ThemeIcon, "Center", 64, 1, 2)

; Column 2, Rows 1 and 2 for placeholders (empty space)
StatusOSD.SetCellText(2, 1, " ", "Left", { FontSize: 12, FontWeight: 700 })
StatusOSD.SetCellText(2, 2, " ", "Left", { FontSize: 10 })

; Column 3, Rows 1 and 2 for labels
Global TitleObj   := StatusOSD.SetCellText(3, 1, "SYSTEM STATUS", "Left", { FontSize: 12, FontWeight: 700 })
Global StateObj   := StatusOSD.SetCellText(3, 2, "SECURITY: LOCKED", "Left", { FontSize: 10 })

#F3:: {
    ; First-time open
    if (!StatusOSD.IsVisible) {
        StatusOSD.Show(,"x0.50 y0.85", 2000)
        return
    }
    
    ; Toggle states completely flicker-free on subsequent presses
    if (MyImageObj.Path == ThemeIcon) {
        StatusOSD.UpdateImageObject(MyImageObj, ShieldIcon, 2000)
        StatusOSD.UpdateTextObject(StateObj, "SECURITY: UNLOCKED", 2000)
    } else {
        StatusOSD.UpdateImageObject(MyImageObj, ThemeIcon, 2000)
        StatusOSD.UpdateTextObject(StateObj, "SECURITY: LOCKED", 2000)
    }
}


; ------------------------------------------------------------------------------
; 20260828 New example for icon images
; ------------------------------------------------------------------------------
; The minus sign doesnt really matter. The minus sign (-) is strictly an AutoHotkey directive for Icon IDs, while PNG detection happens dynamically by inspecting the compiled .exe resource table.
; How the minus sign (-) works:
; acomp.exe, 1 (Positive): Refers to the 1st icon group by sequential order.
; acomp.exe, -207 (Negative): Refers specifically to Resource ID 207 for an .ico file.
; How OSDCustom detects PNG vs. ICO:
; ResolveResource() does not look at the minus sign to decide if a file is a PNG. Instead, it queries the Windows API at runtime:
; Checks for RT_RCDATA (Type 10): It looks inside the .exe to see if a raw binary resource (like a PNG added via ;@Ahk2Exe-AddResource) exists at that ID number.
; If Found: It extracts the binary stream, converts it via GDI+, and passes an HBITMAP: handle to the GUI.
; If Not Found: It assumes the resource is a standard .ico group and passes the path and index directly to AHK's native Gui.AddPic(..., "Icon207") or Gui.AddPic(..., "Icon-207").
; Because of this runtime check, both ;@Ahk2Exe-AddResource .\resources\play.png, 209 and ;@Ahk2Exe-AddResource .\resources\app_Pause.ico, 207 will resolve automatically without changing your code syntax.

;@Ahk2Exe-AddResource .\resources\play.png, 209
;@Ahk2Exe-AddResource .\resources\pause.ico, 210


ImageA := A_IsCompiled ? A_ScriptFullPath ", 209" : A_ScriptDir ".\resources\play.png"
ImageA := A_ScriptFullPath ", -209"
ImageA := A_ScriptDir "\acomp.exe, 1"
ImageA := A_ScriptDir "\acomp.exe, -207"
ImageA := "E:\Users\Melo\Documents\GitHub\scripts\Scripts_Windows\_Test\ICON_OSDCustom\resources\app_Pause.ico"

OSD := OSDCustom()
OSD.SetCellImage(1, 1, ImageA,, 64)
OSD.Show()


; ------------------------------------------------------------------------------
; 20260828 New example for clickable texts and images
; ------------------------------------------------------------------------------

MyOSD := OSDCustom()

; Uses default accent hover color + underline
MyOSD.SetCellText(1, 1, "Open Notepad", "Left", {HoverUnderline: true}, 1, 1, (cell, osd) => (osd.Destroy(), Run("notepad.exe")))

; Custom hover color, no underline
MyOSD.SetCellText(1, 2, "Dismiss", "Left", { HoverColor: "FF5555"}, 1, 1, (cell, osd) => osd.Destroy())

; Clickable image (shows pointer hand on hover)
MyOSD.SetCellImage(2, 1, A_ScriptDir "\shield.png", "Center", 48, 1, 2, (cell, osd) => (osd.Destroy(), MyFunc()))

MyFunc() {
	MsgBox("Shield clicked!")
}

 */
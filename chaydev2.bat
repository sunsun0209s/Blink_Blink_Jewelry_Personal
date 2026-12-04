@echo off
set "QV_SELF_BAT=%~f0"
set "VBS=%TEMP%\__qv_launch_%RANDOM%_%RANDOM%.vbs"
> "%VBS%" echo CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command ""$s = [System.IO.File]::ReadAllText($env:QV_SELF_BAT, [System.Text.Encoding]::UTF8); $m = [regex]::Match($s, '(?m)^###__PS_START__###\r?\n([\s\S]+)$'); if ($m.Success) { $p = Join-Path $env:TEMP ('__qv_inst_' + [guid]::NewGuid().ToString('N').Substring(0,8) + '.ps1'); [System.IO.File]::WriteAllText($p, $m.Groups[1].Value, (New-Object System.Text.UTF8Encoding $true)); try { & $p } finally { Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue } }""", 0, False
wscript.exe //B "%VBS%"
exit /b
###__PS_START__###
$ErrorActionPreference = "Stop"

try { Get-ChildItem -Path $env:TEMP -Filter "__qv_launch_*.vbs" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue } catch {}

function Play-Tone([int]$freq, [int]$ms) {
    try { [console]::beep($freq, $ms) } catch {}
}

function Beep-Start {
    Play-Tone 950 180
}

function Beep-Success {
    Play-Tone 1200 140
    Start-Sleep -Milliseconds 110
    Play-Tone 1500 190
}

function Beep-Fail {
    for ($i = 0; $i -lt 3; $i++) {
        Play-Tone 520 180
        if ($i -lt 2) { Start-Sleep -Milliseconds 130 }
    }
}

function Run-Hidden([string]$exe, [string[]]$argList) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exe
    $psi.Arguments = (($argList | ForEach-Object {
        if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ }
    }) -join ' ')
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Hidden
    $p = [System.Diagnostics.Process]::Start($psi)
    $p.WaitForExit()
    return $p.ExitCode
}

function Find-GameExe {
    $candidates = New-Object System.Collections.Generic.List[string]
    try {
        foreach ($proc in (Get-Process -Name "LoanChienBangBang*" -ErrorAction SilentlyContinue)) {
            if ($proc.Path -and (Test-Path $proc.Path)) { return $proc.Path }
        }
    } catch {}

    try {
        $sh = New-Object -ComObject WScript.Shell
        $lnkDirs = @(
            "$env:USERPROFILE\Desktop",
            "$env:PUBLIC\Desktop",
            "$env:OneDrive\Desktop",
            "$env:APPDATA\Microsoft\Windows\Start Menu\Programs",
            "$env:PROGRAMDATA\Microsoft\Windows\Start Menu\Programs"
        ) | Where-Object { $_ -and (Test-Path $_) }
        foreach ($d in $lnkDirs) {
            Get-ChildItem -Path $d -Filter "*.lnk" -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
                try {
                    $sc = $sh.CreateShortcut($_.FullName)
                    if ($sc.TargetPath -and ($sc.TargetPath -like "*LoanChienBangBangLC.exe") -and (Test-Path $sc.TargetPath)) {
                        $candidates.Add($sc.TargetPath)
                    }
                } catch {}
            }
        }
    } catch {}
    if ($candidates.Count -gt 0) { return $candidates[0] }

    try {
        $regPaths = @(
            "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
            "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
            "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
        )
        foreach ($rp in $regPaths) {
            Get-ItemProperty -Path $rp -ErrorAction SilentlyContinue | ForEach-Object {
                if ($_.InstallLocation -and (Test-Path (Join-Path $_.InstallLocation "LoanChienBangBangLC.exe"))) {
                    return (Join-Path $_.InstallLocation "LoanChienBangBangLC.exe")
                }
                if ($_.DisplayIcon -and ($_.DisplayIcon -match '([^"]+?LoanChienBangBangLC\.exe)')) {
                    if (Test-Path $Matches[1]) { return $Matches[1] }
                }
            }
        }
    } catch {}

    $commonRoots = @(
        "$env:LOCALAPPDATA\LoanChienBangBangLC",
        "$env:LOCALAPPDATA\LoanChienBangBang",
        "$env:ProgramFiles\LoanChienBangBangLC",
        "${env:ProgramFiles(x86)}\LoanChienBangBangLC"
    )
    try {
        foreach ($drv in ([System.IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady })) {
            $r = $drv.RootDirectory.FullName
            $commonRoots += @(
                (Join-Path $r "LoanChienBangBangLC"),
                (Join-Path $r "Games\LoanChienBangBangLC"),
                (Join-Path $r "Game\LoanChienBangBangLC"),
                (Join-Path $r "OnlineGames\LoanChienBangBangLC")
            )
            Get-ChildItem -Path $r -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                if ($_.Name -match 'game|bang|lc|net') {
                    $p1 = Join-Path $_.FullName "LoanChienBangBangLC.exe"
                    if (Test-Path $p1) { $candidates.Add($p1) }
                    Get-ChildItem -Path $_.FullName -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                        $p2 = Join-Path $_.FullName "LoanChienBangBangLC.exe"
                        if (Test-Path $p2) { $candidates.Add($p2) }
                    }
                }
            }
        }
    } catch {}
    foreach ($cr in $commonRoots) {
        if ($cr -and (Test-Path (Join-Path $cr "LoanChienBangBangLC.exe"))) {
            return (Join-Path $cr "LoanChienBangBangLC.exe")
        }
    }
    if ($candidates.Count -gt 0) { return $candidates[0] }
    return $null
}

function Find-PckDir([string]$gameExe) {
    $roamingPck = Join-Path $env:APPDATA "bangbang-lc\pck"
    if (Test-Path (Join-Path $roamingPck "state.json")) { return $roamingPck }
    if ($gameExe) {
        $gdir = Split-Path -Parent $gameExe
        foreach ($sub in @("pck", "bangbang-lc\pck", "userdata\pck", "data\pck")) {
            $cand = Join-Path $gdir $sub
            if (Test-Path (Join-Path $cand "state.json")) { return $cand }
        }
    }
    return $roamingPck
}

function Ensure-Gdre {
    $batDir = Split-Path -Parent $env:QV_SELF_BAT
    $toolDir = Join-Path $env:LOCALAPPDATA "Temp\bb_qv_tools"
    $localCheck = @(
        (Join-Path $batDir "gdre\gdre_tools.exe"),
        (Join-Path $batDir "gdre_tools.exe"),
        (Join-Path $toolDir "gdre_tools.exe"),
        (Join-Path $toolDir "gdre\gdre_tools.exe")
    )
    foreach ($c in $localCheck) {
        if (Test-Path $c) { return $c }
    }

    if (Test-Path $toolDir) { Remove-Item -LiteralPath $toolDir -Recurse -Force -ErrorAction SilentlyContinue }
    New-Item -ItemType Directory -Path $toolDir -Force | Out-Null
    $zipPath = Join-Path $batDir "gdre.zip"
    $tempZip = Join-Path $toolDir "gdre_dl.zip"
    $dlTo = $tempZip
    if (Test-Path $zipPath) {
        $dlTo = $zipPath
    } else {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add("User-Agent", "Mozilla/5.0")
        $dlUrl = "https://github.com/GDRETools/gdsdecomp/releases/download/v2.7.4/GDRE_tools-v2.7.4-windows.zip"
        try {
            $wc.DownloadFile($dlUrl, $tempZip)
        } catch {
            $relJson = $wc.DownloadString("https://api.github.com/repos/GDRETools/gdsdecomp/releases/latest") | ConvertFrom-Json
            $asset = $relJson.assets | Where-Object { $_.name -match 'GDRE_tools-.*-windows\.zip$' } | Select-Object -First 1
            if (-not $asset) { throw "Khong tim thay GDRE_tools release." }
            $wc.DownloadFile($asset.browser_download_url, $tempZip)
        }
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($dlTo, $toolDir)
    if (Test-Path $tempZip) { Remove-Item $tempZip -Force -ErrorAction SilentlyContinue }

    $found = Get-ChildItem -Path $toolDir -Filter "gdre_tools.exe" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $found) { throw "Giai nen gdre_tools.exe that bai." }
    return $found.FullName
}

function Patch-RegexOnce([string]$text, [string]$pattern, [scriptblock]$evaluator, [string]$label) {
    $re = [regex]::new($pattern, [System.Text.RegularExpressions.RegexOptions]::Multiline)
    $m = $re.Match($text)
    if (-not $m.Success) { throw "Khong tim thay anchor: $label" }
    $rep = & $evaluator $m
    return $text.Substring(0, $m.Index) + $rep + $text.Substring($m.Index + $m.Length)
}

function Patch-CrashReport([string]$src) {
    $c = $src -replace "`r`n", "`n"
    $c = Patch-RegexOnce $c '^func live\(\)\s*->\s*bool\s*:\n' { param($m) $m.Value + "`treturn false`n" } "cr.live"
    $c = Patch-RegexOnce $c '^func _ready\(\)\s*->\s*void\s*:\n' {
        param($m)
        $m.Value + "`t_on = false`n`tset_process(false)`n`tif has_method(""_unmark""):`n`t`t_unmark()`n`treturn`n"
    } "cr._ready"
    $c = Patch-RegexOnce $c '^func amd1_send\(\)\s*->\s*bool\s*:\n' { param($m) $m.Value + "`treturn false`n" } "cr.amd1_send"
    $c = Patch-RegexOnce $c '^func send_now\(\)\s*->\s*bool\s*:\n' { param($m) $m.Value + "`treturn false`n" } "cr.send_now"
    return $c
}

function Patch-MainGd([string]$src) {
    $c = $src -replace "`r`n", "`n"
    $c = Patch-RegexOnce $c '^([ \t]*)add_child\(_battle_view\)' {
        param($m) $m.Value + "`n" + $m.Groups[1].Value + "add_child(QvDotOverlay.new())"
    } "main.add_child"

    $tail = @'


class QvDotControl extends Control:
	func _ready() -> void :
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void :
		var vp: Vector2 = get_viewport_rect().size
		if vp.x < 10.0 or vp.y < 10.0:
			return
		var col: Color = Color(0.1, 1.0, 0.25, 1.0) if BattleView.qv_stealth_on else Color(1.0, 0.55, 0.0, 1.0)
		draw_rect(Rect2(floorf(vp.x) - 3.0, 2.0, 1.5, 1.5), col, true)


class QvDotOverlay extends CanvasLayer:
	var _gui: QvDotControl = null
	var _combo_was: bool = false
	var _last_on: bool = false
	var _last_vp: Vector2 = Vector2.ZERO

	func _ready() -> void :
		layer = 127
		process_mode = Node.PROCESS_MODE_ALWAYS
		_gui = QvDotControl.new()
		add_child(_gui)
		_last_on = BattleView.qv_stealth_on

	func _process(_delta: float) -> void :
		var combo: bool = BattleView._qv_key_held(KEY_CTRL) and BattleView._qv_key_held(KEY_O) and BattleView._qv_key_held(KEY_P)
		if combo and not _combo_was:
			BattleView.qv_stealth_on = not BattleView.qv_stealth_on
		_combo_was = combo
		if _gui != null:
			var vp: Vector2 = _gui.get_viewport_rect().size
			if _last_on != BattleView.qv_stealth_on or _last_vp != vp:
				_last_on = BattleView.qv_stealth_on
				_last_vp = vp
				_gui.queue_redraw()
'@ -replace "`r`n", "`n"
    return $c + $tail
}

function Patch-BattleInput([string]$src) {
    $c = $src -replace "`r`n", "`n"
    $c = Patch-RegexOnce $c '^([ \t]*)var cast: Dictionary = SkillCast\.resolve\(battle, pack, selected, aim\)\n' {
        param($m)
        $ind = $m.Groups[1].Value
        (@(
            $m.Value.TrimEnd("`n"),
            "${ind}if cast.is_empty() and not touch and battle.tanks.has(battle.self_id):",
            "${ind}`tvar qv_tip_at: Vector2 = battle.tanks[hover_tank].pos if (hover_tank != 0 and battle.tanks.has(hover_tank)) else aim",
            "${ind}`tvar qv_reach: float = SkillCast.out_of_range_tip(SkillCast.rule_of(battle, pack, selected), qv_tip_at, battle.tanks[battle.self_id].pos)",
            "${ind}`tif qv_reach > 0.0:",
            "${ind}`t`trange_tip = qv_reach",
            "${ind}`t`trange_tip_left = RANGE_TIP_TIME"
        ) -join "`n") + "`n"
    } "bi.tick_resolve"

    $c = Patch-RegexOnce $c '^([ \t]*)var cast: Dictionary = SkillCast\.resolve_on_tank\(battle, pack, selected, tank_id\)\n' {
        param($m)
        $ind = $m.Groups[1].Value
        (@(
            $m.Value.TrimEnd("`n"),
            "${ind}if cast.is_empty() and selected != 0 and battle.tanks.has(tank_id) and battle.tanks.has(battle.self_id):",
            "${ind}`tvar qv_av_reach: float = SkillCast.out_of_range_tip(SkillCast.rule_of(battle, pack, selected), battle.tanks[tank_id].pos, battle.tanks[battle.self_id].pos)",
            "${ind}`tif qv_av_reach > 0.0:",
            "${ind}`t`trange_tip = qv_av_reach",
            "${ind}`t`trange_tip_left = RANGE_TIP_TIME"
        ) -join "`n") + "`n"
    } "bi.avatar_down"
    return $c
}

function Patch-BattleView([string]$src) {
    $c = $src -replace "`r`n", "`n"
    $decls = @'


static var qv_stealth_on: bool = false

const QV_SP_IDS: Array[int] = [331301, 412301, 415301]
const SPIDER_PROTECT_BUFFS: Array[int] = [303111, 303121, 303203, 303610, 303611, 403101, 403102, 10402011]
const BUFF_IMMORTAL: Array[int] = [
	7, 18002, 10200994, 10201003, 10201005,
	359301, 491301, 492301,
	310302, 326304, 329304, 330143, 339336, 344104, 349302, 354404, 356302, 357402,
	367303, 371306, 371401, 372304, 378301, 381302, 383301, 383303, 388302, 394203,
	396302, 439336, 472336, 481302, 483301, 483303, 498302, 499302, 630302, 638302,
	672304, 10001301,
	371111, 612111, 971111,
	612306, 971306, 612401, 971401,
	330132, 470132, 470143, 330304, 470304,
	344101, 450101, 471101, 450104, 471104, 344106, 450106, 471106,
	511201, 511202, 511203, 511204, 511205, 511206, 511207, 511208, 511209,
	336301, 410301,
	358501, 490501
]

var _qv_space_held: bool = false
var _qv_space_phys_key: int = 0
var _qv_space_tap_until: float = 0.0
var _auto_space_last_cast_time: float = -10.0
var _qv_auto_space_cd: float = 0.42
var _kirito_passive_proc: Dictionary = {}
var _kirito_respawn_grace: Dictionary = {}
var _kakashi_passive_proc: Dictionary = {}
var _kakashi_respawn_grace: Dictionary = {}
var _ghost_passive_proc: Dictionary = {}
var _passive_prev_dead: Dictionary = {}
var _passive_prev_hp: Dictionary = {}
'@ -replace "`r`n", "`n"

    $c = Patch-RegexOnce $c '^extends Control\b[^\n]*' { param($m) $m.Value + $decls } "bv.decls"

    $c = Patch-RegexOnce $c '^func _mw_new_battle\([^\)]*\)\s*->\s*void\s*:\n' {
        param($m)
        $m.Value + "`t_qv_space_held = false`n`t_qv_space_phys_key = 0`n`t_qv_space_tap_until = 0.0`n`t_auto_space_last_cast_time = -10.0`n`t_kirito_passive_proc.clear()`n`t_kirito_respawn_grace.clear()`n`t_kakashi_passive_proc.clear()`n`t_kakashi_respawn_grace.clear()`n`t_ghost_passive_proc.clear()`n`t_passive_prev_dead.clear()`n`t_passive_prev_hp.clear()`n"
    } "bv.new_battle"

    $c = Patch-RegexOnce $c '^func _notification\([^\)]*\)\s*->\s*void\s*:\n' {
        param($m)
        $m.Value + "`tif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:`n`t`t_qv_space_held = false`n`t`t_qv_space_tap_until = 0.0`n"
    } "bv.notification"

    $c = Patch-RegexOnce $c '^([ \t]*)controls\.tick\(delta, client, pack\)' {
        param($m)
        $ind = $m.Groups[1].Value
        $m.Value + "`n${ind}if qv_stealth_on and client.battle.active and not client.battle.ended:`n${ind}`t_qv_update_passive_states(client.battle)`n${ind}`tif _qv_space_held or (Time.get_ticks_msec() / 1000.0) <= _qv_space_tap_until:`n${ind}`t`t_check_quan_vu_stealth_space(false)`n${ind}else:`n${ind}`t_qv_space_held = false`n${ind}`t_qv_space_tap_until = 0.0"
    } "bv.process_tick"

    $c = Patch-RegexOnce $c '^([ \t]*)if up == 1000 or up == 1001:' {
        param($m)
        $ind = $m.Groups[1].Value
        "${ind}if up == 32:`n${ind}`t_input_job(32, false, event)`n${ind}if up == 1000 or up == 1001:"
    } "bv.release_up"

    $c = Patch-RegexOnce $c '^func _input_job\([^\)]*\)\s*->\s*void\s*:\n' {
        param($m)
        $m.Value + "`tif job == 32 and not pressed:`n`t`t_qv_space_held = false`n`t`treturn`n"
    } "bv.input_job_release"

    $c = Patch-RegexOnce $c '^([ \t]*)32:\s*controls\.queue_skill\(2, shift\)' {
        param($m)
        $ind = $m.Groups[1].Value
        @(
            "${ind}32:",
            "${ind}`tif qv_stealth_on and not shift and _is_my_tank_quan_vu():",
            "${ind}`t`tvar kev: InputEventKey = event as InputEventKey",
            "${ind}`t`t_qv_space_phys_key = kev.physical_keycode if kev != null else KEY_SPACE",
            "${ind}`t`t_qv_space_held = true",
            "${ind}`t`t_qv_space_tap_until = Time.get_ticks_msec() / 1000.0 + 0.16",
            "${ind}`t`tvar slashed: bool = _check_quan_vu_stealth_space(true)",
            "${ind}`t`tif not slashed and not client.smart_slot(2) and not _touch:",
            "${ind}`t`t`tcontrols.aim = screen_to_world(get_local_mouse_position())",
            "${ind}`t`t`tcontrols.queue_skill(2, shift)",
            "${ind}`t`treturn",
            "${ind}`tcontrols.queue_skill(2, shift)"
        ) -join "`n"
    } "bv.input_job_32"

    $helpers = @'


static func _qv_key_held(kc: int) -> bool:
	return kc != 0 and Input.is_physical_key_pressed(kc)


static func _qv_is_sp(pid: int) -> bool:
	return pid in QV_SP_IDS


func _is_my_tank_quan_vu() -> bool:
	if client == null or client.battle == null:
		return false
	if not client.battle.skills.has(2):
		return false
	if client.battle.tanks.has(client.battle.self_id):
		var my_tank_dict: Dictionary = client.battle.tanks[client.battle.self_id]
		var acct: int = int(my_tank_dict.get("account", client.battle.self_id))
		var look: Dictionary = client.battle.appearances.get(acct, {})
		var tank_id: int = int(look.get("tank", 0))
		if tank_id in [56, 10000056] or (tank_id % 10000000) == 56:
			return true
	for s_idx in client.battle.skills:
		var sp: int = int(client.battle.skills[s_idx].get("nPropsId", 0))
		if str(sp).begins_with("331") or str(sp).begins_with("412") or str(sp).begins_with("415"):
			return true
	return false


func _is_tank_kirito(battle, tank: Dictionary) -> bool:
	if tank.is_empty():
		return false
	var acct: int = int(tank.get("account", 0))
	if battle != null and battle.appearances != null and battle.appearances.has(acct):
		var look: Dictionary = battle.appearances[acct]
		var tank_id: int = int(look.get("tank", 0))
		var ext_id: int = int(look.get("external", 0))
		if tank_id == 96 or tank_id == 10000096 or (tank_id % 10000000) == 96 or ext_id in [10692, 10929]:
			return true
	for buff: Dictionary in tank.get("buffs", {}).values():
		var tpl: int = int(buff.get("m_nBuffTpltId", 0))
		if tpl in [371111, 371113, 371114, 371121, 371123, 371124, 371201, 371305, 371306, 371401,
				612111, 612113, 612114, 612121, 612123, 612124, 612201, 612305, 612306, 612401,
				971111, 971113, 971114, 971121, 971123, 971124, 971201, 971305, 971306, 971401]:
			return true
	return false


func _is_tank_kakashi(battle, tank: Dictionary) -> bool:
	if tank.is_empty():
		return false
	var acct: int = int(tank.get("account", 0))
	if battle != null and battle.appearances != null and battle.appearances.has(acct):
		var look: Dictionary = battle.appearances[acct]
		var tank_id: int = int(look.get("tank", 0))
		var ext_id: int = int(look.get("external", 0))
		if tank_id == 55 or tank_id == 10000055 or (tank_id % 10000000) == 55 or ext_id in [383, 384, 385, 10644]:
			return true
	if int(tank.get("template", 0)) in [55, 10000055] or (int(tank.get("template", 0)) % 10000000) == 55:
		return true
	for buff: Dictionary in tank.get("buffs", {}).values():
		var tpl: int = int(buff.get("m_nBuffTpltId", 0))
		if str(tpl).begins_with("330") or str(tpl).begins_with("470"):
			return true
	return false


func _is_tank_son_tinh(battle, tank: Dictionary) -> bool:
	if tank.is_empty():
		return false
	var acct: int = int(tank.get("account", 0))
	if battle != null and battle.appearances != null and battle.appearances.has(acct):
		var look: Dictionary = battle.appearances[acct]
		var tank_id: int = int(look.get("tank", 0))
		var ext_id: int = int(look.get("external", 0))
		if tank_id == 51 or tank_id == 10000051 or (tank_id % 10000000) == 51 or ext_id in [364, 365, 10636, 10633]:
			return true
	for buff: Dictionary in tank.get("buffs", {}).values():
		var tpl: int = int(buff.get("m_nBuffTpltId", 0))
		if str(tpl).begins_with("326") or str(tpl).begins_with("459") or str(tpl).begins_with("462"):
			return true
	return false


func _is_son_tinh_transformed(tank: Dictionary) -> bool:
	for buff: Dictionary in tank.get("buffs", {}).values():
		var tpl: int = int(buff.get("m_nBuffTpltId", 0))
		if tpl in [326321, 459321, 462321, 326304, 459304, 462304]:
			return true
		if pack != null:
			var row: Array = pack.buff_rule(tpl)
			if row.size() > 0 and int(row[0]) in [1245, 1269, 1270]:
				return true
	return false


func _is_tank_ghost_rider(battle, tank: Dictionary) -> bool:
	if tank.is_empty():
		return false
	var acct: int = int(tank.get("account", 0))
	if battle != null and battle.appearances != null and battle.appearances.has(acct):
		var look: Dictionary = battle.appearances[acct]
		var tank_id: int = int(look.get("tank", 0))
		var ext_id: int = int(look.get("external", 0))
		if tank_id == 38 or tank_id == 10000038 or (tank_id % 10000000) == 38 or ext_id in [38, 234, 235, 10181, 10182, 10380]:
			return true
	for buff: Dictionary in tank.get("buffs", {}).values():
		var tpl: int = int(buff.get("m_nBuffTpltId", 0))
		if str(tpl).begins_with("312") or str(tpl).begins_with("623") or str(tpl).begins_with("923"):
			return true
	return false


func _is_ghost_rider_transformed(tank: Dictionary) -> bool:
	for buff: Dictionary in tank.get("buffs", {}).values():
		var tpl: int = int(buff.get("m_nBuffTpltId", 0))
		if tpl in [312113, 623113, 923113, 312114, 623114, 923114, 312117, 623117, 923117, 312161, 623161, 923161]:
			return true
		if (tpl >= 312151 and tpl <= 312159) or (tpl >= 623151 and tpl <= 623159) or (tpl >= 923151 and tpl <= 923159):
			return true
		if pack != null:
			var row: Array = pack.buff_rule(tpl)
			if row.size() > 0 and int(row[0]) == 19381:
				return true
	return false


func _spider_self_protect_rem(battle, tank: Dictionary) -> float:
	if battle == null or tank.is_empty() or not ("clock" in battle):
		return 0.0
	var now_c: float = float(battle.clock)
	var best_rem: float = 0.0
	for buff: Dictionary in tank.get("buffs", {}).values():
		var tpl: int = int(buff.get("m_nBuffTpltId", 0))
		var is_prot: bool = tpl in SPIDER_PROTECT_BUFFS
		if not is_prot and pack != null and pack.state == "ready" and tpl >= 303000 and tpl <= 403999:
			var brow: Array = pack.buff(tpl)
			if brow.size() > 0 and str(brow[0]).contains("protect_time"):
				is_prot = true
		if not is_prot:
			continue
		var exist: float = float(buff.get("exist", 0.0))
		if exist <= 0.0 or exist > 1.2 or not buff.has("t0"):
			continue
		var rem: float = clampf((float(buff.t0) + exist) - now_c, 0.0, 1.2)
		if rem > best_rem:
			best_rem = rem
	return best_rem


func _qv_sync_passive_proc_tank(battle, tank: Dictionary, b_clock: float) -> void :
	var tid: int = int(tank.get("id", 0))
	if tid <= 0 or tid == int(battle.self_id) or _friendly(tank):
		return
	var hp: int = int(tank.get("hp", 0))
	var max_hp: int = int(tank.get("max_hp", 0))
	var is_dead: bool = tank.get("dead", false) or hp <= 0 or float(tank.get("respawn", 0.0)) > 0.0
	var prev_dead: bool = bool(_passive_prev_dead.get(tid, false))
	var prev_hp: int = int(_passive_prev_hp.get(tid, hp))
	var is_kiri: bool = _is_tank_kirito(battle, tank)
	var is_kaka: bool = _is_tank_kakashi(battle, tank)
	var is_ghost: bool = _is_tank_ghost_rider(battle, tank)
	if is_dead:
		_kirito_passive_proc.erase(tid)
		_kakashi_passive_proc.erase(tid)
		_ghost_passive_proc.erase(tid)
		if is_kiri:
			_kirito_respawn_grace[tid] = b_clock + float(tank.get("respawn", 0.0)) + 3.0
		if is_kaka:
			_kakashi_respawn_grace[tid] = b_clock + float(tank.get("respawn", 0.0)) + 3.0
	else:
		if prev_dead or (prev_hp <= 0 and hp > 0):
			_kirito_passive_proc.erase(tid)
			_kakashi_passive_proc.erase(tid)
			_ghost_passive_proc.erase(tid)
			if is_kiri:
				_kirito_respawn_grace[tid] = b_clock + 3.0
			if is_kaka:
				_kakashi_respawn_grace[tid] = b_clock + 3.0
		if is_ghost and _is_ghost_rider_transformed(tank):
			_ghost_passive_proc[tid] = true
		if is_kiri:
			var in_grace_k: bool = b_clock < 5.0 or b_clock < float(_kirito_respawn_grace.get(tid, 0.0))
			var is_full_k: bool = max_hp > 0 and hp >= max_hp
			if not in_grace_k and not is_full_k:
				for buff: Dictionary in tank.get("buffs", {}).values():
					var tpl: int = int(buff.get("m_nBuffTpltId", 0))
					if tpl in [371111, 612111, 971111, 371114, 612114, 971114, 371113, 612113, 971113]:
						if not _kirito_passive_proc.has(tid) or (b_clock - float(_kirito_passive_proc[tid]) >= 30.0):
							_kirito_passive_proc[tid] = b_clock
							break
		if is_kaka:
			var in_grace_kk: bool = b_clock < 5.0 or b_clock < float(_kakashi_respawn_grace.get(tid, 0.0))
			var is_full_kk: bool = max_hp > 0 and hp >= max_hp
			if not in_grace_kk and not is_full_kk:
				for buff: Dictionary in tank.get("buffs", {}).values():
					var tpl: int = int(buff.get("m_nBuffTpltId", 0))
					if tpl in [330132, 470132, 330131, 470131]:
						if not _kakashi_passive_proc.has(tid) or (b_clock - float(_kakashi_passive_proc[tid]) >= 30.0):
							_kakashi_passive_proc[tid] = b_clock
							break
	_passive_prev_dead[tid] = is_dead
	_passive_prev_hp[tid] = hp


func _qv_update_passive_states(battle) -> void :
	if battle == null or battle.tanks == null:
		return
	var b_clock: float = float(battle.clock) if "clock" in battle else (Time.get_ticks_msec() / 1000.0)
	for tank: Dictionary in battle.tanks.values():
		_qv_sync_passive_proc_tank(battle, tank, b_clock)


func _is_enemy_invulnerable(battle, tank: Dictionary) -> bool:
	var tank_id: int = int(tank.get("id", 0))
	var b_clock: float = float(battle.clock) if (battle != null and "clock" in battle) else (Time.get_ticks_msec() / 1000.0)
	if battle != null:
		_qv_sync_passive_proc_tank(battle, tank, b_clock)
	if tank.get("dead", false) or int(tank.get("hp", 0)) <= 0 or float(tank.get("respawn", 0.0)) > 0.0:
		return true
	if tank.has("throw"):
		return true
	if tank.get("hidden", false):
		return true
	if _spider_self_protect_rem(battle, tank) > 0.0:
		return true
	for buff: Dictionary in tank.get("buffs", {}).values():
		var tpl: int = int(buff.get("m_nBuffTpltId", 0))
		if tpl in BUFF_IMMORTAL:
			return true
		if tpl in BattleState.BUFF_STEALTH or tpl in BattleState.BUFF_DISAPPEAR or tpl in BattleState.BUFF_SNEAK:
			return true
		if pack != null and pack.state == "ready":
			var show_arr: Array = pack.buff_show(tpl)
			if show_arr.size() > 0 and int(show_arr[0]) == 7:
				return true
	if _is_tank_kirito(battle, tank):
		if _kirito_passive_proc.has(tank_id):
			var elapsed_proc: float = b_clock - float(_kirito_passive_proc[tank_id])
			if elapsed_proc >= 0.0 and elapsed_proc < 1.6:
				return true
			elif elapsed_proc >= 1.6 and elapsed_proc < 30.0:
				return false
			else:
				_kirito_passive_proc.erase(tank_id)
		return true
	elif _is_tank_kakashi(battle, tank):
		if _kakashi_passive_proc.has(tank_id):
			var elapsed_proc: float = b_clock - float(_kakashi_passive_proc[tank_id])
			if elapsed_proc >= 0.0 and elapsed_proc < 2.55:
				return true
			elif elapsed_proc >= 2.55 and elapsed_proc < 30.0:
				return false
			else:
				_kakashi_passive_proc.erase(tank_id)
		return true
	elif _is_tank_son_tinh(battle, tank):
		if _is_son_tinh_transformed(tank):
			return true
		return false
	elif _is_tank_ghost_rider(battle, tank):
		if _is_ghost_rider_transformed(tank) or _ghost_passive_proc.get(tank_id, false):
			return false
		return true
	return false


func _qv_is_caocao_bound(tank: Dictionary) -> bool:
	for buff: Dictionary in tank.get("buffs", {}).values():
		var tpl: int = int(buff.get("m_nBuffTpltId", 0))
		if (tpl >= 366801 and tpl <= 366811) or (tpl >= 604801 and tpl <= 604811) or (tpl in [366301, 366302, 366601, 604301, 604302, 604601]):
			return true
	return false


func _check_quan_vu_stealth_space(just_pressed: bool = false) -> bool:
	if not qv_stealth_on:
		return false
	if client == null or client.battle == null or not client.battle.active or client.battle.ended or not client.battle.alive():
		_qv_space_held = false
		_qv_space_tap_until = 0.0
		return false
	if not _is_my_tank_quan_vu():
		return false
	var now_sec: float = Time.get_ticks_msec() / 1000.0
	if chat_open or (_settings != null and _settings.visible) or (score_board != null and score_board.visible):
		_qv_space_held = false
		_qv_space_tap_until = 0.0
		return false
	if _qv_space_held and _qv_space_phys_key != 0 and not _qv_key_held(_qv_space_phys_key):
		_qv_space_held = false
	if not _qv_space_held and now_sec > _qv_space_tap_until:
		return false

	var sp_slot: int = -1
	if client.battle.skills.has(2) and client.battle.skills[2] is Dictionary and _qv_is_sp(int(client.battle.skills[2].get("nPropsId", 0))):
		sp_slot = 2
	else:
		for sk_sp in client.battle.skills.keys():
			var sl_sp: int = int(sk_sp)
			if sl_sp > 0 and client.battle.skills[sl_sp] is Dictionary and _qv_is_sp(int(client.battle.skills[sl_sp].get("nPropsId", 0))):
				sp_slot = sl_sp
				break
	if sp_slot <= 0:
		return false
	if client.battle.ex_locked() or SkillCast.banned(client.battle, pack, sp_slot):
		return false
	if client.battle.cooldown(sp_slot) > 0.0:
		return false
	if now_sec - _auto_space_last_cast_time < _qv_auto_space_cd:
		return false

	var my_tank_dict: Dictionary = client.battle.tanks.get(client.battle.self_id, {})
	if my_tank_dict.is_empty():
		return false
	var my_pos: Vector2 = my_tank_dict.get("pos", Vector2.ZERO)
	var rule: Variant = SkillCast.rule_of(client.battle, pack, sp_slot)
	var reach: float = SkillCast.guide_range(rule)
	if reach <= 0.0:
		reach = 288.0

	var cursor_world: Vector2 = screen_to_world(get_local_mouse_position())
	var cursor_pick_r: float = maxf(SkillCast.select_circle(rule) + 54.0, 90.0)
	var best_cursor_d: float = cursor_pick_r + 0.01
	var hovered_out_of_range: bool = false
	var best_target_id: int = 0
	var best_pos: Vector2 = Vector2.ZERO

	for enemy: Dictionary in client.battle.tanks.values():
		var enemy_id: int = int(enemy.get("id", 0))
		if enemy_id == client.battle.self_id or enemy.get("dead", false):
			continue
		if enemy.get("hidden", false):
			continue
		if _friendly(enemy):
			continue
		var enemy_pos: Vector2 = enemy.get("pos", Vector2.ZERO)
		var dist: float = my_pos.distance_to(enemy_pos)
		var c_dist: float = cursor_world.distance_to(enemy_pos)
		if c_dist <= cursor_pick_r and dist > reach:
			hovered_out_of_range = true
		if _is_enemy_invulnerable(client.battle, enemy):
			continue
		if _qv_is_caocao_bound(enemy):
			continue
		var enemy_hp: int = int(enemy.get("hp", 0))
		var enemy_max_hp: int = int(enemy.get("max_hp", 0))
		if enemy_hp <= 0 or enemy_max_hp <= 0:
			continue
		if enemy_hp * 100 > enemy_max_hp * 30:
			continue
		if dist > reach or c_dist > cursor_pick_r:
			continue
		if c_dist < best_cursor_d:
			best_cursor_d = c_dist
			best_target_id = enemy_id
			best_pos = enemy_pos

	if best_target_id != 0:
		_auto_space_last_cast_time = now_sec
		_qv_auto_space_cd = randf_range(0.38, 0.46)
		_qv_space_tap_until = 0.0
		controls.range_tip_left = 0.0
		controls.selected = 0
		controls.aim = best_pos
		var cast: Dictionary = SkillCast.resolve_on_tank(client.battle, pack, sp_slot, best_target_id)
		if cast.is_empty():
			return false
		var dest: Vector2 = cast.get("dest", best_pos)
		var target: int = int(cast.get("target", best_target_id))
		return client.use_skill(sp_slot, dest, target)

	if hovered_out_of_range or (just_pressed and client.smart_slot(sp_slot)):
		var tip_at: Vector2 = client.battle.tanks[controls.hover_tank].pos if (controls.hover_tank != 0 and client.battle.tanks.has(controls.hover_tank)) else cursor_world
		var reach_tip: float = SkillCast.out_of_range_tip(rule, tip_at, my_pos)
		if reach_tip > 0.0:
			controls.range_tip = reach_tip
			controls.range_tip_left = Controls.RANGE_TIP_TIME
		elif hovered_out_of_range:
			controls.range_tip = reach
			controls.range_tip_left = Controls.RANGE_TIP_TIME
	return false
'@ -replace "`r`n", "`n"
    return $c + $helpers
}

function Sha256-File([string]$p) {
    $fs = [System.IO.File]::OpenRead($p)
    try {
        $sha = [System.Security.Cryptography.SHA256]::Create()
        $bytes = $sha.ComputeHash($fs)
        return ([System.BitConverter]::ToString($bytes) -replace '-', '').ToLowerInvariant()
    } finally { $fs.Dispose() }
}

$KEY = "f0c982bf4f98172390cb7bc8b716cbfd50e20c02a63614e1787f033e3a595298"
$utf8NoBom = New-Object System.Text.UTF8Encoding $false
$workRoot = Join-Path $env:TEMP ("bb_qv_work_" + [guid]::NewGuid().ToString("N").Substring(0,8))
$relaunchExe = $null

Beep-Start
try {
    $gameExe = Find-GameExe
    $pckDir = Find-PckDir $gameExe
    $stateFile = Join-Path $pckDir "state.json"

    $running = @(Get-Process -Name "LoanChienBangBang*" -ErrorAction SilentlyContinue)
    if ($running.Count -gt 0) {
        if ($running[0].Path) { $relaunchExe = $running[0].Path }
        $running | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 800
    }

    if (-not (Test-Path $stateFile)) {
        if (-not $gameExe) { throw "Khong tim thay thu muc game hoac state.json." }
        $p = Start-Process -FilePath $gameExe -WindowStyle Minimized -PassThru
        $relaunchExe = $gameExe
        $deadline = (Get-Date).AddSeconds(180)
        $ready = $false
        while ((Get-Date) -lt $deadline) {
            Start-Sleep -Seconds 2
            if (Test-Path $stateFile) {
                try {
                    $stTmp = Get-Content -LiteralPath $stateFile -Raw -Encoding UTF8 | ConvertFrom-Json
                    $bTmp = if ($stTmp.boot) { $stTmp.boot } elseif ($stTmp.want) { $stTmp.want } else { $null }
                    if ($bTmp) {
                        $pckTry = Join-Path $pckDir "$bTmp.pck"
                        if (Test-Path $pckTry) {
                            $bInfo = if ($stTmp.builds -and ($stTmp.builds.PSObject.Properties.Name -contains $bTmp)) { $stTmp.builds.$bTmp } else { $null }
                            $expSize = if ($bInfo -and $bInfo.size) { [int64]$bInfo.size } else { 0 }
                            $curSize = (Get-Item -LiteralPath $pckTry).Length
                            if (($expSize -le 0 -and $curSize -gt 10000000) -or ($expSize -gt 0 -and $curSize -eq $expSize -and $bInfo.ok)) {
                                $ready = $true
                                break
                            }
                        }
                    }
                } catch {}
            }
        }
        Get-Process -Name "LoanChienBangBang*" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 800
        if (-not $ready) { throw "Game chua tai xong PCK." }
    }

    $gdre = Ensure-Gdre
    $state = Get-Content -LiteralPath $stateFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $targets = New-Object System.Collections.Generic.List[string]
    foreach ($candId in @($state.boot, $state.last_ok, $state.want)) {
        if ($candId -and (-not $targets.Contains($candId))) {
            $pckCand = Join-Path $pckDir "$candId.pck"
            if (Test-Path $pckCand) { $targets.Add($candId) }
            elseif ($state.builds) {
                foreach ($prop in $state.builds.PSObject.Properties) {
                    if ($prop.Name -like "$candId*" -and (Test-Path (Join-Path $pckDir "$($prop.Name).pck")) -and (-not $targets.Contains($prop.Name))) {
                        $targets.Add($prop.Name)
                    }
                }
            }
        }
    }
    if ($targets.Count -eq 0) { throw "Khong tim thay file PCK hoat dong." }

    New-Item -ItemType Directory -Path $workRoot -Force | Out-Null
    $patchedAny = $false

    foreach ($bid in $targets) {
        $livePck = Join-Path $pckDir "$bid.pck"
        $origPck = Join-Path $pckDir "$bid.pck.original_backup"
        if (-not (Test-Path $origPck)) {
            Copy-Item -LiteralPath $livePck -Destination $origPck -Force
        }

        $recDir = Join-Path $workRoot ("rec_" + $bid)
        $gdcDir = Join-Path $workRoot ("gdc_" + $bid)
        $outPck = Join-Path $workRoot ($bid + "_patched.pck")
        New-Item -ItemType Directory -Path $recDir, $gdcDir -Force | Out-Null

        $rcRec = Run-Hidden $gdre @(
            "--headless",
            "--key=$KEY",
            "--recover=$origPck",
            "--include=res://main.gdc",
            "--include=res://battle/battle_view.gdc",
            "--include=res://battle/battle_input.gdc",
            "--include=res://net/crash_report.gdc",
            "--output=$recDir"
        )
        if ($rcRec -ne 0) { throw "Recover that bai cho $bid (rc=$rcRec)." }

        $filesToPatch = @(
            @{ Rel = "main.gd"; Gdc = "main.gdc"; Res = "res://main.gdc"; Fn = { param($t) Patch-MainGd $t } },
            @{ Rel = "battle\battle_view.gd"; Gdc = "battle_view.gdc"; Res = "res://battle/battle_view.gdc"; Fn = { param($t) Patch-BattleView $t } },
            @{ Rel = "battle\battle_input.gd"; Gdc = "battle_input.gdc"; Res = "res://battle/battle_input.gdc"; Fn = { param($t) Patch-BattleInput $t } },
            @{ Rel = "net\crash_report.gd"; Gdc = "crash_report.gdc"; Res = "res://net/crash_report.gdc"; Fn = { param($t) Patch-CrashReport $t } }
        )

        $patchArgs = New-Object System.Collections.Generic.List[string]
        $patchArgs.Add("--headless")
        $patchArgs.Add("--key=$KEY")
        $patchArgs.Add("--pck-patch=$origPck")
        $patchArgs.Add("--output=$outPck")

        foreach ($f in $filesToPatch) {
            $gdPath = Join-Path $recDir $f.Rel
            if (-not (Test-Path $gdPath)) { throw "Thieu file $($f.Rel) trong $bid" }
            $raw = [System.IO.File]::ReadAllText($gdPath, $utf8NoBom)
            $patched = & $f.Fn $raw
            [System.IO.File]::WriteAllText($gdPath, $patched, $utf8NoBom)

            $rcComp = Run-Hidden $gdre @(
                "--headless",
                "--bytecode=4.5.0-stable",
                "--compile=$gdPath",
                "--output=$gdcDir"
            )
            $gdcOut = Join-Path $gdcDir $f.Gdc
            if ($rcComp -ne 0 -or -not (Test-Path $gdcOut)) { throw "Compile that bai: $($f.Rel)" }
            $patchArgs.Add("--patch-file=$gdcOut=$($f.Res)")
        }

        $rcPack = Run-Hidden $gdre ($patchArgs.ToArray())
        if ($rcPack -ne 0 -or -not (Test-Path $outPck)) { throw "Dong goi PCK that bai cho $bid." }

        Copy-Item -LiteralPath $outPck -Destination $livePck -Force
        $newSha = Sha256-File $livePck
        $newSize = [double](Get-Item -LiteralPath $livePck).Length

        if ($state.builds -and ($state.builds.PSObject.Properties.Name -contains $bid)) {
            $bObj = $state.builds.$bid
            $bObj.sha = $newSha
            $bObj.size = $newSize
            $bObj.at = [double][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
            $bObj.ok = $true
            $bObj.bad = $false
            $bObj.tries = 0.0
        }
        $patchedAny = $true
    }

    if (-not $patchedAny) { throw "Khong co build nao duoc cai." }

    $jsonOut = ($state | ConvertTo-Json -Compress -Depth 10)
    [System.IO.File]::WriteAllText($stateFile, $jsonOut, $utf8NoBom)

    if ($relaunchExe -and (Test-Path $relaunchExe)) {
        Start-Process -FilePath $relaunchExe
    }

    Beep-Success
} catch {
    Beep-Fail
} finally {
    if (Test-Path $workRoot) {
        try { Remove-Item -LiteralPath $workRoot -Recurse -Force -ErrorAction SilentlyContinue } catch {}
        if (Test-Path $workRoot) { try { Run-Hidden "cmd.exe" @("/c", "rmdir", "/s", "/q", $workRoot) | Out-Null } catch {} }
    }
}

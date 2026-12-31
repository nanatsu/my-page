# 25分の作業と5分の休みを、かわるがわる数える小さな窓。休みの間は猫が伸びをする。
# 止め方: 窓の × を押す、または  tools\timer.ps1 -Stop
# このファイルは BOM つき UTF-8 で保存する(PowerShell 5.1 で日本語が化けないように)。

param(
    [switch]$Stop,
    [ValidateRange(0.05, 600)]
    [double]$Work = 25,
    [ValidateRange(0.05, 600)]
    [double]$Rest = 5
)

$ErrorActionPreference = 'Stop'
$eventName = 'Local\neko-juku-work-timer'

# 止める合図だけを送って終わる
if ($Stop) {
    $signal = $null
    if ([Threading.EventWaitHandle]::TryOpenExisting($eventName, [ref]$signal)) {
        [void]$signal.Set()
        $signal.Dispose()
        '窓を閉じる合図を送りました。'
    } else {
        '窓は今ありません。'
    }
    exit
}

# 窓は一つだけ
$isNew = $false
$stopSignal = New-Object Threading.EventWaitHandle($false, [Threading.EventResetMode]::ManualReset, $eventName, [ref]$isNew)
if (-not $isNew) {
    $stopSignal.Dispose()
    '窓はもう出ています。'
    exit
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

# ---- 数える ----

$script:phase = 'work'      # work か rest
$script:running = $false
$script:remaining = [TimeSpan]::FromMinutes($Work)
$script:due = [DateTime]::UtcNow
$script:folded = $false
$script:restStart = [DateTime]::UtcNow

function Get-Remaining {
    if ($script:running) { $script:due - [DateTime]::UtcNow } else { $script:remaining }
}

function Set-Phase($name) {
    $script:phase = $name
    $minutes = if ($name -eq 'work') { $Work } else { $Rest }
    $script:remaining = [TimeSpan]::FromMinutes($minutes)
    $script:due = [DateTime]::UtcNow + $script:remaining
    $script:restStart = [DateTime]::UtcNow
}

function Switch-Running {
    if ($script:running) {
        $script:remaining = Get-Remaining
        $script:running = $false
    } else {
        $script:due = [DateTime]::UtcNow + $script:remaining
        $script:running = $true
    }
    Update-View
}

function Reset-All {
    $script:running = $false
    Set-Phase 'work'
    Update-View
}

# ---- 猫の絵 ----

# 伸びの深さ。0 はふつうに立つ、1 はいちばん伸びた形。5秒でひと回り
function Get-Stretch([double]$sec) {
    $t = $sec % 5
    if ($t -lt 0.5) { return 0.0 }
    if ($t -lt 2.0) { $x = ($t - 0.5) / 1.5; return $x * $x * (3 - 2 * $x) }
    if ($t -lt 3.5) { return 1.0 - 0.03 * [Math]::Abs([Math]::Sin(($t - 2) * 12)) }
    if ($t -lt 4.5) { $x = 4.5 - $t; return $x * $x * (3 - 2 * $x) }
    return 0.0
}

$furColor = [Drawing.Color]::FromArgb(240, 160, 75)
$backColor = [Drawing.Color]::FromArgb(214, 135, 55)
$darkColor = [Drawing.Color]::FromArgb(50, 40, 35)

function New-RoundPen($color, $width) {
    $pen = New-Object Drawing.Pen($color, $width)
    $pen.StartCap = 'Round'
    $pen.EndCap = 'Round'
    $pen.LineJoin = 'Round'
    $pen
}

$pens = @{
    Body = New-RoundPen $furColor 30
    Leg  = New-RoundPen $furColor 9
    Far  = New-RoundPen $backColor 9
    Tail = New-RoundPen $furColor 7
    Line = New-RoundPen $darkColor 1.6
}
$furBrush = New-Object Drawing.SolidBrush($furColor)
$darkBrush = New-Object Drawing.SolidBrush($darkColor)

function New-Point([double]$x, [double]$y) { New-Object Drawing.PointF($x, $y) }

# 220x110 の紙に描く。$s は伸びの深さ、$sec はしっぽの揺れ
function Draw-Cat($g, [double]$s, [double]$sec) {
    $g.SmoothingMode = 'AntiAlias'
    $hipX = 152; $hipY = 62 - 8 * $s
    $shX = 92 - 8 * $s; $shY = 62 + 15 * $s

    # しっぽ
    $sway = 6 * [Math]::Sin($sec * 2.5)
    $g.DrawBezier($pens.Tail, (New-Point 162 ($hipY - 4)), (New-Point 185 ($hipY - 2)), (New-Point 178 ($hipY - 28)), (New-Point (190 + $sway) ($hipY - 40)))

    # 向こう側の足、体、手前の足
    $pawX = 88 - 50 * $s
    $g.DrawLine($pens.Far, [single]($shX + 8), [single]$shY, [single]($pawX + 12), [single]97)
    $g.DrawLine($pens.Far, [single]($hipX - 8), [single]$hipY, [single]142, [single]97)
    $g.DrawCurve($pens.Body, [Drawing.PointF[]]@((New-Point $shX $shY), (New-Point 122 (60 + 8 * $s)), (New-Point $hipX $hipY)))
    $g.DrawLine($pens.Leg, [single]$shX, [single]$shY, [single]$pawX, [single]99)
    $g.DrawLine($pens.Leg, [single]($hipX + 6), [single]$hipY, [single]160, [single]99)

    # 頭
    $hx = 74 - 14 * $s; $hy = 42 + 24 * $s
    $g.FillPolygon($furBrush, [Drawing.PointF[]]@((New-Point ($hx - 17) ($hy - 25)), (New-Point ($hx - 2) ($hy - 14)), (New-Point ($hx - 17) ($hy - 2))))
    $g.FillPolygon($furBrush, [Drawing.PointF[]]@((New-Point ($hx + 17) ($hy - 25)), (New-Point ($hx + 2) ($hy - 14)), (New-Point ($hx + 17) ($hy - 2))))
    $g.FillEllipse($furBrush, [single]($hx - 19), [single]($hy - 17), [single]38, [single]34)

    # 目(伸びる時は閉じる)、鼻、ひげ
    foreach ($ex in ($hx - 8), ($hx + 6)) {
        if ($s -gt 0.4) {
            $g.DrawArc($pens.Line, [single]($ex - 3), [single]($hy - 5), [single]6, [single]5, [single]0, [single]180)
        } else {
            $g.FillEllipse($darkBrush, [single]($ex - 2), [single]($hy - 5), [single]4, [single]6)
        }
    }
    $g.FillEllipse($darkBrush, [single]($hx - 3), [single]($hy + 3), [single]4, [single]3)
    $g.DrawLine($pens.Line, [single]($hx - 22), [single]($hy + 3), [single]($hx - 13), [single]($hy + 4))
    $g.DrawLine($pens.Line, [single]($hx + 11), [single]($hy + 4), [single]($hx + 20), [single]($hy + 3))
}

# ---- 窓 ----

$fontName = 'Yu Gothic UI'
$paper = [Drawing.Color]::FromArgb(250, 247, 240)
$restPaper = [Drawing.Color]::FromArgb(223, 240, 230)

$form = New-Object Windows.Forms.Form
$form.Text = '作業と休み'
$form.FormBorderStyle = 'FixedToolWindow'
$form.StartPosition = 'Manual'
$form.ShowInTaskbar = $true
$form.TopMost = $true
$form.AutoScaleMode = 'None'
$form.Font = New-Object Drawing.Font($fontName, 9)

$phaseLabel = New-Object Windows.Forms.Label
$phaseLabel.TextAlign = 'MiddleCenter'
$timeLabel = New-Object Windows.Forms.Label
$timeLabel.TextAlign = 'MiddleCenter'
$canvas = New-Object Windows.Forms.PictureBox
$runButton = New-Object Windows.Forms.Button
$resetButton = New-Object Windows.Forms.Button
$resetButton.Text = '最初から'
$foldButton = New-Object Windows.Forms.Button
$topCheck = New-Object Windows.Forms.CheckBox
$topCheck.Text = 'いつも手前'
$topCheck.Checked = $true
$form.Controls.AddRange(@($phaseLabel, $timeLabel, $canvas, $runButton, $resetButton, $topCheck, $foldButton))

$bigFont = New-Object Drawing.Font($fontName, 30, [Drawing.FontStyle]::Bold)
$smallFont = New-Object Drawing.Font($fontName, 13, [Drawing.FontStyle]::Bold)

function Set-Layout {
    foreach ($c in $phaseLabel, $runButton, $resetButton, $topCheck) { $c.Visible = -not $script:folded }
    if ($script:folded) {
        $form.ClientSize = New-Object Drawing.Size(180, 36)
        $timeLabel.Font = $smallFont
        $timeLabel.SetBounds(2, 3, 66, 30)
        $canvas.SetBounds(70, 3, 60, 30)
        $foldButton.Text = '開く'
        $foldButton.SetBounds(132, 5, 44, 26)
    } else {
        $form.ClientSize = New-Object Drawing.Size(240, 262)
        $phaseLabel.SetBounds(10, 6, 220, 22)
        $timeLabel.Font = $bigFont
        $timeLabel.SetBounds(10, 28, 220, 56)
        $canvas.SetBounds(10, 86, 220, 110)
        $runButton.SetBounds(10, 200, 108, 28)
        $resetButton.SetBounds(122, 200, 108, 28)
        $topCheck.SetBounds(14, 234, 110, 22)
        $foldButton.Text = '畳む'
        $foldButton.SetBounds(166, 232, 64, 26)
    }
    # 画面からはみ出さないように戻す
    $area = [Windows.Forms.Screen]::FromControl($form).WorkingArea
    $form.Left = [Math]::Max($area.Left, [Math]::Min($form.Left, $area.Right - $form.Width))
    $form.Top = [Math]::Max($area.Top, [Math]::Min($form.Top, $area.Bottom - $form.Height))
    $canvas.Invalidate()
}

function Update-View {
    $sec = [Math]::Max(0, [Math]::Ceiling((Get-Remaining).TotalSeconds))
    $time = '{0:00}:{1:00}' -f [Math]::Floor($sec / 60), ($sec % 60)
    $name = if ($script:phase -eq 'work') { '作業' } else { '休み' }
    if ($timeLabel.Text -ne $time) { $timeLabel.Text = $time }

    $state = if ($script:running) { $name } else { "$name(止まっています)" }
    if ($phaseLabel.Text -ne $state) { $phaseLabel.Text = $state }
    $label = if ($script:running) { '一時停止' } else { 'はじめる' }
    if ($runButton.Text -ne $label) { $runButton.Text = $label }

    $color = if ($script:phase -eq 'work') { $paper } else { $restPaper }
    if ($form.BackColor -ne $color) { $form.BackColor = $color; $canvas.Invalidate() }
}

$canvas.Add_Paint({
    $g = $_.Graphics
    $g.ScaleTransform($canvas.Width / 220, $canvas.Height / 110)
    if ($script:phase -eq 'rest') {
        $sec = if ($script:running) { ([DateTime]::UtcNow - $script:restStart).TotalSeconds } else { 0 }
        Draw-Cat $g (Get-Stretch $sec) $sec
    } else {
        Draw-Cat $g 0 0
    }
})

$runButton.Add_Click({ Switch-Running })
$resetButton.Add_Click({ Reset-All; $canvas.Invalidate() })
$topCheck.Add_CheckedChanged({ $form.TopMost = $topCheck.Checked })
$foldButton.Add_Click({ $script:folded = -not $script:folded; Set-Layout })

# -WindowStyle Hidden で起こすと最初の表示も隠されるので、一度だけ出し直す
$script:shown = $false
$form.Add_Shown({
    if (-not $script:shown) {
        $script:shown = $true
        $form.Hide()
        $form.Show()
    }
})

$timer = New-Object Windows.Forms.Timer
$timer.Interval = 66
$timer.Add_Tick({
    if ($stopSignal.WaitOne(0)) { $form.Close(); return }
    if (-not $script:running) { return }
    if ([DateTime]::UtcNow -ge $script:due) {
        if ($script:phase -eq 'work') { Set-Phase 'rest' } else { Set-Phase 'work' }
    }
    Update-View
    if ($script:phase -eq 'rest') { $canvas.Invalidate() }
})

try {
    $area = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $form.Location = New-Object Drawing.Point(($area.Right - 270), ($area.Bottom - 320))
    Set-Layout
    Update-View
    $timer.Start()
    [Windows.Forms.Application]::Run($form)
} finally {
    $timer.Dispose()
    $form.Dispose()
    $stopSignal.Dispose()
}

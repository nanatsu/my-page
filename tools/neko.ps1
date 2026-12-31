# タスクトレイに住む小さな猫。1時間ごとに「水を飲もう」と知らせる。
# 猫かお知らせを押すと、そこからまた1時間を数え直す。
# 止め方: 猫を右クリックして「おやすみ」、または  tools\neko.ps1 -Stop
# このファイルは BOM つき UTF-8 で保存する(PowerShell 5.1 で日本語が化けないように)。

param(
    [switch]$Stop,
    [ValidateRange(0.05, 1440)]
    [double]$Minutes = 60
)

$ErrorActionPreference = 'Stop'
$eventName = 'Local\neko-juku-water-cat'

# 止める合図だけを送って終わる
if ($Stop) {
    $signal = $null
    if ([Threading.EventWaitHandle]::TryOpenExisting($eventName, [ref]$signal)) {
        [void]$signal.Set()
        $signal.Dispose()
        '猫におやすみを伝えました。'
    } else {
        '猫は今いません。'
    }
    exit
}

# 猫は一匹だけ
$isNew = $false
$stopSignal = New-Object Threading.EventWaitHandle($false, [Threading.EventResetMode]::ManualReset, $eventName, [ref]$isNew)
if (-not $isNew) {
    $stopSignal.Dispose()
    '猫はもういます。'
    exit
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing

function New-CatIcon {
    $bmp = New-Object Drawing.Bitmap(32, 32)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $fur = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(240, 160, 75))
    $dark = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(50, 40, 35))
    $line = New-Object Drawing.Pen([Drawing.Color]::FromArgb(50, 40, 35), 1.5)

    # 耳、顔、目、鼻、ひげ
    $g.FillPolygon($fur, [Drawing.Point[]]@('2,1', '14,8', '3,18'))
    $g.FillPolygon($fur, [Drawing.Point[]]@('30,1', '18,8', '29,18'))
    $g.FillEllipse($fur, 1, 6, 30, 25)
    $g.FillEllipse($dark, 8, 14, 5, 7)
    $g.FillEllipse($dark, 19, 14, 5, 7)
    $g.FillEllipse($dark, 14, 21, 4, 3)
    $g.DrawLine($line, 1, 21, 7, 22)
    $g.DrawLine($line, 31, 21, 25, 22)

    $g.Dispose()
    [Drawing.Icon]::FromHandle($bmp.GetHicon())
}

function Reset-Count {
    $script:due = [DateTime]::UtcNow.AddMinutes($Minutes)
}

function Update-Tip {
    $left = [Math]::Max(0, [Math]::Ceiling(($script:due - [DateTime]::UtcNow).TotalMinutes))
    $text = "猫: 次のお水まで あと${left}分"
    if ($cat.Text -ne $text) { $cat.Text = $text }
}

$cat = New-Object Windows.Forms.NotifyIcon
$timer = New-Object Windows.Forms.Timer
$menu = New-Object Windows.Forms.ContextMenuStrip

try {
    $cat.Icon = New-CatIcon

    [void]$menu.Items.Add('数え直す').Add_Click({ Reset-Count; Update-Tip })
    [void]$menu.Items.Add('おやすみ(止める)').Add_Click({ [Windows.Forms.Application]::Exit() })
    $cat.ContextMenuStrip = $menu

    $cat.Add_MouseClick({
        if ($_.Button -eq [Windows.Forms.MouseButtons]::Left) { Reset-Count; Update-Tip }
    })
    $cat.Add_BalloonTipClicked({ Reset-Count; Update-Tip })

    $timer.Interval = 1000
    $timer.Add_Tick({
        if ($stopSignal.WaitOne(0)) {
            [Windows.Forms.Application]::Exit()
            return
        }
        if ([DateTime]::UtcNow -ge $script:due) {
            # 押されなくても、また1時間後に知らせる
            Reset-Count
            $cat.ShowBalloonTip(10000, '猫より', '水を飲もう', [Windows.Forms.ToolTipIcon]::None)
        }
        Update-Tip
    })

    Reset-Count
    Update-Tip
    $cat.Visible = $true
    $timer.Start()
    [Windows.Forms.Application]::Run()
} finally {
    $timer.Dispose()
    $cat.Visible = $false
    $cat.Dispose()
    $menu.Dispose()
    $stopSignal.Dispose()
}

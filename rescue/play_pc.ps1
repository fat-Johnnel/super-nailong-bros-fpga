param([string]$PortName = 'COM7')

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationCore
[System.Windows.Forms.Application]::EnableVisualStyles()

$serial = [System.IO.Ports.SerialPort]::new($PortName, 115200, 'None', 8, 'One')
$serial.WriteTimeout = 200
$bgm = [System.Windows.Media.MediaPlayer]::new()
$clearSound = [System.Windows.Media.MediaPlayer]::new()
$enemySound = [System.Windows.Media.MediaPlayer]::new()
$deathSound = [System.Windows.Media.MediaPlayer]::new()
$script:enemyCount = $null
$script:soundState = 0
$statusClock = [System.Diagnostics.Stopwatch]::StartNew()
$script:lastStatus = 0
$form = [System.Windows.Forms.Form]::new()
$form.Text = "Super Nailong Bros - $PortName"
$form.ClientSize = [System.Drawing.Size]::new(495, 124)
$form.StartPosition = 'CenterScreen'
$form.KeyPreview = $true

$inputBox = [System.Windows.Forms.TextBox]::new()
$inputBox.Multiline = $true
$inputBox.ReadOnly = $true
$inputBox.Dock = 'Fill'
$inputBox.Font = [System.Drawing.Font]::new('Segoe UI', 12)
$inputBox.Text = "Keep this window focused while playing.`r`nLeft / Right: move    Up: jump`r`nDown: crouch or enter a pipe    Z: attack    Enter: restart"
$form.Controls.Add($inputBox)

$keyBits = @{ Left = 1; Right = 2; Down = 4; Up = 8; Return = 16; Enter = 16; Z = 32 }
$script:held = 0
$timer = [System.Windows.Forms.Timer]::new()
$timer.Interval = 25

function Set-GameSound([int]$state) {
    if ($script:soundState -eq $state) { return }
    if ($script:soundState -eq 2) { $clearSound.Stop() }
    if ($script:soundState -eq 3) { $deathSound.Stop() }
    $script:soundState = $state
    switch ($state) {
        0 { $bgm.Stop(); $enemySound.Stop() }
        1 { $bgm.Play() }
        2 { $bgm.Pause(); $clearSound.Play() }
        3 { $bgm.Pause(); $deathSound.Play() }
    }
}

$bgm.Add_MediaEnded({
    if ($script:soundState -eq 1) {
        $bgm.Position = [TimeSpan]::Zero
        $bgm.Play()
    }
})

function Send-Controls {
    try {
        $frame = [byte[]]@((0x80 -bor $script:held))
        $serial.Write($frame, 0, 1)
        while ($serial.BytesToRead -gt 0) {
            $reply = $serial.ReadByte()
            if ($reply -ge 0xE0 -and $reply -le 0xE3) {
                $script:lastStatus = $statusClock.ElapsedMilliseconds
                Set-GameSound ($reply - 0xE0)
            } elseif ($reply -ge 0xD0 -and $reply -le 0xDF) {
                $count = $reply -band 0x0f
                if ($null -ne $script:enemyCount -and $script:enemyCount -ne $count -and $script:soundState -ne 0) {
                    $enemySound.Position = [TimeSpan]::Zero
                    $enemySound.Play()
                }
                $script:enemyCount = $count
            }
        }
        if ($statusClock.ElapsedMilliseconds - $script:lastStatus -gt 500) {
            Set-GameSound 0
            $script:enemyCount = $null
        }
    } catch {
        $timer.Stop()
        Set-GameSound 0
        $inputBox.Text = "Serial connection lost on $PortName.`r`nClose this window and open it again.`r`n$($_.Exception.Message)"
    }
}

$inputBox.Add_PreviewKeyDown({
    param($sender, $eventArgs)
    if ($keyBits.ContainsKey($eventArgs.KeyCode.ToString())) { $eventArgs.IsInputKey = $true }
})
$form.Add_KeyDown({
    param($sender, $eventArgs)
    $bit = $keyBits[$eventArgs.KeyCode.ToString()]
    if ($bit) {
        $eventArgs.Handled = $true
        if (($script:held -band $bit) -eq 0) {
            $script:held = $script:held -bor $bit
            Send-Controls
        }
    }
})
$form.Add_KeyUp({
    param($sender, $eventArgs)
    $bit = $keyBits[$eventArgs.KeyCode.ToString()]
    if ($bit) {
        $eventArgs.Handled = $true
        $script:held = $script:held -band (-bnot $bit)
        Send-Controls
    }
})
$form.Add_Deactivate({ $script:held = 0; Send-Controls })
$form.Add_FormClosing({ $script:held = 0; Send-Controls; $timer.Stop() })
$form.Add_Shown({ $inputBox.Focus() | Out-Null; Send-Controls })
$timer.Add_Tick({ Send-Controls })

try {
    $bgm.Open([uri](Join-Path $PSScriptRoot 'bgm.wav'))
    $clearSound.Open([uri](Join-Path $PSScriptRoot 'clear.wav'))
    $enemySound.Open([uri](Join-Path $PSScriptRoot 'enemy-defeat.wav'))
    $deathSound.Open([uri](Join-Path $PSScriptRoot 'player-death.wav'))
    $serial.Open()
    $timer.Start()
    [System.Windows.Forms.Application]::Run($form)
} finally {
    $timer.Dispose()
    Set-GameSound 0
    $bgm.Close()
    $clearSound.Close()
    $enemySound.Close()
    $deathSound.Close()
    $serial.Dispose()
    $form.Dispose()
}

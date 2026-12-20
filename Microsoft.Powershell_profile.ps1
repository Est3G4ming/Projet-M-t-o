if ($Host.Name -eq 'ConsoleHost') {
    # Retire l'ancienne enveloppe si le profil est recharge.
    if (Get-Command Disable-RetroErrorBeep -ErrorAction SilentlyContinue) {
        Disable-RetroErrorBeep
    }

    $retroDir = Join-Path $env:USERPROFILE 'Documents\WindowsPowerShell'

    $inviteFile = Join-Path $retroDir 'invite_retro.ps1'
    if (Test-Path -LiteralPath $inviteFile) { . $inviteFile }

    $psFile = Join-Path $retroDir 'psreadline_retro.ps1'
    if (Test-Path -LiteralPath $psFile) {
        . $psFile
        Enable-RetroPSReadLine
    }

    $soundFile = Join-Path $retroDir 'retro_sound.ps1'
    if (Test-Path -LiteralPath $soundFile) {
        . $soundFile
        Enable-RetroErrorBell
    }

    $bootFile = Join-Path $retroDir 'boot_retro.ps1'
    if (Test-Path -LiteralPath $bootFile) { . $bootFile }
}
# Remplacer l'ancien bloc retro V1 par celui-ci dans $PROFILE.
# Placer les quatre scripts .ps1 dans Documents\WindowsPowerShell.
if ($Host.Name -eq 'ConsoleHost') {
    # En cas de rechargement du profil, defaire d'abord l'enveloppe
    # existante avant de redefinir l'invite. Compatible avec V1 et V3.
    if (Get-Command Disable-RetroErrorBeep -ErrorAction SilentlyContinue) {
        Disable-RetroErrorBeep
    }
    $retroDir = Join-Path $env:USERPROFILE 'Documents\WindowsPowerShell'
    $inviteFile = Join-Path $retroDir 'invite_retro.ps1'
    if (Test-Path -LiteralPath $inviteFile) { . $inviteFile }
    $psFile = Join-Path $retroDir 'psreadline_retro.ps1'
    if (Test-Path -LiteralPath $psFile) { . $psFile; Enable-RetroPSReadLine }
    $soundFile = Join-Path $retroDir 'retro_sound.ps1'
    if (Test-Path -LiteralPath $soundFile) { . $soundFile; Enable-RetroErrorBell }
    $bootFile = Join-Path $retroDir 'boot_retro.ps1'
    if (Test-Path -LiteralPath $bootFile) { . $bootFile }
    # Optionnel : retirer le # ci-dessous pour un faux boot a chaque onglet.
    # if (Get-Command Show-RetroBoot -ErrorAction SilentlyContinue) { Show-RetroBoot }
}

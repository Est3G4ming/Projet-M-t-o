# Copiez ce bloc dans le profil affiche par : $PROFILE
# Placez les scripts retro dans le meme dossier que ce profil.
# Le profil charge aussi Documents\PowerShell et Documents\WindowsPowerShell en secours.
if ($Host.Name -eq 'ConsoleHost') {
    if (Get-Command Disable-RetroErrorBell -ErrorAction SilentlyContinue) {
        Disable-RetroErrorBell
    }

    $profileDir = Split-Path -Parent $PROFILE
    $documents = [Environment]::GetFolderPath('MyDocuments')
    $retroDirs = @($profileDir, (Join-Path $documents 'PowerShell'),
        (Join-Path $documents 'WindowsPowerShell')) | Select-Object -Unique
    $retroDir = $null
    foreach ($candidate in $retroDirs) {
        if ($candidate -and (Test-Path -LiteralPath (Join-Path $candidate 'invite_retro.ps1'))) {
            $retroDir = $candidate
            break
        }
    }
    if (-not $retroDir) {
        Write-Warning "Scripts retro introuvables. Placez les fichiers .ps1 dans '$profileDir'."
    }
    else {
        . (Join-Path $retroDir 'invite_retro.ps1')
        $psFile = Join-Path $retroDir 'psreadline_retro.ps1'
        if (Test-Path -LiteralPath $psFile) { . $psFile; Enable-RetroPSReadLine }
        else { Write-Warning "Script manquant : $psFile" }
        $soundFile = Join-Path $retroDir 'retro_sound.ps1'
        if (Test-Path -LiteralPath $soundFile) { . $soundFile; Enable-RetroErrorBell }
        else { Write-Warning "Script manquant : $soundFile" }
        $bootFile = Join-Path $retroDir 'boot_retro.ps1'
        if (Test-Path -LiteralPath $bootFile) { . $bootFile }
        else { Write-Warning "Script manquant : $bootFile" }
    }

    # Optionnel : decommenter pour lancer le faux boot a chaque session.
    # if (Get-Command Show-RetroBoot -ErrorAction SilentlyContinue) { Show-RetroBoot }
}

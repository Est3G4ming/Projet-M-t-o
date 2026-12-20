# Profil d'activation de l'apparence retro (Windows PowerShell 5.1 et PowerShell 7).
# Placer ce fichier, ou son contenu, dans le fichier indique par $PROFILE.
if ($Host.Name -eq 'ConsoleHost') {
    # Annule l'enveloppe de prompt precedente lors d'un rechargement du profil.
    if (Get-Command Disable-RetroErrorBell -ErrorAction SilentlyContinue) {
        Disable-RetroErrorBell
    }

    $profileDir = Split-Path -Parent $PROFILE
    $documents = [Environment]::GetFolderPath('MyDocuments')
    $retroDirs = @($profileDir, (Join-Path $documents 'PowerShell'),
        (Join-Path $documents 'WindowsPowerShell')) | Select-Object -Unique

    # Cherche d'abord les scripts a cote du profil, puis les emplacements classiques.
    $retroDir = $null
    foreach ($candidate in $retroDirs) {
        if ($candidate -and (Test-Path -LiteralPath (Join-Path $candidate 'invite_retro.ps1'))) {
            $retroDir = $candidate
            break
        }
    }
    if (-not $retroDir) {
        Write-Warning "Scripts retro introuvables. Placez les fichiers .ps1 dans '$profileDir' (dossier du profil PowerShell)."
    }
    else {
        $inviteFile = Join-Path $retroDir 'invite_retro.ps1'
        . $inviteFile

        $psFile = Join-Path $retroDir 'psreadline_retro.ps1'
        if (Test-Path -LiteralPath $psFile) {
            . $psFile
            Enable-RetroPSReadLine
        } else { Write-Warning "Script manquant : $psFile" }

        $soundFile = Join-Path $retroDir 'retro_sound.ps1'
        if (Test-Path -LiteralPath $soundFile) {
            . $soundFile
            Enable-RetroErrorBell
        } else { Write-Warning "Script manquant : $soundFile" }

        $bootFile = Join-Path $retroDir 'boot_retro.ps1'
        if (Test-Path -LiteralPath $bootFile) {
            . $bootFile
        } else { Write-Warning "Script manquant : $bootFile" }
    }
}

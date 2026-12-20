<#
.SYNOPSIS
    Installe ou desinstalle le Terminal Retro sur cette machine.

.DESCRIPTION
    Installation :
      - copie les scripts .ps1, le shader .hlsl et la sonnerie .wav dans
        le dossier de scripts PowerShell de l'utilisateur ;
      - ajoute un bloc de chargement (entre des marqueurs, idempotent) au
        profil PowerShell, avec sauvegarde horodatee du profil ;
      - fusionne les reglages retro (palette MDA, shader CRT, sonnerie,
        police) dans settings.json de Windows Terminal, apres sauvegarde ;
      - prend en charge les settings.json "JSONC" (commentaires, virgules
        de fin) ; les commentaires perdus par la fusion sont conserves
        dans la sauvegarde.

    Desinstallation :
      - retire le bloc du profil, les fichiers installes et, sur demande,
        restaure settings.json.

    Chaque parametre accepte -WhatIf pour simuler sans rien modifier.

.PARAMETER TargetDir
    Dossier d'installation des fichiers. Defaut :
    <Mes Documents>\WindowsPowerShell.

.PARAMETER SettingsPath
    Chemin de settings.json de Windows Terminal. Defaut : detection
    automatique (version Store, Preview, ou hors Store).

.PARAMETER ProfilePath
    Chemin du profil PowerShell a modifier. Defaut : $PROFILE.

.PARAMETER Uninstall
    Desinstalle au lieu d'installer.

.PARAMETER NoProfile
    Ne touche pas au profil PowerShell.

.PARAMETER RestoreSettings
    (desinstallation) restaure settings.json depuis la sauvegarde
    creee a l'installation, au lieu de la modification prudente.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\install.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\install.ps1 -WhatIf

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$TargetDir = '',
    [string]$SettingsPath = '',
    [string]$ProfilePath = '',
    [switch]$Uninstall,
    [switch]$NoProfile,
    [switch]$RestoreSettings
)

$ErrorActionPreference = 'Stop'

if ($RestoreSettings -and -not $Uninstall) {
    throw '-RestoreSettings n est valable qu avec -Uninstall.'
}

$commonFile = Join-Path $PSScriptRoot 'retro-install-common.ps1'
if (-not (Test-Path -LiteralPath $commonFile)) {
    throw "Fichier manquant : retro-install-common.ps1 (doit se trouver dans le meme dossier que install.ps1)."
}
. $commonFile

# --- Resolutions par defaut ----------------------------------------------

function Get-DefaultTargetDir {
    $docs = [Environment]::GetFolderPath('MyDocuments')
    if ([string]::IsNullOrEmpty($docs)) { $docs = $env:USERPROFILE }
    if ([string]::IsNullOrEmpty($docs)) { $docs = $HOME }
    return (Join-Path $docs 'WindowsPowerShell')
}

function Get-DefaultSettingsPath {
    if ([string]::IsNullOrEmpty($env:LOCALAPPDATA)) { return '' }
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json')
    )
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c) { return $c }
    }
    return ''
}

if ([string]::IsNullOrEmpty($TargetDir)) { $TargetDir = Get-DefaultTargetDir }
$TargetDir = [System.IO.Path]::GetFullPath($TargetDir)

# Refuser les emplacements dangereux : racines de disque, dossiers
# systemes, profil ou Documents (nos fichiers ne doivent jamais s y
# installer en vrac, ni l uninstaller en supprimant au passage).
$targetNorm = ($TargetDir -replace '[\\/]+$', '')
if ($targetNorm -eq ([System.IO.Path]::GetPathRoot($TargetDir) -replace '[\\/]+$', '')) {
    throw "Dossier cible refuse (racine de disque) : $TargetDir"
}
$forbiddenDirs = @(
    [Environment]::GetFolderPath('Windows'),
    [Environment]::GetFolderPath('ProgramFiles'),
    [Environment]::GetFolderPath('ProgramFilesX86'),
    [Environment]::GetFolderPath('MyDocuments'),
    $HOME,
    $env:USERPROFILE
)
foreach ($f in $forbiddenDirs) {
    if ([string]::IsNullOrEmpty($f)) { continue }
    $fNorm = ($f -replace '[\\/]+$', '')
    if ($targetNorm -eq $fNorm) {
        throw "Dossier cible refuse : $TargetDir (choisissez un sous-dossier, par exemple $TargetDir\TerminalRetro)."
    }
}
if ([string]::IsNullOrEmpty($SettingsPath)) { $SettingsPath = Get-DefaultSettingsPath }
if ([string]::IsNullOrEmpty($ProfilePath)) { $ProfilePath = $PROFILE }

$stateFile = Join-Path $TargetDir 'retro-install.state.json'

# --- Bloc de profil -------------------------------------------------------

function Get-RetroProfileBlock {
    # Construit le bloc avec des fins de ligne CRLF, quel que soit
    # l'encodage des lignes du fichier install.ps1.
    param([Parameter(Mandatory = $true)][string]$Dir)
    $dirLiteral = $Dir -replace "'", "''"
    $lines = @(
        $script:RetroMarkerBegin
        '# Genere par install.ps1 du projet Terminal Retro. Ne pas editer entre les marqueurs.'
        "if (`$Host.Name -eq 'ConsoleHost') {"
        '    if (Get-Command Disable-RetroErrorBeep -ErrorAction SilentlyContinue) { Disable-RetroErrorBeep }'
        "    `$retroDir = '$dirLiteral'"
        "    `$inviteFile = Join-Path `$retroDir 'invite_retro.ps1'"
        "    if (Test-Path -LiteralPath `$inviteFile) { . `$inviteFile }"
        "    `$psFile = Join-Path `$retroDir 'psreadline_retro.ps1'"
        "    if (Test-Path -LiteralPath `$psFile) { . `$psFile; Enable-RetroPSReadLine }"
        "    `$soundFile = Join-Path `$retroDir 'retro_sound.ps1'"
        "    if (Test-Path -LiteralPath `$soundFile) { . `$soundFile; Enable-RetroErrorBell }"
        "    `$bootFile = Join-Path `$retroDir 'boot_retro.ps1'"
        "    if (Test-Path -LiteralPath `$bootFile) { . `$bootFile }"
        '}'
        $script:RetroMarkerEnd
    )
    return (($lines -join "`r`n") + "`r`n")
}

function Get-ProfilePattern {
    return ('(?s)' + [regex]::Escape($script:RetroMarkerBegin) + '.*?' + [regex]::Escape($script:RetroMarkerEnd))
}

function Set-RetroProfileBlock {
    # Ecrit ou remplace le bloc dans le profil. Renvoie le chemin de la
    # sauvegarde effectuee (chaine vide si aucune).
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Block
    )
    $pattern = Get-ProfilePattern
    $backup = ''
    if (Test-Path -LiteralPath $Path) {
        $info = Read-TextFilePreservingEncoding -Path $Path
        $hasMarkers = [regex]::IsMatch($info.Text, $pattern)
        if ($hasMarkers) {
            # Un seul bloc attendu ; remplace tous les doublons eventuels.
            $oldBlock = [regex]::Match($info.Text, $pattern).Value
            $newText = [regex]::Replace($info.Text, $pattern, [System.Text.RegularExpressions.MatchEvaluator] { param($m) $Block })
            if ($oldBlock.TrimEnd([char[]]"`r`n") -cne $Block.TrimEnd([char[]]"`r`n")) {
                # Le contenu du bloc change (mise a jour de version) :
                # on conserve une sauvegarde du profil tel qu il etait.
                # (La regex s arrete sur le marqueur de fin, sans le CRLF
                # final du bloc : on normalise avant de comparer.)
                $stampU = Get-Date -Format 'yyyyMMdd-HHmmss'
                $backup = "$Path.retro-backup-$stampU-$([guid]::NewGuid().ToString('N').Substring(0, 6))"
                Copy-Item -LiteralPath $Path -Destination $backup
            }
        }
        else {
            # Premiere installation sur ce profil : sauvegarde (suffixe
            # unique : deux backups a la meme seconde ne doivent jamais
            # s ecraser).
            $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
            $backup = "$Path.retro-backup-$stamp-$([guid]::NewGuid().ToString('N').Substring(0, 6))"
            Copy-Item -LiteralPath $Path -Destination $backup
            $base = $info.Text.TrimEnd([char[]]"`r`n")
            if ([string]::IsNullOrWhiteSpace($base)) { $newText = $Block }
            else { $newText = $base + "`r`n`r`n" + $Block }
        }
        Write-TextFileWithEncoding -Path $Path -Text $newText -Encoding $info.Encoding -WriteBom $info.WriteBom
    }
    else {
        $enc = New-Object System.Text.UTF8Encoding($false)
        Write-TextFileWithEncoding -Path $Path -Text $Block -Encoding $enc -WriteBom $false
    }
    return $backup
}

function Remove-RetroProfileBlock {
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    $info = Read-TextFilePreservingEncoding -Path $Path
    $pattern = Get-ProfilePattern
    if (-not [regex]::IsMatch($info.Text, $pattern)) { return $false }
    # Remplacement strict du bloc, sans nettoyage agressif des abords :
    # consommer les lignes vides autour risquerait de concatener le
    # contenu precedent et suivant. La fin de fichier est ramenee a une
    # seule fin de ligne, comme apres l installation.
    $newText = [regex]::Replace($info.Text, $pattern, '')
    $newText = $newText.TrimEnd([char[]]"`r`n")
    if ($newText.Length -gt 0) { $newText += "`r`n" }
    Write-TextFileWithEncoding -Path $Path -Text $newText -Encoding $info.Encoding -WriteBom $info.WriteBom
    return $true
}

# --- Reglages Windows Terminal -------------------------------------------

function Get-NewestSettingsBackup {
    param([Parameter(Mandatory = $true)][string]$Path)
    $dir = Split-Path -Parent $Path
    $leaf = Split-Path -Leaf $Path
    if ([string]::IsNullOrEmpty($dir)) { $dir = '.' }
    $found = @(Get-ChildItem -LiteralPath $dir -Filter ($leaf + '.retro-backup-*') -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTimeUtc)
    if ($found.Count -gt 0) { return $found[$found.Count - 1].FullName }
    return ''
}

function Update-RetroSettings {
    # Fusionne les reglages retro dans settings.json (avec sauvegarde de
    # premier plan). Renvoie un objet Status/Backup/Message.
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([Parameter(Mandatory = $true)][string]$Path)
    $result = New-Object PSObject -Property @{ Status = 'skipped'; Backup = ''; Message = '' }
    if (-not (Test-Path -LiteralPath $Path)) {
        $result.Message = "settings.json introuvable : $Path (reglages retro non appliques)."
        return $result
    }
    $backup = Get-NewestSettingsBackup -Path $Path
    if ([string]::IsNullOrEmpty($backup)) {
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $backup = "$Path.retro-backup-$stamp-$([guid]::NewGuid().ToString('N').Substring(0, 6))"
        if ($PSCmdlet.ShouldProcess($backup, 'Sauvegarder settings.json')) {
            Copy-Item -LiteralPath $Path -Destination $backup
        }
    }
    $result.Backup = $backup
    $info = Read-TextFilePreservingEncoding -Path $Path
    $settings = ConvertFrom-Jsonc -Text $info.Text
    $changed = Set-RetroSettings -Settings $settings -Dir $TargetDir
    if (-not $changed) {
        $result.Status = 'unchanged'
        $result.Message = 'settings.json deja a jour.'
        return $result
    }
    $json = ConvertTo-Json -InputObject $settings -Depth 100
    if ($PSCmdlet.ShouldProcess($Path, 'Appliquer les reglages retro')) {
        Write-TextFileWithEncoding -Path $Path -Text $json -Encoding $info.Encoding -WriteBom $info.WriteBom
        $result.Status = 'updated'
        $result.Message = 'settings.json mis a jour.'
    }
    else {
        $result.Status = 'whatif'
        $result.Message = 'settings.json (simulation, non modifie).'
    }
    return $result
}

function Remove-RetroSettings {
    # Desinstallation des reglages : restaure la sauvegarde de premier
    # plan si -RestoreSettings, sinon retire seulement les cles dont la
    # valeur est encore exactement celle de l'installation.
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        # Chaine vide legitime : aucune sauvegarde disponible.
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Backup,
        [bool]$FullRestore
    )
    $result = New-Object PSObject -Property @{ Status = 'skipped'; Message = '' }
    if (-not (Test-Path -LiteralPath $Path)) {
        $result.Message = 'settings.json introuvable, rien a retirer.'
        return $result
    }
    if ($FullRestore) {
        if ([string]::IsNullOrEmpty($Backup) -or -not (Test-Path -LiteralPath $Backup)) {
            $result.Message = 'Aucune sauvegarde settings.json a restaurer.'
            return $result
        }
        if ($PSCmdlet.ShouldProcess($Path, 'Restaurer settings.json depuis la sauvegarde')) {
            $bytes = [System.IO.File]::ReadAllBytes($Backup)
            [System.IO.File]::WriteAllBytes($Path, $bytes)
            $result.Status = 'restored'
            $result.Message = "settings.json restaure depuis $Backup"
        }
        return $result
    }

    $info = Read-TextFilePreservingEncoding -Path $Path
    $settings = ConvertFrom-Jsonc -Text $info.Text
    $changed = $false

    $baseline = $null
    if (-not [string]::IsNullOrEmpty($Backup) -and (Test-Path -LiteralPath $Backup)) {
        try {
            $bInfo = Read-TextFilePreservingEncoding -Path $Backup
            $baseline = ConvertFrom-Jsonc -Text $bInfo.Text
        }
        catch { $baseline = $null }
    }

    $retroDefaults = Get-RetroDefaults -Dir $TargetDir
    $profiles = Get-JsonProperty $settings 'profiles'
    $defaults = $null
    if ($null -ne $profiles) { $defaults = Get-JsonProperty $profiles 'defaults' }

    # Cles de niveau "defaults" (dont font.face, imbriquee).
    foreach ($p in $retroDefaults.PSObject.Properties) {
        if ($null -eq $defaults) { break }
        if ($p.Name -eq 'font') { continue }
        $current = Get-JsonProperty $defaults $p.Name
        if (-not (Test-JsonPropertyEqual $current $p.Value)) { continue }
        $baselineValue = $null
        $inBaseline = $false
        if ($null -ne $baseline) {
            $bPath = "profiles/defaults/$($p.Name)"
            if (Test-JsonPropertyPath $baseline $bPath) {
                $baselineValue = Get-JsonPropertyPath $baseline $bPath
                $inBaseline = $true
            }
        }
        if ($inBaseline) { Set-JsonProperty $defaults $p.Name $baselineValue }
        else { $defaults.PSObject.Properties.Remove($p.Name) }
        $changed = $true
    }
    # font.face
    if ($null -ne $defaults) {
        $font = Get-JsonProperty $defaults 'font'
        if ($null -ne $font -and (Get-JsonProperty $font 'face') -eq $script:RetroFontFace) {
            $restoreFace = $null
            $restore = $false
            if ($null -ne $baseline -and (Test-JsonPropertyPath $baseline 'profiles/defaults/font/face')) {
                $restoreFace = Get-JsonPropertyPath $baseline 'profiles/defaults/font/face'
                $restore = $true
            }
            if ($restore) { Set-JsonProperty $font 'face' $restoreFace }
            else {
                $font.PSObject.Properties.Remove('face')
                # S il ne reste aucune propriete, on supprime le bloc font
                # entier (parcours explicite : pas de dependance a .Count).
                $hasOther = $false
                foreach ($fp in $font.PSObject.Properties) {
                    if ($fp.Name -ne 'face') { $hasOther = $true }
                }
                if (-not $hasOther -and $null -ne $defaults) {
                    $defaults.PSObject.Properties.Remove('font')
                }
            }
            $changed = $true
        }
    }

    # Schema couleur.
    $schemes = Get-JsonProperty $settings 'schemes'
    if ($null -ne $schemes) {
        $ours = $null
        foreach ($s in $schemes) {
            if ((Get-JsonProperty $s 'name') -eq $script:RetroSchemeName) { $ours = $s; break }
        }
        if ($null -ne $ours) {
            # Retirer seulement si plus aucune profil ne l'utilise et si
            # la sauvegarde ne la contenait pas.
            $stillUsed = $false
            if ($null -ne $defaults -and (Get-JsonProperty $defaults 'colorScheme') -eq $script:RetroSchemeName) {
                # Le schema est encore la valeur par defaut : la boucle
                # defaults precedente l a deja restaure dans le cas
                # normal ; ce controle rend l ordre des etapes inoffensif.
                $stillUsed = $true
            }
            if ($null -ne $profiles) {
                $list = Get-JsonProperty $profiles 'list'
                if ($null -ne $list) {
                    foreach ($prof in $list) {
                        if ((Get-JsonProperty $prof 'colorScheme') -eq $script:RetroSchemeName) { $stillUsed = $true }
                    }
                }
            }
            $inBaseline = $false
            if ($null -ne $baseline) {
                $bSchemes = Get-JsonProperty $baseline 'schemes'
                if ($null -ne $bSchemes) {
                    foreach ($bs in $bSchemes) {
                        if ((Get-JsonProperty $bs 'name') -eq $script:RetroSchemeName) { $inBaseline = $true }
                    }
                }
            }
            if (-not $stillUsed -and -not $inBaseline) {
                $filtered = New-Object System.Collections.ArrayList
                foreach ($s in $schemes) {
                    if ((Get-JsonProperty $s 'name') -ne $script:RetroSchemeName) { [void]$filtered.Add($s) }
                }
                $hadSchemesBefore = ($null -ne $baseline -and (Test-JsonProperty $baseline 'schemes'))
                if ($filtered.Count -eq 0 -and -not $hadSchemesBefore) {
                    # Le baseline n'avait pas de tableau schemes : on
                    # retire la cle entiere (memes regles que actions).
                    $settings.PSObject.Properties.Remove('schemes')
                }
                else {
                    Set-JsonProperty $settings 'schemes' $filtered
                }
                $changed = $true
            }
        }
    }

    # Raccourci Maj+F10 dans actions / keybindings.
    foreach ($key in @('actions', 'keybindings')) {
        $list = Get-JsonProperty $settings $key
        if ($null -eq $list) { continue }
        $filtered = New-Object System.Collections.ArrayList
        $removed = $false
        foreach ($a in $list) {
            if (Test-RetroActionIsOurs $a) { $removed = $true }
            else { [void]$filtered.Add($a) }
        }
        if ($removed) {
            if ($filtered.Count -eq 0) {
                # Ne retirer la liste que si elle n'existait pas avant.
                $existedBefore = $false
                if ($null -ne $baseline -and (Test-JsonProperty $baseline $key)) { $existedBefore = $true }
                if (-not $existedBefore) {
                    $settings.PSObject.Properties.Remove($key)
                    $changed = $true
                }
                else {
                    Set-JsonProperty $settings $key $filtered
                    $changed = $true
                }
            }
            else {
                Set-JsonProperty $settings $key $filtered
                $changed = $true
            }
        }
    }

    if (-not $changed) {
        $result.Status = 'unchanged'
        $result.Message = 'Aucun reglage retro a retirer (valeurs deja modifiees ou absentes).'
        return $result
    }
    if ($PSCmdlet.ShouldProcess($Path, 'Retirer les reglages retro')) {
        $json = ConvertTo-Json -InputObject $settings -Depth 100
        Write-TextFileWithEncoding -Path $Path -Text $json -Encoding $info.Encoding -WriteBom $info.WriteBom
        $result.Status = 'cleaned'
        $result.Message = 'Reglages retro retires de settings.json.'
    }
    return $result
}

# --- Fichier d'etat -------------------------------------------------------

function Save-InstallState {
    param(
        [string]$SettingsBackup,
        [string]$ProfileBackup
    )
    $state = New-Object PSObject
    Set-JsonProperty $state 'version' $script:RetroVersion
    Set-JsonProperty $state 'schemaVersion' 1
    Set-JsonProperty $state 'installedAt' ((Get-Date).ToUniversalTime().ToString('o'))
    Set-JsonProperty $state 'targetDir' $TargetDir
    Set-JsonProperty $state 'profilePath' $ProfilePath
    Set-JsonProperty $state 'profileBackup' $ProfileBackup
    Set-JsonProperty $state 'settingsPath' $SettingsPath
    Set-JsonProperty $state 'settingsBackup' $SettingsBackup
    Set-JsonProperty $state 'files' (@($script:RetroInstalledFiles))
    $json = ConvertTo-Json -InputObject $state -Depth 5
    Write-Utf8NoBom -Path $stateFile -Text $json
}

function Read-InstallState {
    if (-not (Test-Path -LiteralPath $stateFile)) { return $null }
    try {
        $info = Read-TextFilePreservingEncoding -Path $stateFile
        return (ConvertFrom-Jsonc -Text $info.Text)
    }
    catch {
        Write-Warning "retro-install.state.json illisible : $($_.Exception.Message)"
        return $null
    }
}

# --- Installation ---------------------------------------------------------

function Invoke-Install {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()
    # Fichiers sources obligatoires.
    # Seuls les fichiers reels de l installation sont obligatoires
    # (profile_snippet.ps1 est un exemple documentaire, jamais copie).
    foreach ($name in $script:RetroInstalledFiles) {
        $src = Join-Path $PSScriptRoot $name
        if (-not (Test-Path -LiteralPath $src)) {
            throw "Fichier source manquant : $name (dossier $PSScriptRoot)."
        }
    }

    if ($PSCmdlet.ShouldProcess($TargetDir, 'Creer le dossier d installation')) {
        if (-not (Test-Path -LiteralPath $TargetDir)) {
            New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
        }
    }
    foreach ($name in $script:RetroInstalledFiles) {
        $src = Join-Path $PSScriptRoot $name
        $dst = Join-Path $TargetDir $name
        if ($PSCmdlet.ShouldProcess($dst, "Copier $name")) {
            # Cas ou l'installateur est lance depuis le dossier
            # d'installation (fichiers deplaces a la main) : source et
            # destination sont le meme fichier — Copy-Item dedans-meme
            # leverait une erreur, on saute la copie.
            $srcFull = [System.IO.Path]::GetFullPath($src)
            $dstFull = [System.IO.Path]::GetFullPath($dst)
            if ($srcFull -ne $dstFull) {
                Copy-Item -LiteralPath $src -Destination $dst -Force
            }
        }
    }
    Write-Host "[1/3] Fichiers copies dans $TargetDir" -ForegroundColor Green

    $profileBackup = ''
    if (-not $NoProfile) {
        $block = Get-RetroProfileBlock -Dir $TargetDir
        if ($PSCmdlet.ShouldProcess($ProfilePath, 'Ajouter le bloc retro au profil')) {
            $profileBackup = Set-RetroProfileBlock -Path $ProfilePath -Block $block
        }
        if ([string]::IsNullOrEmpty($profileBackup)) {
            Write-Host "[2/3] Profil mis a jour : $ProfilePath" -ForegroundColor Green
        }
        else {
            Write-Host "[2/3] Profil mis a jour : $ProfilePath (sauvegarde : $profileBackup)" -ForegroundColor Green
        }
    }
    else {
        Write-Host '[2/3] Profil ignore (-NoProfile).' -ForegroundColor Yellow
    }

    $settingsBackup = ''
    if (-not [string]::IsNullOrEmpty($SettingsPath)) {
        $r = Update-RetroSettings -Path $SettingsPath
        $settingsBackup = $r.Backup
        $color = 'Green'
        if ($r.Status -eq 'skipped') { $color = 'Yellow' }
        Write-Host "[3/3] $($r.Message)" -ForegroundColor $color
        if (-not [string]::IsNullOrEmpty($settingsBackup)) {
            Write-Host "      Sauvegarde : $settingsBackup" -ForegroundColor DarkGray
        }
    }
    else {
        Write-Host '[3/3] settings.json de Windows Terminal introuvable.' -ForegroundColor Yellow
        Write-Host '      Appliquez les reglages manuellement : voir LISEZMOI_V3.md.' -ForegroundColor Yellow
    }

    if ($PSCmdlet.ShouldProcess($stateFile, 'Ecrire le fichier detat')) {
        Save-InstallState -SettingsBackup $settingsBackup -ProfileBackup $profileBackup
    }

    Write-Host ''
    Write-Host 'Installation terminee.' -ForegroundColor Cyan
    Write-Host 'Etapes suivantes :' -ForegroundColor Cyan
    Write-Host '  1. Installez la police "PxPlus IBM VGA 9x16" si elle manque (voir README).'
    Write-Host '  2. Fermez TOUTES les fenetres de Windows Terminal puis relancez-le.'
    Write-Host '  3. Dans un onglet PowerShell, testez la sonnerie : Test-RetroSounds'
    Write-Host '  4. Faux demarrage BIOS a la demande : Show-RetroBoot'
}

# --- Desinstallation ------------------------------------------------------

function Invoke-Uninstall {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()
    $state = Read-InstallState

    # 1. Profil.
    if (-not $NoProfile) {
        $removed = $false
        if ($PSCmdlet.ShouldProcess($ProfilePath, 'Retirer le bloc retro du profil')) {
            $removed = Remove-RetroProfileBlock -Path $ProfilePath
        }
        if ($removed) { Write-Host "[1/3] Bloc retire du profil : $ProfilePath" -ForegroundColor Green }
        else { Write-Host "[1/3] Aucun bloc retro dans : $ProfilePath" -ForegroundColor Yellow }
    }
    else {
        Write-Host '[1/3] Profil ignore (-NoProfile).' -ForegroundColor Yellow
    }

    # 2. Fichiers.
    foreach ($name in $script:RetroInstalledFiles) {
        $dst = Join-Path $TargetDir $name
        if ((Test-Path -LiteralPath $dst) -and $PSCmdlet.ShouldProcess($dst, 'Supprimer le fichier installe')) {
            Remove-Item -LiteralPath $dst -Force
        }
    }
    if ((Test-Path -LiteralPath $stateFile) -and $PSCmdlet.ShouldProcess($stateFile, 'Supprimer le fichier detat')) {
        Remove-Item -LiteralPath $stateFile -Force
    }
    Write-Host "[2/3] Fichiers installes supprimes de $TargetDir" -ForegroundColor Green

    # 3. Reglages.
    $settingsTarget = $SettingsPath
    $backup = ''
    if ([string]::IsNullOrEmpty($settingsTarget) -and $null -ne $state) {
        $s = Get-JsonProperty $state 'settingsPath'
        if (-not [string]::IsNullOrEmpty($s)) { $settingsTarget = $s }
    }
    if ($null -ne $state) {
        $b = Get-JsonProperty $state 'settingsBackup'
        if (-not [string]::IsNullOrEmpty($b)) { $backup = $b }
    }
    if ([string]::IsNullOrEmpty($backup) -and -not [string]::IsNullOrEmpty($settingsTarget)) {
        $backup = Get-NewestSettingsBackup -Path $settingsTarget
    }
    if (-not [string]::IsNullOrEmpty($settingsTarget)) {
        $r = Remove-RetroSettings -Path $settingsTarget -Backup $backup -FullRestore:$RestoreSettings
        $color = 'Green'
        if ($r.Status -eq 'skipped' -or $r.Status -eq 'unchanged') { $color = 'Yellow' }
        Write-Host "[3/3] $($r.Message)" -ForegroundColor $color
        if ($RestoreSettings -and -not [string]::IsNullOrEmpty($backup)) {
            if ((Test-Path -LiteralPath $backup) -and $PSCmdlet.ShouldProcess($backup, 'Supprimer la sauvegarde consommee')) {
                Remove-Item -LiteralPath $backup -Force
            }
        }
    }
    else {
        Write-Host '[3/3] settings.json inconnu : rien a retirer.' -ForegroundColor Yellow
    }

    Write-Host ''
    Write-Host 'Desinstallation terminee. Ouvrez un nouvel onglet PowerShell.' -ForegroundColor Cyan
    if ($RestoreSettings) {
        Write-Host 'Les sauvegardes de profil restent en place (*.retro-backup-*).' -ForegroundColor DarkGray
    }
}

# --- Point d'entree -------------------------------------------------------

if ($Uninstall) { Invoke-Uninstall }
else { Invoke-Install }

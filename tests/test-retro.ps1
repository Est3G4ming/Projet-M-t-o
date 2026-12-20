# Tests autonomes, sans Pester : pwsh -NoProfile -File tests/test-retro.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
function Assert-True($Condition, $Message) {
    if (-not $Condition) { throw $Message }
}
# Fonctions partagees (parseur JSONC, constantes du projet).
. (Join-Path $root 'retro-install-common.ps1')

# Analyser tous les scripts du projet avec le parseur PowerShell.
Get-ChildItem -LiteralPath $root -Filter '*.ps1' -File -Recurse | ForEach-Object {
    $tokens = $null
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$tokens, [ref]$errors)
    Assert-True ($errors.Count -eq 0) "Erreur de syntaxe dans $($_.Name) : $errors"
}

. (Join-Path $root 'invite_retro.ps1')
. (Join-Path $root 'retro_sound.ps1')
$global:LASTEXITCODE = 42
Assert-True ((prompt) -match '^\[(USER|ADMIN)\] .+> $') 'Format de prompt incorrect'
Assert-True ($global:LASTEXITCODE -eq 42) 'Le prompt a modifie LASTEXITCODE'
$original = ${function:global:prompt}
Enable-RetroErrorBell
Assert-True $global:RetroPromptWrapped 'Enveloppe non activee'
$wrapper = ${function:global:prompt}
Enable-RetroErrorBell
Assert-True ([object]::ReferenceEquals($wrapper, ${function:global:prompt})) 'Double enveloppe'
# Remplacer temporairement la sortie sonore pour compter les appels.
$global:BellCount = 0
function global:Invoke-RetroBell { $global:BellCount++ }
[void](prompt) # premiere invite, sans son
Assert-True ($global:BellCount -eq 0) 'Son inattendu au premier prompt'
Write-Error 'echec intentionnel' -ErrorAction Continue 2>$null
[void](prompt)
Assert-True ($global:BellCount -eq 1) 'Aucun son apres echec'
[void](prompt)
Assert-True ($global:BellCount -eq 1) 'Son inattendu apres succes'
Test-RetroSounds
Assert-True ($global:BellCount -eq 2) 'Test-RetroSounds ne joue pas la sonnerie'
$global:LASTEXITCODE = 37
[void](prompt)
Assert-True ($global:LASTEXITCODE -eq 37) 'Enveloppe : LASTEXITCODE modifie'
Disable-RetroErrorBell
Assert-True ([object]::ReferenceEquals($original, ${function:global:prompt})) 'Invite non restauree'
Enable-RetroErrorBell
function global:prompt { 'autre invite> ' }
Disable-RetroErrorBell
Assert-True ((prompt) -eq 'autre invite> ') 'Une invite externe a ete ecrasee'

. (Join-Path $root 'boot_retro.ps1')
Assert-True ($global:RetroBootClearAfter -eq $true) 'Valeur par defaut du boot incorrecte'
$global:RetroBootClearAfter = $false
$boot = Show-RetroBoot 6>&1 | Out-String
Assert-True ($boot -match 'IBM Personal Computer' -and $boot -match 'Starting MS-DOS') 'Sequence de boot incomplete'

. (Join-Path $root 'psreadline_retro.ps1')
Enable-RetroPSReadLine
$options = Get-PSReadLineOption
Assert-True ($options.EditMode -eq 'Windows') 'Mode PSReadLine incorrect'
Assert-True ($options.BellStyle -eq 'Audible') 'Sonnerie PSReadLine incorrecte'
if ($null -ne $options.PSObject.Properties['PredictionSource']) {
    Assert-True ($options.PredictionSource -eq 'None') 'Prediction encore activee'
}

# Reproduire l'installation decrite : tester chacun des deux blocs et deux rechargements.
$oldUserProfile = $env:USERPROFILE
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ('retro-test-' + [guid]::NewGuid())
try {
    $env:USERPROFILE = $temp
    $dir = Join-Path $temp 'Documents\WindowsPowerShell'
    [void](New-Item -ItemType Directory -Path $dir -Force)
    foreach ($name in @('invite_retro.ps1', 'retro_sound.ps1', 'boot_retro.ps1', 'psreadline_retro.ps1')) {
        Copy-Item -LiteralPath (Join-Path $root $name) -Destination $dir
    }
    foreach ($name in @('Microsoft.Powershell_profile.ps1', 'profile_snippet.ps1')) {
        . (Join-Path $root $name)
        Assert-True $global:RetroPromptWrapped "$name : enveloppe absente"
        . (Join-Path $root $name)
        Assert-True $global:RetroPromptWrapped "$name : enveloppe absente apres rechargement"
        Assert-True (-not [object]::ReferenceEquals($global:RetroOriginalPrompt, $global:RetroWrapperPrompt)) "$name : enveloppe recursive"
        Assert-True ((prompt) -match '^\[(USER|ADMIN)\] .+> $') "$name : invite incorrecte"
        $global:BellCount = 0
        function global:Invoke-RetroBell { $global:BellCount++ }
        Write-Error 'echec intentionnel' -ErrorAction Continue 2>$null
        [void](prompt)
        Assert-True ($global:BellCount -eq 1) "$name : sonnerie absente ou multiple apres rechargement"
        Disable-RetroErrorBell
    }
}
finally {
    $env:USERPROFILE = $oldUserProfile
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
}
# --- settings.json du projet ---------------------------------------------
$settingsFile = Join-Path $root 'settings.json'
$settingsBytes = [System.IO.File]::ReadAllBytes($settingsFile)
$hasBom = ($settingsBytes.Length -ge 3 -and $settingsBytes[0] -eq 0xEF -and $settingsBytes[1] -eq 0xBB -and $settingsBytes[2] -eq 0xBF)
Assert-True (-not $hasBom) 'settings.json ne doit pas contenir de BOM'
$settingsRaw = Get-Content -LiteralPath $settingsFile -Raw
Assert-True (-not $settingsRaw.Contains("`t")) 'settings.json ne doit pas contenir de tabulations'
$projectSettings = ConvertFrom-Jsonc -Text $settingsRaw
$schemeMatches = @($projectSettings.schemes | Where-Object { $_.name -eq 'CRT Rouge MDA' })
Assert-True ($schemeMatches.Count -eq 1) 'Schema CRT Rouge MDA absent ou en double'
Assert-True (@($projectSettings.profiles.list | Where-Object { $_.guid -eq $projectSettings.defaultProfile }).Count -eq 1) 'defaultProfile absent de profiles.list'
$shaderPath = $projectSettings.profiles.defaults.'experimental.pixelShaderPath'
Assert-True ($shaderPath.StartsWith('%USERPROFILE%')) 'Le chemin du shader doit etre portable (%USERPROFILE%)'
Assert-True ($shaderPath.EndsWith('terminal_retro_80_90.hlsl')) 'Nom de shader inattendu'
$bellPath = $projectSettings.profiles.defaults.bellSound
Assert-True ($bellPath.EndsWith('bell_retro.wav')) 'Nom de sonnerie inattendu'
Assert-True ($projectSettings.profiles.defaults.colorScheme -eq 'CRT Rouge MDA') 'colorScheme par defaut inattendu'
Assert-True (Test-RetroActionPresent $projectSettings.actions) 'Raccourci toggleShaderEffects absent de actions'
Assert-True (Test-RetroActionPresent $projectSettings.keybindings) 'Raccourci toggleShaderEffects absent de keybindings'

# --- Shader HLSL ----------------------------------------------------------
$hlslFile = Join-Path $root 'terminal_retro_80_90.hlsl'
$hlslBytes = [System.IO.File]::ReadAllBytes($hlslFile)
$nonAscii = $false
foreach ($b in $hlslBytes) { if ($b -gt 127) { $nonAscii = $true; break } }
Assert-True (-not $nonAscii) 'Le shader doit rester en ASCII pur (compatibilite compilateur)'
$hlslRaw = Get-Content -LiteralPath $hlslFile -Raw
$hlslNoComments = [regex]::Replace($hlslRaw, '(?m)//.*$', '')
$open = ([regex]::Matches($hlslNoComments, '\{')).Count
$close = ([regex]::Matches($hlslNoComments, '\}')).Count
Assert-True ($open -eq $close) "Accolades desequilibrees dans le shader ($open/$close)"
$openP = ([regex]::Matches($hlslNoComments, '\(')).Count
$closeP = ([regex]::Matches($hlslNoComments, '\)')).Count
Assert-True ($openP -eq $closeP) "Parentheses desequilibrees dans le shader ($openP/$closeP)"
foreach ($define in @('PIXELISE', 'COURBURE', 'SCANLINE', 'APERTURE', 'LUEUR', 'GLARE', 'VIGNETTE', 'PHOSPHORE', 'FLICKER', 'ROLL', 'ROLL_SPEED', 'SCAN_DRIFT', 'WARMUP', 'PERSIST')) {
    Assert-True ([regex]::IsMatch($hlslRaw, "(?m)^#define\s+$define\s+")) "Define $define absent du shader"
}
# WARMUP doit rester a 0 : Time boucle toutes les 1000 s dans Windows
# Terminal, un flash d'allumage actif rejouerait periodiquement.
Assert-True ([regex]::IsMatch($hlslRaw, '(?m)^#define\s+WARMUP\s+0(\.0+)?\s')) 'WARMUP doit rester desactive (boucle Time de 1000 s)'

# --- Parseur JSONC (commentaires, URLs, virgules de fin) ------------------
$sampleJsonc = @'
{
    // commentaire simple
    "url": "https://exemple.org/a",  // apres une valeur
    "list": [1, 2, 3,], /* commentaire bloc */
    "obj": { "x": 1, },
    "chaine": "du // texte // dans une chaine",
    "echappe": "guillemet \" et antislash \\",
}
'@
$sample = ConvertFrom-Jsonc -Text $sampleJsonc
Assert-True ($sample.url -eq 'https://exemple.org/a') 'JSONC : URL cassee par le nettoyage'
Assert-True (@($sample.list).Count -eq 3) 'JSONC : virgule de fin dans un tableau non traitee'
Assert-True ($sample.obj.x -eq 1) 'JSONC : virgule de fin dans un objet non traitee'
Assert-True ($sample.chaine -eq 'du // texte // dans une chaine') 'JSONC : commentaires dans les chaines mal traites'
# JSON "\\\" -> un seul antislash final ; "\" -> un guillemet.
Assert-True ($sample.echappe -eq ('guillemet " et antislash ' + [char]92)) 'JSONC : echappements mal traites'

# --- Aller-retour de l'installateur --------------------------------------
$installer = Join-Path $root 'install.ps1'
$itestRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('retro-install-' + [guid]::NewGuid())
try {
    New-Item -ItemType Directory -Path $itestRoot -Force | Out-Null
    $iDir = Join-Path $itestRoot 'WindowsPowerShell'
    $iSettings = Join-Path $itestRoot 'settings.json'
    $iProfile = Join-Path $itestRoot 'profile.ps1'

    # settings.json de test realiste : commentaires + URL + virgule de fin.
    $iSettingsJson = @'
{
    // reglages de base du test
    "$schema": "https://aka.ms/terminal-profiles-schema", // lien officiel
    "defaultProfile": "{11111111-2222-3333-4444-555555555555}",
    "profiles": {
        "defaults": { "colorScheme": "Campbell" },
        "list": [
            { "guid": "{11111111-2222-3333-4444-555555555555}", "name": "PowerShell" },
        ],
    },
    "schemes": [],
}
'@
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($iSettings, $iSettingsJson, $utf8NoBom)
    $originalSettingsBytes = [System.IO.File]::ReadAllBytes($iSettings)
    $originalProfileText = "Write-Host 'profil original'`r`n"
    [System.IO.File]::WriteAllText($iProfile, $originalProfileText, $utf8NoBom)

    # 1. Installation.
    & $installer -TargetDir $iDir -SettingsPath $iSettings -ProfilePath $iProfile
    foreach ($name in $script:RetroInstalledFiles) {
        Assert-True (Test-Path -LiteralPath (Join-Path $iDir $name)) "Installation : fichier absent $name"
    }
    Assert-True (Test-Path -LiteralPath (Join-Path $iDir 'retro-install.state.json')) 'Installation : fichier detat absent'
    $pText = Get-Content -LiteralPath $iProfile -Raw
    Assert-True (([regex]::Matches($pText, [regex]::Escape($script:RetroMarkerBegin))).Count -eq 1) 'Profil : marqueur debut absent ou double'
    Assert-True (([regex]::Matches($pText, [regex]::Escape($script:RetroMarkerEnd))).Count -eq 1) 'Profil : marqueur fin absent ou double'
    Assert-True ($pText.Contains("Write-Host 'profil original'")) 'Profil : contenu original perdu'
    $profileBackups = @(Get-ChildItem -LiteralPath $itestRoot -Filter ($iProfile.Split([IO.Path]::DirectorySeparatorChar)[-1] + '.retro-backup-*') -File -ErrorAction SilentlyContinue)
    Assert-True ($profileBackups.Count -eq 1) 'Profil : sauvegarde de premier plan absente'
    $settingsObj = ConvertFrom-Jsonc -Text (Get-Content -LiteralPath $iSettings -Raw)
    $d = $settingsObj.profiles.defaults
    Assert-True ($d.colorScheme -eq 'CRT Rouge MDA') 'Settings : colorScheme non applique'
    Assert-True ($d.'experimental.pixelShaderPath'.EndsWith('terminal_retro_80_90.hlsl')) 'Settings : chemin du shader non applique'
    Assert-True ($d.bellSound.EndsWith('bell_retro.wav')) 'Settings : chemin de la sonnerie non applique'
    $fontAfterInstall = 'ABSENT'
    if (Test-JsonProperty $d 'font') { $fontAfterInstall = ($d.font | ConvertTo-Json -Compress -Depth 5) }
    Assert-True ((Test-JsonProperty $d 'font') -and ((Get-JsonProperty $d.font 'face') -eq 'PxPlus IBM VGA 9x16')) "Settings : police non appliquee (font=$fontAfterInstall)"
    Assert-True (@($settingsObj.schemes | Where-Object { $_.name -eq 'CRT Rouge MDA' }).Count -eq 1) 'Settings : schema non ajoute'
    Assert-True (@($settingsObj.schemes).Count -eq 1) 'Settings : schema en double'
    Assert-True (Test-RetroActionPresent $settingsObj.actions) 'Settings : raccourci non ajoute'
    $settingsBackups = @(Get-ChildItem -LiteralPath $itestRoot -Filter 'settings.json.retro-backup-*' -File)
    Assert-True ($settingsBackups.Count -eq 1) 'Settings : sauvegarde de premier plan absente'

    # 2. Reinstallation : idempotence.
    & $installer -TargetDir $iDir -SettingsPath $iSettings -ProfilePath $iProfile
    $pText = Get-Content -LiteralPath $iProfile -Raw
    Assert-True (([regex]::Matches($pText, [regex]::Escape($script:RetroMarkerBegin))).Count -eq 1) 'Reinstallation : marqueur duplique'
    $settingsObj = ConvertFrom-Jsonc -Text (Get-Content -LiteralPath $iSettings -Raw)
    Assert-True (@($settingsObj.schemes | Where-Object { $_.name -eq 'CRT Rouge MDA' }).Count -eq 1) 'Reinstallation : schema duplique'
    $settingsBackups = @(Get-ChildItem -LiteralPath $itestRoot -Filter 'settings.json.retro-backup-*' -File)
    Assert-True ($settingsBackups.Count -eq 1) 'Reinstallation : sauvegarde duale creee'
    $profileBackups = @(Get-ChildItem -LiteralPath $itestRoot -Filter '*.retro-backup-*' -File)
    Assert-True (@($profileBackups | Where-Object { $_.Name -like 'profile.ps1.retro-backup-*' }).Count -eq 1) 'Reinstallation : profil sauvegarde une nouvelle fois'

    # 3. Execution reelle du profil installe (integration de bout en bout).
    # Ordre important : le profil re-dot-source retro_sound.ps1, qui
    # redefinit Invoke-RetroBell avec la vraie sonnerie. Le compteur doit
    # donc etre installe APRES l execution du profil.
    . $iProfile
    $global:BellCount = 0
    function global:Invoke-RetroBell { $global:BellCount++ }
    Assert-True ((prompt) -match '^\[(USER|ADMIN)\] .+> $') 'Profil installe : invite incorrecte'
    Write-Error 'echec intentionnel' -ErrorAction Continue 2>$null
    [void](prompt)
    Assert-True ($global:BellCount -eq 1) 'Profil installe : sonnerie absente apres echec'
    Disable-RetroErrorBell

    # 4. Desinstallation par defaut (modification prudente des reglages).
    & $installer -Uninstall -TargetDir $iDir -SettingsPath $iSettings -ProfilePath $iProfile
    foreach ($name in $script:RetroInstalledFiles) {
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $iDir $name))) "Desinstallation : fichier present $name"
    }
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $iDir 'retro-install.state.json'))) 'Desinstallation : fichier detat present'
    $pText = Get-Content -LiteralPath $iProfile -Raw
    Assert-True (-not $pText.Contains($script:RetroMarkerBegin)) 'Desinstallation : bloc profil present'
    Assert-True ($pText.Contains("Write-Host 'profil original'")) 'Desinstallation : contenu original perdu'
    $settingsObj = ConvertFrom-Jsonc -Text (Get-Content -LiteralPath $iSettings -Raw)
    $d = $settingsObj.profiles.defaults
    Assert-True ($d.colorScheme -eq 'Campbell') 'Desinstallation : colorScheme non restauree'
    Assert-True (-not (Test-JsonProperty $d 'experimental.pixelShaderPath')) 'Desinstallation : chemin du shader present'
    Assert-True (-not (Test-JsonProperty $d 'bellSound')) 'Desinstallation : chemin de la sonnerie present'
    $fontAfterUninstall = 'ABSENT'
    if (Test-JsonProperty $d 'font') { $fontAfterUninstall = ($d.font | ConvertTo-Json -Compress -Depth 5) }
    Assert-True (-not (Test-JsonProperty $d 'font')) "Desinstallation : police presente (font=$fontAfterUninstall ; defaults=$($d | ConvertTo-Json -Compress -Depth 10))"
    Assert-True (@($settingsObj.schemes).Count -eq 0) 'Desinstallation : schema present'
    Assert-True (-not (Test-JsonProperty $settingsObj 'actions')) 'Desinstallation : actions presente'
    Assert-True (-not (Test-JsonProperty $settingsObj 'keybindings')) 'Desinstallation : keybindings presente'
    Assert-True (@(Get-ChildItem -LiteralPath $itestRoot -Filter 'settings.json.retro-backup-*' -File).Count -eq 1) 'Desinstallation : sauvegarde perdue'

    # 5. Reinstallation + restoration complete de settings.json.
    & $installer -TargetDir $iDir -SettingsPath $iSettings -ProfilePath $iProfile
    & $installer -Uninstall -RestoreSettings -TargetDir $iDir -SettingsPath $iSettings -ProfilePath $iProfile
    $restoredBytes = [System.IO.File]::ReadAllBytes($iSettings)
    Assert-True ($restoredBytes.Length -eq $originalSettingsBytes.Length -and
        (Compare-Object $restoredBytes $originalSettingsBytes -SyncWindow 0).Count -eq 0) 'Restoration : settings.json pas identique a l original'
    Assert-True (@(Get-ChildItem -LiteralPath $itestRoot -Filter 'settings.json.retro-backup-*' -File).Count -eq 0) 'Restoration : sauvegarde non consommee'

    # 6. -WhatIf ne doit rien modifier.
    $beforeProfile = Get-Content -LiteralPath $iProfile -Raw
    $beforeSettings = [System.IO.File]::ReadAllBytes($iSettings)
    & $installer -WhatIf -TargetDir $iDir -SettingsPath $iSettings -ProfilePath $iProfile 6>$null
    foreach ($name in $script:RetroInstalledFiles) {
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $iDir $name))) "WhatIf : fichier cree $name"
    }
    Assert-True ((Get-Content -LiteralPath $iProfile -Raw) -eq $beforeProfile) 'WhatIf : profil modifie'
    $afterSettings = [System.IO.File]::ReadAllBytes($iSettings)
    Assert-True ($afterSettings.Length -eq $beforeSettings.Length -and
        (Compare-Object $afterSettings $beforeSettings -SyncWindow 0).Count -eq 0) 'WhatIf : settings.json modifie'
}
finally {
    if (Test-Path -LiteralPath $itestRoot) { Remove-Item -LiteralPath $itestRoot -Recurse -Force }
}

Write-Host 'Tous les tests retro ont reussi.'

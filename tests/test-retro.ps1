# Tests autonomes, sans Pester : pwsh -NoProfile -File tests/test-retro.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
function Assert-True($Condition, $Message) {
    if (-not $Condition) { throw $Message }
}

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
Write-Host 'Tous les tests retro ont reussi.'

# Sonnerie BEL (code 7) et bip optionnel a l'echec de commande.
# Le son est choisi par Windows Terminal / Windows ; aucun ton garanti.
if ($null -eq $global:RetroPromptWrapped) { $global:RetroPromptWrapped = $false }
if ($null -eq $global:RetroErrorEnabled) { $global:RetroErrorEnabled = $false }

function global:Invoke-RetroBell {
    try { [Console]::Write([char]7) } catch { }
}
function global:Test-RetroSounds {
    Write-Host 'Test de la sonnerie BEL du terminal.'
    Invoke-RetroBell
}
function global:Enable-RetroErrorBell {
    if ($Host.Name -ne 'ConsoleHost') { return }
    # Si notre enveloppe est toujours celle en service : simple
    # reactivation. Si une autre extension a enveloppe par-dessus
    # (chaine detournee), on re-enveloppe l invite actuelle plutot que
    # de croire a tort que tout est deja en place.
    if ($global:RetroPromptWrapped -and
        [object]::ReferenceEquals(${function:global:prompt}, $global:RetroWrapperPrompt)) {
        $global:RetroErrorEnabled = $true
        return
    }
    if (-not (Test-Path function:global:prompt)) { return }
    $global:RetroOriginalPrompt = ${function:global:prompt}
    $global:RetroErrorEnabled = $true
    $global:RetroCommandRan = $false
    function global:prompt {
        $ok = $?
        $savedExit = $global:LASTEXITCODE
        if ($global:RetroErrorEnabled -and $global:RetroCommandRan -and -not $ok) {
            Invoke-RetroBell
        }
        $global:RetroCommandRan = $true
        try { & $global:RetroOriginalPrompt }
        finally { $global:LASTEXITCODE = $savedExit }
    }
    $global:RetroWrapperPrompt = ${function:global:prompt}
    $global:RetroPromptWrapped = $true
}
function global:Disable-RetroErrorBell {
    $global:RetroErrorEnabled = $false
    if ($global:RetroPromptWrapped -and $global:RetroOriginalPrompt -and
        [object]::ReferenceEquals(${function:global:prompt}, $global:RetroWrapperPrompt)) {
        # Cas normal : on remet l invite d origine.
        Set-Item -Path function:global:prompt -Value $global:RetroOriginalPrompt
        $global:RetroPromptWrapped = $false
        $global:RetroOriginalPrompt = $null
        $global:RetroWrapperPrompt = $null
    }
    elseif ($global:RetroPromptWrapped) {
        # Chaine detournee par une autre extension : on desactive
        # seulement. On conserve RetroOriginalPrompt, car l enveloppe
        # tierce appelle encore notre ancienne enveloppe interne, qui
        # reference cette variable.
        $global:RetroPromptWrapped = $false
    }
    else {
        $global:RetroPromptWrapped = $false
        $global:RetroOriginalPrompt = $null
        $global:RetroWrapperPrompt = $null
    }
}
# Noms V1 conserves pour la commande d'activation/desactivation d'erreur.
function global:Enable-RetroErrorBeep { Enable-RetroErrorBell }
function global:Disable-RetroErrorBeep { Disable-RetroErrorBell }

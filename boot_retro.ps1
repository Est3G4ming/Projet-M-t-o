# boot_retro.ps1 - Faux demarrage BIOS / POST / DOS (OPTIONNEL)
#
# Affiche une sequence de demarrage IBM PC au lancement, puis
# efface l'ecran pour laisser l'invite propre.
# Duree totale : ~2 secondes. Texte uni (couleur MDA via le scheme).
#
# Utilisation :
#   - Manuellement : tapez  Show-RetroBoot  dans PowerShell.
#   - Automatique : decommentez la ligne "Show-RetroBoot" dans
#     profile_snippet.ps1 (V3). Attention : chaque nouvel onglet
#     Terminal lance un nouveau PowerShell, donc le boot rejouera
#     a chaque onglet si vous l'activez dans le profil.
#
# Reglages :
#   $global:RetroBootClearAfter = $true   (defaut : efface apres le boot)
#   $global:RetroBootClearAfter = $false  (laisse le texte du boot visible)

if ($null -eq $global:RetroBootClearAfter) { $global:RetroBootClearAfter = $true }
# Facteur de vitesse des pauses : 1.0 = realite, 0 = instantane
# (utilise par la suite de tests pour ne pas ralentir la CI).
if ($null -eq $global:RetroBootDelayScale) { $global:RetroBootDelayScale = 1.0 }

function global:Show-RetroBoot {
    # Clear-Host peut echouer sur une console sans handle valide
    # ( redirection en CI, certaines sessions sans console ) :
    # on continue plutot que de faire echouer la sequence.
    try { Clear-Host -ErrorAction Stop } catch { }
    Write-Host "IBM Personal Computer"
    Write-Host "BIOS Version 1.00  01/01/84"
    Write-Host ""
    Write-Host -NoNewline "Memory Test: "
    foreach ($kb in @(0,64,128,192,256,320,384,448,512,576,640)) {
        Write-Host -NoNewline "$kb"
        Start-Sleep -Milliseconds ([int](60 * $global:RetroBootDelayScale))
        if ($kb -ne 640) { Write-Host -NoNewline " " }
    }
    Write-Host " OK"
    Write-Host ""
    Write-Host "Starting MS-DOS..."
    Start-Sleep -Milliseconds ([int](400 * $global:RetroBootDelayScale))
    Write-Host ""
    Start-Sleep -Milliseconds ([int](200 * $global:RetroBootDelayScale))

    if ($global:RetroBootClearAfter) { try { Clear-Host -ErrorAction Stop } catch { } }
}

# PSReadLine epure pour Windows PowerShell 5.1 et PowerShell 7.
# A charger dans une session ConsoleHost depuis le profil PowerShell.
function global:Enable-RetroPSReadLine {
    if ($Host.Name -ne 'ConsoleHost') { return }
    try { Import-Module PSReadLine -ErrorAction Stop }
    catch { Write-Warning 'PSReadLine est indisponible : reglages retro ignores.'; return }
    $cmd = Get-Command Set-PSReadLineOption -ErrorAction SilentlyContinue
    if (-not $cmd) { Write-Warning 'Set-PSReadLineOption indisponible.'; return }
    # EditMode reinitialise les raccourcis PSReadLine personnalises.
    try { Set-PSReadLineOption -EditMode Windows -ErrorAction Stop }
    catch { Write-Warning "EditMode : $_" }
    try { Set-PSReadLineOption -BellStyle Audible -ErrorAction Stop }
    catch { Write-Warning "BellStyle : $_" }
    try { Set-PSReadLineOption -ContinuationPrompt '> ' -ErrorAction Stop }
    catch { Write-Warning "ContinuationPrompt : $_" }
    if ($cmd.Parameters.ContainsKey('PredictionSource')) {
        try { Set-PSReadLineOption -PredictionSource None -ErrorAction Stop }
        catch { Write-Warning "Desactivation de la prediction : $_" }
    }
    # Ne modifie pas l'historique ni sa persistence : ce sont des
    # donnees utilisateur, sans rapport avec l'apparence retro.
    $tokens = @('Comment','Keyword','String','Operator','Variable','Command','Parameter','Type','Number','Member')
    if ($cmd.Parameters.ContainsKey('Colors')) {
        # Red est une valeur ConsoleColor valide. Dans la palette
        # Terminal V2, sa couleur ANSI vive vaut le rouge du texte.
        $colors = @{ Default = 'Red'; Error = 'Red'; ContinuationPrompt = 'Red' }
        foreach ($token in $tokens) { $colors[$token] = 'Red' }
        try { Set-PSReadLineOption -Colors $colors -ErrorAction Stop }
        catch { Write-Warning "Couleurs PSReadLine : $_" }
    }
    elseif ($cmd.Parameters.ContainsKey('TokenKind')) {
        # PSReadLine 1.x : les couleurs sont configurees individuellement.
        foreach ($token in $tokens) {
            try { Set-PSReadLineOption -TokenKind $token -ForegroundColor Red -ErrorAction Stop }
            catch { Write-Warning "Couleur $token : $_" }
        }
    }
}

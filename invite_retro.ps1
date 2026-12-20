# Invite inspiree de DOS ; reste une session PowerShell, pas MS-DOS.
# Affiche le chemin courant complet et un indicateur de droits.
function global:prompt {
    $savedExit = $global:LASTEXITCODE
    $isAdmin = $false
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($identity)
        $isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { }
    $tag = if ($isAdmin) { '[ADMIN]' } else { '[USER]' }
    $path = $PWD.Path
    if ($null -ne $savedExit) { $global:LASTEXITCODE = $savedExit }
    return "$tag $path> "
}

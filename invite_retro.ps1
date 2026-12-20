# Invite inspiree de DOS ; la session reste PowerShell, pas MS-DOS.
# Affiche le chemin courant complet et un indicateur de droits Windows.
function global:prompt {
    $savedExitCode = $global:LASTEXITCODE
    $isAdmin = $false
    try {
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
            $principal = New-Object -TypeName Security.Principal.WindowsPrincipal -ArgumentList $identity
            $isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        }
    } catch {
        # L'invite reste utilisable même si la détection des droits échoue.
        $isAdmin = $false
    }
    $tag = if ($isAdmin) { '[ADMIN]' } else { '[USER]' }
    $path = $PWD.Path
    $global:LASTEXITCODE = $savedExitCode
    return "$tag $path> "
}

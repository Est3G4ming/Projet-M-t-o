# retro-install-common.ps1 - fonctions partagees par install.ps1 et les tests.
# ASCII uniquement : compatible Windows PowerShell 5.1 sans BOM.
# Ce fichier ne fait que definir des fonctions ; il ne modifie rien.

# --- Constantes du projet -------------------------------------------------

$script:RetroMarkerBegin = '# >>> TERMINAL-RETRO (installateur) >>>'
$script:RetroMarkerEnd = '# <<< TERMINAL-RETRO (installateur) <<<'

$script:RetroInstalledFiles = @(
    'invite_retro.ps1',
    'retro_sound.ps1',
    'psreadline_retro.ps1',
    'boot_retro.ps1',
    'terminal_retro_80_90.hlsl',
    'bell_retro.wav'
)

$script:RetroSchemeName = 'CRT Rouge MDA'
$script:RetroFontFace = 'PxPlus IBM VGA 9x16'
$script:RetroVersion = '3.1.0'

# Schema JSON de la couleur, a fusionner dans profiles -> schemes.
$script:RetroSchemeJson = @'
{
    "background": "#0D0202",
    "black": "#0D0202",
    "blue": "#AA0000",
    "brightBlack": "#AA0000",
    "brightBlue": "#FF5555",
    "brightCyan": "#FF5555",
    "brightGreen": "#FF5555",
    "brightPurple": "#FF5555",
    "brightRed": "#FF5555",
    "brightWhite": "#FFAAAA",
    "brightYellow": "#FF5555",
    "cursorColor": "#FFAAAA",
    "cyan": "#AA0000",
    "foreground": "#FF5555",
    "green": "#AA0000",
    "name": "CRT Rouge MDA",
    "purple": "#AA0000",
    "red": "#AA0000",
    "selectionBackground": "#AA0000",
    "selectionForeground": "#0D0202",
    "white": "#FF5555",
    "yellow": "#AA0000"
}
'@

# --- Lecture / ecriture JSON (JSONC : commentaires + virgules de fin) -----

function ConvertFrom-Jsonc {
    <#
    .SYNOPSIS
        Convertit un JSON "JSONC" (commentaires // et /* */, virgules de fin)
        en objet PowerShell. Tient compte des chaines de caracteres : un
        '//' dans une URL n'est pas un commentaire.
    #>
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Text
    )
    $sb = New-Object System.Text.StringBuilder
    $inString = $false
    $escape = $false
    $i = 0
    $len = $Text.Length
    while ($i -lt $len) {
        $c = $Text[$i]
        if ($inString) {
            [void]$sb.Append($c)
            if ($escape) { $escape = $false }
            elseif ($c -eq '\') { $escape = $true }
            elseif ($c -eq '"') { $inString = $false }
            $i++
            continue
        }
        if ($c -eq '"') {
            $inString = $true
            [void]$sb.Append($c)
            $i++
            continue
        }
        if ($c -eq '/' -and ($i + 1) -lt $len) {
            $next = $Text[$i + 1]
            if ($next -eq '/') {
                while ($i -lt $len -and $Text[$i] -ne "`n") { $i++ }
                continue
            }
            if ($next -eq '*') {
                $i += 2
                $closed = $false
                while ($i -lt $len) {
                    if ($Text[$i] -eq '*' -and ($i + 1) -lt $len -and $Text[$i + 1] -eq '/') { $closed = $true; break }
                    $i++
                }
                if (-not $closed) { throw 'JSONC : commentaire bloc /* non ferme.' }
                $i += 2
                continue
            }
        }
        if ($c -eq ',') {
            # Virgule de fin ? On saute les espaces et commentaires suivants.
            $j = $i + 1
            while ($j -lt $len) {
                $wj = $Text[$j]
                if ($wj -eq ' ' -or $wj -eq "`t" -or $wj -eq "`r" -or $wj -eq "`n") { $j++; continue }
                if ($wj -eq '/' -and ($j + 1) -lt $len -and $Text[$j + 1] -eq '/') {
                    while ($j -lt $len -and $Text[$j] -ne "`n") { $j++ }
                    continue
                }
                if ($wj -eq '/' -and ($j + 1) -lt $len -and $Text[$j + 1] -eq '*') {
                    $j += 2
                    while ($j -lt $len -and -not ($Text[$j] -eq '*' -and ($j + 1) -lt $len -and $Text[$j + 1] -eq '/')) { $j++ }
                    $j += 2
                    if ($j -gt $len) { $j = $len }
                    continue
                }
                break
            }
            if ($j -lt $len -and ($Text[$j] -eq ']' -or $Text[$j] -eq '}')) {
                $i++
                continue
            }
            [void]$sb.Append($c)
            $i++
            continue
        }
        [void]$sb.Append($c)
        $i++
    }
    $clean = $sb.ToString()
    if ([string]::IsNullOrWhiteSpace($clean)) { throw 'JSON vide apres nettoyage.' }
    return (ConvertFrom-Json -InputObject $clean)
}

function Write-Utf8NoBom {
    # Ecrit du UTF-8 sans BOM, quel que soit l'hote (5.1 et 7).
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Text
    )
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Text, $enc)
}

function Read-TextFilePreservingEncoding {
    <#
    .SYNOPSIS
        Lit un fichier texte en detectant l'encodage (BOM UTF-8/UTF-16,
        sinon UTF-8 strict, sinon Latin-1) et renvoie un objet avec le
        texte et l'encodage a reutiliser pour recrire le fichier a l'identique.
    #>
    param([Parameter(Mandatory = $true)][string]$Path)
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    $result = New-Object PSObject -Property @{ Text = ''; Encoding = $null; WriteBom = $false }
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        $result.Encoding = New-Object System.Text.UTF8Encoding($true)
        $result.WriteBom = $true
        $result.Text = (New-Object System.Text.UTF8Encoding($false)).GetString($bytes, 3, $bytes.Length - 3)
        return $result
    }
    # UTF-32 LE/BE : a detecter AVANT UTF-16, car un BOM UTF-32 LE
    # (FF FE 00 00) commence aussi par FF FE.
    if ($bytes.Length -ge 4 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE -and $bytes[2] -eq 0x00 -and $bytes[3] -eq 0x00) {
        $result.Encoding = [System.Text.Encoding]::UTF32
        $result.WriteBom = $true
        $result.Text = [System.Text.Encoding]::UTF32.GetString($bytes, 4, $bytes.Length - 4)
        return $result
    }
    if ($bytes.Length -ge 4 -and $bytes[0] -eq 0x00 -and $bytes[1] -eq 0x00 -and $bytes[2] -eq 0xFE -and $bytes[3] -eq 0xFF) {
        $result.Encoding = New-Object System.Text.UTF32Encoding($true, $true)
        $result.WriteBom = $true
        $result.Text = $result.Encoding.GetString($bytes, 4, $bytes.Length - 4)
        return $result
    }
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
        $result.Encoding = [System.Text.Encoding]::Unicode
        $result.WriteBom = $true
        $result.Text = [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
        return $result
    }
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
        $result.Encoding = [System.Text.Encoding]::BigEndianUnicode
        $result.WriteBom = $true
        $result.Text = [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2)
        return $result
    }
    # Pas de BOM : UTF-8 strict si possible (ecrit par pwsh 7 / notepad
    # modernes), sinon Latin-1 (byte-transparent, ne casse jamais un
    # ancien profil ANSI).
    $strictUtf8 = New-Object System.Text.UTF8Encoding($false, $true)
    try {
        $result.Text = $strictUtf8.GetString($bytes)
        $result.Encoding = New-Object System.Text.UTF8Encoding($false)
        return $result
    }
    catch {
        try { $latin1 = [System.Text.Encoding]::Latin1 }
        catch { $latin1 = [System.Text.Encoding]::GetEncoding(28591) }
        $result.Encoding = $latin1
        $result.Text = $latin1.GetString($bytes)
        return $result
    }
}

function Write-TextFileWithEncoding {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        # Texte vide legitime : un profil qui ne contient que le bloc
        # retro devient vide apres la desinstallation.
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text,
        [Parameter(Mandatory = $true)]$Encoding,
        [bool]$WriteBom = $false
    )
    # GetBytes() n'inclut jamais le BOM : on le prepends explicitement.
    $bytes = $Encoding.GetBytes($Text)
    if ($WriteBom) {
        $preamble = $Encoding.GetPreamble()
        if ($null -ne $preamble -and $preamble.Length -gt 0) {
            $combined = New-Object byte[] ($preamble.Length + $bytes.Length)
            [System.Array]::Copy($preamble, 0, $combined, 0, $preamble.Length)
            [System.Array]::Copy($bytes, 0, $combined, $preamble.Length, $bytes.Length)
            $bytes = $combined
        }
    }
    # Ecriture atomique : fichier temporaire dans le meme dossier puis
    # remplacement. Un plantement en cours d ecriture ne peut donc pas
    # corrompre le fichier de l utilisateur.
    $dir = [System.IO.Path]::GetDirectoryName($Path)
    if ([string]::IsNullOrEmpty($dir)) { $dir = '.' }
    $tmp = $Path + '.retro-tmp-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
    try {
        [System.IO.File]::WriteAllBytes($tmp, $bytes)
        if ([System.IO.File]::Exists($Path)) {
            # [NullString] : PowerShell convertirait $null en "" sur un
            # parametre string, et File.Replace rejeterait ce chemin vide.
            [System.IO.File]::Replace($tmp, $Path, [NullString]::Value)
        }
        else {
            [System.IO.File]::Move($tmp, $Path)
        }
    }
    finally {
        if ([System.IO.File]::Exists($tmp)) {
            Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        }
    }
}

# --- Fusion de proprietes JSON -------------------------------------------

function Set-JsonProperty {
    # Ajoute ou remplace une propriete sur un PSCustomObject.
    param(
        [Parameter(Mandatory = $true)]$Object,
        [Parameter(Mandatory = $true)][string]$Name,
        $Value
    )
    $prop = $Object.PSObject.Properties[$Name]
    if ($null -ne $prop) { $prop.Value = $Value }
    else { $Object | Add-Member -NotePropertyName $Name -NotePropertyValue $Value }
}

function Get-JsonProperty {
    param(
        [Parameter(Mandatory = $true)]$Object,
        [Parameter(Mandatory = $true)][string]$Name
    )
    $prop = $Object.PSObject.Properties[$Name]
    if ($null -ne $prop) { return $prop.Value }
    return $null
}

function Test-JsonProperty {
    param(
        [Parameter(Mandatory = $true)]$Object,
        [Parameter(Mandatory = $true)][string]$Name
    )
    return ($null -ne $Object.PSObject.Properties[$Name])
}

function Get-JsonPropertyPath {
    # Acces a une propriete imbriquee, separateur '/' (une cle peut
    # contenir un point, par exemple experimental.pixelShaderPath).
    # Exemple : 'profiles/defaults/font/face'. Renvoie $null si un
    # maillon manque ou vaut null.
    param(
        $Object,
        [Parameter(Mandatory = $true)][string]$Path
    )
    $node = $Object
    foreach ($seg in $Path.Split('/')) {
        if ($null -eq $node) { return $null }
        $node = Get-JsonProperty $node $seg
    }
    return $node
}

function Test-JsonPropertyPath {
    # Vrai si tout le chemin existe (derniere propriete presente, meme
    # si sa valeur est $null).
    param(
        $Object,
        [Parameter(Mandatory = $true)][string]$Path
    )
    $segments = $Path.Split('/')
    $node = $Object
    for ($i = 0; $i -lt $segments.Count; $i++) {
        if ($null -eq $node) { return $false }
        if (-not (Test-JsonProperty $node $segments[$i])) { return $false }
        if ($i -eq $segments.Count - 1) { return $true }
        $node = Get-JsonProperty $node $segments[$i]
    }
    return $false
}

function Test-JsonPropertyEqual {
    # Comparaison structurelle : le -eq de PowerShell est casse sur les
    # tableaux (bellSound accepte un tableau) et ignore la casse. On
    # compare serialise en JSON, methode exacte et insensitive au type.
    param($A, $B)
    if ($null -eq $A -and $null -eq $B) { return $true }
    if ($null -eq $A -or $null -eq $B) { return $false }
    $ja = ConvertTo-Json -InputObject $A -Depth 20 -Compress
    $jb = ConvertTo-Json -InputObject $B -Depth 20 -Compress
    return ($ja -ceq $jb)
}

# --- Reglages retro a fusionner ------------------------------------------

function Get-RetroDefaults {
    # Chemins absolus calcules a partir du dossier d'installation.
    param([Parameter(Mandatory = $true)][string]$Dir)
    $dirFull = [System.IO.Path]::GetFullPath($Dir)
    $shader = Join-Path $dirFull 'terminal_retro_80_90.hlsl'
    $bell = Join-Path $dirFull 'bell_retro.wav'
    $defaults = New-Object PSObject
    Set-JsonProperty $defaults 'antialiasingMode' 'aliased'
    Set-JsonProperty $defaults 'bellStyle' 'audible'
    Set-JsonProperty $defaults 'bellSound' $bell
    Set-JsonProperty $defaults 'colorScheme' $script:RetroSchemeName
    Set-JsonProperty $defaults 'cursorShape' 'vintage'
    Set-JsonProperty $defaults 'experimental.pixelShaderPath' $shader
    Set-JsonProperty $defaults 'experimental.retroTerminalEffect' $false
    $font = Get-JsonProperty $defaults 'font'
    if ($null -eq $font) {
        $font = New-Object PSObject
        Set-JsonProperty $defaults 'font' $font
    }
    Set-JsonProperty $font 'face' $script:RetroFontFace
    Set-JsonProperty $defaults 'scrollbarState' 'hidden'
    Set-JsonProperty $defaults 'useAcrylic' $false
    return $defaults
}

function Add-JsonArrayItem {
    # Ajoute un element a une propriete tableau d'un PSCustomObject.
    # ConvertFrom-Json produit des tableaux fixes : on repasse par un
    # ArrayList mutable avant d'ajouter.
    param(
        [Parameter(Mandatory = $true)]$Object,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)]$Item
    )
    $list = Get-JsonProperty $Object $Name
    if ($null -eq $list) {
        $list = New-Object System.Collections.ArrayList
    }
    elseif ($list -is [System.Array]) {
        $mutable = New-Object System.Collections.ArrayList
        foreach ($x in $list) { [void]$mutable.Add($x) }
        $list = $mutable
    }
    elseif ($list -isnot [System.Collections.IList]) {
        throw "Propriete '$Name' : un tableau est attendu (obtenu : $($list.GetType().Name))."
    }
    [void]$list.Add($Item)
    Set-JsonProperty $Object $Name $list
}

function Add-RetroScheme {
    # Ajoute le schema "CRT Rouge MDA" s'il n'existe pas deja, ou le
    # met a jour si le schema embarque a change entre versions (sinon
    # les installations existantes garderaient l ancien pour toujours).
    param([Parameter(Mandatory = $true)]$Settings)
    $scheme = ConvertFrom-Json -InputObject $script:RetroSchemeJson
    $schemes = Get-JsonProperty $Settings 'schemes'
    if ($null -ne $schemes) {
        foreach ($s in $schemes) {
            if ((Get-JsonProperty $s 'name') -eq $script:RetroSchemeName) {
                if (Test-JsonPropertyEqual $s $scheme) { return $false }
                # Remplacement en place, meme position dans la liste.
                $updated = New-Object System.Collections.ArrayList
                foreach ($x in $schemes) {
                    if ((Get-JsonProperty $x 'name') -eq $script:RetroSchemeName) { [void]$updated.Add($scheme) }
                    else { [void]$updated.Add($x) }
                }
                Set-JsonProperty $Settings 'schemes' $updated
                return $true
            }
        }
    }
    Add-JsonArrayItem -Object $Settings -Name 'schemes' -Item $scheme | Out-Null
    return $true
}

function Test-RetroActionIsOurs {
    # Une entree d action correspond a celle installee par le projet
    # (formes modernes et anciennes de Windows Terminal). Source
    # unique : utilisee a l installation ET a la desinstallation.
    param($Action)
    if ($null -eq $Action) { return $false }
    $id = Get-JsonProperty $Action 'id'
    if ($id -eq 'Terminal.ToggleShaderEffects') { return $true }
    $cmd = Get-JsonProperty $Action 'command'
    if ($cmd -is [string] -and $cmd -eq 'toggleShaderEffects') { return $true }
    if ($null -ne $cmd -and $cmd -isnot [string]) {
        $action = Get-JsonProperty $cmd 'action'
        if ($action -eq 'toggleShaderEffects') { return $true }
    }
    return $false
}

function Test-RetroActionPresent {
    # Verifie qu'une entree "toggleShaderEffects" existe dans un tableau
    # d'actions (formes modernes et anciennes de Windows Terminal).
    param($ActionList)
    if ($null -eq $ActionList) { return $false }
    foreach ($a in $ActionList) {
        if (Test-RetroActionIsOurs $a) { return $true }
    }
    return $false
}

function Add-RetroActions {
    # Ajoute le raccourci Maj+F10 (bascule des effets shader) si absent.
    param([Parameter(Mandatory = $true)]$Settings)
    $added = $false
    $entryJson = '{ "command": "toggleShaderEffects", "keys": "shift+f10" }'
    foreach ($key in @('actions', 'keybindings')) {
        $list = Get-JsonProperty $Settings $key
        if ($null -eq $list -or -not (Test-RetroActionPresent $list)) {
            $entry = ConvertFrom-Json -InputObject $entryJson
            Add-JsonArrayItem -Object $Settings -Name $key -Item $entry | Out-Null
            $added = $true
        }
    }
    return $added
}

function Set-RetroSettings {
    # Applique tous les reglages retro a l'objet settings.json.
    # Renvoie $true si quelque chose a ete modifie.
    param(
        [Parameter(Mandatory = $true)]$Settings,
        [Parameter(Mandatory = $true)][string]$Dir
    )
    $changed = $false
    $profiles = Get-JsonProperty $Settings 'profiles'
    if ($null -eq $profiles) {
        $profiles = New-Object PSObject
        Set-JsonProperty $Settings 'profiles' $profiles
    }
    if ($profiles -is [string] -or $profiles -is [System.Array] -or $profiles -is [System.ValueType]) {
        throw "settings.json invalide : profiles doit etre un objet JSON (obtenu : $($profiles.GetType().Name))."
    }
    $defaults = Get-JsonProperty $profiles 'defaults'
    if ($null -eq $defaults) {
        $defaults = New-Object PSObject
        Set-JsonProperty $profiles 'defaults' $defaults
    }
    if ($defaults -is [string] -or $defaults -is [System.Array] -or $defaults -is [System.ValueType]) {
        throw "settings.json invalide : profiles.defaults doit etre un objet JSON (obtenu : $($defaults.GetType().Name))."
    }
    $retroDefaults = Get-RetroDefaults -Dir $Dir
    foreach ($p in $retroDefaults.PSObject.Properties) {
        $current = Get-JsonProperty $defaults $p.Name
        if ($p.Name -eq 'font') {
            $font = Get-JsonProperty $defaults 'font'
            $face = $null
            if ($null -ne $font) { $face = Get-JsonProperty $font 'face' }
            if ($face -ne $script:RetroFontFace) {
                if ($null -eq $font) {
                    $font = New-Object PSObject
                    Set-JsonProperty $defaults 'font' $font
                }
                Set-JsonProperty $font 'face' $script:RetroFontFace
                $changed = $true
            }
            continue
        }
        # Comparaison structurelle : le -eq casse sur les tableaux
        # (bellSound peut en etre un) et ignore la casse.
        if (Test-JsonPropertyEqual $current $p.Value) { continue }
        Set-JsonProperty $defaults $p.Name $p.Value
        $changed = $true
    }
    if (Add-RetroScheme $Settings) { $changed = $true }
    if (Add-RetroActions $Settings) { $changed = $true }
    return $changed
}

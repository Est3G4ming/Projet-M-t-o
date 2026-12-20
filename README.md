# Terminal Retro 80/90 — Windows Terminal, tube CRT MDA rouge

[![CI](https://github.com/Est3G4ming/Projet-M-t-o/actions/workflows/ci.yml/badge.svg)](https://github.com/Est3G4ming/Projet-M-t-o/actions/workflows/ci.yml)
[![Licence MIT](https://img.shields.io/badge/licence-MIT-green.svg)](LICENSE)

*Transformez Windows Terminal en machine des années 80 : invite de commande façon DOS, palette monochrome MDA rouge, shader CRT complet (scanlines alignées sur la grille VGA, grille d'ouverture, persistance du phosphore, bombement du verre, vignette, micro-flicker), sonnerie BEL personnalisée et faux démarrage BIOS optionnel. 100 % PowerShell + HLSL, sans droits administrateur, sans rien casser : tout est réversible en une commande.*

> **English summary:** A CRT-styled Windows Terminal setup (IBM DOS look, red MDA monochrome palette, custom HLSL shader with scanlines/aperture grille/phosphor persistence, DOS-style prompt, BEL bell, optional fake BIOS boot). Ships with an idempotent PowerShell installer, a full test suite, and CI on Windows PowerShell 5.1 + PowerShell 7. MIT licensed. See [Quick start](#démarrage-rapide) below — the rest of this file is in French; [LISEZMOI_V3.md](LISEZMOI_V3.md) is the detailed French manual.

## Ce que vous obtenez

| Élément | Détail |
| --- | --- |
| Shader CRT `.hlsl` | Pixelisation 720×400 (grille texte VGA 80×25), scanlines alignées sur les lignes de pixels, grille d'ouverture verticale, halo/persistance du phosphore recalculés en texels VGA, reflet de verre, vignette, courbure modérée, flicker et rouleau faibles |
| Palette | « CRT Rouge MDA » : fond quasi-noir `#0D0202`, texte rouge `#FF5555`, 4 niveaux d'intensité — le rendu monochrome IBM |
| Invite | `[USER] C:\chemin>` ou `[ADMIN] C:\chemin>`, selon les droits effectifs |
| Sonnerie | BEL (0x07) avec `bellSound` wav rétro ; signal d'échec optionnel à l'invite (`Enable-RetroErrorBell`) |
| PSReadLine | Prédiction désactivée, mode Windows, couleurs rouges unifiées, historique intact |
| Faux boot | `Show-RetroBoot` : POST IBM PC, comptage mémoire, « Starting MS-DOS... » (~1,3 s, facultatif) |
| Installateur | `install.ps1` : copie des fichiers, bloc de profil idempotent avec sauvegarde, fusion des réglages Windows Terminal (tolère les commentaires JSONC), désinstallation propre, `-WhatIf` |
| Qualité | Tests autonomes (aller-retour complet de l'installateur) + CI sur **Windows PowerShell 5.1**, **PowerShell 7 Windows** et **PowerShell 7 Linux** |

## Démarrage rapide

### Avec l'installateur (recommandé)

```powershell
# Depuis la racine du projet (ou du dossier extrait du zip) :
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Puis, dans l'ordre :

1. Installez la police **PxPlus IBM VGA 9x16** (voir [Exigences](#exigences)) si elle manque.
2. Fermez **toutes** les fenêtres de Windows Terminal et relancez-le.
3. Testez : `Test-RetroSounds` (sonnerie), `Show-RetroBoot` (faux démarrage).

L'installateur sauvegarde automatiquement votre profil PowerShell et votre `settings.json` avant de les modifier. Vérifiez ce qu'il va faire sans rien changer :

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -WhatIf
```

### Installation manuelle

Suivez [LISEZMOI_V3.md](LISEZMOI_V3.md) (copie des scripts, bloc de profil, réglages Terminal). Les chemins de `settings.json` utilisent `%USERPROFILE%` : adaptez-les si votre Windows Terminal ne les développe pas.

### Déinstallation

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall              # prudent : ne touche que ce qui est encore à notre empreinte
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall -RestoreSettings  # restaure settings.json depuis la sauvegarde d'origine
```

## Tests et intégration continue

```powershell
powershell -NoProfile -File .\tests\test-retro.ps1   # Windows PowerShell 5.1
pwsh -NoProfile -File .\tests\test-retro.ps1         # PowerShell 7
```

La suite vérifie, sans Pester ni réseau :

- la syntaxe de **tous** les scripts `.ps1` (analyseur PowerShell natif) ;
- le format de l'invite, l'enveloppe de sonnerie (pas de double wrap), `$LASTEXITCODE` préservé ;
- les réglages PSReadLine et la séquence de boot ;
- `settings.json` (JSON valide, sans BOM ni tabulation, schéma présent, chemins portables) ;
- le shader HLSL (ASCII pur, accolades/parenthèses équilibrées, toutes les constantes présentes, `WARMUP` désactivé) ;
- le parseur JSONC (commentaires, URLs, virgules de fin) ;
- l'**aller-retour complet de l'installateur** dans un dossier temporaire : installation, re-installation idempotente, exécution réelle du profil installé, désinstallation prudente, restauration intégrale, et respect de `-WhatIf`.

Chaque push exécute cette suite sur les trois moteurs PowerShell via GitHub Actions (onglet *Actions*).

## Personnaliser le shader

Toutes les constantes sont en haut de [`terminal_retro_80_90.hlsl`](terminal_retro_80_90.hlsl) ; modifiez, enregistrez, et Windows Terminal recharge le shader.

| Constante | Défaut | Rôle |
| --- | --- | --- |
| `PIXELISE` | `1` | `1` = pixelisation VGA 720×400 ; `0` = rendu lisse moderne |
| `COURBURE` | `0.03` | Bombement du verre (0 = plat) |
| `SCANLINE` | `0.65` | Intensité des scanlines |
| `APERTURE` | `0.16` | Grille d'ouverture verticale (0 = off) |
| `LUEUR` | `0.55` | Halo du phosphore autour des glyphes |
| `PERSIST` | `0.08` | Trainée verticale du phosphore (0 = off) |
| `GLARE` | `0.018` | Reflet de verre en haut à gauche (0 = off) |
| `VIGNETTE` | `0.24` | Assombrissement des coins |
| `PHOSPHORE` | `0.065` | Lueur rouge de fond (visible sur écran vide) |
| `FLICKER` | `0.015` | Micro-flicker (confort : ≤ 0.04) |
| `ROLL` / `ROLL_SPEED` | `0.03` / `0.02` | Barre de rouleau lente (0 = off) |
| `SCAN_DRIFT` | `0.0` | Dérive des scanlines (0 = fixes, authentique) |
| `WARMUP` | `0.0` | Flash d'allumage — **désactivé** : la variable `Time` de Windows Terminal boucle toutes les 1000 s, un flash actif rejouerait périodiquement. Mettez `0.5` si vous l'assumez |

Notes :

- **Économie GPU** : si toutes les constantes temporelles (`FLICKER`, `ROLL`, `WARMUP`, `SCAN_DRIFT`) sont à `0`, Windows Terminal détecte que `Time` n'est plus lu et cesse le redessin continu.
- **Raccourci** : `Maj+F10` active/désactive les shaders pour comparer.
- Recharge : ouvrir un nouvel onglet, ou toucher le fichier, ou `Maj+F10`.

## Dépannage

| Symptôme | Cause probable | Solution |
| --- | --- | --- |
| Texte rouge mais aucun effet CRT | Shader non chargé | Vérifiez `experimental.pixelShaderPath` dans `settings.json` (chemin réel du fichier `.hlsl`), redémarrez Windows Terminal |
| Rien ne change avec `Maj+F10` | Shader non compilé / GPU | Windows Terminal affiche une erreur si le shader ne compile pas ; les VM sans accélération D3D ne l'affichent pas |
| Pas de son au BEL | `bellStyle` ou volume | `bellStyle` doit être `audible`/`all` ; vérifiez le volume Windows ; sous Linux/CI, aucune sortie audio n'est garantie |
| « En cas de blocage des scripts » | ExecutionPolicy | `powershell -ExecutionPolicy Bypass -File ...` ou examinez la policy (voir LISEZMOI_V3.md) |
| Police floue | Taille non native | La police 9×16 est nette aux multiples de 16 px (12 pt à 100 %) ; évitez les demi-tailles |
| Certains programmes affichent d'autres couleurs | Couleurs directes (24-bit) | La palette ne s'applique qu'aux couleurs 16 ANSI ; le shader, lui, s'applique à tout |

## Exigences

- Windows 10/11 avec **Windows Terminal** (≥ 1.6 pour `experimental.pixelShaderPath` ; testé sur les schémas récents) ;
- **Windows PowerShell 5.1** (fourni par Windows) ou **PowerShell 7** ;
- un GPU prenant en charge le rendu D3D (toute machine récente ; pas de shader dans une VM sans accélération) ;
- police **PxPlus IBM VGA 9x16** : *The Ultimate Oldschool PC Font Pack* de VileR (int10h.org), licence CC BY-SA 4.0 — **non incluse** ici (licence et téléchargement chez l'auteur ; des dépôts GitHub comme `raptyk/windows-terminal-retro-crt` la fournissent non modifiée). Sans elle, Windows Terminal bascule sur une police de secours : le reste fonctionne.

## Arborescence

```
.
├── install.ps1                  # installateur / désinstallateur
├── retro-install-common.ps1     # fonctions partagées (JSONC, fusion, encodages)
├── invite_retro.ps1             # invite [USER]/[ADMIN] C:\chemin>
├── retro_sound.ps1              # sonnerie BEL + signal d'erreur
├── psreadline_retro.ps1         # réglages PSReadLine rétro
├── boot_retro.ps1               # faux démarrage BIOS (optionnel)
├── profile_snippet.ps1          # bloc à coller dans $PROFILE (manuel)
├── Microsoft.Powershell_profile.ps1  # variante CRLF du même bloc
├── terminal_retro_80_90.hlsl    # shader CRT
├── bell_retro.wav               # sonnerie
├── settings.json                # réglages Terminal (chemins %USERPROFILE%)
├── tests/test-retro.ps1         # suite de tests autonome
├── .github/workflows/ci.yml     # CI : PS 5.1, pwsh Windows, pwsh Linux
├── README.md · LISEZMOI_V3.md · CHANGELOG.md · CONTRIBUTING.md · LICENSE
└── Terminal-Retro-V3.1.zip      # archive de distribution (même contenu, hors .git)
```

## Licence

Code sous licence [MIT](LICENSE). La police *PxPlus IBM VGA* (CC BY-SA 4.0, VileR) n'est pas incluse dans ce dépôt. Le fichier son `bell_retro.wav` est fourni pour ce projet.

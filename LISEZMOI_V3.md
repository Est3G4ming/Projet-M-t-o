# Terminal rétro — V3.1 PowerShell et sonnerie

Cette étape conserve les fichiers visuels V2 et ajoute une invite inspirée de DOS, un PSReadLine épuré et une sonnerie BEL. **Cela reste PowerShell, pas MS-DOS.** Le faux démarrage est facultatif et désactivé par défaut. La V3.1 ajoute un installateur automatisé (`install.ps1`), une suite de tests étendue et une intégration continue (voir [README.md](README.md)).

## Contenu

- `psreadline_retro.ps1` : désactive les prédictions si l'option existe ; uniformise les couleurs de saisie ; garde l'historique et sa sauvegarde tels qu'ils étaient.
- `invite_retro.ps1` : invite `[ADMIN] C:\chemin>` ou `[USER] C:\chemin>`, selon les droits effectifs.
- `retro_sound.ps1` : sonnerie BEL et signalement des échecs à l'invite.
- `boot_retro.ps1` : mise en scène fictive de démarrage, non activée automatiquement.
- `profile_snippet.ps1` : bloc de chargement à mettre dans le profil PowerShell.
- `settings.json` et `terminal_retro_80_90.hlsl` : copies de la V2 ; seul le chemin du shader dans `settings.json` a été adapté. Si la V2 fonctionne déjà, inutile de les réinstaller.

## Installation

### Option A — installateur automatique (recommandé)

Depuis la racine du projet (ou le dossier extrait de `Terminal-Retro-V3.1.zip`) :

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

L'installateur copie les scripts, le shader et la sonnerie dans `<Documents>\WindowsPowerShell`, ajoute un bloc de chargement à votre profil PowerShell (avec sauvegarde horodatee du profil) et fusionne les réglages rétro dans `settings.json` de Windows Terminal (avec sauvegarde de premier plan). Il supporte les `settings.json` contenant des commentaires. Simulez l'installation sans rien modifier avec `-WhatIf` ; désinstallez avec `-Uninstall` (voir aussi `-RestoreSettings`, `-NoProfile`, `-TargetDir`, `-SettingsPath`, `-ProfilePath`).

### Option B — installation manuelle

1. **Sauvegardez** votre profil PowerShell et, si vous souhaitez les modifier, les réglages de Terminal. Dans le PowerShell concerné, affichez le chemin exact de votre profil :
   ```powershell
   $PROFILE
   ```
   S'il n'existe pas, créez-le sans écraser un fichier existant :
   ```powershell
   if (-not (Test-Path -LiteralPath $PROFILE)) {
       New-Item -ItemType File -Path $PROFILE -Force
   }
   ```
2. Copiez les quatre scripts `invite_retro.ps1`, `psreadline_retro.ps1`, `retro_sound.ps1` et `boot_retro.ps1` dans `<Documents>\WindowsPowerShell` (par défaut `%USERPROFILE%\Documents\WindowsPowerShell`). Le bloc fourni charge ce dossier via `$env:USERPROFILE`. Le fichier `$PROFILE` lui-même peut se trouver ailleurs : vérifiez son chemin avec `$PROFILE`.
3. Ouvrez le profil avec `notepad $PROFILE`. **Remplacez l'ancien bloc rétro V1** par tout le contenu de `profile_snippet.ps1`. Ne supprimez pas vos autres réglages. Fermez puis rouvrez l'onglet PowerShell ; une nouvelle session évite de conserver des raccourcis de l'ancienne version.
4. Si vous n'avez pas encore installé la V2 : dans Windows Terminal, ouvrez les paramètres JSON et utilisez la copie V3.1 de `settings.json` après sauvegarde. Copiez le shader au chemin indiqué par `experimental.pixelShaderPath` ou adaptez ce chemin. Le fichier fourni référence `%USERPROFILE%\Documents\WindowsPowerShell\terminal_retro_80_90.hlsl` ; si votre version de Windows Terminal ne développe pas les variables d'environnement, remplacez `%USERPROFILE%` par le chemin absolu réel. Copiez aussi `bell_retro.wav` (même règle pour `bellSound`). Installez aussi la police `PxPlus IBM VGA 9x16` si nécessaire.

Ne contournez pas la stratégie d'exécution PowerShell sans l'avoir examinée : si les scripts sont bloqués, vérifiez le message d'erreur et la stratégie de votre machine ou contactez son administrateur.

### Si seul le texte rouge apparaît

L'invite PowerShell et l'effet CRT sont deux choses distinctes : les fichiers `.ps1` configurent l'invite, tandis que Windows Terminal charge le shader `.hlsl`. Pour obtenir l'effet visuel :

1. Copiez la **nouvelle version** de `terminal_retro_80_90.hlsl` au chemin indiqué par `experimental.pixelShaderPath` dans les paramètres de Windows Terminal. Dans le fichier fourni, c'est `%USERPROFILE%\Documents\WindowsPowerShell\terminal_retro_80_90.hlsl` ; adaptez ce chemin à votre installation si besoin. Copiez aussi `bell_retro.wav` si vous utilisez le chemin `bellSound` fourni.
2. Le `settings.json` fourni a été corrigé : une virgule manquait avant `font`. Si vous préférez conserver vos paramètres actuels, sauvegardez-les et reportez-y seulement le chemin du shader et les réglages souhaités, au lieu de tout remplacer.
3. Fermez et rouvrez Windows Terminal. Avec les raccourcis du fichier fourni, `Maj+F10` active ou désactive les shaders : comparez les deux états. Le balayage, le halo et la vignette doivent être visibles dans la zone du terminal ; le shader ne transforme ni les onglets ni les bordures de la fenêtre en boîtier physique.
4. Si aucun changement n'apparaît, vérifiez le chemin et les éventuels messages d'erreur de Windows Terminal, puis essayez une version récente de Terminal et des pilotes graphiques compatibles. Le rendu et la visibilité des lignes dépendent aussi de la résolution, de la taille de la fenêtre et du matériel.

Les valeurs `SCANLINE`, `LUEUR`, `VIGNETTE` et `PHOSPHORE` au début du shader permettent d'ajuster l'intensité. Une fenêtre vide reste volontairement sombre pour conserver la lisibilité.

## Contrôles

Une suite de tests autonome est fournie dans `tests/test-retro.ps1`. Depuis la racine du projet, lancez-la dans une session de test :

```powershell
powershell -NoProfile -File .\tests\test-retro.ps1  # Windows PowerShell 5.1
pwsh -NoProfile -File .\tests\test-retro.ps1        # PowerShell 7
```

Elle vérifie la syntaxe de tous les scripts, l'invite, l'enveloppe de sonnerie, le rechargement des profils, les réglages PSReadLine, la séquence de boot, `settings.json`, la structure du shader HLSL, le parseur JSONC et l'aller-retour complet de l'installateur (installation, re-installation, désinstallation, `-WhatIf`). Elle modifie temporairement l'invite et les réglages PSReadLine de sa session, efface l'écran et simule la sonnerie : elle ne peut pas vérifier que le matériel émet réellement un son.

Chaque push déclenche aussi cette suite en intégration continue sur Windows PowerShell 5.1, PowerShell 7 (Windows) et PowerShell 7 (Linux) : consultez l'onglet **Actions** du dépôt.

Dans un nouvel onglet **PowerShell** de Windows Terminal :

1. Vérifiez l'invite et testez le BEL :
   ```powershell
   Test-RetroSounds
   ```
   Le caractère 0x07 est transmis à Terminal, dont `bellStyle` est `audible` dans les paramètres fournis. Le volume, le son et les éventuelles restrictions dépendent de Windows, de Terminal et de la sortie audio. Ce n'est pas nécessairement le son d'un haut-parleur PC d'époque.
2. Lancez une commande qui échoue :
   ```powershell
   Get-Item 'Z:\ce-dossier-n-existe-pas'
   ```
   Un BEL doit accompagner le retour à l'invite. Pour désactiver ce signal **sans désactiver les BEL émis par les programmes** : `Disable-RetroErrorBell`. Pour le réactiver : `Enable-RetroErrorBell`. L'erreur est détectée via `$?` ; elle ne couvre pas tous les cas d'échec et peut aussi signaler une annulation `Ctrl+C`.
3. Examinez PSReadLine :
   ```powershell
   Get-PSReadLineOption | Select-Object EditMode, BellStyle, PredictionSource
   ```
   Si `PredictionSource` est disponible, il doit valoir `None`. Les versions anciennes de PSReadLine ne disposent pas de la prédiction ni de toutes les mêmes options. En cas de réglage refusé, le script affiche un avertissement.
4. Rechargez le profil deux fois avec `. $PROFILE` puis retestez l'erreur : pas de double enveloppe ni de double sonnerie attendu. `Ctrl+C` doit toujours interrompre `Start-Sleep 30`.

La sonnerie **PSReadLine** (`BellStyle Audible`) est un réglage propre à PSReadLine : sa méthode sonore dépend de sa version et de l'hôte ; elle n'est pas garantie comme étant le même BEL. La touche Entrée n'est plus détournée pour jouer un bip. L'historique n'est ni limité ni effacé par cette version.

## Faux démarrage et retour arrière

- Pour voir la séquence fictive : `Show-RetroBoot`. Elle efface l'écran avant et après ; pour conserver le texte après la séquence, définissez `$global:RetroBootClearAfter = $false` avant de la lancer. Elle ne modifie ni le BIOS ni le démarrage de Windows.
- Pour l'afficher automatiquement à chaque nouvel onglet PowerShell, décommentez la dernière ligne du bloc ajouté au profil. L'ouverture de chaque onglet sera retardée et son écran effacé.
- Pour revenir à votre configuration précédente : retirez le bloc V3 du profil, restaurez votre sauvegarde si nécessaire, puis ouvrez un nouvel onglet. `Disable-RetroErrorBell` ne restaure que l'invite entourée, pas les options PSReadLine.

## Déinstallation

Avec l'installateur (méthode recommandée) :

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall               # retire le bloc du profil, les fichiers, et les réglages encore à notre empreinte
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall -RestoreSettings  # en plus : restaure settings.json depuis la sauvegarde d'origine
```

Sans l'installateur : retirez le bloc V3 entre les marqueurs (ou de `profile_snippet.ps1`) de votre `$PROFILE`, supprimez les fichiers copiés, et restaurez votre sauvegarde de `settings.json` si vous en avez une. Les sauvegardes créées portent le suffixe `.retro-backup-<date>`.

## Limites et compatibilité

- `EditMode Windows` réinitialise les raccourcis personnalisés PSReadLine. Définissez vos raccourcis souhaités **après** ce bloc. Si un autre outil redéfinit `prompt` après ce bloc, le signal d'erreur ne l'entourera plus ; ne réactivez l'enveloppe qu'après avoir désactivé l'ancienne avec `Disable-RetroErrorBell`.
- Les réglages PowerShell n'affectent pas `cmd.exe`. La palette V2 limite les couleurs du *scheme*, mais les applications qui émettent des couleurs directes et les effets du shader peuvent produire d'autres couleurs à l'écran. La grille simulée 720×400 ne garantit pas que chaque cellule de texte corresponde exactement à une cellule VGA après redimensionnement.
- Les scripts ont été analysés syntaxiquement et testés partiellement sous PowerShell 7.5 sur Linux. Le fonctionnement réel sous Windows Terminal, Windows PowerShell 5.1, PSReadLine 1.x et le son sur votre matériel **restent à vérifier**.

Références : [options PSReadLine](https://learn.microsoft.com/en-us/powershell/module/psreadline/set-psreadlineoption) ; [sonnerie Windows Terminal](https://learn.microsoft.com/en-us/windows/terminal/customize-settings/profile-advanced).

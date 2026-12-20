# Changelog

Les modifications notables du projet suivent [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).
Numérotation sémantique : le numéro de version apparaît dans le nom de l'archive `Terminal-Retro-*.zip`.

## [3.1.0] — 2026-12-20

### Ajouté

- **`install.ps1` + `retro-install-common.ps1`** : installateur automatisé —
  copie des fichiers, bloc de profil PowerShell entre marqueurs (idempotent,
  avec sauvegarde horodatee du profil), fusion des réglages Windows Terminal
  avec sauvegarde de premier plan, support JSONC (commentaires, URLs,
  virgules de fin), fichier d'état, désinstallation prudente ou intégrale
  (`-RestoreSettings`), simulation `-WhatIf`.
- **Intégration continue** (`.github/workflows/ci.yml`) : la suite de tests
  s'exécute sur Windows PowerShell 5.1, PowerShell 7 (Windows) et
  PowerShell 7 (Linux), plus un contrôle d'hygiène du dépôt (JSON valide,
  ASCII pur pour les `.ps1`/`.hlsl`, pas de clé API, pas de fichier hors sujet).
- **Tests étendus** (`tests/test-retro.ps1`) : validation de `settings.json`,
  contrôles structurels du shader HLSL, tests unitaires du parseur JSONC, et
  aller-retour complet de l'installateur (installation, re-installation,
  exécution du profil installé, désinstallation, restauration, `-WhatIf`).
- **Documentation** : nouveau `README.md` bilingue, `CHANGELOG.md`,
  `CONTRIBUTING.md`, `LICENSE` (MIT).
- **`.gitattributes`** : normalisation `text=auto`, marqueurs binaires.

### Modifié

- **`settings.json`** : chemins en `%USERPROFILE%\\Documents\\WindowsPowerShell\\...`
  (plus de chemin personnel codé en dur), tabulations remplacées par des
  espaces, raccourci `Maj+F10` (bascule des shaders) ajouté aussi dans
  `actions`.
- **`LISEZMOI_V3.md`** : l'installation par installateur est documentée en
  premier, chemins mis à jour.

### Corrigé

- **Shader** : `WARMUP` désactivé par défaut. La variable `Time` de Windows
  Terminal boucle toutes les 1000 secondes (source : `BackendD3D.cpp` de
  microsoft/terminal) ; le flash d'allumage rejouait périodiquement toutes
  les ~17 minutes. Les effets périodiques (`FLICKER`, `ROLL`) utilisent
  `frac()` et sont insensibles.

### Supprimé (hors sujet du projet terminal)

- `météo.py` — script météo sans rapport avec le terminal, qui contenait
  **une clé API OpenWeatherMap en clair dans l'historique Git**. La clé doit
  être révoquée côté OpenWeatherMap (voir le README de la PR) ; elle reste
  dans les anciens commits.
- `Simulateur-V2.zip` (labo VLAN), `Five Golden Rules - Rythme.ppsx`
  (présentation).

## [3.0.0] — précédemment (LISEZMOI_V3.md)

- Invite DOS `[USER]`/`[ADMIN]`, sonnerie BEL + signal d'erreur optionnel,
  PSReadLine épuré, faux boot `Show-RetroBoot`, shader CRT V2
  (pixelisation 720×400, scanlines alignées, grille d'ouverture), palette
  « CRT Rouge MDA », suite de tests autonome.

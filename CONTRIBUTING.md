# Contribuer au Terminal Retro

Merci de votre intérêt ! Le projet vise un terminal rétro **fiable et distribuable** : chaque changement passe par la CI.

## Rapide

1. Branchez, modifiez, puis lancez la suite de tests **avant** de pousser :
   ```powershell
   pwsh -NoProfile -File .\tests\test-retro.ps1
   ```
2. Ouvrez une PR : GitHub Actions exécute la suite sur Windows PowerShell 5.1, PowerShell 7 (Windows) et PowerShell 7 (Linux). La PR doit être au vert.
3. Décrivez le *pourquoi* du changement et comment vous l'avez testé.

## Règles du dépôt

- **ASCII uniquement** dans les `.ps1` et le `.hlsl` (compatibilité Windows PowerShell 5.1 sans BOM) — la CI le vérifie. La documentation (`.md`) est en UTF-8.
- **Aucune clé, aucun secret** en clair (la CI le vérifie). Les fichiers hors sujet (présentations, labs réseau, scripts sans rapport) sont exclus à vie.
- `settings.json` doit rester un JSON valide sans BOM ni tabulation, avec des chemins portables (`%USERPROFILE%`).
- Ne cassez pas l'idempotence de l'installateur : tout nouveau réglage appliqué doit être retirable par `-Uninstall`.
- Conservez la compatibilité 5.1 : pas d'opérateur ternaire, pas de `??`, pas de `ForEach-Object -Parallel`, attention aux tableaux en lecture seule issus de `ConvertFrom-Json`.

## Structure

Voir l'arborescence du [README](README.md#arborescence). Le détail d'usage est dans [LISEZMOI_V3.md](LISEZMOI_V3.md), l'historique dans [CHANGELOG.md](CHANGELOG.md).

# Mini-projet Linux — Chapitre 12 (12.3 Livrables et évaluation)

**Étudiant :** Bougaidan Monssef (monôme)  
**Date :** 21 décembre 2026  

## Contenu du dépôt
- `creer_comptes.sh` : script commenté de création idempotente des groupes, comptes utilisateurs, répertoires SGID (`2770`), mots de passe et `chage -d 0` (avec support du mode simulation `-n`).
- `sauvegarde_homes.sh` : script commenté de sauvegarde compressée (`tar.gz`) avec journalisation et rotation.
- `etudiants.csv` : jeu de données de test.
- `rapport_mini_projet_linux.docx` : rapport (≤ 4 pages) avec captures, planification `cron`, sortie `shellcheck` et difficultés rencontrées.

## Utilisation rapide
```bash
# Simulation (aucune modification ni écriture de log)
sudo ./creer_comptes.sh -n etudiants.csv

# Création effective
sudo ./creer_comptes.sh etudiants.csv

# Sauvegarde manuelle
sudo ./sauvegarde_homes.sh

# Vérification statique
shellcheck creer_comptes.sh sauvegarde_homes.sh

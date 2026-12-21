
# Mini-projet Linux — Script Administration

**Étudiant :** Bougaidan Monssef (monôme)  
**Filière :** LST-IDAI, S5 — Système Linux (1/2 module)  
**Date :** 21 décembre 2026

Automatisation de l'administration des comptes étudiants (création idempotente, répertoires partagés SGID, journalisation, mode simulation), sauvegarde compressée avec rotation des 7 dernières archives, et suppression sécurisée avec archivage préalable (bonus).

---

## Contenu du dépôt

| Fichier | Rôle |
| --- | --- |
| `creer_comptes.sh` | Création idempotente des groupes, comptes utilisateurs, dossiers SGID (`2770`), mots de passe aléatoires, `chage -d 0`, journalisation et mode simulation (`-n`). |
| `sauvegarde_homes.sh` | Sauvegarde compressée (`.tar.gz`) des répertoires personnels avec droits `600`, journalisation et rotation/rétention. |
| `sauvegarde_etudiants.sh` | Sauvegarde dédiée des données étudiants dans `/var/backups/etudiants/` avec conservation des 7 dernières archives (`find` + `sort` + `awk`), gestion d'erreurs et journalisation. |
| `supprimer_comptes.sh` | **Bonus :** archive `/home/<login>` (`600`) avant `userdel -r`, avec support `-n` (dry-run), `-h` (aide) et bilan (`supprimes`, `ignores`, `erreurs`). |
| `etudiants.csv` | Jeu de données de test au format `;` (`login;nom;prenom;groupe`). |
| `rapport_mini_projet_linux.pdf` | Rapport technique (≤ 4 pages) : architecture, captures, planification `cron`, sorties `shellcheck` et difficultés rencontrées. |

---

## Format du fichier CSV

Délimiteur `;`, en-tête optionnel, lignes vides et fins de ligne CRLF (`\r\n`) tolérées :

```csv
login;nom;prenom;groupe
salaoui;Alaoui;Sara;gi1
ybenali;Benali;Youssef;gi1
achraibi;Chraibi;Amine;gi2
sidrissi;Idrissi;Salma;gi2
otazi;Tazi;Omar;gi1

```

---

## Utilisation rapide

Toutes les opérations système exigent les droits `root` (`sudo`).

```bash
chmod +x *.sh

# 1. Vérification statique (syntaxe + ShellCheck)
bash -n creer_comptes.sh sauvegarde_homes.sh sauvegarde_etudiants.sh supprimer_comptes.sh
shellcheck creer_comptes.sh sauvegarde_homes.sh sauvegarde_etudiants.sh supprimer_comptes.sh

# 2. Création de comptes (simulation puis exécution)
sudo ./creer_comptes.sh -n etudiants.csv
sudo ./creer_comptes.sh etudiants.csv

# 3. Sauvegardes
sudo ./sauvegarde_homes.sh
sudo ./sauvegarde_etudiants.sh

# 4. Bonus : aide, simulation et suppression avec archivage
./supprimer_comptes.sh -h
sudo ./supprimer_comptes.sh -n etudiants.csv
sudo ./supprimer_comptes.sh etudiants.csv

```

---

## Planification `cron` (exemple)

Sauvegarde quotidienne à 02:00 (à adapter selon la politique de rétention du cours) :

```cron
0 2 * * * /root/scripts/sauvegarde_homes.sh

```

---

## Sécurité et robustesse

* Mode strict `set -euo pipefail` et guillemetage systématique des variables.
* Contrôle des privilèges `root` et validation des arguments / chemins CSV.
* Nettoyage des retours chariot (`\r`), gestion des doublons/comptes existants (`SKIP`) et compteurs de bilan.
* Archives et journaux sensibles protégés (`chmod 600`, propriétaire `root:root`).

---

## Notes

* `sauvegarde_etudiants.sh` conserve automatiquement les **7 archives les plus récentes** (`etudiants_*.tar.gz`) dans `/var/backups/etudiants/`.
* Si l'accès réseau Git est indisponible depuis WSL, mettez à jour `README.md` via l'interface GitHub puis resynchronisez votre copie locale avec `git fetch origin && git reset --hard origin/main`.


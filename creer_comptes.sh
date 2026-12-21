#!/usr/bin/env bash
set -euo pipefail

LOG_FILE="/var/log/creer_comptes.log"
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: creer_comptes.sh [-n] [-h] <fichier_etudiants.csv>

Cree de maniere idempotente les groupes, repertoires SGID (2770) et comptes
etudiants listes dans un CSV (separateur ';').

Options:
  -n    Mode simulation (dry-run) : affiche les actions sans modifier le systeme.
  -h    Affiche cette aide detaillee et quitte.
EOF
}

log_msg() {
  local line
  line="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
  if [[ "$DRY_RUN" -eq 0 && -w "$(dirname "$LOG_FILE")" ]]; then
    printf '%s\n' "$line" | tee -a "$LOG_FILE"
  else
    printf '%s\n' "$line"
  fi
}

generate_password() {
  local chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
  local pass="" i idx
  for ((i = 0; i < 14; i++)); do
    idx=$((RANDOM % ${#chars}))
    pass+="${chars:idx:1}"
  done
  printf '%s\n' "$pass"
}

while getopts ":nh" opt; do
  case "$opt" in
    n) DRY_RUN=1 ;;
    h)
      usage
      exit 0
      ;;
    \?)
      echo "Option invalide : -$OPTARG" >&2
      usage >&2
      exit 1
      ;;
  esac
done
shift $((OPTIND - 1))

if [[ "$#" -ne 1 ]]; then
  usage >&2
  exit 1
fi

csv_file="$1"
if [[ ! -f "$csv_file" || ! -r "$csv_file" ]]; then
  echo "Erreur : fichier CSV introuvable ou illisible : $csv_file" >&2
  exit 1
fi

if [[ "$DRY_RUN" -eq 0 && "${EUID}" -ne 0 ]]; then
  echo "Erreur : ce script necessite les droits root (sudo)." >&2
  exit 1
fi

if [[ "$DRY_RUN" -eq 0 ]]; then
  mkdir -p "$(dirname "$LOG_FILE")"
  touch "$LOG_FILE"
  chown root:root "$LOG_FILE"
  chmod 600 "$LOG_FILE"
fi

crees=0
ignores=0
erreurs=0

while IFS=';' read -r login nom prenom groupe || [[ -n "${login:-}" ]]; do
  # Nettoyer les retours chariot CRLF et espaces superflus
  login="${login//$'\r'/}"
  nom="${nom//$'\r'/}"
  prenom="${prenom//$'\r'/}"
  groupe="${groupe//$'\r'/}"

  login="${login#"${login%%[![:space:]]*}"}"
  login="${login%"${login##*[![:space:]]}"}"
  groupe="${groupe#"${groupe%%[![:space:]]*}"}"
  groupe="${groupe%"${groupe##*[![:space:]]}"}"

  # Ignorer lignes vides, commentaires ou en-tete
  if [[ -z "$login" || "$login" == \#* || "$login" == "login" ]]; then
    continue
  fi

  if [[ -z "$groupe" ]]; then
    log_msg "ERREUR groupe manquant pour : $login"
    erreurs=$((erreurs + 1))
    continue
  fi

  if id "$login" >/dev/null 2>&1; then
    log_msg "SKIP utilisateur existant : $login"
    ignores=$((ignores + 1))
    continue
  fi

  groupe_dir="/srv/groupes/$groupe"
  home_dir="/home/$login"

  if [[ "$DRY_RUN" -eq 1 ]]; then
    log_msg "DRY-RUN creation prevue : $login (groupe=$groupe, dossier=$groupe_dir, home=$home_dir)"
    continue
  fi

  if ! getent group "$groupe" >/dev/null 2>&1; then
    groupadd "$groupe"
    log_msg "OK creation groupe : $groupe"
  fi

  mkdir -p "$groupe_dir"
  chown "root:$groupe" "$groupe_dir"
  chmod 2770 "$groupe_dir"

  full_name="${prenom:+$prenom }${nom}"
  useradd -m -s /bin/bash -c "$full_name" -g "$groupe" "$login"

  mdp="$(generate_password)"
  printf '%s:%s\n' "$login" "$mdp" | chpasswd
  chage -d 0 "$login"

  log_msg "OK creation utilisateur : $login (groupe=$groupe)"
  crees=$((crees + 1))
done < "$csv_file"

log_msg "Bilan : crees=$crees, ignores=$ignores, erreurs=$erreurs"

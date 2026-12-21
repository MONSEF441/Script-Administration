#!/usr/bin/env bash
set -euo pipefail

DRY_RUN=0
LOG_FILE="/var/log/creer_comptes.log"
CRED_FILE="/root/comptes_etudiants.txt"

usage() {
  echo "Usage: $0 [-n] <fichier_etudiants.csv>" >&2
}

while getopts "n" opt; do
  case "$opt" in
    n) DRY_RUN=1 ;;
    *) usage; exit 2 ;;
  esac
done
shift $((OPTIND - 1))

if [ "$(id -u)" -ne 0 ]; then
  echo "Erreur : droits root requis." >&2
  exit 1
fi

CSV_FILE="${1:-}"
if [ -z "$CSV_FILE" ] || [ ! -f "$CSV_FILE" ]; then
  usage
  exit 2
fi

crees=0
ignores=0
erreurs=0

log_msg() {
  local line
  line="[$(date '+%Y-%m-%d %H:%M:%S')] $1"
  echo "$line"
  if [ "$DRY_RUN" -eq 0 ]; then
    echo "$line" >> "$LOG_FILE"
  fi
}

generate_password() {
  tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 14
}

if [ "$DRY_RUN" -eq 0 ]; then
  mkdir -p "$(dirname "$LOG_FILE")" "$(dirname "$CRED_FILE")"
  touch "$LOG_FILE" "$CRED_FILE"
  chown root:root "$LOG_FILE" "$CRED_FILE"
  chmod 600 "$LOG_FILE" "$CRED_FILE"
fi

while IFS=';' read -r login nom prenom groupe || [ -n "$login" ]; do
  login="${login//$'\r'/}"
  nom="${nom//$'\r'/}"
  prenom="${prenom//$'\r'/}"
  groupe="${groupe//$'\r'/}"

  [ -z "$login" ] && continue
  [ "$login" = "login" ] && continue

  if id "$login" >/dev/null 2>&1; then
    ignores=$((ignores + 1))
    log_msg "SKIP utilisateur existant : $login"
    continue
  fi

  if [ -z "$groupe" ]; then
    erreurs=$((erreurs + 1))
    log_msg "ERR groupe manquant pour : $login"
    continue
  fi

  if [ "$DRY_RUN" -eq 1 ]; then
    log_msg "DRY-RUN creation prevue : $login (groupe=$groupe, dossier=/srv/groupes/$groupe, home=/home/$login)"
    continue
  fi

  if ! getent group "$groupe" >/dev/null 2>&1; then
    if ! groupadd "$groupe"; then
      erreurs=$((erreurs + 1))
      log_msg "ERR creation groupe : $groupe ($login)"
      continue
    fi
  fi

  mkdir -p "/srv/groupes/$groupe"
  chown "root:$groupe" "/srv/groupes/$groupe"
  chmod 2770 "/srv/groupes/$groupe"

  if ! useradd -m -s /bin/bash -c "$prenom $nom" -g "$groupe" "$login"; then
    erreurs=$((erreurs + 1))
    log_msg "ERR creation utilisateur : $login"
    continue
  fi

  mdp="$(generate_password)"
  if ! printf '%s:%s\n' "$login" "$mdp" | chpasswd; then
    erreurs=$((erreurs + 1))
    log_msg "ERR definition mot de passe : $login"
    continue
  fi

  chage -d 0 "$login"
  chmod 700 "/home/$login"
  printf '%s;%s\n' "$login" "$mdp" >> "$CRED_FILE"

  crees=$((crees + 1))
  log_msg "OK creation utilisateur : $login (groupe=$groupe)"
done < "$CSV_FILE"

echo "Bilan : crees=$crees, ignores=$ignores, erreurs=$erreurs"

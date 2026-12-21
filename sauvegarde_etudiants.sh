#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR="/var/backups/etudiants"
LOG_FILE="/var/log/sauvegarde_etudiants.log"
STAMP="$(date '+%Y-%m-%d_%H-%M')"
ARCHIVE="$BACKUP_DIR/etudiants_$STAMP.tar.gz"

if [ "$(id -u)" -ne 0 ]; then
  echo "Erreur : droits root requis." >&2
  exit 1
fi

mkdir -p "$BACKUP_DIR" "$(dirname "$LOG_FILE")"
chown root:root "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"

TARGETS=()
for u in salaoui ybenali achraibi sidrissi otazi; do
  [ -d "/home/$u" ] && TARGETS+=("/home/$u")
done
[ -d "/srv/groupes" ] && TARGETS+=("/srv/groupes")

if [ "${#TARGETS[@]}" -eq 0 ]; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERR aucun repertoire a sauvegarder" | tee -a "$LOG_FILE" >&2
  exit 1
fi

if tar -czf "$ARCHIVE" "${TARGETS[@]}" 2>>"$LOG_FILE"; then
  chmod 600 "$ARCHIVE"

  # Garder uniquement les 7 archives les plus recentes (sans SC2012)
  mapfile -t old_archives < <(
    find "$BACKUP_DIR" -maxdepth 1 -type f -name 'etudiants_*.tar.gz' -printf '%T@ %p\n' \
      | sort -nr \
      | awk 'NR > 7 { sub(/^[^ ]+ /, ""); print }'
  )
  if [ "${#old_archives[@]}" -gt 0 ]; then
    rm -f -- "${old_archives[@]}"
  fi

  echo "[$(date '+%Y-%m-%d %H:%M:%S')] OK sauvegarde : $ARCHIVE" | tee -a "$LOG_FILE"
else
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERR echec sauvegarde : $ARCHIVE" | tee -a "$LOG_FILE" >&2
  exit 1
fi

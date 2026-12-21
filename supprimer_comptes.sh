cd ~/projet_linux   # or: cd ~/final_check

cat <<'EOF' > supprimer_comptes.sh
#!/usr/bin/env bash
set -euo pipefail

DRY_RUN=0
LOG_FILE="/var/log/supprimer_comptes.log"
ARCHIVE_DIR="/var/backups/etudiants"

usage() {
  cat <<'USAGE'
Usage: supprimer_comptes.sh [-n] [-h] <fichier_etudiants.csv>

Supprime les comptes etudiants listes dans un CSV (separateur ';')
apres archivage de leur repertoire personnel.

Options:
  -n    Mode simulation (dry-run) : affiche les actions sans modifier le systeme.
  -h    Affiche cette aide detaillee et quitte.
USAGE
}

log_msg() {
  local level="$1"
  local msg="$2"
  local ts
  ts="$(date '+%Y-%m-%d %H:%M:%S')"
  printf '[%s] %s : %s\n' "$ts" "$level" "$msg" | tee -a "$LOG_FILE" >/dev/null
}

while getopts ":nh" opt; do
  case "$opt" in
    n) DRY_RUN=1 ;;
    h)
      usage
      exit 0
      ;;
    \?)
      usage >&2
      exit 2
      ;;
  esac
done
shift $((OPTIND - 1))

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "Erreur : droits root requis." >&2
  exit 1
fi

if [[ $# -ne 1 || ! -f "$1" ]]; then
  usage >&2
  exit 2
fi

CSV_FILE="$1"

mkdir -p "$(dirname "$LOG_FILE")" "$ARCHIVE_DIR"
chown root:root "$ARCHIVE_DIR"
chmod 700 "$ARCHIVE_DIR"
touch "$LOG_FILE"
chmod 600 "$LOG_FILE"

supprimes=0
ignores=0
erreurs=0

line_num=0
while IFS=';' read -r login _nom _prenom _groupe || [[ -n "${login:-}" ]]; do
  line_num=$((line_num + 1))
  login="${login//$'\r'/}"
  login="${login#"${login%%[![:space:]]*}"}"
  login="${login%"${login##*[![:space:]]}"}"

  if [[ "$line_num" -eq 1 && "$login" == "login" ]]; then
    continue
  fi
  if [[ -z "$login" ]]; then
    continue
  fi

  if ! id "$login" >/dev/null 2>&1; then
    log_msg "SKIP" "utilisateur inexistant : $login"
    ignores=$((ignores + 1))
    continue
  fi

  home_dir="$(getent passwd "$login" | cut -d: -f6)"
  stamp="$(date '+%Y-%m-%d_%H-%M-%S')"
  archive_path="${ARCHIVE_DIR}/home_${login}_${stamp}.tar.gz"

  if [[ "$DRY_RUN" -eq 1 ]]; then
    log_msg "DRY-RUN" "archivage prevu $home_dir -> $archive_path puis suppression de $login"
    continue
  fi

  if [[ -n "$home_dir" && -d "$home_dir" ]]; then
    if ! tar -czf "$archive_path" "$home_dir"; then
      log_msg "ERR" "echec archivage : $login ($home_dir)"
      erreurs=$((erreurs + 1))
      continue
    fi
    chmod 600 "$archive_path"
  fi

  pkill -u "$login" 2>/dev/null || true

  if userdel -r "$login" 2>/dev/null; then
    log_msg "OK" "supprime : $login (archive=$archive_path)"
    supprimes=$((supprimes + 1))
  else
    log_msg "ERR" "echec suppression : $login"
    erreurs=$((erreurs + 1))
  fi
done < "$CSV_FILE"

echo "Bilan : supprimes=$supprimes, ignores=$ignores, erreurs=$erreurs"
EOF

chmod +x supprimer_comptes.sh
bash -n supprimer_comptes.sh
shellcheck supprimer_comptes.sh
./supprimer_comptes.sh -h
sudo ./supprimer_comptes.sh -n etudiants.csv

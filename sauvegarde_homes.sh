#!/bin/bash

set -Eeuo pipefail

BACKUP_DIR="/var/backups/etudiants"
LOG_FILE="/var/log/sauvegarde_homes.log"
DATE=$(date +"%Y%m%d_%H%M%S")
ARCHIVE="$BACKUP_DIR/sauvegarde_$DATE.tar.gz"

if [[ $EUID -ne 0 ]]; then
    echo "Erreur : ce script doit être exécuté avec sudo."
    exit 1
fi

mkdir -p "$BACKUP_DIR"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

DOSSIERS=()

if [[ -d /home ]]; then
    DOSSIERS+=("home")
fi

if [[ -d /srv/groupes ]]; then
    DOSSIERS+=("srv/groupes")
else
    log "Attention : /srv/groupes n'existe pas encore."
fi

log "Début de la sauvegarde."

if tar --ignore-failed-read \
    --exclude='home/*/.cache' \
    --exclude='home/*/snap/firefox/common/.cache' \
    -czf "$ARCHIVE" -C / "${DOSSIERS[@]}"; then

    log "Sauvegarde réussie : $ARCHIVE"
else
    log "Erreur pendant la sauvegarde."
    exit 1
fi

find "$BACKUP_DIR" -maxdepth 1 -type f -name "sauvegarde_*.tar.gz" \
    -printf '%T@ %p\n' | sort -nr | tail -n +8 |
    cut -d' ' -f2- |
    while IFS= read -r ancien; do
        rm -f -- "$ancien"
        log "Ancienne sauvegarde supprimée : $ancien"
    done

log "Fin du script."

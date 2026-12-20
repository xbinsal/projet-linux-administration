#!/bin/bash

set -Eeuo pipefail

CSV="etudiants.csv"
BACKUP_DIR="/var/backups/etudiants/suppressions"
LOG_FILE="/var/log/supprimer_comptes.log"
SIMULATION=false

if [[ $EUID -ne 0 ]]; then
    echo "Erreur : exécutez ce script avec sudo."
    exit 1
fi

if [[ "${1:-}" == "-n" ]]; then
    SIMULATION=true
elif [[ $# -gt 0 ]]; then
    echo "Utilisation : sudo ./supprimer_comptes.sh [-n]"
    exit 1
fi

if [[ ! -f "$CSV" ]]; then
    echo "Erreur : fichier $CSV introuvable."
    exit 1
fi

mkdir -p "$BACKUP_DIR"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

while IFS=';' read -r login _; do

    [[ "$login" == "login" ]] && continue
    [[ -z "$login" ]] && continue

    if ! [[ "$login" =~ ^[a-z_][a-z0-9_-]*[$]?$ ]]; then
        log "Identifiant invalide ignoré : $login"
        continue
    fi

    if ! id "$login" &>/dev/null; then
        log "Compte inexistant : $login"
        continue
    fi

    HOME_DIR=$(getent passwd "$login" | cut -d: -f6)

    if [[ -z "$HOME_DIR" || ! -d "$HOME_DIR" ]]; then
        log "Dossier personnel introuvable pour $login. Suppression annulée."
        continue
    fi

    DATE=$(date +"%Y%m%d_%H%M%S")
    ARCHIVE="$BACKUP_DIR/${login}_${DATE}.tar.gz"

    if [[ "$SIMULATION" == true ]]; then
        log "[SIMULATION] Sauvegarde puis suppression prévues pour : $login"
        continue
    fi

    if tar -czf "$ARCHIVE" -C "$(dirname "$HOME_DIR")" "$(basename "$HOME_DIR")"; then
        log "Sauvegarde créée : $ARCHIVE"
    else
        log "Échec de sauvegarde pour $login. Suppression annulée."
        continue
    fi

    read -r -p "Confirmer la suppression du compte $login ? (oui/non) : " reponse

    if [[ "$reponse" == "oui" ]]; then
        if userdel "$login"; then
            log "Compte supprimé : $login"
        else
            log "Erreur pendant la suppression de $login"
        fi
    else
        log "Suppression annulée pour $login"
    fi

done < "$CSV"

log "Fin du script."

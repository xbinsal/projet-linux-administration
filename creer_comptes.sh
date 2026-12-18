#!/usr/bin/env bash
set -euo pipefail

LOG_FILE="/var/log/creer_comptes.log"
PASS_FILE="/root/identifiants_initiaux.csv"
GROUP_BASE_DIR="/srv/groupes"

SIMULATION=0
CREATED=0
IGNORED=0
ERRORS=0

# --- Fonctions ---

usage() {
    cat <<EOF
Usage: $0 [-n] [-h] <fichier_etudiants.csv>

Options:
  -n    Mode simulation (affiche les actions sans modifier le système)
  -h    Affiche cette aide détaillée

Format attendu du CSV (séparateur ';'):
  login;nom;prenom;groupe
EOF
}

log_msg() {
    local niveau="$1"
    local message="$2"
    local horodatage
    horodatage=$(date '+%Y-%m-%d %H:%M:%S')
    if [[ "$SIMULATION" -eq 0 ]]; then
        echo "[$horodatage] [$niveau] $message" >> "$LOG_FILE"
    fi
}

cleanup_value() {
    local val="$1"
    # Supprime les retours chariot Windows (\r) et espaces en début/fin
    val="${val%$'\r'}"
    val="${val#"${val%%[![:space:]]*}"}"
    val="${val%"${val##*[![:space:]]}"}"
    printf '%s' "$val"
}

preparer_repertoire_groupe() {
    local groupe="$1"
    local dir_groupe="${GROUP_BASE_DIR}/${groupe}"

    if [[ ! -d "$dir_groupe" ]]; then
        if [[ "$SIMULATION" -eq 1 ]]; then
            echo "[SIMULATION] mkdir -p \"$dir_groupe\" && chown root:\"$groupe\" \"$dir_groupe\" && chmod 2770 \"$dir_groupe\""
        else
            mkdir -p "$dir_groupe"
            chown "root:${groupe}" "$dir_groupe"
            # 2770 : rwx pour propriétaire et groupe, SGID activé (2), aucun accès pour les autres (0)
            chmod 2770 "$dir_groupe"
            log_msg "INFO" "Répertoire partagé créé : $dir_groupe (SGID, 2770)"
        fi
    fi
}

# --- Gestion des options ---

while [[ $# -gt 0 ]]; do
    case "$1" in
        -n)
            SIMULATION=1
            shift
            ;;
        -h)
            usage
            exit 0
            ;;
        --)
            shift
            break
            ;;
        -*)
            echo "Erreur : Option inconnue $1" >&2
            usage >&2
            exit 2
            ;;
        *)
            break
            ;;
    esac
done

# --- Vérifications initiales ---

if [[ "$EUID" -ne 0 ]]; then
    echo "Erreur : Ce script doit être exécuté avec les droits root (sudo)." >&2
    exit 1
fi

if [[ $# -ne 1 ]]; then
    echo "Erreur : Veuillez fournir le chemin du fichier CSV." >&2
    usage >&2
    exit 2
fi

CSV_FILE="$1"

if [[ ! -f "$CSV_FILE" || ! -r "$CSV_FILE" ]]; then
    echo "Erreur : Le fichier '$CSV_FILE' n'existe pas ou n'est pas lisible." >&2
    usage >&2
    exit 2
fi

# Initialisation des fichiers (en mode réel uniquement)
if [[ "$SIMULATION" -eq 0 ]]; then
    touch "$LOG_FILE"
    chmod 640 "$LOG_FILE"
    mkdir -p "$GROUP_BASE_DIR"

    if [[ ! -f "$PASS_FILE" ]]; then
        echo "login;mot_de_passe" > "$PASS_FILE"
    fi
    chmod 600 "$PASS_FILE"
    log_msg "INFO" "=== Début du traitement de $CSV_FILE ==="
else
    echo "=== MODE SIMULATION ACTIVÉ (aucune modification ne sera effectuée) ==="
fi

# --- Lecture et traitement du CSV ---

first_line=1
while IFS=';' read -r raw_login raw_nom raw_prenom raw_groupe || [[ -n "${raw_login:-}" ]]; do
    # Ignorer l'en-tête
    if [[ "$first_line" -eq 1 ]]; then
        first_line=0
        continue
    fi

    login=$(cleanup_value "${raw_login:-}")
    nom=$(cleanup_value "${raw_nom:-}")
    prenom=$(cleanup_value "${raw_prenom:-}")
    groupe=$(cleanup_value "${raw_groupe:-}")

    # Ignorer les lignes vides
    if [[ -z "$login" && -z "$nom" && -z "$prenom" && -z "$groupe" ]]; then
        continue
    fi

    # Vérifier que tous les champs sont présents
    if [[ -z "$login" || -z "$nom" || -z "$prenom" || -z "$groupe" ]]; then
        echo "[ERREUR] Ligne incomplète ignorée : '$login;$nom;$prenom;$groupe'" >&2
        log_msg "ERROR" "Ligne incomplète : '$login;$nom;$prenom;$groupe'"
        ERRORS=$((ERRORS + 1))
        continue
    fi

    # Bonus : Vérifier le format du login (minuscules et chiffres, 3 à 16 caractères)
    if [[ ! "$login" =~ ^[a-z0-9]{3,16}$ ]]; then
        echo "[ERREUR] Format de login invalide : '$login' (attendu: [a-z0-9]{3,16})" >&2
        log_msg "ERROR" "Format de login invalide : '$login'"
        ERRORS=$((ERRORS + 1))
        continue
    fi

    # 1. Créer le groupe s'il n'existe pas
    if ! getent group "$groupe" >/dev/null 2>&1; then
        if [[ "$SIMULATION" -eq 1 ]]; then
            echo "[SIMULATION] groupadd \"$groupe\""
        else
            groupadd "$groupe"
            log_msg "INFO" "Groupe créé : $groupe"
        fi
    fi

    # 2. Créer/configurer le répertoire partagé du groupe (Partie B)
    preparer_repertoire_groupe "$groupe"

    # 3. Vérifier si l'utilisateur existe déjà
    if id "$login" &>/dev/null; then
        echo "[IGNORÉ] L'utilisateur '$login' existe déjà."
        log_msg "WARN" "Compte déjà existant, ignoré : $login"
        IGNORED=$((IGNORED + 1))
        continue
    fi

    # 4. Créer le compte utilisateur
    if [[ "$SIMULATION" -eq 1 ]]; then
        echo "[SIMULATION] useradd -m -s /bin/bash -c \"$prenom $nom\" -g \"$groupe\" \"$login\""
        echo "[SIMULATION] chpasswd (mot de passe aléatoire) + chage -d 0 \"$login\" + chmod 700 \"/home/$login\""
        CREATED=$((CREATED + 1))
    else
        if useradd -m -s /bin/bash -c "$prenom $nom" -g "$groupe" "$login" 2>/dev/null; then
    if password=$(openssl rand -base64 12) \
       && echo "${login}:${password}" | chpasswd \
       && chage -d 0 "$login" \
       && chmod 700 "/home/${login}"; then
        # Sauvegarde du secret (jamais dans le journal !)
        echo "${login};${password}" >> "$PASS_FILE"
        log_msg "INFO" "Compte créé : $login (groupe: $groupe)"
        echo "[CRÉÉ] $login ($prenom $nom) -> groupe $groupe"
        CREATED=$((CREATED + 1))
    else
        echo "[ERREUR] Échec de configuration du mot de passe/droits pour '$login'." >&2
        log_msg "ERROR" "Échec mot de passe/droits pour : $login"
        ERRORS=$((ERRORS + 1))
        continue
    fi
else
    echo "[ERREUR] Échec de la création du compte '$login'." >&2
    log_msg "ERROR" "Échec useradd pour : $login"
    ERRORS=$((ERRORS + 1))
    continue
fi

        # Sauvegarde du secret (jamais dans le journal !)
        echo "${login};${password}" >> "$PASS_FILE"
        log_msg "INFO" "Compte créé : $login (groupe: $groupe)"
        echo "[CRÉÉ] $login ($prenom $nom) -> groupe $groupe"
        CREATED=$((CREATED + 1))
    fi

done < "$CSV_FILE"

# --- Bilan final ---

if [[ "$SIMULATION" -eq 0 ]]; then
    log_msg "INFO" "=== Fin du traitement | Créés: $CREATED | Ignorés: $IGNORED | Erreurs: $ERRORS ==="
fi

echo ""
echo "===== BILAN ====="
echo "Comptes créés   : $CREATED"
echo "Comptes ignorés : $IGNORED"
echo "Erreurs         : $ERRORS"
if [[ "$SIMULATION" -eq 0 ]]; then
    echo "Journal         : $LOG_FILE"
    echo "Identifiants    : $PASS_FILE (chmod 600)"
fi

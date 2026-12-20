# Projet Linux – Administration système

## 1. Présentation du projet

Ce projet consiste à automatiser plusieurs tâches d'administration système sous Linux à l'aide de scripts Bash.

L'objectif est de faciliter la gestion des comptes étudiants, des groupes, des répertoires partagés et des sauvegardes.

## 2. Réalisé par

**Membre 1 :** Salaheddine Hanyny
**Membre 2 :** Assiya Rifki

**Encadrant :** Pr. Hassan Zili

## 3. Répartition du travail

### Membre 1 – Gestion des utilisateurs

- Création des comptes étudiants.
- Création et gestion des groupes.
- Gestion des répertoires partagés.
- Génération des mots de passe initiaux.

### Membre 2 – Sauvegarde et suppression

- Création du script de sauvegarde `sauvegarde_homes.sh`.
- Automatisation des sauvegardes avec Cron.
- Création du script `supprimer_comptes.sh`.
- Sauvegarde des dossiers personnels avant suppression des comptes.
- Préparation du README et du rapport final.

## 4. Fichiers du projet

| Fichier                | Description                       |
| ---------------------- | --------------------------------- |
| `etudiants.csv`        | Informations des étudiants        |
| `creer_comptes.sh`     | Création des comptes              |
| `sauvegarde_homes.sh`  | Sauvegarde automatique            |
| `supprimer_comptes.sh` | Suppression sécurisée des comptes |
| `README.md`            | Documentation du projet           |

## 5. Partie C – Sauvegarde automatique

Le script `sauvegarde_homes.sh` permet de :

- Sauvegarder les dossiers `/home` et `/srv/groupes` lorsque ce dernier existe.
- Créer des archives compressées au format `.tar.gz`.
- Stocker les sauvegardes dans `/var/backups/etudiants/`.
- Conserver les 7 sauvegardes les plus récentes.
- Enregistrer les opérations dans un fichier journal.

### Exécution

```bash
sudo ./sauvegarde_homes.sh
```

### Planification avec Cron

La sauvegarde est programmée chaque jour à 02h00.

```bash
0 2 * * * /bin/bash /home/assiya/projet-linux-administration/sauvegarde_homes.sh
```

## 6. Partie D – Suppression des comptes

Le script `supprimer_comptes.sh` permet de :

- Lire les identifiants depuis le fichier CSV.
- Vérifier l'existence des comptes.
- Sauvegarder les dossiers personnels avant suppression.
- Demander une confirmation avant chaque suppression.
- Ignorer les identifiants invalides.

### Mode simulation

```bash
sudo ./supprimer_comptes.sh -n
```

### Exécution réelle

```bash
sudo ./supprimer_comptes.sh
```

## 7. Outils utilisés

- Ubuntu 24.04 LTS
- Bash
- Cron
- Tar et Gzip
- Git et GitHub
- ShellCheck

## 8. Conclusion

Ce projet nous a permis de mettre en pratique les commandes Linux et la programmation Bash afin d'automatiser des tâches courantes d'administration système, tout en améliorant la sécurité et la gestion des données.

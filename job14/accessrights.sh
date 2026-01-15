#!/bin/bash

CSV_FILE="/home/laplateforme/Shell_Userlist.csv"

if [ ! -f "$CSV_FILE" ]; then
    echo "Erreur: Le fichier $CSV_FILE n'existe pas"
    exit 1
fi

if [ "$EUID" -ne 0 ]; then
    echo "Ce script doit être exécuté en tant que root (sudo)"
    exit 1
fi

tail -n +2 "$CSV_FILE" | while IFS=',' read -r id prenom nom mdp role
do
    prenom=$(echo "$prenom" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')
    nom=$(echo "$nom" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')
    role=$(echo "$role" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')
    
    username="${prenom}.${nom}"
    
    if id "$username" &>/dev/null; then
        echo "L'utilisateur $username existe déjà"
        
        if [ "$role" = "admin" ]; then
            if ! groups "$username" | grep -q sudo; then
                usermod -aG sudo "$username"
                echo "Droits sudo ajoutés pour $username"
            fi
        else
            if groups "$username" | grep -q sudo; then
                deluser "$username" sudo 2>/dev/null
                echo "Droits sudo retirés pour $username"
            fi
        fi
    else
        useradd -m -s /bin/bash "$username"
        echo "$username:$mdp" | chpasswd
        echo "Utilisateur $username créé avec succès"
        
        if [ "$role" = "admin" ]; then
            usermod -aG sudo "$username"
            echo "Droits sudo attribués à $username"
        fi
    fi
done

echo "Traitement terminé!"

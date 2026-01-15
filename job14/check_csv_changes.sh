#!/bin/bash

CSV_FILE="/home/laplateforme/Shell_Userlist.csv"
CHECKSUM_FILE="/home/laplateforme/.csv_checksum"
SCRIPT="/home/laplateforme/accessrights.sh"

CURRENT_CHECKSUM=$(md5sum "$CSV_FILE" | awk '{print $1}')

if [ -f "$CHECKSUM_FILE" ]; then
    LAST_CHECKSUM=$(cat "$CHECKSUM_FILE")
    
    if [ "$CURRENT_CHECKSUM" != "$LAST_CHECKSUM" ]; then
        echo "Changement détecté dans le CSV, exécution du script..."
        bash "$SCRIPT"
        echo "$CURRENT_CHECKSUM" > "$CHECKSUM_FILE"
    fi
else
    bash "$SCRIPT"
    echo "$CURRENT_CHECKSUM" > "$CHECKSUM_FILE"
fi

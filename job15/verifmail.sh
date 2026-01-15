#!/bin/bash

if [ $# -eq 0 ]; then
    echo "Usage: $0 <adresse_email>"
    exit 1
fi

EMAIL="$1"

REGEX="^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$"

if [[ $EMAIL =~ $REGEX ]]; then
    echo "Adresse correcte"
else
    echo "Mauvais Format"
fi

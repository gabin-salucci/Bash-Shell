#!/bin/bash

if [ $# -eq 0 ]; then
    echo "Usage: $0 <numero_telephone>"
    exit 1
fi

TEL="$1"

REGEX="^(0|\+33|0033)[1-9][0-9]{8}$"

if [[ $TEL =~ $REGEX ]]; then
    echo "Numéro correct"
else
    echo "Mauvais Format"
fi

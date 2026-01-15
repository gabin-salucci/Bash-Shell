#!/bin/bash

if [ $# -ne 3 ]; then
    echo "Erreur : Il faut 3 arguments, par exemple : ./my_calculator.sh 2 + 3"
    exit 1
fi

num1=$1
operator=$2
num2=$3

case $operator in
    "+")
        result=$((num1 + num2))
        ;;
    "-")
        result=$((num1 - num2))
        ;;
    "x")
        result=$((num1 * num2))
        ;;
    "/")
        if [ $num2 -eq 0 ]; then
            echo "Erreur : Division par zéro impossible."
            exit 1
        fi
        result=$((num1 / num2))
        ;;
    *)
        echo "Opérateur invalide. Utilisez l'un des suivants : +, -, x, ÷"
        exit 1
        ;;
esac

echo "Résultat : $num1 $operator $num2 = $result"

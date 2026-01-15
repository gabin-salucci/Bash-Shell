#!/bin/bash
mkdir -p ~/Backup
DATE=$(date +%d-%m-%Y-%H:%M)
FILENAME="number_connection-$DATE"
CONNECTIONS=$(grep "Accepted" /var/log/auth.log 2>/dev/null | grep "$USER" | wc -l)


echo "Nombre de connexions pour $USER : $CONNECTIONS" > ~/$FILENAME
tar -czf ~/Backup/$FILENAME.tar.gz ~/$FILENAME
rm -f ~/$FILENAME


cd ~/Backup && ls -t *.tar.gz 2>/dev/null | tail -n +6 | xargs -r rm -f

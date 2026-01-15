#!/bin/bash
# Challenge Triple A - Script de Monitoring Système avec Alertes Email
# Collecte les données système, génère un dashboard HTML et envoie des alertes

set -euo pipefail

# ========== CONFIGURATION DES ALERTES ==========
# Adresse email de destination
ALERT_EMAIL="gabin.salucci@gmail.com"

CPU_THRESHOLD=80          
MEM_AVAILABLE_THRESHOLD=2  
MEM_PERCENT_THRESHOLD=90  

ALERT_STATE_FILE="/tmp/monitor_alerts.state"

EMAIL_METHOD="mail"
SENDMAIL_PATH="/usr/sbin/sendmail"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'


check_alert_sent() {
    local alert_type=$1
    
    if [ -f "$ALERT_STATE_FILE" ]; then
        grep -q "^${alert_type}:" "$ALERT_STATE_FILE" && return 0 || return 1
    fi
    return 1
}

mark_alert_sent() {
    local alert_type=$1
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    touch "$ALERT_STATE_FILE"
    sed -i "/^${alert_type}:/d" "$ALERT_STATE_FILE" 2>/dev/null || true
    echo "${alert_type}:${timestamp}" >> "$ALERT_STATE_FILE"
}

reset_alert_state() {
    local alert_type=$1
    
    if [ -f "$ALERT_STATE_FILE" ]; then
        sed -i "/^${alert_type}:/d" "$ALERT_STATE_FILE" 2>/dev/null || true
    fi
}


send_email_with_mail() {
    local subject=$1
    local body=$2
    
    echo -e "$body" | mail -s "$subject" "$ALERT_EMAIL"
}

send_alert_email() {
    local subject=$1
    local body=$2
    
    echo -e "${YELLOW}Envoi d'une alerte email...${NC}"
    
    case "$EMAIL_METHOD" in
        "mail")
            if command -v mail &> /dev/null; then
                send_email_with_mail "$subject" "$body"
                echo -e "${GREEN}Email envoyé avec succès via 'mail'${NC}"
            else
                echo -e "${RED}Erreur: La commande 'mail' n'est pas disponible${NC}"
                echo -e "${YELLOW}Installez-la avec: sudo apt-get install mailutils${NC}"
                return 1
            fi
            ;;
        "sendmail")
            if [ -x "$SENDMAIL_PATH" ]; then
                send_email_with_sendmail "$subject" "$body"
                echo -e "${GREEN}Email envoyé avec succès via 'sendmail'${NC}"
            else
                echo -e "${RED}Erreur: sendmail n'est pas disponible à $SENDMAIL_PATH${NC}"
                return 1
            fi
            ;;
        *)
            echo -e "${RED}Erreur: Méthode d'envoi email invalide: $EMAIL_METHOD${NC}"
            return 1
            ;;
    esac
}


check_cpu_alert() {
    local cpu_percent=$1
    local cpu_value=$(echo "$cpu_percent" | tr ',' '.' | cut -d'.' -f1)
    
    if [ "$cpu_value" -gt "$CPU_THRESHOLD" ]; then
        if ! check_alert_sent "cpu_high"; then
            local subject="[ALERTE] Utilisation CPU élevée sur $(hostname)"
            local body="ALERTE SYSTÈME - $(date '+%Y-%m-%d %H:%M:%S')

Serveur: $(hostname)
Alerte: Utilisation CPU élevée

Détails:
- Utilisation CPU: ${cpu_percent}%
- Seuil d'alerte: ${CPU_THRESHOLD}%
- Charge système: $LOAD1, $LOAD5, $LOAD15

Top 3 processus CPU:
$TOP_CPU_PROCS

Action requise: Vérifier les processus consommant le CPU.
"
            send_alert_email "$subject" "$body"
            mark_alert_sent "cpu_high"
        else
            echo -e "${YELLOW}Alerte CPU déjà envoyée (seuil: ${CPU_THRESHOLD}%)${NC}"
        fi
    else
        # CPU revenu à la normale, réinitialiser l'état
        if check_alert_sent "cpu_high"; then
            echo -e "${GREEN}CPU revenu à la normale (${cpu_percent}%)${NC}"
            reset_alert_state "cpu_high"
        fi
    fi
}


check_memory_alert() {
    local mem_available=$1
    local mem_percent=$2
    local mem_percent_int=$(echo "$mem_percent" | tr ',' '.' | cut -d'.' -f1)
    
    local alert_triggered=0
    local alert_reasons=""
    
    
    if [ "$(echo "$mem_available < $MEM_AVAILABLE_THRESHOLD" | bc)" -eq 1 ]; then
        alert_reasons+="- RAM disponible: ${mem_available} GB (seuil: ${MEM_AVAILABLE_THRESHOLD} GB)\n"
        alert_triggered=1
    fi
    
   
    if [ "$mem_percent_int" -gt "$MEM_PERCENT_THRESHOLD" ]; then
        alert_reasons+="- Utilisation RAM: ${mem_percent}% (seuil: ${MEM_PERCENT_THRESHOLD}%)\n"
        alert_triggered=1
    fi
    
    if [ "$alert_triggered" -eq 1 ]; then
        if ! check_alert_sent "mem_low"; then
            local subject="[ALERTE] Mémoire faible sur $(hostname)"
            local body="ALERTE SYSTÈME - $(date '+%Y-%m-%d %H:%M:%S')

Serveur: $(hostname)
Alerte: Mémoire RAM faible

Détails:
${alert_reasons}
Statistiques mémoire:
- Total: ${MEM_TOTAL} GB
- Utilisée: ${MEM_USED} GB
- Disponible: ${mem_available} GB
- Utilisation: ${mem_percent}%

Top 3 processus RAM:
$TOP_MEM_PROCS

Action requise: Libérer de la mémoire ou arrêter des processus.
"
            send_alert_email "$subject" "$body"
            mark_alert_sent "mem_low"
        else
            echo -e "${YELLOW}Alerte RAM déjà envoyée${NC}"
        fi
    else
        
        if check_alert_sent "mem_low"; then
            echo -e "${GREEN}RAM revenue à la normale (${mem_percent}%, ${mem_available} GB disponible)${NC}"
            reset_alert_state "mem_low"
        fi
    fi
}


get_system_info() {
    echo -e "${GREEN}Collecte des informations système...${NC}"
    
    HOSTNAME=$(hostname)
    OS=$(uname -s)
    KERNEL=$(uname -r)
    DISTRIBUTION=$(cat /etc/os-release 2>/dev/null | grep "PRETTY_NAME" | cut -d'"' -f2 || echo "Unknown")
    BOOT_TIME=$(who -b | awk '{print $3, $4}')
    UPTIME=$(uptime -p | sed 's/up //')
    USERS_COUNT=$(who | wc -l)
}


get_cpu_info() {
    echo -e "${GREEN}Collecte des informations CPU...${NC}"
    
    CPU_CORES=$(grep -c "^core id" /proc/cpuinfo 2>/dev/null || nproc)
    CPU_THREADS=$(nproc)
    
    # Fréquence CPU (en MHz)
    if [ -f /proc/cpuinfo ]; then
        CPU_FREQ_CURRENT=$(grep "cpu MHz" /proc/cpuinfo | head -1 | awk '{print $4}' | cut -d'.' -f1)
        CPU_FREQ_MAX=$(lscpu | grep "CPU max MHz" | awk '{print $4}' | cut -d'.' -f1 || echo "$CPU_FREQ_CURRENT")
    else
        CPU_FREQ_CURRENT=0
        CPU_FREQ_MAX=0
    fi
    
  
    CPU_PERCENT=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1)
    
  
    CPU_PER_CORE=$(mpstat -P ALL 1 1 2>/dev/null | grep -E "^Average.*[0-9]+" | awk '{print 100-$NF}' | tail -n +2 || echo "")
}


get_memory_info() {
    echo -e "${GREEN}Collecte des informations mémoire...${NC}"
    
    MEM_TOTAL=$(free -g | awk '/^Mem:/ {print $2}')
    MEM_USED=$(free -g | awk '/^Mem:/ {print $3}')
    MEM_AVAILABLE=$(free -g | awk '/^Mem:/ {print $7}')
    MEM_PERCENT=$(free | awk '/^Mem:/ {printf "%.1f", $3/$2 * 100}')
}


get_network_info() {
    echo -e "${GREEN}Collecte des informations réseau...${NC}"
    
    IP_ADDRESS=$(ip route get 8.8.8.8 2>/dev/null | grep -oP 'src \K[^ ]+' || echo "127.0.0.1")
}


get_process_info() {
    echo -e "${GREEN}Collecte des informations processus...${NC}"
    
   
    TOP_CPU_PROCS=$(ps aux --sort=-%cpu | head -4 | tail -3)
    
    
    TOP_MEM_PROCS=$(ps aux --sort=-%mem | head -4 | tail -3)
}


get_file_stats() {
    echo -e "${GREEN}Analyse des fichiers...${NC}"
    
    HOME_DIR="$HOME"
    
    
    TXT_COUNT=$(find "$HOME_DIR" -type f -name "*.txt" 2>/dev/null | wc -l || echo 0)
    PY_COUNT=$(find "$HOME_DIR" -type f -name "*.py" 2>/dev/null | wc -l || echo 0)
    PDF_COUNT=$(find "$HOME_DIR" -type f -name "*.pdf" 2>/dev/null | wc -l || echo 0)
    JPG_COUNT=$(find "$HOME_DIR" -type f \( -name "*.jpg" -o -name "*.jpeg" \) 2>/dev/null | wc -l || echo 0)
    TOTAL_FILES=$(find "$HOME_DIR" -type f 2>/dev/null | wc -l || echo 0)
    
  
    if [ "$TOTAL_FILES" -gt 0 ]; then
        TXT_PERCENT=$(echo "scale=2; $TXT_COUNT * 100 / $TOTAL_FILES" | bc)
        PY_PERCENT=$(echo "scale=2; $PY_COUNT * 100 / $TOTAL_FILES" | bc)
        PDF_PERCENT=$(echo "scale=2; $PDF_COUNT * 100 / $TOTAL_FILES" | bc)
        JPG_PERCENT=$(echo "scale=2; $JPG_COUNT * 100 / $TOTAL_FILES" | bc)
    else
        TXT_PERCENT=0
        PY_PERCENT=0
        PDF_PERCENT=0
        JPG_PERCENT=0
    fi
}


get_load_average() {
    echo -e "${GREEN}Collecte de la charge système...${NC}"
    
    LOAD_AVG=$(uptime | awk -F'load average:' '{print $2}' | sed 's/,//g')
    LOAD1=$(echo $LOAD_AVG | awk '{print $1}')
    LOAD5=$(echo $LOAD_AVG | awk '{print $2}')
    LOAD15=$(echo $LOAD_AVG | awk '{print $3}')
}


get_color_class() {
    local percent=$1
    
    local value=$(echo "$percent" | tr ',' '.' | cut -d'.' -f1)
    
   
    if [ -z "$value" ]; then
        value=0
    fi
    
    if [ "$value" -le 50 ]; then
        echo "status-good"
    elif [ "$value" -le 80 ]; then
        echo "status-warning"
    else
        echo "status-danger"
    fi
}

generate_top_cpu_html() {
    local html=""
    local rank=1
    
    echo "$TOP_CPU_PROCS" | while IFS= read -r line; do
        local name=$(echo "$line" | awk '{print $11}')
        local cpu=$(echo "$line" | awk '{print $3}')
        
        html+="<div class=\"process-item\">"
        html+="<span class=\"process-rank\">#$rank</span>"
        html+="<span class=\"process-name\">$name</span>"
        html+="<span class=\"process-value\">${cpu}%</span>"
        html+="</div>"
        
        echo "$html"
        html=""
        rank=$((rank + 1))
    done
}


generate_top_mem_html() {
    local html=""
    local rank=1
    
    echo "$TOP_MEM_PROCS" | while IFS= read -r line; do
        local name=$(echo "$line" | awk '{print $11}')
        local mem=$(echo "$line" | awk '{print $4}')
        
        html+="<div class=\"process-item\">"
        html+="<span class=\"process-rank\">#$rank</span>"
        html+="<span class=\"process-name\">$name</span>"
        html+="<span class=\"process-value\">${mem}%</span>"
        html+="</div>"
        
        echo "$html"
        html=""
        rank=$((rank + 1))
    done
}


generate_file_stats_html() {
    cat <<EOF
<div class="file-stat">
    <span class="file-ext">.txt</span>
    <span class="file-count">$TXT_COUNT fichiers</span>
    <span class="file-percent">($TXT_PERCENT%)</span>
</div>
<div class="file-stat">
    <span class="file-ext">.py</span>
    <span class="file-count">$PY_COUNT fichiers</span>
    <span class="file-percent">($PY_PERCENT%)</span>
</div>
<div class="file-stat">
    <span class="file-ext">.pdf</span>
    <span class="file-count">$PDF_COUNT fichiers</span>
    <span class="file-percent">($PDF_PERCENT%)</span>
</div>
<div class="file-stat">
    <span class="file-ext">.jpg</span>
    <span class="file-count">$JPG_COUNT fichiers</span>
    <span class="file-percent">($JPG_PERCENT%)</span>
</div>
EOF
}


generate_cpu_cores_html() {
    local core_num=0
    
    echo "$CPU_PER_CORE" | while IFS= read -r percent; do
        if [ -n "$percent" ]; then
            # Convertir virgule en point et arrondir
            local percent_clean=$(echo "$percent" | tr ',' '.')
            local percent_int=$(printf "%.0f" "$percent_clean")
            local color=$(get_color_class "$percent_clean")
            
            cat <<EOF
<div class="cpu-core">
    <span>Core $core_num</span>
    <div class="progress-bar">
        <div class="progress-fill $color" style="width: ${percent_int}%"></div>
    </div>
    <span>${percent_clean}%</span>
</div>
EOF
            core_num=$((core_num + 1))
        fi
    done
}

generate_html() {
    echo -e "${GREEN}Génération du dashboard HTML...${NC}"
    
    local TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
    local CPU_COLOR=$(get_color_class "$CPU_PERCENT")
    local MEM_COLOR=$(get_color_class "$MEM_PERCENT")
    
    
    if [ ! -f "template.html" ]; then
        echo -e "${RED}Erreur: template.html introuvable${NC}"
        exit 1
    fi
    
    
    cp template.html index.html
    
   
    sed -i "s/{{timestamp}}/$TIMESTAMP/g" index.html
    sed -i "s/{{hostname}}/$HOSTNAME/g" index.html
    sed -i "s/{{os}}/$OS $KERNEL/g" index.html
    sed -i "s|{{distribution}}|$DISTRIBUTION|g" index.html
    sed -i "s/{{uptime}}/$UPTIME/g" index.html
    sed -i "s/{{users_count}}/$USERS_COUNT/g" index.html
    sed -i "s/{{boot_time}}/$BOOT_TIME/g" index.html
    
    sed -i "s/{{cpu_cores}}/$CPU_CORES/g" index.html
    sed -i "s/{{cpu_threads}}/$CPU_THREADS/g" index.html
    sed -i "s/{{cpu_freq_current}}/$CPU_FREQ_CURRENT/g" index.html
    sed -i "s/{{cpu_freq_max}}/$CPU_FREQ_MAX/g" index.html
    sed -i "s/{{cpu_percent}}/$CPU_PERCENT/g" index.html
    sed -i "s/{{cpu_color}}/$CPU_COLOR/g" index.html
    
    sed -i "s/{{mem_total}}/$MEM_TOTAL/g" index.html
    sed -i "s/{{mem_used}}/$MEM_USED/g" index.html
    sed -i "s/{{mem_available}}/$MEM_AVAILABLE/g" index.html
    sed -i "s/{{mem_percent}}/$MEM_PERCENT/g" index.html
    sed -i "s/{{mem_color}}/$MEM_COLOR/g" index.html
    
    sed -i "s/{{ip_address}}/$IP_ADDRESS/g" index.html
    
    sed -i "s/{{load1}}/$LOAD1/g" index.html
    sed -i "s/{{load5}}/$LOAD5/g" index.html
    sed -i "s/{{load15}}/$LOAD15/g" index.html
    
    sed -i "s/{{file_total}}/$TOTAL_FILES/g" index.html
    
    
    local TOP_CPU_HTML=$(generate_top_cpu_html)
    local TOP_MEM_HTML=$(generate_top_mem_html)
    local FILE_STATS_HTML=$(generate_file_stats_html)
    local CPU_CORES_HTML=$(generate_cpu_cores_html)
    
    
    echo "$TOP_CPU_HTML" > /tmp/top_cpu.tmp
    echo "$TOP_MEM_HTML" > /tmp/top_mem.tmp
    echo "$FILE_STATS_HTML" > /tmp/file_stats.tmp
    echo "$CPU_CORES_HTML" > /tmp/cpu_cores.tmp
    
    
    sed -i "/{{top_cpu_processes}}/r /tmp/top_cpu.tmp" index.html
    sed -i "s/{{top_cpu_processes}}//g" index.html
    
    sed -i "/{{top_mem_processes}}/r /tmp/top_mem.tmp" index.html
    sed -i "s/{{top_mem_processes}}//g" index.html
    
    sed -i "/{{file_stats}}/r /tmp/file_stats.tmp" index.html
    sed -i "s/{{file_stats}}//g" index.html
    
    sed -i "/{{cpu_cores}}/r /tmp/cpu_cores.tmp" index.html
    sed -i "s/{{cpu_cores}}//g" index.html
    
    
    rm -f /tmp/top_cpu.tmp /tmp/top_mem.tmp /tmp/file_stats.tmp /tmp/cpu_cores.tmp
    
    echo -e "${GREEN}Fichier index.html généré avec succès!${NC}"
}


main() {
    echo -e "${YELLOW}=== Script de Monitoring Système avec Alertes ===${NC}"
    echo -e "${YELLOW}Configuration:${NC}"
    echo -e "  - Email d'alerte: ${ALERT_EMAIL}"
    echo -e "  - Seuil CPU: ${CPU_THRESHOLD}%"
    echo -e "  - Seuil RAM disponible: ${MEM_AVAILABLE_THRESHOLD} GB"
    echo -e "  - Seuil RAM utilisation: ${MEM_PERCENT_THRESHOLD}%"
    echo ""
    
    get_system_info
    get_cpu_info
    get_memory_info
    get_network_info
    get_process_info
    get_file_stats
    get_load_average
    
  
    echo ""
    echo -e "${YELLOW}Vérification des alertes...${NC}"
    check_cpu_alert "$CPU_PERCENT"
    check_memory_alert "$MEM_AVAILABLE" "$MEM_PERCENT"
    
    
    echo ""
    generate_html
    
    echo ""
    echo -e "${GREEN}Terminé! Ouvrez index.html dans votre navigateur.${NC}"
}


main

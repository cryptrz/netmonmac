#!/bin/bash

# Temporary file for DNS cache
CACHE_FILE=$(mktemp)
trap "rm -f $CACHE_FILE" EXIT

resolve_ip() {
    local ip=$1
    if [[ ! $ip =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "$ip"
        return
    fi

    if grep -q "^$ip|" "$CACHE_FILE" 2>/dev/null; then
        grep "^$ip|" "$CACHE_FILE" | cut -d'|' -f2
        return
    fi

    local domain=""
    if command -v host >/dev/null 2>&1; then
        domain=$(host "$ip" 2>/dev/null | awk '/pointer/ {print $5}' | tr -d '.' | head -1)
    fi
    if [ -z "$domain" ] && command -v nslookup >/dev/null 2>&1; then
        domain=$(nslookup "$ip" 2>/dev/null | awk '/name =/ {print $4}' | head -1)
    fi
    if [ -z "$domain" ] && command -v dig >/dev/null 2>&1; then
        domain=$(dig +short -x "$ip" 2>/dev/null | sed 's/\.$//' | head -1)
    fi

    if [ -z "$domain" ]; then
        domain="$ip"
    fi

    echo "$ip|$domain" >> "$CACHE_FILE"
    echo "$domain"
}

clear
echo "Network Connections - $(date)"
printf "%-20s %-10s %-25s %-20s %s\n" "IP Address" "Port" "Domain" "Process" "Uptime"
echo "--------------------------------------------------"

lsof -i -n -P 2>/dev/null | tail -n +2 | while read -r line; do
    pid=$(echo "$line" | awk '{print $2}')
    process=$(echo "$line" | awk '{print $1}')
    name=$(echo "$line" | awk '{print $9}')

    if [ "${name#*->}" != "$name" ]; then
        remote=${name#*->}
    else
        remote=$name
    fi
    remote=${remote%(*}
    remote=${remote%\)}

    ip=$(echo "$remote" | awk -F: '{print $1}')
    port=$(echo "$remote" | awk -F: '{print $2}')

    domain=$(resolve_ip "$ip")
    uptime=$(ps -p "$pid" -o lstart= 2>/dev/null || echo "N/A")

    printf "%-20s %-10s %-25s %-20s %s\n" "$ip" "$port" "$domain" "$process" "$uptime"
done

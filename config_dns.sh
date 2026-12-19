#!/bin/bash
# config_dns.sh - Configuracion automatica e idempotente de BIND9 (Ubuntu Server)
# Practica 3 - Administracion de Sistemas

set -u

if [ "$EUID" -ne 0 ]; then
    echo "Ejecuta este script con sudo: sudo ./config_dns.sh"
    exit 1
fi

validar_ip() {
    local ip=$1 o
    [[ $ip =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
    IFS='.' read -ra oct <<< "$ip"
    for o in "${oct[@]}"; do
        [ "$o" -le 255 ] || return 1
    done
    return 0
}

pedir_ip() {
    local msg=$1 def=$2 valor
    while true; do
        read -r -p "$msg [$def]: " valor
        valor=${valor:-$def}
        if validar_ip "$valor"; then
            echo "$valor"
            return
        fi
        echo "  IP invalida, intenta de nuevo." >&2
    done
}

echo "=== Configuracion de servidor DNS (BIND9) ==="
read -r -p "Dominio [reprobados.com]: " DOMINIO
DOMINIO=${DOMINIO:-reprobados.com}
IP_DNS=$(pedir_ip "IP de este servidor DNS (ns1)" "192.168.100.10")
IP_HOST=$(pedir_ip "IP a la que resolveran @ y www" "192.168.100.50")

# 1. Instalacion (solo si falta)
if dpkg -s bind9 >/dev/null 2>&1; then
    echo "[OK] BIND9 ya esta instalado."
else
    echo "[..] Instalando BIND9..."
    apt-get update -y && apt-get install -y bind9 bind9utils bind9-doc || exit 1
fi

# 2. Declarar la zona (sin duplicarla)
CONF=/etc/bind/named.conf.local
ZONEFILE=/var/cache/bind/db.$DOMINIO
if grep -q "zone \"$DOMINIO\"" "$CONF"; then
    echo "[OK] La zona $DOMINIO ya estaba declarada en $CONF."
else
    cat >> "$CONF" <<ZONA
zone "$DOMINIO" {
    type master;
    file "$ZONEFILE";
};
ZONA
    echo "[OK] Zona $DOMINIO agregada a $CONF."
fi

# 3. Archivo de zona (se regenera; el serial usa fecha y hora)
SERIAL=$(date +%Y%m%d%H)
cat > "$ZONEFILE" <<REGISTROS
\$TTL 604800
@   IN  SOA ns1.$DOMINIO. admin.$DOMINIO. (
            $SERIAL   ; Serial
            604800    ; Refresh
            86400     ; Retry
            2419200   ; Expire
            604800 )  ; Negative Cache TTL
@       IN  NS  ns1.$DOMINIO.
ns1     IN  A   $IP_DNS
@       IN  A   $IP_HOST
www     IN  A   $IP_HOST
REGISTROS
echo "[OK] Archivo de zona escrito en $ZONEFILE (serial $SERIAL)."

# 4. Validacion antes de reiniciar
if ! named-checkconf; then
    echo "[ERROR] named-checkconf encontro errores. No se reinicia el servicio."
    exit 1
fi
if ! named-checkzone "$DOMINIO" "$ZONEFILE"; then
    echo "[ERROR] named-checkzone encontro errores. No se reinicia el servicio."
    exit 1
fi

# 5. Servicio
systemctl enable bind9 >/dev/null 2>&1
systemctl restart bind9
if systemctl is-active --quiet bind9; then
    echo "[OK] Servicio bind9 activo."
else
    echo "[ERROR] bind9 no inicio. Revisa: journalctl -u bind9 -n 30"
    exit 1
fi

# 6. Verificacion
echo
echo "=== Verificacion ==="
dig @"$IP_DNS" "$DOMINIO" +short
dig @"$IP_DNS" "www.$DOMINIO" +short
echo "Listo."

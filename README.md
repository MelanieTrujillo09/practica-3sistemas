# Practica 3 - Servidor DNS (Linux y Windows Server)

Administracion de Sistemas - Ingenieria en Software, UAS Facultad de Ingenieria Mochis.

Configuracion de un servidor DNS para el dominio `reprobados.com` en Linux (BIND9) y en Windows Server (rol DNS), con scripts interactivos e idempotentes, y pruebas desde un cliente Windows.

## Topologia (VMware Workstation)

| Maquina | IP |
|---|---|
| srv-linux-sistemas (DNS BIND9) | 192.168.100.10 |
| srv-win-sistemas (DNS Windows Server) | 192.168.100.20 |
| cli-win-sistemas (cliente) | 192.168.100.50 |

## Registros de la zona `reprobados.com`

| Nombre | Tipo | Valor |
|---|---|---|
| ns1 | A | 192.168.100.10 |
| @ | A | 192.168.100.50 |
| www | A | 192.168.100.50 |

## Scripts

- `config_dns.sh`: instala BIND9 si falta, declara la zona sin duplicarla, regenera el archivo de zona, valida con `named-checkconf` y `named-checkzone` antes de reiniciar y verifica con `dig`.
- `config_dns.ps1`: instala el rol DNS si falta, crea la zona y los registros A solo si no existen, y muestra una tabla de verificacion.

Ambos piden por teclado el dominio y las IPs (con valores por defecto) y validan que las IPs sean correctas. Se pueden ejecutar varias veces sin duplicar nada.

### Uso en Linux

```bash
chmod +x config_dns.sh
sudo ./config_dns.sh
```

### Uso en Windows Server (PowerShell como administrador)

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
.\config_dns.ps1
```

## Pruebas desde el cliente

```
nslookup reprobados.com 192.168.100.10
nslookup www.reprobados.com 192.168.100.10
nslookup reprobados.com
nslookup www.reprobados.com
ping reprobados.com
ping www.reprobados.com
```

Se repiten contra 192.168.100.20 para el servidor Windows. Todas las consultas deben responder 192.168.100.50.

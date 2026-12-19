# config_dns.ps1 - Configuracion automatica e idempotente de DNS (Windows Server)
# Practica 3 - Administracion de Sistemas

function Pedir-IP($msg, $def) {
    while ($true) {
        $v = Read-Host "$msg [$def]"
        if ([string]::IsNullOrWhiteSpace($v)) { $v = $def }
        if ($v -match '^(\d{1,3}\.){3}\d{1,3}$') {
            $ip = $null
            if ([System.Net.IPAddress]::TryParse($v, [ref]$ip)) { return $v }
        }
        Write-Host "  IP invalida, intenta de nuevo."
    }
}

Write-Host "=== Configuracion de servidor DNS (Windows Server) ==="
$zona = Read-Host "Dominio [reprobados.com]"
if ([string]::IsNullOrWhiteSpace($zona)) { $zona = "reprobados.com" }
$ipDns  = Pedir-IP "IP del servidor DNS (ns1)" "192.168.100.10"
$ipHost = Pedir-IP "IP a la que resolveran @ y www" "192.168.100.50"

# 1. Rol DNS (solo si falta)
if ((Get-WindowsFeature DNS).Installed) {
    Write-Host "[OK] El rol DNS ya esta instalado."
} else {
    Write-Host "[..] Instalando rol DNS..."
    Install-WindowsFeature DNS -IncludeManagementTools | Out-Null
}

# 2. Zona (sin duplicarla)
if (Get-DnsServerZone -Name $zona -ErrorAction SilentlyContinue) {
    Write-Host "[OK] La zona $zona ya existe."
} else {
    Add-DnsServerPrimaryZone -Name $zona -ZoneFile "$zona.dns"
    Write-Host "[OK] Zona $zona creada."
}

# 3. Registros A (sin duplicarlos)
$registros = @(
    @{ N = "ns1"; IP = $ipDns },
    @{ N = "@";   IP = $ipHost },
    @{ N = "www"; IP = $ipHost }
)
foreach ($r in $registros) {
    $existe = Get-DnsServerResourceRecord -ZoneName $zona -Name $r.N -RRType A -ErrorAction SilentlyContinue
    if ($existe) {
        Write-Host "[OK] $($r.N) ya existe."
    } else {
        Add-DnsServerResourceRecordA -Name $r.N -ZoneName $zona -IPv4Address $r.IP
        Write-Host "[OK] Registro $($r.N) -> $($r.IP) creado."
    }
}

# 4. Verificacion
Write-Host ""
Write-Host "=== Verificacion ==="
Get-DnsServerResourceRecord -ZoneName $zona -RRType A |
    Select-Object HostName, @{N="IP";E={$_.RecordData.IPv4Address}} |
    Format-Table -AutoSize
Write-Host "Listo."

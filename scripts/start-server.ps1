# NetConnect server launcher. Run via start-server.bat (double-click).
# Keeps all secrets OUTSIDE the repository, in %LOCALAPPDATA%\NetConnect (override: NETCONNECT_HOME).
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
Set-Location $repo

$home_ = if ($env:NETCONNECT_HOME) { $env:NETCONNECT_HOME } else { Join-Path $env:LOCALAPPDATA 'NetConnect' }
New-Item -ItemType Directory -Force $home_ | Out-Null
$keystore = Join-Path $home_ 'server.p12'
$cert     = Join-Path $home_ 'server.cer'
$trust    = Join-Path $home_ 'trusted.p12'
$pwFile   = Join-Path $home_ 'store-password.txt'

foreach ($tool in 'java','keytool','mvn') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "'$tool' not found on PATH. Install JDK 21 and Maven 3.9+." }
}

# Local keystore password: random, generated once, stored in the user's profile (not in Git).
if (-not (Test-Path $pwFile)) {
    $bytes = New-Object byte[] 24
    [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    [Convert]::ToBase64String($bytes).Replace('+','a').Replace('/','b').Replace('=','c') | Set-Content -NoNewline $pwFile
}
$env:NETCONNECT_DEMO_STORE_PASSWORD = (Get-Content -Raw $pwFile).Trim()

# Certificate: create on first run, renew after 25 days. SAN covers localhost, this PC's name and LAN IPs.
$needCert = (-not (Test-Path $keystore)) -or ((Get-Item $keystore).LastWriteTime -lt (Get-Date).AddDays(-25))
if ($needCert) {
    Write-Host 'Generating server certificate...'
    $ips = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
        ForEach-Object { $_.IPAddress })
    $san = @('dns:localhost', 'ip:127.0.0.1', "dns:$($env:COMPUTERNAME.ToLower())") + ($ips | ForEach-Object { "ip:$_" })
    foreach ($f in $keystore,$cert,$trust) { if (Test-Path $f) { Remove-Item $f -Force } }
    & keytool -genkeypair -alias netconnect -keyalg RSA -keysize 3072 -validity 30 -dname 'CN=NetConnect' `
        -ext ('SAN=' + ($san -join ',')) -storetype PKCS12 -keystore $keystore -storepass:env NETCONNECT_DEMO_STORE_PASSWORD
    & keytool -exportcert -alias netconnect -keystore $keystore -storepass:env NETCONNECT_DEMO_STORE_PASSWORD -file $cert
    & keytool -importcert -noprompt -alias netconnect -file $cert -storetype PKCS12 -keystore $trust -storepass:env NETCONNECT_DEMO_STORE_PASSWORD
    Write-Host ('Certificate valid for: ' + ($san -join ', '))
}

# Access code: from NETCONNECT_ACCESS_CODE if already set, otherwise ask (hidden input).
if (-not $env:NETCONNECT_ACCESS_CODE) {
    $secure = Read-Host 'Choose the shared access code (give this to your team, not in Git)' -AsSecureString
    $env:NETCONNECT_ACCESS_CODE = [System.Net.NetworkCredential]::new('', $secure).Password
}
if (-not $env:NETCONNECT_ACCESS_CODE) { throw 'Access code must not be empty.' }

$env:NETCONNECT_KEY_STORE = $keystore
$env:NETCONNECT_KEY_STORE_PASSWORD = $env:NETCONNECT_DEMO_STORE_PASSWORD

# Build on first run (or if classes are missing).
if (-not (Test-Path 'server\target\classes') -or -not (Test-Path 'common\target\classes')) {
    Write-Host 'Building server (first run only)...'
    & mvn -B -q -pl server -am install -DskipTests
    if ($LASTEXITCODE -ne 0) { throw 'Maven build failed.' }
}

# Host that the server tells clients to use for file transfers (port 5052). It MUST be reachable by
# other PCs, so 'localhost' is wrong. Use NETCONNECT_SERVER_HOST if set, else the Wi-Fi IP, else ask.
if (-not $env:NETCONNECT_SERVER_HOST -or $env:NETCONNECT_SERVER_HOST -eq 'localhost') {
    $cands = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and $_.InterfaceAlias -notmatch 'vEthernet|WSL|VirtualBox|VMware|Loopback' })
    $wifi = $cands | Where-Object { $_.InterfaceAlias -match '^Wi-?Fi|Wireless' } | Select-Object -First 1
    if ($wifi) { $env:NETCONNECT_SERVER_HOST = $wifi.IPAddress }
    elseif ($cands.Count -ge 1) {
        $cands | ForEach-Object { Write-Host "   $($_.IPAddress) ($($_.InterfaceAlias))" }
        $typed = Read-Host "Type the IP other PCs should use for file transfers [$($cands[0].IPAddress)]"
        $env:NETCONNECT_SERVER_HOST = $(if ($typed) { $typed } else { $cands[0].IPAddress })
    }
}
Write-Host "File-transfer host advertised to clients: $env:NETCONNECT_SERVER_HOST"

$lan = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
    ForEach-Object { "$($_.IPAddress) ($($_.InterfaceAlias))" })
Write-Host ''
Write-Host '=== NetConnect server ===' -ForegroundColor Cyan
Write-Host "Clients on THIS PC use host: localhost"
if ($lan.Count) {
    Write-Host 'Clients on OTHER PCs use the IP of your Wi-Fi/Ethernet adapter (ignore virtual ones like vEthernet/WSL):'
    $lan | ForEach-Object { Write-Host "   $_" }
    Write-Host 'Allow TCP 5050, UDP 5051, TCP 5052 in Windows Firewall for the classroom network.'
}
Write-Host "Give other PCs this file so they trust the server: $cert"
Write-Host 'Press Ctrl+C to stop.'
Write-Host ''

& mvn -B -q -f server\pom.xml org.codehaus.mojo:exec-maven-plugin:3.5.0:java

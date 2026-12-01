# NetConnect client launcher. Run via start-client.bat (double-click).
# Same PC as the server: just press Enter at the prompts.
# Other PC: copy server.cer from the server PC and give its path when asked (first time only).
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
Set-Location $repo

$home_ = if ($env:NETCONNECT_HOME) { $env:NETCONNECT_HOME } else { Join-Path $env:LOCALAPPDATA 'NetConnect' }
New-Item -ItemType Directory -Force $home_ | Out-Null
$trust = Join-Path $home_ 'trusted.p12'
$clientTrustPw = 'netconnect-trust'   # truststore holds only the PUBLIC server certificate

foreach ($tool in 'java','keytool','mvn') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "'$tool' not found on PATH. Install JDK 21 and Maven 3.9+." }
}

$serverHost = Read-Host 'Server host or IP [localhost]'
if (-not $serverHost) { $serverHost = 'localhost' }

# Trust: use the truststore the server script created on this PC, or import a server.cer you were given.
$trustPw = $null
$serverPwFile = Join-Path $home_ 'store-password.txt'
if ((Test-Path $trust) -and (Test-Path $serverPwFile)) {
    $trustPw = (Get-Content -Raw $serverPwFile).Trim()       # same PC as server
} else {
    $trust = Join-Path $home_ 'client-trusted.p12'
    $trustPw = $clientTrustPw
    if (-not (Test-Path $trust)) {
        $cer = (Read-Host 'Path to server.cer (copied from the server PC)').Trim('"')
        if (-not (Test-Path $cer)) { throw "Certificate file not found: $cer" }
        $env:NETCONNECT_TRUST_PW_TMP = $trustPw
        & keytool -importcert -noprompt -alias netconnect -file $cer -storetype PKCS12 -keystore $trust -storepass:env NETCONNECT_TRUST_PW_TMP
        Remove-Item Env:NETCONNECT_TRUST_PW_TMP
    }
}

$env:NETCONNECT_SERVER_HOST = $serverHost
$env:NETCONNECT_TRUST_STORE = $trust
$env:NETCONNECT_TRUST_STORE_PASSWORD = $trustPw

if (-not (Test-Path 'client\target\classes') -or -not (Test-Path 'common\target\classes')) {
    Write-Host 'Building client (first run only)...'
    & mvn -B -q -pl client -am install -DskipTests
    if ($LASTEXITCODE -ne 0) { throw 'Maven build failed.' }
}

Write-Host "Starting NetConnect client -> $serverHost ..."
& mvn -B -q -f client\pom.xml org.openjfx:javafx-maven-plugin:0.0.8:run

param(
  [Parameter(Mandatory=$true)][string]$AdminUser,
  [Parameter(Mandatory=$true)][string]$Password,
  [string]$AuthDb = "admin",
  [string]$HostIp = "18.61.157.150",
  [string]$CaFile = ".\fresh-ssl-now\client-files\mongodb-ca.crt",
  [string]$ClientPem = ".\fresh-ssl-now\client-files\windows-client.pem"
)

Write-Host "=== 1. Network check ==="
Test-NetConnection $HostIp -Port 27017

Write-Host "=== 2. Direct TLS MongoDB check ==="
$uri = "mongodb://$AdminUser`:$Password@$HostIp`:27017/$AuthDb?tls=true&authSource=$AuthDb&directConnection=true&serverSelectionTimeoutMS=10000"
mongosh $uri --tlsCAFile $CaFile --tlsCertificateKeyFile $ClientPem --eval "db.adminCommand({ ping: 1 })"

Write-Host "=== 3. Done ==="

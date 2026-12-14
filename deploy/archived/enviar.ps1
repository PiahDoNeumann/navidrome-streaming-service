<#
.SYNOPSIS
Envia uma pasta de álbum para o bucket S3 do SeaweedFS e dispara o scan do Navidrome.

.EXAMPLE
./deploy/enviar.ps1 "D:\Musicas\Artista\Album"

.EXAMPLE
./deploy/enviar.ps1 "D:\Downloads\album-x" -Destino "Artista/Album"
#>
param(
	[Parameter(Mandatory)]
	[string]$Origem,
	# Caminho no bucket; por padrão usa as duas últimas pastas de $Origem (Artista/Album).
	[string]$Destino,
	[string]$Remote = "mymusic"
)

$ErrorActionPreference = "Stop"

foreach ($name in "NAVIDROME_URL", "NAVIDROME_USER", "NAVIDROME_PASSWORD") {
	if (-not [Environment]::GetEnvironmentVariable($name)) { throw "Variável de ambiente $name não definida." }
}

$pasta = Get-Item -LiteralPath $Origem
if (-not $pasta.PSIsContainer) { throw "Origem precisa ser uma pasta: $Origem" }

if (-not $Destino) { $Destino = "$($pasta.Parent.Name)/$($pasta.Name)" }

rclone copy $pasta.FullName "${Remote}:music/$Destino" --progress
if ($LASTEXITCODE -ne 0) { throw "rclone falhou (código $LASTEXITCODE)." }

# Autenticação Subsonic (salted MD5 token: t = md5(password + salt))
$salt = [guid]::NewGuid().ToString("N").Substring(0, 12)
$md5 = [System.Security.Cryptography.MD5]::Create()
try {
	$bytes = [System.Text.Encoding]::UTF8.GetBytes($env:NAVIDROME_PASSWORD + $salt)
	$hashBytes = $md5.ComputeHash($bytes)
	$token = [System.BitConverter]::ToString($hashBytes).Replace("-", "").ToLowerInvariant()
}
finally {
	$md5.Dispose()
}

$baseUrl = $env:NAVIDROME_URL.TrimEnd("/")
$u = [Uri]::EscapeDataString($env:NAVIDROME_USER)
$t = [Uri]::EscapeDataString($token)
$s = [Uri]::EscapeDataString($salt)
$scanUrl = "$baseUrl/rest/startScan?u=$u&t=$t&s=$s&v=1.16.1&c=enviar-ps1&f=json"

$resp = Invoke-RestMethod -Method Get -Uri $scanUrl
$subsonic = $resp.'subsonic-response'
if (-not $subsonic -or $subsonic.status -ne "ok") {
	$errMsg = if ($subsonic.error) { "$($subsonic.error.message) (code $($subsonic.error.code))" } else { "resposta inesperada" }
	throw "Navidrome startScan falhou: $errMsg"
}

Write-Host "Enviado para music/$Destino. Scan do Navidrome disparado."

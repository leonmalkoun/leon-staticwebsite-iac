param(
  [string]$ResourceGroupName = "Leon-IaC",
  [string]$LocalFolder = "C:\Users\leon.malkoun\OneDrive - IT-Total Sweden AB\Skrivbordet\Public Cloud\mazdastaticwebiac",
  [string]$IndexDocument = "index.html",
  [string]$ErrorDocument404Path = "404.html"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# --- Pre-flight ---
if (-not (Test-Path -LiteralPath $LocalFolder)) {
  throw "LocalFolder finns inte: $LocalFolder"
}

# Logga in om det behövs
try { Get-AzContext | Out-Null } catch { Connect-AzAccount | Out-Null }

# --- Hämta storage accounts i RG ---
$accounts = Get-AzStorageAccount -ResourceGroupName $ResourceGroupName
if (-not $accounts -or $accounts.Count -eq 0) {
  throw "Hittade inga storage accounts i resource group '$ResourceGroupName'."
}

# --- Välj storage account om fler än 1 ---
$storage = $null
if ($accounts.Count -eq 1) {
  $storage = $accounts[0]
} else {
  Write-Host "Flera storage accounts hittades i '$ResourceGroupName'. Välj ett:" -ForegroundColor Cyan
  for ($i=0; $i -lt $accounts.Count; $i++) {
    Write-Host ("[{0}] {1}" -f ($i+1), $accounts[$i].StorageAccountName)
  }

  do {
    $choice = Read-Host "Ange nummer"
  } while (-not [int]::TryParse($choice, [ref]$null) -or $choice -lt 1 -or $choice -gt $accounts.Count)

  $storage = $accounts[[int]$choice - 1]
}

$ctx = $storage.Context
$saName = $storage.StorageAccountName

Write-Host "Valt storage account: $saName" -ForegroundColor Green

# --- Enable Static Website (skapar $web bakom kulisserna) ---
Enable-AzStorageStaticWebsite `
  -Context $ctx `
  -IndexDocument $IndexDocument `
  -ErrorDocument404Path $ErrorDocument404Path | Out-Null

Write-Host "Static website enabled: index='$IndexDocument', 404='$ErrorDocument404Path'" -ForegroundColor Green

# --- Ladda upp ALLT innehåll, behåll mappstruktur ---
$files = Get-ChildItem -LiteralPath $LocalFolder -Recurse -File
if ($files.Count -eq 0) {
  throw "Inga filer hittades i $LocalFolder"
}

$base = (Resolve-Path -LiteralPath $LocalFolder).Path.TrimEnd('\')
$uploaded = 0

foreach ($f in $files) {
  $full = (Resolve-Path -LiteralPath $f.FullName).Path
  $relative = $full.Substring($base.Length).TrimStart('\')
  $blobName = $relative -replace '\\','/'   # blob paths använder /

  Set-AzStorageBlobContent `
    -File $full `
    -Container '$web' `
    -Blob $blobName `
    -Context $ctx `
    -Force | Out-Null

  $uploaded++
  if ($uploaded % 25 -eq 0) {
    Write-Host "Uploaded: $uploaded / $($files.Count)"
  }
}

Write-Host "Upload klar. Totalt uppladdade filer: $uploaded" -ForegroundColor Green

# --- Hämta och skriv ut URL ---
$props = Get-AzStorageAccount -ResourceGroupName $ResourceGroupName -Name $saName
$webEndpoint = $props.PrimaryEndpoints.Web

if ($webEndpoint) {
  Write-Host "Static Website URL: $webEndpoint" -ForegroundColor Cyan
} else {
  Write-Host "Kunde inte läsa ut web-endpoint. (Det kan ta någon minut efter enable.)" -ForegroundColor Yellow
}
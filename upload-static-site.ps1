# ===== KONFIG =====
$resourceGroup = "Leon-IaC"
$storageAccountName = Read-Host "Ange storage account name"
$localFolder = "C:\Users\leon.malkoun\OneDrive - IT-Total Sweden AB\Skrivbordet\Public Cloud\mazdastaticwebiac"

# ===== HÄMTA STORAGE ACCOUNT =====
$storage = Get-AzStorageAccount `
    -ResourceGroupName $resourceGroup `
    -Name $storageAccountName

$ctx = $storage.Context

# ===== AKTIVERA STATIC WEBSITE =====
Enable-AzStorageStaticWebsite `
    -Context $ctx `
    -IndexDocument "index.html" `
    -ErrorDocument404Path "404.html"

Write-Host "Static website enabled."

# ===== LADDAR UPP HTML FILER =====
Get-ChildItem -Path $localFolder -Filter *.html | ForEach-Object {

    Set-AzStorageBlobContent `
        -File $_.FullName `
        -Container '$web' `
        -Blob $_.Name `
        -Context $ctx `
        -Force

    Write-Host "Uploaded:" $_.Name
}

Write-Host "Upload klar."
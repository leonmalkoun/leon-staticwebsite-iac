@description('Azure region, t.ex. westeurope eller northeurope.')
param location string = resourceGroup().location

@minLength(3)
@maxLength(24)
@description('Storage account name (3-24, endast små bokstäver och siffror).')
param storageAccountName string

@allowed([
  'StorageV2'
])
param kind string = 'StorageV2'

@allowed([
  'Standard_LRS'
  'Standard_GRS'
  'Standard_RAGRS'
  'Standard_ZRS'
])
param skuName string = 'Standard_LRS'

@allowed([
  'Hot'
  'Cool'
])
param accessTier string = 'Hot'

@allowed([
  'TLS1_2'
])
param minimumTlsVersion string = 'TLS1_2'

param tags object = {}

resource sa 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  kind: kind
  sku: {
    name: skuName
  }
  tags: tags
  properties: {
    allowBlobPublicAccess: true
    minimumTlsVersion: minimumTlsVersion
    supportsHttpsTrafficOnly: true
    accessTier: accessTier
  }
}

output storageAccountId string = sa.id
output storageAccountName string = sa.name

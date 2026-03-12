@description('Azure region. Default = RG location.')
param location string = resourceGroup().location

@minLength(1)
@description('Function App name (måste vara unik i Azure).')
param functionAppName string

@minLength(3)
@maxLength(24)
@description('Storage account name (3-24, endast små bokstäver och siffror).')
param storageAccountName string

@minLength(1)
@description('Table name att skapa i storage account (t.ex. FunctionData).')
param tableName string

@minLength(4)
@description('Log Analytics workspace name.')
param logAnalyticsWorkspaceName string

@minLength(1)
@description('Application Insights name.')
param appInsightsName string

@allowed([
  'dotnet-isolated'
  'node'
  'python'
  'java'
  'powershell'
])
@description('FUNCTIONS_WORKER_RUNTIME')
param functionsWorkerRuntime string

@description('Function runtime version. ~4 är standard för Azure Functions v4.')
param functionsExtensionVersion string = '~4'

@description('Plan name (Consumption Y1).')
param hostingPlanName string = '${functionAppName}-plan'

@description('Tags')
param tags object = {}

var storageSku = 'Standard_LRS'

/*
  Storage account för Function App + Table Storage
*/
resource sa 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  sku: { name: storageSku }
  kind: 'StorageV2'
  tags: tags
  properties: {
    // Normalt för function storage: ingen publik blob som default
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
  }
}

// Hämta nycklar till storage account (för AzureWebJobsStorage)
var storageKeys = listKeys(sa.id, '2023-01-01')

/*
  Skapa tabellen i storage accountet
*/
resource table 'Microsoft.Storage/storageAccounts/tableServices/tables@2023-01-01' = {
  name: '${sa.name}/default/${tableName}'
}

/*
  Log Analytics workspace (för workspace-baserad App Insights)
*/
resource law 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsWorkspaceName
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

/*
  Application Insights (workspace-based)
*/
resource ai 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  kind: 'web'
  tags: tags
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: law.id
  }
}

/*
  Consumption plan (Y1)
*/
resource plan 'Microsoft.Web/serverfarms@2022-09-01' = {
  name: hostingPlanName
  location: location
  kind: 'functionapp'
  tags: tags
  sku: {
    name: 'Y1'
    tier: 'Dynamic'
  }
  properties: {}
}

/*
  Function App
*/
resource fa 'Microsoft.Web/sites@2022-09-01' = {
  name: functionAppName
  location: location
  kind: 'functionapp'
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      appSettings: [
        // Krävs för Functions
        {
          name: 'FUNCTIONS_EXTENSION_VERSION'
          value: functionsExtensionVersion
        }
        {
          name: 'FUNCTIONS_WORKER_RUNTIME'
          value: functionsWorkerRuntime
        }

        // Storage koppling för Functions host
        {
          name: 'AzureWebJobsStorage'
          value: 'DefaultEndpointsProtocol=https;AccountName=${sa.name};AccountKey=${storageKeys.keys[0].value};EndpointSuffix=${environment().suffixes.storage}'
        }

        // Rekommenderat för package/zip deploy
        {
          name: 'WEBSITE_RUN_FROM_PACKAGE'
          value: '1'
        }

        // App Insights koppling
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: ai.properties.ConnectionString
        }
      ]
    }
  }
}

output functionAppId string = fa.id
output functionAppName string = fa.name
output storageAccountId string = sa.id
output tableResourceId string = table.id
output appInsightsId string = ai.id
output logAnalyticsWorkspaceId string = law.id

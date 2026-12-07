// TD 1 - Festival Cloud'n'Roll

@description('Région de déploiement : celle du groupe de ressources')
param location string = resourceGroup().location

@description('Nom du compte de stockage, unique au monde')
param storageName string = 'sttd1${uniqueString(resourceGroup().id)}'

@description('Adresse e-mail qui reçoit les alertes de budget')
param alertEmail string

@description('Montant du budget mensuel, dans la devise de votre abonnement')
param budgetAmount int = 5

@description('Mettre à false si votre abonnement refuse la création du budget')
param deployBudget bool = true

@description('Début du budget : premier jour du mois en cours')
param budgetStartDate string = '${utcNow('yyyy-MM')}-01'

var tags = {
  projet: 'festival'
  environnement: 'td'
}

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageName
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    accessTier: 'Hot'
    allowBlobPublicAccess: true
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storage
  name: 'default'
}

resource siteContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: 'site'
  properties: {
    publicAccess: 'Blob'
  }
}

resource documentsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: 'documents'
  properties: {
    publicAccess: 'None'
  }
}

resource lifecycle 'Microsoft.Storage/storageAccounts/managementPolicies@2023-05-01' = {
  parent: storage
  name: 'default'
  properties: {
    policy: {
      rules: [
        {
          name: 'archivage-documents'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              blobTypes: [
                'blockBlob'
              ]
              prefixMatch: [
                'documents/'
              ]
            }
            actions: {
              baseBlob: {
                tierToCool: {
                  daysAfterModificationGreaterThan: 30
                }
                
                delete: {
                  daysAfterModificationGreaterThan: 365
                }
              }
            }
          }
        }
      ]
    }
  }
}

resource budget 'Microsoft.Consumption/budgets@2023-05-01' = if (deployBudget) {
  name: 'budget-td1'
  properties: {
    category: 'Cost'
    amount: budgetAmount
    timeGrain: 'Monthly'
    timePeriod: {
      startDate: budgetStartDate
    }
    notifications: {
      alerte80: {
        enabled: true
        operator: 'GreaterThan'
        threshold: 80
        contactEmails: [
          alertEmail
        ]
      }
    }
  }
}

output storageAccountName string = storage.name

output siteUrl string = '${storage.properties.primaryEndpoints.blob}site/index.html'
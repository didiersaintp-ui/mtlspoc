# Terraform Outputs

output "aks_cluster_name" {
  description = "Name of the AKS cluster"
  value       = azurerm_kubernetes_cluster.main.name
}

output "aks_cluster_id" {
  description = "ID of the AKS cluster"
  value       = azurerm_kubernetes_cluster.main.id
}

output "aks_kubeconfig" {
  description = "Kubeconfig for the AKS cluster"
  value       = azurerm_kubernetes_cluster.main.kube_config_raw
  sensitive   = true
}

output "aks_fqdn" {
  description = "FQDN of the AKS cluster"
  value       = azurerm_kubernetes_cluster.main.fqdn
}

output "aks_node_resource_group" {
  description = "Resource group containing AKS nodes"
  value       = azurerm_kubernetes_cluster.main.node_resource_group
}

output "kubectl_config_command" {
  description = "Command to configure kubectl"
  value       = "az aks get-credentials --resource-group ${azurerm_resource_group.main.name} --name ${azurerm_kubernetes_cluster.main.name}"
}

output "cluster_info" {
  description = "Summary of cluster information"
  value = {
    name                = azurerm_kubernetes_cluster.main.name
    resource_group      = azurerm_resource_group.main.name
    location            = azurerm_resource_group.main.location
    kubernetes_version  = azurerm_kubernetes_cluster.main.kubernetes_version
    node_count          = var.node_count
    acr_login_server    = azurerm_container_registry.acr.login_server
    key_vault_uri       = azurerm_key_vault.main.vault_uri
  }
}

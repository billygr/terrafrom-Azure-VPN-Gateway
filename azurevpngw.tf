# Provider Authentication Variables
variable "subscription_id" {
  description = "Azure Subscription ID"
  type        = string
  sensitive   = true
}

variable "client_id" {
  description = "Azure Service Principal Client ID"
  type        = string
  sensitive   = true
}

variable "client_secret" {
  description = "Azure Service Principal Client Secret"
  type        = string
  sensitive   = true
}

variable "tenant_id" {
  description = "Azure Tenant ID"
  type        = string
  sensitive   = true
}

# Variables
variable "name" {
  description = "Name of the VPN Gateway"
  type        = string
  default     = "vgw-prod-westeurope-001"
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "westeurope"
}

variable "gateway_type" {
  description = "Type of gateway"
  type        = string
  default     = "Vpn"
  validation {
    condition     = contains(["Vpn", "ExpressRoute"], var.gateway_type)
    error_message = "Gateway type must be either Vpn or ExpressRoute."
  }
}

variable "sku" {
  description = "SKU of the VPN Gateway"
  type        = string
  default     = "VpnGw2AZ"
}

variable "vpn_gateway_generation" {
  description = "Generation of the VPN Gateway"
  type        = string
  default     = "Generation2"
}

variable "vpn_type" {
  description = "VPN type"
  type        = string
  default     = "RouteBased"
  validation {
    condition     = contains(["RouteBased", "PolicyBased"], var.vpn_type)
    error_message = "VPN type must be either RouteBased or PolicyBased."
  }
}

variable "existing_vnet_name" {
  description = "Name of the existing virtual network"
  type        = string
  default     = "vnet-prod-westeurope-001"
}

variable "existing_vnet_resource_group" {
  description = "Resource group of the existing virtual network"
  type        = string
  default     = "rg-azure-prod-001"
}

variable "subnet_address_prefix" {
  description = "Address prefix for the Gateway subnet"
  type        = string
  default     = "172.30.0.0/24"
}

variable "public_ip_name" {
  description = "Name of the public IP address"
  type        = string
  default     = "pip-vgw-prod-westeurope-001"
}

variable "local_network_gateway_name" {
  description = "Name of the local network gateway"
  type        = string
  default     = "lgw-prod-westeurope-001"
}

variable "local_gateway_address_prefixes" {
  description = "Address prefixes for the local network gateway"
  type        = list(string)
  default     = ["172.30.0.0/16"]
}

variable "local_gateway_ip_address" {
  description = "Public IP address of the on-premises VPN device"
  type        = string
  default     = ""  # Will use VPN Gateway's IP if not specified
}

# Data source for existing virtual network
data "azurerm_virtual_network" "existing" {
  name                = var.existing_vnet_name
  resource_group_name = var.existing_vnet_resource_group
}

# Gateway Subnet
resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet"
  resource_group_name  = var.existing_vnet_resource_group
  virtual_network_name = var.existing_vnet_name
  address_prefixes     = [var.subnet_address_prefix]
}

# Public IP Address
resource "azurerm_public_ip" "vpn_gateway" {
  name                = var.public_ip_name
  location            = var.location
  resource_group_name = var.existing_vnet_resource_group
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
}

# Virtual Network Gateway (VPN Gateway)
resource "azurerm_virtual_network_gateway" "vpn" {
  name                = var.name
  location            = var.location
  resource_group_name = var.existing_vnet_resource_group

  type     = var.gateway_type
  vpn_type = var.vpn_type

  active_active = false
  enable_bgp    = false
  sku           = var.sku
  generation    = var.vpn_gateway_generation

  ip_configuration {
    name                          = "default"
    public_ip_address_id          = azurerm_public_ip.vpn_gateway.id
    private_ip_address_allocation = "Dynamic"
    subnet_id                     = azurerm_subnet.gateway.id
  }

  depends_on = [
    azurerm_subnet.gateway,
    azurerm_public_ip.vpn_gateway
  ]
}

# Local Network Gateway
resource "azurerm_local_network_gateway" "onprem" {
  name                = var.local_network_gateway_name
  location            = var.location
  resource_group_name = var.existing_vnet_resource_group
  gateway_address     = var.local_gateway_ip_address != "" ? var.local_gateway_ip_address : azurerm_public_ip.vpn_gateway.ip_address
  address_space       = var.local_gateway_address_prefixes

  depends_on = [
    azurerm_public_ip.vpn_gateway
  ]
}

# Outputs
output "vpn_gateway_id" {
  description = "ID of the VPN Gateway"
  value       = azurerm_virtual_network_gateway.vpn.id
}

output "public_ip_address" {
  description = "Public IP address of the VPN Gateway"
  value       = azurerm_public_ip.vpn_gateway.ip_address
}

output "gateway_subnet_id" {
  description = "ID of the Gateway subnet"
  value       = azurerm_subnet.gateway.id
}

output "local_network_gateway_id" {
  description = "ID of the Local Network Gateway"
  value       = azurerm_local_network_gateway.onprem.id
}

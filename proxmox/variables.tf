variable "proxmox_endpoint" {
  type = string
}

variable "api_token" {
  type      = string
  sensitive = true
  ephemeral = true
}

variable "node_name" {
  type    = string
  default = "proxmox"
}

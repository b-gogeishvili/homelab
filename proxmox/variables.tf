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

variable "debian_cloud_image" {
  type    = string
  default = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-amd64.qcow2"
}

variable "lxc_template" {
  type    = string
  default = "debian-13-standard_13.6-1_amd64.tar.zst"
}

variable "lxc_datastore_id" {
  type    = string
  default = "local-lvm"
}

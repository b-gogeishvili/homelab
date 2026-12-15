resource "proxmox_virtual_environment_container" "traefik-lxc" {
  description = "Traefik - Reverse Proxy"
  tags        = ["lxc", "traefik", "debian-13", "terraform"]

  node_name     = var.node_name
  vm_id         = 103
  unprivileged  = true
  start_on_boot = true
  started       = true

  features {
    nesting = true
  }

  initialization {
    hostname = "traefik"

    dns {
      servers = ["172.24.40.2", "1.1.1.1"]
    }

    ip_config {
      ipv4 {
        address = "172.24.40.3/24"
        gateway = "172.24.40.1"
      }
    }

    user_account {
      keys = [trimspace(file("~/.ssh/homelab.pub"))]
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
  }

  operating_system {
    template_file_id = proxmox_download_file.debian_13_lxc_template.id
    type             = "debian"
  }

  cpu {
    cores = 1
  }

  memory {
    dedicated = 256
    swap      = 0
  }


  disk {
    datastore_id = var.lxc_datastore_id
    size         = 8
  }
}

resource "proxmox_download_file" "debian_13_lxc_template" {
  content_type = "vztmpl"
  datastore_id = "local"
  node_name    = var.node_name
  url          = "http://download.proxmox.com/images/system/${var.lxc_template}"
  file_name    = var.lxc_template
  overwrite    = false
}

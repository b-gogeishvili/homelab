resource "proxmox_virtual_environment_vm" "k8s-master-01" {
  name        = "k8s-master-01"
  description = "Master Node"
  tags        = ["k8s", "debian-13", "terraform"]

  node_name = var.node_name
  vm_id     = 200
  on_boot   = true

  agent {
    enabled = false
  }
  # if agent is not enabled, the VM may not be able to shutdown properly, and may need to be forced off
  stop_on_destroy = true

  cpu {
    cores = 2
  }

  memory {
    dedicated = 2048
  }

  disk {
    import_from  = proxmox_download_file.latest_debian_13_qcow2_img.id
    interface    = "scsi0"
  }

  initialization {
    ip_config {
      ipv4 {
        address = "172.24.40.10/24"
        gateway = "172.24.40.1"
      }
    }

    user_account {
      username = "root"
      keys     = [trimspace(file("~/.ssh/homelab.pub"))]
    }
  }

  network_device {
    bridge = "vmbr0"
  }
}

resource "proxmox_download_file" "latest_debian_13_qcow2_img" {
  content_type = "import"
  datastore_id = "local"
  node_name    = var.node_name
  url = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-amd64.qcow2"
  file_name = "debian-13-cloudimg-amd64.qcow2"
}

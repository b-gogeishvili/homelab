locals {
  k8s_nodes = {
    "k8s-master-01" = { vm_id = 200, ip = "172.24.40.10", cores = 2, memory = 4096, role = "master" }
    "k8s-worker-01" = { vm_id = 210, ip = "172.24.40.21", cores = 2, memory = 2048, role = "worker" }
    "k8s-worker-02" = { vm_id = 211, ip = "172.24.40.22", cores = 2, memory = 2048, role = "worker" }
  }
}

resource "proxmox_virtual_environment_vm" "k8s" {
  for_each = local.k8s_nodes

  name        = each.key
  description = "Kubernetes ${each.value.role} node"
  tags        = ["k8s", each.value.role, "debian-13", "terraform"]

  node_name = var.node_name
  vm_id     = each.value.vm_id
  on_boot   = true

  agent {
    enabled = false
  }
  # if agent is not enabled, the VM may not be able to shutdown properly, and may need to be forced off
  stop_on_destroy = true

  cpu {
    cores = each.value.cores
  }

  memory {
    dedicated = each.value.memory
  }

  disk {
    import_from = proxmox_download_file.latest_debian_13_qcow2_img.id
    interface   = "scsi0"
    size        = 32
  }

  initialization {
    dns {
      servers = ["172.24.40.2"]
    }

    ip_config {
      ipv4 {
        address = "${each.value.ip}/24"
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
  url          = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-amd64.qcow2"
  file_name    = "debian-13-cloudimg-amd64.qcow2"
}

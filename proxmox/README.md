# Proxmox

OpenTofu configuration that creates the VMs and LXC containers on the Proxmox
host, using the [`bpg/proxmox`](https://registry.terraform.io/providers/bpg/proxmox/latest/docs)
provider. It only creates the machines; [Ansible](../ansible) configures what runs on them.

## Resources

| File            | Resource                                        | What it creates                                    |
|-----------------|-------------------------------------------------|----------------------------------------------------|
| `kubernetes.tf` | `proxmox_virtual_environment_vm.k8s`            | Kubernetes VMs, one per entry in `local.k8s_nodes` |
| `kubernetes.tf` | `proxmox_download_file.latest_debian_13_qcow2_img` | Debian 13 cloud image the VMs boot from         |
| `traefik.tf`    | `proxmox_virtual_environment_container.traefik` | Traefik LXC container                              |
| `traefik.tf`    | `proxmox_download_file.debian_13_lxc_template`  | Debian 13 LXC template                             |

### Machines

| Name            | Type | ID  | Address        | CPU | RAM     | Disk  |
|-----------------|------|-----|----------------|-----|---------|-------|
| `k8s-master-01` | VM   | 210 | `172.24.40.10` | 2   | 4096 MB | 32 GB |
| `k8s-worker-01` | VM   | 221 | `172.24.40.21` | 2   | 2048 MB | 32 GB |
| `k8s-worker-02` | VM   | 212 | `172.24.40.22` | 2   | 2048 MB | 32 GB |
| `traefik`       | LXC  | 103 | `172.24.40.3`  | 1   | 256 MB  | 8 GB  |

All machines sit on `vmbr0` in the Homelab network (VLAN 40) with gateway
`172.24.40.1`, and accept the SSH key `~/.ssh/homelab.pub` for `root`.

To add a Kubernetes node, add an entry to `local.k8s_nodes` in `kubernetes.tf`.

## Variables

| Variable             | Default                                   | Description |
|----------------------|-------------------------------------------|-------------|
| `proxmox_endpoint`   | —                                         | Proxmox API URL, e.g. `https://172.24.40.254:8006/` |
| `api_token`          | —                                         | API token as `user@realm!token-id=secret` (sensitive) |
| `node_name`          | `proxmox`                                 | Proxmox node name, as shown under **Datacenter** in the web UI |
| `debian_cloud_image` | Debian 13 `latest` generic cloud image    | URL of the VM image |
| `lxc_template`       | `debian-13-standard_13.6-1_amd64.tar.zst` | LXC template file; list current ones with `pveam available --section system` |
| `lxc_datastore_id`   | `local-lvm`                               | Storage for LXC root disks |

Set them in `terraform.tfvars` in this folder (git-ignored, loaded automatically):

```hcl
proxmox_endpoint = "https://172.24.40.254:8006/"
api_token        = "terraform@pve!tofu=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
```

Or keep the token out of files with an environment variable:

```powershell
$env:TF_VAR_api_token = "terraform@pve!tofu=..."
```

### Creating the API token

**Datacenter → Permissions → API Tokens → Add**, user `terraform@pve`, with
**Privilege Separation** unticked. The secret is shown only once; store it in a
password manager. A lost secret can't be recovered: remove the token and create
a new one.

## Usage

```powershell
tofu init
tofu plan
tofu apply
```

## Notes

- **State is local and git-ignored.** If `terraform.tfstate` is lost, OpenTofu
  no longer knows the machines exist. Either delete them in Proxmox and apply
  again, or bring them back with `import` blocks (VM id format `<node>/<vm_id>`).
- **`overwrite = false` on the downloads.** With it on, every refresh asks the
  download URL for the file size, which can hang, and a new upstream `latest`
  image would make OpenTofu replace the file and every VM built from it.
- **Don't change `node_name` after the first apply**: every resource is tied to
  the node, so OpenTofu would recreate all of them.
- **The QEMU guest agent is off** because the Debian cloud image doesn't include
  it, so `stop_on_destroy` forces VMs off on destroy.
- The provider skips TLS verification (`insecure = true`) because Proxmox uses a
  self-signed certificate on its API.

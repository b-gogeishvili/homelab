# Homelab

Infrastructure as code for my home network and Proxmox host: the router
configuration, the virtual machines and containers, and the software on them.

## Layout

| Folder                   | Tool                 | What it holds                                                        |
|--------------------------|----------------------|----------------------------------------------------------------------|
| [`network/`](./network)  | RouterOS export      | MikroTik router config: VLANs, DHCP, firewall, WireGuard VPN         |
| [`proxmox/`](./proxmox)  | OpenTofu (`bpg/proxmox`) | VMs and LXC containers on the Proxmox host                       |
| [`ansible/`](./ansible)  | Ansible              | Installs and configures the software inside those VMs and containers |

The layers build on each other: the router provides the networks, OpenTofu
creates machines in them, and Ansible configures the machines.

```mermaid
flowchart LR
    NET[network/<br/>MikroTik] -->|VLAN 40 Homelab| PVE
    subgraph PVE[Proxmox host 172.24.40.254]
        TF[proxmox/<br/>OpenTofu] -->|creates| M[VMs and LXCs]
    end
    ANS[ansible/] -->|SSH, configures| M
```

## Homelab network (VLAN 40)

Everything managed here lives in `172.24.40.0/24`. DHCP hands out `.192`–`.253`;
the addresses below are static.

| Address                         | Host                    | Managed by            |
|---------------------------------|-------------------------|-----------------------|
| `172.24.40.1`                   | MikroTik router         | `network/`            |
| `172.24.40.2`                   | Pi-hole (DNS)           | `ansible/` (role ready, host not yet in OpenTofu) |
| `172.24.40.3`                   | Traefik (reverse proxy) | `proxmox/` + `ansible/` |
| `172.24.40.10`                  | `k8s-master-01`         | `proxmox/`            |
| `172.24.40.21`, `172.24.40.22`  | `k8s-worker-01`, `-02`  | `proxmox/`            |
| `172.24.40.100`–`.150`          | Reserved for Kubernetes LoadBalancer services | — |
| `172.24.40.254`                 | Proxmox host            | manual                |

Services are reachable as `<name>.steamland.dev` through Traefik, with a
wildcard Let's Encrypt certificate (DNS challenge through Cloudflare). They are
only reachable from home or over the WireGuard VPN; nothing is port-forwarded.
See [`network/README.md`](./network/README.md) for which networks can reach which.

## Workflow

1. **Network**: change the router, then export its config into
   [`network/config.rsc`](./network/config.rsc) and update the network readme.
2. **Machines**: `tofu apply` in [`proxmox/`](./proxmox).
3. **Software**: `ansible-playbook site.yml` in [`ansible/`](./ansible).

## Requirements

- [OpenTofu](https://opentofu.org) 1.11 or later (the API token uses an ephemeral variable)
- Ansible, run from Linux or WSL
- SSH key pair at `~/.ssh/homelab` and `~/.ssh/homelab.pub`, used for every VM and container
- A Proxmox API token and a Cloudflare DNS API token (see the folder readmes)

## Secrets

No secrets are committed in plain text:

- OpenTofu variables go in `proxmox/terraform.tfvars` or `TF_VAR_*` environment
  variables; `*.tfvars` and state files are git-ignored.
- Ansible secrets are encrypted with Ansible Vault (`vault.yml` files).

## Roadmap

- Move the Kubernetes nodes from Debian to Talos Linux.
- Add the Pi-hole container to OpenTofu and enable its Ansible role.
- Store the OpenTofu state remotely or encrypted, so it can't be lost again.
- Restrict the Proxmox web UI and SSH with the Proxmox firewall.

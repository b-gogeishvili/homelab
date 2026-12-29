# Homelab

My homelab infrastructure, represented as code.

## Layout

| Folder                     | Description                  |
|----------------------------|------------------------------|
| [`network/`](./network)    | RouterOS configuration files |
| [`opentofu/`](./opentofu)  | Infrastructure as Code       |
| [`ansible/`](./ansible)    | Configuration management     |


```mermaid
flowchart TB
    NET((Internet)) --> R["MikroTik hEX<br/>router, firewall, VLANs"]
    VPN["Remote devices"] -. WireGuard .-> R
    R --- SW["Switch"]
    SW ---|"VLAN 50 · Wi-Fi"| AP["Access point<br/>172.24.50.0/24"]
    SW ---|"VLAN 40 · Homelab"| PVE

    subgraph PVE["Proxmox VE · 172.24.40.254"]
        direction TB
        PH["Pi-hole<br/>DNS"]
        TR["Traefik<br/>reverse proxy"]
        subgraph K8S["Kubernetes · kubeadm + Calico"]
            CP["control plane"]
            W1["worker 1"]
            W2["worker 2"]
            CP --- W1
            CP --- W2
        end
    end

    classDef net fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef svc fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef k8s fill:#ede9fe,stroke:#7c3aed,color:#4c1d95
    class R,SW,AP net
    class PH,TR svc
    class CP,W1,W2 k8s
```

## Homelab network (VLAN 40)

Everything managed here lives in `172.24.40.0/24`.
the addresses below are static.

Services are reachable as `<service>.steamland.dev` through Traefik, with a
wildcard Let's Encrypt certificate (DNS challenge through Cloudflare). They are
only reachable from home or over the WireGuard VPN; nothing is port-forwarded.
See [`network/README.md`](./network/README.md) for more information about the network.

## Roadmap

- Add the Pi-hole container to OpenTofu and enable its Ansible role.
- Restrict the Proxmox web UI and SSH with the Proxmox firewall.
- Add Authenic to the cluster.
- Move the Kubernetes nodes from Debian to Talos Linux (far future).

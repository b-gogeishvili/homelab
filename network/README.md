# Network

A MikroTik router running RouterOS 7.25 handles routing for the home network. The full
configuration export is in [config.rsc](./config.rsc).

## Topology

```mermaid
flowchart LR
    ISP[ISP] -->|ether4| WANBR
    VPNC[Remote VPN access] -.->|WireGuard over WAN| WG

    subgraph Router[MikroTik router]
        WANBR["<b>wan-bridge</b><br/>DHCP client, IGMP snooping v3"]
        LANBR["<b>bridge</b><br/>VLAN filtering"]
        WG["<b>wg-homelab</b><br/>WireGuard"]
    end

    WANBR -->|ether3| IPTV[IPTV box]
    LANBR -->|"ether1 trunk<br/>untagged LAN + VLAN 30/40/50"| SW[Homelab switch]
    LANBR -->|"ether2 access<br/>VLAN 30 untagged"| PC[Personal device]

    SW -->|VLAN 30| PERSONAL[Personal]
    SW -->|VLAN 40| HOMELAB[Homelab]
    SW -->|VLAN 50| AP[Wi-Fi access point]

    classDef quiet fill:transparent,stroke:#8b949e,stroke-width:1px
    classDef wan fill:#fff7ed,stroke:#ea580c,stroke-width:3px,color:#7c2d12
    classDef lan fill:#eff6ff,stroke:#2563eb,stroke-width:3px,color:#1e3a8a
    classDef vpn fill:#f0fdf4,stroke:#16a34a,stroke-width:3px,color:#14532d

    class ISP,VPNC,IPTV,SW,PC,PERSONAL,HOMELAB,AP quiet
    class WANBR wan
    class LANBR lan
    class WG vpn

    style Router fill:transparent,stroke:#8b949e,stroke-dasharray:5 5

    linkStyle 0,2 stroke:#ea580c,stroke-width:2px
    linkStyle 1 stroke:#16a34a,stroke-width:2px
    linkStyle 3,4,5,6,7 stroke:#2563eb,stroke-width:2px
```

## Physical ports

| Port     | Bridge       | Role           | Notes                                        |
|----------|--------------|----------------|----------------------------------------------|
| `ether1` | `bridge`     | Homelab Switch | Trunk: untagged LAN, tagged VLANs 30, 40, 50 |
| `ether2` | `bridge`     | Personal Port  | Access port, VLAN 30 untagged                |
| `ether3` | `wan-bridge` | IPTV Box       | Bridged with the ISP port                    |
| `ether4` | `wan-bridge` | ISP Port       | Uplink to the ISP                            |
| `ether5` | —            | —              | Disabled                                     |
| `sfp1`   | —            | —              | Disabled                                     |

## Bridges

- **`bridge`**: The LAN bridge, with `vlan-filtering=yes`. It carries the untagged
  management LAN and the VLAN interfaces. It belongs to the `LAN` interface list.
- **`wan-bridge`**: Bridges the ISP port (`ether4`) with the IPTV box
  (`ether3`), so the set-top box talks to the ISP directly. IGMP snooping
  (v3) is on for multicast IPTV. The router gets its public address
  from a DHCP client on this bridge. It belongs to the `WAN` interface list.

## Networks

| Name     | Interface    | VLAN | Subnet            | Gateway        | DHCP pool                         | DNS servers              |
|----------|--------------|------|-------------------|----------------|-----------------------------------|--------------------------|
| LAN      | `bridge`     | —    | `10.8.8.0/26`     | `10.8.8.1`     | `10.8.8.30` – `10.8.8.62`         | `10.8.8.1`, `1.1.1.1`    |
| Personal | `personal`   | 30   | `172.24.30.0/24`  | `172.24.30.1`  | `172.24.30.128` – `172.24.30.254` | `172.24.40.2`, `1.1.1.1` |
| Homelab  | `homelab`    | 40   | `172.24.40.0/24`  | `172.24.40.1`  | `172.24.40.192` – `172.24.40.253` | `172.24.40.2`, `1.1.1.1` |
| Wi-Fi    | `wi-fi`      | 50   | `172.24.50.0/24`  | `172.24.50.1`  | `172.24.50.16` – `172.24.50.254`  | `172.24.40.2`, `1.1.1.1` |
| VPN      | `wg-homelab` | —    | `192.168.99.0/24` | `192.168.99.1` | — (static per peer)               | —                        |


## WireGuard VPN

The `wg-homelab` interface gives remote devices access to the home
network. The router holds `192.168.99.1/24` on it, and the input firewall accepts
the WireGuard UDP port from the `WAN` list. DDNS through MikroTik IP Cloud is
on, so clients can reach the router by its domain name when the
public address changes.

## Firewall

### Input chain (traffic to the router)

The router evaluates these rules in order:

1. Accept `established`, `related` and `untracked` connections.
2. Drop `invalid` connections.
3. Accept WireGuard (UDP, listen port) from the `WAN` list (logged as
   `IN-ALLOW-WIREGUARD`).
4. Allow Wi-Fi clients to reach the router for DHCP (UDP 67) and DNS
   (TCP/UDP 53).
5. Drop any other traffic from Wi-Fi to the router (`IN-BLOCK-WIFI`).
6. Allow Homelab clients to reach the router for DHCP (UDP 67) and DNS
   (TCP/UDP 53).
7. Drop any other traffic from Homelab to the router (`IN-BLOCK-LAB`).
8. Drop everything else that arrives from the `WAN` list.
Any traffic that no rule matches, such as traffic from LAN, Personal or VPN
clients, is accepted.

### Forward chain (traffic through the router)

1. FastTrack `established`/`related` connections and accept them.
2. Isolate the networks from each other:

   | From \ To | LAN      | Personal | Homelab | Wi-Fi    | VPN      | Internet |
   |-----------|----------|----------|---------|----------|----------|----------|
   | LAN       | —        | allow    | allow   | allow    | allow    | allow    |
   | Personal  | allow    | —        | allow   | allow    | allow    | allow    |
   | Homelab   | **drop** | **drop** | —       | **drop** | **drop** | allow    |
   | Wi-Fi     | **drop** | **drop** | allow   | —        | **drop** | allow    |
   | VPN       | allow    | allow    | allow   | allow    | —        | allow    |

   Wi-Fi → Homelab stays open so that Wi-Fi clients can use the DNS server at
   `172.24.40.2`. The `established,related` rule lets replies through for
   connections that an allowed network started.

3. Drop `invalid` connections.
4. Drop new connections from `WAN` that weren't destination-NATed
   (`FWD-BLOCK-WAN`).

Drops between networks are logged with a `FWD-<FROM>-TO-<TO>` prefix, except
the Homelab → VPN and Wi-Fi → VPN rules. The `invalid` and WAN drops on the
input chain, and the `invalid` drop on the forward chain, are not logged.

## Router services and hardening

| Service       | State    | Details                                                                  |
|---------------|----------|--------------------------------------------------------------------------|
| SSH           | Enabled  | Custom port (masked), `strong-crypto=yes`, RSA host key, allowed from LAN, Personal, Wi-Fi, VPN |
| Winbox        | Enabled  | Allowed from LAN, Personal, Wi-Fi, VPN                                   |
| FTP           | Disabled |                                                                          |
| Telnet        | Disabled |                                                                          |
| WWW           | Disabled |                                                                          |
| Reverse proxy | Disabled |                                                                          |
| API           | Disabled |                                                                          |
| API-SSL       | Disabled |                                                                          |

The service allow-lists include Wi-Fi, but the input firewall drops all
Wi-Fi traffic to the router except DHCP and DNS. In practice, you can only
manage the router from LAN, Personal or the WireGuard VPN.

Other restrictions:

- Neighbor discovery runs only on the `LAN` interface list.
- MAC server and MAC Winbox are limited to the `LAN` interface list.
- IPv6 is disabled.


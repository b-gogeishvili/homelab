# Network

A MikroTik router running RouterOS 7.25 handles routing for the home network. The full
configuration export is in [config.rsc](./config.rsc). This document
explains what that configuration does.

## Topology

```mermaid
flowchart TD
    ISP[ISP / Magti] -->|ether4| WANBR
    VPNC[Remote VPN clients] -.->|WireGuard over WAN| WG

    subgraph Router[MikroTik router]
        WANBR[wan-bridge<br/>DHCP client, IGMP snooping v3]
        LANBR[bridge<br/>VLAN filtering]
        WG[wg-homelab<br/>WireGuard]
    end

    WANBR -->|ether3| IPTV[IPTV box]
    LANBR -->|ether1 trunk<br/>untagged LAN + VLAN 30/40/50| SW[Homelab switch]
    LANBR -->|ether2 access<br/>VLAN 30 untagged| PC[Personal device]

    SW -->|VLAN 30| PERSONAL[Personal]
    SW -->|VLAN 40| HOMELAB[Homelab]
    SW -->|VLAN 50| AP[Wi-Fi access point]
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
  from a DHCP client on this bridge (comment `Magti`). It belongs to the `WAN`
  interface list.

## Networks

| Name     | Interface    | VLAN | Subnet            | Gateway        | DHCP pool                         | DNS servers              |
|----------|--------------|------|-------------------|----------------|-----------------------------------|--------------------------|
| LAN      | `bridge`     | —    | `10.8.8.0/26`     | `10.8.8.1`     | `10.8.8.30` – `10.8.8.62`         | `10.8.8.1`, `1.1.1.1`    |
| Personal | `personal`   | 30   | `172.24.30.0/24`  | `172.24.30.1`  | `172.24.30.128` – `172.24.30.254` | `172.24.40.2`, `1.1.1.1` |
| Homelab  | `homelab`    | 40   | `172.24.40.0/24`  | `172.24.40.1`  | `172.24.40.192` – `172.24.40.253` | `172.24.40.2`, `1.1.1.1` |
| Wi-Fi    | `wi-fi`      | 50   | `172.24.50.0/24`  | `172.24.50.1`  | `172.24.50.16` – `172.24.50.254`  | `172.24.40.2`, `1.1.1.1` |
| VPN      | `wg-homelab` | —    | `192.168.99.0/24` | `192.168.99.1` | — (static per peer)               | —                        |

Addresses outside the DHCP pools are kept for static assignments. In Homelab
these include Pi-hole (`172.24.40.2`), the Kubernetes nodes (`172.24.40.10` and
up) and the Proxmox host (`172.24.40.254`), which sits just past the end of the
pool. The VLANs
use `172.24.40.2`, a host in the Homelab network, as their primary DNS server.
Cloudflare DNS (`1.1.1.1`) is the fallback.

### Bridge VLAN table

| VLAN | Tagged           | Untagged |
|------|------------------|----------|
| 30   | `ether1`, bridge | `ether2` |
| 40   | `ether1`, bridge | —        |
| 50   | `ether1`, bridge | —        |

## WireGuard VPN

The `wg-homelab` interface (MTU 1420) gives remote devices access to the home
network. The router holds `192.168.99.1/24` on it, and the input firewall accepts
the WireGuard UDP port from the `WAN` list. DDNS through MikroTik IP Cloud is
on, so clients can reach the router by its `*.sn.mynetname.net` name when the
public address changes.

| Peer            | Address           | Device             |
|-----------------|-------------------|--------------------|
| `zenbook-linux` | `192.168.99.2/32` | Zenbook (Linux)    |
| `zenbook-win`   | `192.168.99.3/32` | Zenbook (Windows)  |
| `macbook`       | `192.168.99.4/32` | MacBook            |

The listen port and peer public keys are masked in the export.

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

### NAT

Outbound traffic that leaves through the `WAN` list is masqueraded.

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

User `bgogeishvili` has an `ssh-ed25519` public key (`zen`) for key-based SSH login.

Other restrictions:

- Neighbor discovery runs only on the `LAN` interface list.
- MAC server and MAC Winbox are limited to the `LAN` interface list.
- IPv6 is disabled.

## System

- Time zone: `Asia/Tbilisi`.
- The NTP client is on and syncs from `time.cloudflare.com`.
- DDNS through IP Cloud is on.

## Applying the configuration

Upload [config.rsc](./config.rsc) to the router and import it:

```routeros
/import file-name=config.rsc
```

The export masks secrets and identifiers as `[MASKED]`. Before you import,
replace them with real values: the `wan-bridge` admin MAC, the WireGuard listen
port (in the interface and the `allow WAN wireguard` rule), the peer public keys,
the SSH port, and the user's SSH key.

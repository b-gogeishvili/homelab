TODO: use dynamic hosts

# Ansible

Configures the software inside the VMs and containers that
[OpenTofu](../proxmox) creates. Ansible connects over SSH as `root` with the
key `~/.ssh/homelab`.

## Running Ansible from Windows

Ansible doesn't run natively on Windows; use WSL. If you run it from the
Windows checkout (`/mnt/c/...`), Ansible sees the folder as world-writable and
ignores `ansible.cfg` for security. Point to it explicitly:

```sh
cd /mnt/c/Users/<you>/Workspace/homelab/ansible
export ANSIBLE_CONFIG=$PWD/ansible.cfg
```

Or clone the repo inside WSL (e.g. `~/homelab`) and run it from there.

## Layout

```
ansible/
  ansible.cfg              # uses inventory/ as the inventory
  site.yml                 # main playbook
  inventory/
    containers.yaml        # group "containers": pi-hole, traefik
    kubernetes.yaml        # group "kubernetes": master, worker-01, worker-02
    group_vars/
      all.yaml             # SSH user and key, CPU architecture
    host_vars/
      traefik/
        vars.yml           # Traefik version, token reference
        vault.yml          # encrypted secrets
  roles/
    traefik/
    pihole/
```

## Inventory

Both inventory files add their group under the parent group `proxmox`; Ansible
merges every file in `inventory/`.

| Group        | Host        | Address        |
|--------------|-------------|----------------|
| `containers` | `pi-hole`   | `172.24.40.2`  |
| `containers` | `traefik`   | `172.24.40.3`  |
| `kubernetes` | `master`    | `172.24.40.10` |
| `kubernetes` | `worker-01` | `172.24.40.21` |
| `kubernetes` | `worker-02` | `172.24.40.22` |

Keep the addresses in sync with [`../proxmox`](../proxmox).

### Variables

Variables go in `inventory/group_vars/<group>.yaml` or
`inventory/host_vars/<host>.yaml` (or a folder of the same name). The name must
match the group or host exactly. These files hold plain variables, without an
`all:`/`vars:` wrapper. A host's own variables override its groups', and
`-e` on the command line overrides everything.

To see the variables a host ends up with:

```sh
ansible-inventory --host traefik
```

## Secrets

Secrets are encrypted with Ansible Vault in `vault.yml` files, next to a
`vars.yml` that refers to them, so you can see which variables exist without
decrypting:

| Variable (in `vars.yml`)           | Secret (in `vault.yml`) |
|------------------------------------|-------------------------|
| `traefik_cloudflare_dns_api_token` | `vault_cf_dns_api_token` |

```sh
ansible-vault edit inventory/host_vars/traefik/vault.yml
```

Pass the vault password when running a playbook with `--ask-vault-pass`.

## Roles

### `traefik`

Installs Traefik as a systemd service running as the `traefik` user.

- Downloads the release pinned by `traefik_version` into
  `/opt/traefik/<version>/` and links it to `/usr/local/bin/traefik`, so
  changing the version and re-running upgrades it.
- Copies `files/traefik.yml` to `/etc/traefik/` (restarts Traefik) and
  `files/dynamic/` to `/etc/traefik/dynamic/`. Traefik watches the dynamic
  folder, so new or changed routes apply without a restart.
- Certificates come from Let's Encrypt with the Cloudflare DNS challenge and are
  stored in `/etc/traefik/acme/acme.json`.

To add a route, add a file to `roles/traefik/files/dynamic/` like the existing
ones and run the playbook.

**Cloudflare token**: create it in Cloudflare under **My Profile → API Tokens**
with only **Zone → DNS → Edit** on `steamland.dev`. If it's lost, **Roll** it
there and update the vault.

### `pihole`

Installs Pi-hole with the official installer in unattended mode, seeded from
`templates/pihole.toml.j2` (upstream DNS, `listeningMode = "ALL"` so the
other VLANs can use it, and local records pointing the `*.steamland.dev` names
at Traefik). Pi-hole rewrites `pihole.toml` itself, so the template is only
written on the first install; run with `-e pihole_force_config=true` to push it
again.

Not enabled yet: it's commented out in `site.yml`, and it needs
`pihole_admin_password` (from a vault) before it can run.

## Usage

```sh
ansible-inventory --graph                          # check the inventory
ansible all -m ping                                # check SSH access
ansible-playbook site.yml --ask-vault-pass --check --diff   # dry run
ansible-playbook site.yml --ask-vault-pass
ansible-playbook site.yml --ask-vault-pass --limit traefik  # one host
```

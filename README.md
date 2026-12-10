# playbooks
Runbooks that I use to manage my servers, run with [vall](https://packages.andreasbackstrom.se/#vall)
(agentless, SSH only, one static binary). Previously these were Ansible playbooks.

## Install vall
Download the latest release for your platform from
**<https://packages.andreasbackstrom.se/#vall>**, then:

```
tar -xzf vall_vX.Y.Z_linux_amd64.tar.gz
sudo install -m 0755 vall_vX.Y.Z_linux_amd64/vall /usr/local/bin/vall
vall version
```

## Setup
1. Copy `secrets.example.yml` to `group_vars/all.yml` and fill it in
   (`target_user`, `ntfy_topic`, `github_token`, `pubkey`).
2. Encrypt it: `vall vault encrypt group_vars/all.yml`. Other group files
   (`group_vars/proxmox.yml`, ...) are created with `vall vault create`. vall's vault
   is **not** compatible with Ansible Vault, so old Ansible-encrypted files must be recreated.
3. Copy `versions.example.yml` to `versions.yml` and set the versions you want to
   pin (see [Versions](#versions)). `versions.yml` is gitignored.
4. `inventory.ini` is the same INI format as before. Groups used: `homelab`, `runners`, `vps`,
   `proxmox` (host that carries the Proxmox API settings) and `pangolin` (same, for Pangolin).

vall asks for the vault password only when an encrypted file is needed
(`--vault-password-file` avoids the prompt).

## Update servers
```
vall apply update.yml -i inventory.ini --ask-become-pass -u USERNAME
```
Use `-l GROUP` to limit to a group or host from `inventory.ini`.
Shell alias (in `~/.bashrc`): `update-local [GROUP]`.

## Runbooks
| File | What it does |
|---|---|
| `update.yml` | apt dist-upgrade, reboot if required |
| `check-hosts.yml` | OS, kernel, IP and uptime (`vall ping` for plain reachability) |
| `deploy-standard-vm.yml` | update, SSH key + hardening, apps, Docker, Newt, aliases |
| `deploy-ssh-key.yml` | install `pubkey` for `target_user`, key-only SSH, no root login |
| `install-apps.yml`, `install-docker.yml`, `install-syncthing.yml` | provisioning |
| `install-newt.yml` | install/upgrade Newt (bump `newt_version` and `newt_sha256` in `versions.yml`) |
| `update-pangolin.yml` | update a self-hosted Pangolin stack (Pangolin, Gerbil, Traefik, Badger) with backup and rollback |
| `install-github-runner.yml` | self-hosted runner: `-l runners -e github_repo=OWNER/REPO` |
| `reboot-notify.yml` | ntfy notification when a host needs a reboot |
| `add-aliases.yml` | add shell aliases for `target_user` |
| `deploy-ct.yml` | create a Proxmox LXC container (`-e node=... -e ct_hostname=...`) |
| `create-resource.yml` | publish a service via Pangolin (replaces `create_resource.sh`) |

Run any of them with `vall apply <file> -i inventory.ini -l <group> --ask-become-pass`.

## Set up on a new machine
Some files are deliberately **not in git** (`inventory.ini`, `group_vars/`, `versions.yml`,
`secrets.yml`). A fresh clone has only the runbooks and the `*.example.yml` templates, so
either restore those files from your own backup or recreate them as below.

1. **Install vall** (see [Install vall](#install-vall)) and check it with `vall version`.
2. **Clone this repo** and work from its directory:
   ```
   git clone <this repo's URL> playbooks && cd playbooks
   ```
3. **SSH access.** vall only needs SSH: a key in `ssh-agent` or `~/.ssh/id_ed25519`, with its
   public half authorised on every server. A key for one host or group can be set with an
   `ssh_key` variable in `group_vars`/`host_vars`. Use `vall known-hosts scan` to seed
   `~/.ssh/known_hosts`, or accept new hosts on first contact. `deploy-ssh-key.yml` installs
   your public key and hardens sshd, but it needs working SSH access to start with.
4. **Restore or recreate the ignored files:**
   - **Inventory:** copy it from your backup, or write one (INI, one host per line):
     ```
     [homelab]
     host1.example.lan

     [pangolin]
     vps.example.com
     ```
     Groups used by the runbooks: `homelab`, `runners`, `vps`, `proxmox`, `pangolin`.
   - **Secrets:** `cp secrets.example.yml group_vars/all.yml`, fill it in, then
     `vall vault encrypt group_vars/all.yml`. Create other group files with
     `vall vault create group_vars/<group>.yml`. vall's vault is not compatible with Ansible
     Vault, so old Ansible-encrypted files must be recreated.
   - **Versions:** `cp versions.example.yml versions.yml` and set the versions
     ([Versions](#versions)).
5. **Per-group settings**, in vaulted files (`vall vault create group_vars/<group>.yml`):
   - `group_vars/proxmox.yml`: `proxmox_url`, `proxmox_token_id`, `proxmox_token_secret`
     (`deploy-ct.yml`)
   - `group_vars/pangolin.yml`: `pangolin_url`, `pangolin_org`, `pangolin_api_key`
     (`create-resource.yml`), plus `docker_stacks_dir` for `update-pangolin.yml`
     (see the header of that runbook)
   - `group_vars/all.yml` (or a group file): `newt_endpoint` (your Pangolin URL). Each Newt
     site in Pangolin has its own ID and secret, so put `newt_id` and `newt_secret` in
     `host_vars/HOST.yml` (`vall vault create host_vars/HOST.yml`), one file per host
     (`install-newt.yml`)
6. **Test with something harmless:**
   ```
   vall ping -i inventory.ini -u USERNAME                  # reachability, OS, uptime
   vall apply check-hosts.yml -i inventory.ini -u USERNAME  # read-only
   ```
   Then a real run, narrowed to one host: `vall apply update.yml -i inventory.ini -l HOST -u USERNAME --ask-become-pass`.

## Versions
Pinned versions live in **`versions.yml`**, which is gitignored (it is not part of the repo,
so keep a copy of your own). `versions.example.yml` lists every key with a placeholder.
Runbooks pull the file in with `- include: versions.yml`, so they must be run from this
directory (or given the full path to the runbook).

| Key | Used by | Where to find the latest stable release |
|---|---|---|
| `pangolin_version`, `gerbil_version`, `badger_version` | `update-pangolin.yml` | GitHub releases of `fosrl/pangolin`, `fosrl/gerbil`, `fosrl/badger` |
| `traefik_version` | `update-pangolin.yml` | GitHub releases of `traefik/traefik` (tags start with `v`) |
| `newt_version`, `newt_sha256` | `install-newt.yml` (also via `deploy-standard-vm.yml`) | GitHub releases of `fosrl/newt`; hash: `sha256sum newt_linux_amd64` |
| `runner_version` | `install-github-runner.yml` | GitHub releases of `actions/runner` |

To change a version: edit `versions.yml`, or override once with `-e`, e.g.
`vall apply update-pangolin.yml -e pangolin_version=1.20.0`. A name set in a runbook's own
`vars:` or with `-e` wins over `versions.yml`. A missing name stops vall with
`undefined variable` before it connects to anything.

## Variables and secrets
| File | Contents | In git? |
|---|---|---|
| `group_vars/*.yml`, `host_vars/*` | per-group / per-host settings and secrets, vault-encrypted (`vall vault ...`) | no |
| `versions.yml` | pinned versions, plain text | no |
| `inventory.ini` | hosts and groups | no |
| `secrets.yml` | local scratch secrets | no |
| `*.example.yml` | templates with placeholders | yes |

Vall loads **one** file per group name (the first of `.yml`, `.yaml`, no extension), so a
second `group_vars/all` file next to `all.yml` is ignored. Variable priority, lowest to highest:
`group_vars/all`, other `group_vars`, `host_vars`, the runbook's `vars:`, `-e`. Only the
`*.example.yml` files belong in this repo: never put real hostnames, paths, tokens or keys
in a runbook, a comment or this README.

## Handy checks
```
vall ping -i inventory.ini -l GROUP -u USERNAME          # can I reach the hosts?
vall actions                                              # every action a runbook can use
vall apply RUNBOOK.yml -i inventory.ini -l HOST ...       # -l narrows, never widens, the runbook's hosts
vall vault view group_vars/GROUP.yml                      # check what a vaulted file contains
```
Runbooks are checked before anything connects: unknown actions, bad arguments and undefined
variables are reported immediately (exit code 2) with nothing touched.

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
3. `inventory.ini` is the same INI format as before. Groups used: `homelab`, `runners`, `vps`,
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
| `install-newt.yml` | install/upgrade Newt (bump `version` and `newt_sha256`) |
| `install-github-runner.yml` | self-hosted runner: `-l runners -e github_repo=OWNER/REPO` |
| `reboot-notify.yml` | ntfy notification when a host needs a reboot |
| `add-aliases.yml` | add shell aliases for `target_user` |
| `deploy-ct.yml` | create a Proxmox LXC container (`-e node=... -e ct_hostname=...`) |
| `create-resource.yml` | publish a service via Pangolin (replaces `create_resource.sh`) |

Run any of them with `vall apply <file> -i inventory.ini -l <group> --ask-become-pass`.

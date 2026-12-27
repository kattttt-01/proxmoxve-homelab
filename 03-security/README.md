# 03 - Security
 
Hardening of the Proxmox VE node and its containers: restricted access, a firewall that says who can talk to whom and on which ports, brute-force protection, an internal decoy (honeypot) and tests that prove the measures work.
 
NAT and a private network hide addresses, but they do not filter traffic. This phase adds the rules that decide which host can reach which service.
 
> **Status:** design and automation completed; execution on the lab node pending. The scripts were checked with `shellcheck` and rehearsed in dry-run mode, but they have not been run on the real Proxmox VE yet: run them in order, keep the VirtualBox console at hand and tick the boxes in [Verification](#verification) as each test passes.
 
## Quick start (automated)
 
Everything below is implemented as scripts in [`scripts/`](scripts/). Each one supports `DRY_RUN=1` (prints what it would do and changes nothing), backs up the files it modifies in `/root/security-backups/` and can be undone with `99-rollback.sh`.
 
1. Take the VirtualBox snapshot (rollback point) and copy the repository to the node (`scp -r` or `git clone`).
2. On Windows create an SSH key (`ssh-keygen -t ed25519`) and copy the `.pub` file to the node, for example `/root/admin.pub`.
3. Rehearse and then run, as `root` on the node:
 
```bash
cd proxmoxve-homelab/03-security/scripts
export ADMIN_USER=<your-admin-name> PUBKEY_FILE=/root/admin.pub ADMIN_IP=192.168.1.21 NODE_IP=192.168.1.142
 
DRY_RUN=1 bash apply-all.sh     # rehearsal: changes nothing
bash apply-all.sh               # real run, pausing at the risky points
```
 
| Script | What it does | Safety net |
| ------ | ------------ | ---------- |
| `00-preflight.sh` | Checks root, Proxmox VE, Debian 13, addresses, Internet, templates and the snapshot | Changes nothing |
| `10-node-access.sh` | Named administrator with sudo and SSH key, Proxmox user and role, key-only SSH, panel and SSH listening on one address | Validates `sshd` before reloading; keep a second session open |
| `20-firewall.sh` | Installs the node and container rules and enables the firewall | **Dead-man switch:** the firewall stops by itself after 300 s unless you run `20-firewall.sh --confirm` |
| `30-services.sh` | fail2ban with the Proxmox filter, automatic updates, Lynis, debsecan | Tests the configuration before starting |
| `40-containers.sh` | Unprivileged check, limits, named user with key, key-only SSH inside containers | No fail2ban in unprivileged containers (they cannot change netfilter) |
| `50-honeypot.sh` | Creates CT 103, installs OpenCanary with believable banners, applies its firewall, plants a honeytoken | Decoy egress blocked except syslog |
| `60-validate.sh` | Runs the automatable tests T01-T12 and writes `evidence/report-<date>.md` | Read-only |
| `99-rollback.sh` | `--firewall`, `--ssh`, `--pveproxy` or `--all` | Back to the previous state |
 
Two tests stay manual: T02 (the 2FA prompt, enabled in the web panel: **Datacenter → Permissions → Two Factor → Add → TOTP**) and the ban test of T07. Save screenshots in `screenshots/` and the generated reports in `evidence/`.
 
## Goal
 
Reduce the attack surface and limit the damage of a compromise, so that:
 
- only the administration PC can manage the node;
- every service accepts connections only from the hosts that need it (for example, the database only from the web server);
- a compromised container cannot reach the hypervisor, the database or the Internet freely;
- suspicious activity is detected and recovery is possible.
 
## Infrastructure overview
 
![Infrastructure diagram](../docs/architecture.png)
 
The diagram shows the physical host, VirtualBox, Proxmox VE, the two bridges and the containers with their IP addresses and permitted flows. Editable source: [`docs/architecture.svg`](../docs/architecture.svg).
 
## Threat model (summary)
 
| ID | Scenario | Main measures |
| -- | -------- | ------------- |
| E1 | Compromised device on the home network tries to reach the panel or SSH | Firewall with `management` IPSet, 2FA, SSH keys |
| E2 | Brute force or reused credentials against SSH and the panel | SSH keys, 2FA, fail2ban |
| E3 | Compromised web container tries to reach the database, the node or the Internet | Per-container firewall, egress filtering, different credentials per service |
| E4 | Own configuration mistakes | Lynis, scans, snapshots |
| E5 | Malware on the Windows host | Updates, disk encryption, single allowed admin IP |
| E6 | Automated / AI-assisted attacker (fast scanning, exploitation and lateral movement) | Minimal attack surface, segmentation, decoy, automatic response |
 
Why AI-assisted attackers matter here: recent reports describe agents that chain several attack stages with little human input and that can rotate IP addresses to evade blocklists, so the design relies on things that do not depend on the source IP (keys, 2FA, segmentation, tripwires) and on fast detection. The full study, with sources, is in the project document.
 
## Design decisions
 
- **Deny by default.** The firewall policy is `DROP` for incoming traffic on the node and on every container.
- **One administrator.** The IPSet `management` contains a single IP (the administration PC). The alias `local_network` is pinned to the node's own IP so the default rules do not open SSH/API to the whole LAN.
- **Node services listen only on `vmbr0`.** The panel (`pveproxy`) and SSH do not listen on `10.10.10.1`, so containers cannot reach them even if a rule is wrong.
- **Containers are reached through the node.** SSH to containers is only accepted from `10.10.10.1` (jump host).
- **Egress filtering.** Containers can only send what they need (DNS, updates, and the documented flows). The honeypot can only send syslog to `srv-mon`.
- **Documented exception.** `vmbr1` has the host IP `10.10.10.1` because the node is the NAT gateway. This is mitigated by the two points above.
- **Honeypot as a tripwire.** OpenCanary is used as an internal alarm, not as a research trap. Default honeypots can be fingerprinted, so the design also uses honeytokens (fake credentials) that are not detectable by fingerprinting.
- **Known vulnerabilities are tracked with their fixes** in [`docs/cve-register.md`](../docs/cve-register.md), and `debsecan` reports fixable CVEs on the node (test T12).
- **Tools chosen with vulnerability data** (see [`docs/tool-selection.md`](../docs/tool-selection.md)): **PostgreSQL 17** for the database and **Prometheus + Alertmanager** (blackbox and node exporters) for monitoring. Zabbix is open source (AGPLv3 since 7.0) but is heavier and has a longer vulnerability history; MariaDB remains a valid alternative.
- **Not adopted (studied):** Wazuh (needs about 4 vCPU and 8 GiB RAM), Zabbix, Grafana, Suricata on the node, T-Pot, and `FORWARD` policy in `DROP` with nftables (optional extension).
 
## Permitted flows
 
| ID | Source | Destination | Port | Action |
| -- | ------ | ----------- | ---- | ------ |
| F1 | Admin PC `192.168.1.21` | Node `192.168.1.142` | 8006/TCP | Allow |
| F2 | Admin PC | Node | 22/TCP | Allow |
| F3 | Rest of the LAN | Node | any | Deny |
| F4 | Containers | Node `10.10.10.1` | ICMP echo | Allow |
| F5 | Containers | Node | rest | Deny and log |
| F6 | Node `10.10.10.1` | All containers | 22/TCP | Allow |
| F7 | LAN | `srv-web` | 80, 443/TCP | Allow (phase 4, DNAT) |
| F8 | `srv-web` | `srv-db` | 5432/TCP (PostgreSQL) | Allow |
| F9 | Any other source | `srv-db` | all | Deny and log |
| F10 | `srv-mon` | `srv-web`, `srv-db` | 9100/TCP (node_exporter) | Allow (phase 6) |
| F11 | `srv-mon` | `srv-web` | 80, 443/TCP (HTTP probe) | Allow (phase 6) |
| F12 | Containers | Honeypot `10.10.10.14` | decoy ports | Allow and log |
| F13 | Honeypot | `srv-mon` | 514/UDP | Allow |
| F14 | Honeypot | anything else | all | Deny |
| F15 | `srv-web`, `srv-db`, `srv-mon` | Internet | 53, 80, 443 | Allow |
| F16 | Anything else | anything | all | Deny and log |
 
The administrator reaches the Prometheus and Alertmanager interfaces through an SSH tunnel via the node (F2 and F6), so no extra port is opened for them. PostgreSQL availability is published locally on `srv-db` (`pg_isready` + textfile collector), so `srv-mon` never connects to the database port.
 
## Files
 
```
03-security/
├── README.md
├── configs/
│   ├── firewall/          # cluster.fw, host.fw and one file per container (100-103)
│   ├── ssh/               # sshd hardening drop-in
│   ├── pveproxy/          # panel listening address
│   ├── fail2ban/          # jail.local and Proxmox filter
│   ├── unattended-upgrades/
│   ├── opencanary/        # example configuration (placeholders)
│   ├── postgresql/        # listen address, pg_hba.conf and least-privilege role (phase 5)
│   └── monitoring/        # Prometheus/alert examples and textfile scripts (phase 6 preview)
├── scripts/
│   ├── lib.sh, apply-all.sh
│   ├── 00-preflight.sh ... 60-validate.sh, 99-rollback.sh
│   ├── baseline.sh        # ports + Lynis index (run before and after)
│   └── test-flows.sh      # checks TCP flows against the matrix
├── evidence/              # baselines and validation reports
└── screenshots/
```
 
Rules in the `.fw` files use literal IPs on purpose, and lines starting with `|` are disabled rules for later phases.
 
## Steps
 
Take a VirtualBox snapshot before every critical step. A firewall mistake can cut off the panel and SSH; the VirtualBox console does not depend on the network and is the way back in (`pve-firewall stop`).
 
### 1. Baseline ("before" evidence)
 
```powershell
# On Windows, with the VM running
& "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" snapshot "pve" take "pre-security" --live
```
 
On the node and on a container:
 
```bash
apt install lynis
bash scripts/baseline.sh before
```
 
![Baseline](screenshots/01-baseline.png)
 
### 2. Named administrator and 2FA
 
```bash
apt install sudo
adduser <admin-user>
usermod -aG sudo <admin-user>
pveum user add <admin-user>@pam --comment "Named administrator"
pveum acl modify / --users <admin-user>@pam --roles Administrator
```
 
Then, in the web panel: **Datacenter → Permissions → Two Factor → Add → TOTP**, and save the recovery keys. Log in with the new user and confirm that 2FA works before restricting `root`.
 
![2FA](screenshots/02-two-factor.png)
 
### 3. SSH with keys and node services on one address
 
On Windows, create a key and install it for the new user (password login still works at this point):
 
```powershell
ssh-keygen -t ed25519
type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh <admin-user>@192.168.1.142 "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
```
 
On the node, apply [`configs/ssh/10-hardening.conf`](configs/ssh/10-hardening.conf) and [`configs/pveproxy/pveproxy`](configs/pveproxy/pveproxy). Keep a second SSH session open while testing:
 
```bash
cp configs/ssh/10-hardening.conf /etc/ssh/sshd_config.d/10-hardening.conf
sshd -t && systemctl reload ssh
cp configs/pveproxy/pveproxy /etc/default/pveproxy
systemctl restart pveproxy
ss -tlnp | grep -E ':(22|8006)\s'
```
 
If SSH uses socket activation (`ssh.socket`), set the listening address there instead.
 
Optional `~/.ssh/config` on Windows to reach containers through the node:
 
```
Host pve
    HostName 192.168.1.142
    User <admin-user>
 
Host srv-web
    HostName 10.10.10.11
    User <container-user>
    ProxyJump pve
```
 
![SSH hardening](screenshots/03-ssh-hardening.png)
 
### 4. Firewall
 
Order matters. Define the objects first and enable the firewall last:
 
1. Reserve the administration PC address in the router (DHCP reservation).
2. **Datacenter → Firewall → Alias / IPSet:** create the aliases, the IPSet `management` (only the admin PC) and override `local_network` with `192.168.1.142`. Reference: [`configs/firewall/cluster.fw`](configs/firewall/cluster.fw).
3. **Node → Firewall:** add the rules from [`host.fw`](configs/firewall/host.fw).
4. **Container 101 (test container) → Firewall:** options (`policy_in: DROP`, `ipfilter`, `macfilter`), rules from [`101.fw`](configs/firewall/101.fw), and make sure the **Firewall** checkbox is ticked on its network interface. Test it first.
5. Repeat for the remaining containers.
6. **Datacenter → Firewall → Options → Firewall: Yes.**
 
```bash
pve-firewall status
```
 
The files can also be placed directly under `/etc/pve/firewall/` and `/etc/pve/nodes/homelab/host.fw`. Egress filtering starts with `policy_out: ACCEPT`; switch it to `DROP` once the `OUT` rules are tested.
 
![Firewall rules](screenshots/04-firewall-rules.png)
 
### 5. Brute-force protection and automatic updates
 
```bash
apt install fail2ban unattended-upgrades apt-listchanges
cp configs/fail2ban/jail.local /etc/fail2ban/jail.local
cp configs/fail2ban/filter.d/proxmox.conf /etc/fail2ban/filter.d/proxmox.conf
cp configs/unattended-upgrades/20auto-upgrades /etc/apt/apt.conf.d/20auto-upgrades
systemctl restart fail2ban
fail2ban-client status
```
 
Check the Proxmox filter with `fail2ban-regex` before relying on it. Containers get the same automatic updates (`40-containers.sh`); fail2ban is not installed in unprivileged containers because they cannot change netfilter.
 
### 6. Container hardening
 
```bash
pct config 100 | grep -E 'unprivileged|features'   # unprivileged: 1, no nesting
pct set 100 --memory 512 --cores 1                  # resource limits (adjust per service)
```
 
Inside each container: a named user with sudo, SSH keys only, `PermitRootLogin no`, and different credentials per service.
 
### 7. Honeypot (CT 103) and honeytokens
 
Create CT 103 (Debian 13, unprivileged, 512 MB, `10.10.10.14/24`, gateway `10.10.10.1`) **without SSH**; administer it from the node with `pct enter 103`. Temporarily allow outbound traffic to install OpenCanary:
 
```bash
apt update && apt install -y python3-venv python3-dev build-essential libssl-dev libffi-dev
python3 -m venv /opt/opencanary-env
/opt/opencanary-env/bin/pip install opencanary
/opt/opencanary-env/bin/opencanaryd --copyconfig
```
 
Edit `/etc/opencanaryd/opencanary.conf` using [`configs/opencanary/opencanary.conf.example`](configs/opencanary/opencanary.conf.example) as a guide (check the OpenCanary documentation for the options of your version), customise the banners so they look like a real Debian 13 system, start it with `opencanaryd --start` and put `policy_out: DROP` back.
 
Honeytokens: place a file with **fake** credentials pointing to the decoy (for example a `.env.bak` in the web server). Never put real secrets in it. Any use of those credentials is an alert.
 
![Honeypot](screenshots/05-honeypot.png)
 
## Verification
 
Evidence for each test goes in `screenshots/`.
 
| ID | Test | How | Expected | Done |
| -- | ---- | --- | -------- | ---- |
| T01 | Node listens only where intended | `ss -tulpn` on the node | Panel and SSH only on `192.168.1.142` | [ ] |
| T02 | Panel from the admin PC | `https://192.168.1.142:8006` | Works and asks for the 2FA code | [ ] |
| T03 | SSH rejects root and passwords | `ssh root@192.168.1.142`; `ssh -o PubkeyAuthentication=no <admin-user>@192.168.1.142` | `Permission denied` | [ ] |
| T04 | A container cannot reach the node | From a container: `bash test-flows.sh 10.10.10.1:8006:closed 10.10.10.1:22:closed`; `ping -c 2 10.10.10.1` | Blocked; ping works | [ ] |
| T05 | Database only from the web server | From `srv-mon`: `bash test-flows.sh 10.10.10.12:5432:closed`; from `srv-web`: `...:open` | Blocked / allowed | [ ] |
| T06 | Egress filtering | From `srv-db`: `apt update`; `timeout 5 bash -c '</dev/tcp/1.1.1.1/4444'` | apt works; second command fails | [ ] |
| T07 | fail2ban | Several wrong panel logins, then `fail2ban-client status proxmox` | Source banned; unban with `fail2ban-client set proxmox unbanip <ip>` | [ ] |
| T08 | The honeypot alerts | From a container: `curl http://10.10.10.14`; check `/var/tmp/opencanary.log` | Entry in the log (and in `srv-mon` later) | [ ] |
| T09 | The honeypot cannot get out | From CT 103: `ping -c 2 8.8.8.8` | No reply | [ ] |
| T10 | Automatic updates | `unattended-upgrade --dry-run -d` | No errors | [ ] |
| T11 | Measurable improvement | `bash scripts/baseline.sh after` and compare with `before` | Higher Lynis hardening index, fewer listening ports | [ ] |
| T12 | No fixable CVE pending | `debsecan --suite trixie --only-fixed` | Empty output | [ ] |
 
For T05 and T07 the services must exist (PostgreSQL in phase 5; for now a temporary listener on port 5432 can be used). For T07 remove the admin PC from `ignoreip` temporarily, or test from another device.
 
## Notes
 
- **Lock-out recovery:** snapshot first, VirtualBox console, `pve-firewall stop`, then fix the rule.
- **Detection is not prevention:** fail2ban reacts to a source address; against attackers that rotate addresses, keys and 2FA are what actually protect.
- **LXC shares the kernel with the node.** It is accepted for resource reasons and mitigated with unprivileged containers, per-container firewall and updates.
 
## Limitations compared with a real infrastructure
 
Single node without high availability, Windows host as a single point of failure, nested virtualization overhead, no VLANs or perimeter firewall, backups on the same machine (phase 7), a single administrator, self-signed certificate and no compliance scope. See the project document for the full comparison.
 
## Operations
 
- **Patching:** automatic security updates daily; weekly `debsecan --suite trixie --only-fixed` and `needrestart`; planned reboot after kernel or Proxmox updates (snapshot first). Every fixable CVE found is recorded in [`docs/cve-register.md`](../docs/cve-register.md).
- **Incident response:** a honeypot hit or the use of the honeytoken is treated as an intrusion: identify the source, contain it (add it to the firewall `blacklist` IPSet or stop the container), keep evidence (container snapshot and logs), restore from a clean backup (phase 7), rotate credentials and patch.
- **Secrets:** one long, unique password per service in a password manager; SSH keys instead of passwords; nothing sensitive in the repository (`.gitignore`).
 
## Next
 
- Phase 4: NGINX and the DNAT rule for ports 80/443 (F7, F15).
- Phase 5: PostgreSQL restricted to the web server (F8, F9), with a role that cannot create objects.
- Phase 6: Prometheus and Alertmanager that detect service outages and receive the honeypot alerts (F10, F11, F13).
- Phase 7: container backups and a restore test.
- Optional: nftables firewall with `FORWARD` policy `DROP`, CrowdSec on the web server.
 
## References
 
- Taboada Gómez, E. (2024). *Proxmox. Curso práctico*. RA-MA Editorial.
- [Proxmox VE Wiki: Firewall](https://pve.proxmox.com/wiki/Firewall)
- [Proxmox VE 9.x Hardening Guide (HomeSecExplorer)](https://github.com/HomeSecExplorer/Proxmox-Hardening-Guide)
- [Vulnerability register and fixes](../docs/cve-register.md)
- [LLM Agent Honeypot: Monitoring AI Hacking Agents in the Wild](https://arxiv.org/abs/2410.13919)
- [Hacking Back the AI-Hacker: Prompt Injection as a Defense Against LLM-driven Cyberattacks](https://arxiv.org/pdf/2410.20911)
 

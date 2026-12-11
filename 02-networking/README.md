# 02 - Networking
 
Configuration of an isolated internal network for the guests of Proxmox VE, with Internet access through NAT. This phase builds on the Proxmox VE installation from [01-deployment](../01-deployment/).
 
## Goal
 
Have the servers communicate with each other on a private network and reach the Internet, without being exposed to the home network.
 
## Environment
 
| Item | Value |
| ---- | ----- |
| Proxmox VE version | 9.3.1 (Debian 13 "trixie") |
| Hypervisor | VirtualBox (adapter: Bridged) |
| Node hostname | `homelab` |
| Management bridge (`vmbr0`) | 192.168.1.142/24 |
| Gateway | 192.168.1.1 |
| DNS | 1.0.0.1 |
 
## Network design
 
Two Linux bridges are used on the Proxmox VE node:
 
- **`vmbr0`:** connected to the physical interface (`nic0`). Provides access to the web panel and Internet access.
- **`vmbr1`:** private internal network (`10.10.10.0/24`) with no physical port. All guests are attached to it. The Proxmox VE node acts as the gateway (`10.10.10.1`) and translates the addresses (NAT) so the guests can reach the Internet.
 
```
Home network (192.168.1.0/24) ── Router 192.168.1.1
                 │
              nic0 / vmbr0  192.168.1.142/24
        ┌────────┴───────── Proxmox VE (homelab)
        │  NAT (MASQUERADE)
        │
     vmbr1  10.10.10.1/24  (no physical port)
        ├── CT 100  debian-test  10.10.10.11
        └── CT 101  srv-test     10.10.10.12
```
 
Why a separate internal network:
 
- **Isolation:** the guests are not visible on the home network.
- **Independence:** the addressing does not depend on the router or its DHCP range.
- **Simplicity:** new guests only need an address in `10.10.10.0/24`; the hypervisor does not need to be reconfigured.
 
## Addressing plan
 
| Host | Type | IP address | Role | Status |
| ---- | ---- | ---------- | ---- | ------ |
| Proxmox VE (`vmbr0`) | Host | 192.168.1.142/24 | Management and Internet access | Done |
| Proxmox VE (`vmbr1`) | Host | 10.10.10.1/24 | Gateway of the internal network | Done |
| CT 100 `debian-test` | LXC | 10.10.10.11/24 | Test container (future web server) | Done |
| CT 101 `srv-test` | LXC | 10.10.10.12/24 | Test container (clone of CT 100). Temporary: this address is reserved for `srv-db` | Done |
| `srv-db` | LXC | 10.10.10.12 | Database | Planned |
| `srv-mon` | LXC | 10.10.10.13 | Monitoring | Planned |
 
CT 100 and CT 101 are test containers. When the web, database and monitoring servers are deployed in later phases, they will take the planned addresses (`.11`, `.12`, `.13`) and the test containers will be removed or renumbered.
 
## Steps
 
### 1. Check the initial state
 
Before making changes, check the interfaces and the routing table of the node:
 
```bash
ip -br a
ip route
```
 
At this point only `vmbr0` exists, and CT 100 is still attached to it.
 
![Initial network state](screenshots/01-initial-network.png)
 
### 2. Back up the network configuration
 
Always keep a copy before editing the network file:
 
```bash
cp /etc/network/interfaces /etc/network/interfaces.bak
```
 
If something goes wrong, restore it with `cp /etc/network/interfaces.bak /etc/network/interfaces` and run `ifreload -a`.
 
![Backup](screenshots/02-interfaces-backup.png)
 
### 3. Add the `vmbr1` bridge
 
Edit `/etc/network/interfaces` and add the following block (the full file is in [configs/interfaces](configs/interfaces)):
 
```
auto vmbr1
iface vmbr1 inet static
        address 10.10.10.1/24
        bridge-ports none
        bridge-stp off
        bridge-fd 0
        post-up   echo 1 > /proc/sys/net/ipv4/ip_forward
        post-up   iptables -t nat -A POSTROUTING -s 10.10.10.0/24 -o vmbr0 -j MASQUERADE
        post-down iptables -t nat -D POSTROUTING -s 10.10.10.0/24 -o vmbr0 -j MASQUERADE
```
 
- `bridge-ports none`: the bridge has no physical interface; it is a private network.
- `ip_forward`: allows the node to forward packets between networks.
- `MASQUERADE`: translates the source address of the guests so they can reach the Internet through `vmbr0`.
 
![vmbr1 block](screenshots/03-vmbr1-config.png)
 
### 4. Apply the changes without rebooting
 
```bash
ifreload -a
```
 
![ifreload](screenshots/04-ifreload.png)
 
### 5. Verify the bridge on the node
 
```bash
ip -br a
cat /proc/sys/net/ipv4/ip_forward
iptables -t nat -L POSTROUTING -n -v
```
 
Expected result: `vmbr1` has `10.10.10.1/24`, IP forwarding returns `1` and the `MASQUERADE` rule appears for `10.10.10.0/24`.
 
![Host verification](screenshots/05-host-verification.png)
 
### 6. Move CT 100 to `vmbr1`
 
After creating `vmbr1`, CT 100 is still attached to `vmbr0` and has an address of the home network. In the web interface go to **100 → Network → net0 → Edit** and set:
 
| Field | Value |
| ----- | ----- |
| Bridge | `vmbr1` |
| IPv4 | Static, `10.10.10.11/24` |
| Gateway (IPv4) | `10.10.10.1` |
 
The DNS is inherited from the host. Restart the container to apply the change.
 
![CT 100 network settings](screenshots/06-ct100-network.png)
 
### 7. Create a second container to test communication
 
CT 100 was cloned to create CT 101 (`srv-test`). The clone inherits the network configuration of the original, so its address must be changed **before** starting both containers, otherwise there would be an IP conflict:
 
| Field | Value |
| ----- | ----- |
| Bridge | `vmbr1` |
| IPv4 | Static, `10.10.10.12/24` |
| Gateway (IPv4) | `10.10.10.1` |
 
![CT 101 network settings](screenshots/07-ct101-network.png)
 
## Verification
 
From CT 100:
 
```bash
ip -br a
ping -c 3 10.10.10.1
ping -c 3 8.8.8.8
ping -c 3 google.com
ping -c 3 10.10.10.12
```
 
From CT 101:
 
```bash
ping -c 3 10.10.10.11
```
 
![CT 100 connectivity](screenshots/08-ct100-connectivity.png)
![CT 100 to CT 101](screenshots/09-ct100-to-ct101.png)
![CT 101 to CT 100](screenshots/10-ct101-to-ct100.png)
 
Checklist:
 
- [x] `vmbr1` is up with `10.10.10.1/24`.
- [x] IP forwarding is enabled and the `MASQUERADE` rule is present.
- [x] The containers reach the gateway (`10.10.10.1`).
- [x] The containers reach the Internet and resolve domain names.
- [x] The containers communicate with each other in both directions.
 
## Notes
 
- **Cloned containers inherit the IP:** the clone gets a new MAC address but keeps the static IP of the original. Change it before starting both containers to avoid conflicts.
- **Moving a container between bridges:** after creating `vmbr1`, the existing container stayed on `vmbr0` with a home-network address and had to be moved manually.
- **Safe editing:** the backup of `/etc/network/interfaces` and `ifreload -a` allow testing changes without rebooting and without losing access to the node.
 
## Limitations
 
The containers on `10.10.10.0/24` are not reachable from the home network. When a service has to be published (for example, the web server in phase 4), a port forwarding rule on the Proxmox VE node will be needed.
 
## References
 
- Taboada Gómez, E. (2024). *Proxmox. Curso práctico*. RA-MA Editorial.
- [Proxmox VE Wiki: Network Configuration](https://pve.proxmox.com/wiki/Network_Configuration)
- [Proxmox VE Administration Guide](https://pve.proxmox.com/pve-docs/)

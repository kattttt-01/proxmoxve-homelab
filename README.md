# Proxmox Homelab

Notes and configurations from building a small virtualized infrastructure with Proxmox VE using nested virtualization. Each folder contains the configuration files and a short write-up of the concepts behind each phase, focused on methodology and low resource usage.

## Contents

| Folder | Phase | Description |
| ------ | ----- | ----------- |
| 01-deployment | Deployment (MVP) | Proxmox VE installation inside a virtual machine with nested virtualization enabled, and creation of the first guests |
| 02-networking | Network configuration | Internal virtual network, bridges and addressing so the servers can communicate with each other and reach the Internet |
| 03-security | Security | Firewall rules per service: which ports each one needs and which hosts can reach it, plus SSH hardening |
| 04-web-server | Web service | NGINX installation and configuration serving a simple site |
| 05-database | Database | Database installation, restricted so that only the web server can reach it |
| 06-monitoring | Monitoring | Monitoring of resources and service availability, with alerts when something goes down |
| 07-backups | Backups | Scheduled container backups and a documented restore test |
| docs | Documentation | Infrastructure diagram and limitations of the lab compared with a real enterprise infrastructure |

## Roadmap

- [x] 01 - Proxmox VE deployment
- [x] 02 - Network configuration
- [ ] 03 - Security: firewall rules per service (ports and allowed sources)
- [ ] 04 - Web server (NGINX)
- [ ] 05 - Database, reachable only from the web server
- [ ] 06 - Monitoring with service-down detection and alerts
- [ ] 07 - Container backups and restore test
- [ ] Infrastructure diagram (physical host, hypervisor, Proxmox, bridges and containers with their IPs)
- [ ] Lab limitations vs. real enterprise infrastructure

## About the project

The goal is to build a complete environment on a single personal computer using only free and open-source software, keeping each step as simple as possible. Lightweight containers (LXC) are preferred over full virtual machines where possible. Beyond installing services, the project focuses on how to administer, protect and maintain them. Folders will be added as each phase is completed.

## Requirements

- CPU with virtualization enabled in the BIOS (VT-x / AMD-V)
- Hypervisor with nested virtualization enabled (VirtualBox, VMware Workstation, etc.)
- 8 GB of RAM minimum (16 GB recommended)

## About the configuration files

This repository does not include passwords, private keys or any sensitive data. Configuration files are sanitized and use placeholder values.

## References

- Taboada Gómez, E. (2024). *Proxmox. Curso práctico*. RA-MA Editorial.
- [Proxmox VE Administration Guide](https://pve.proxmox.com/pve-docs/)
- [Proxmox VE Wiki: Network Configuration](https://pve.proxmox.com/wiki/Network_Configuration)ration)

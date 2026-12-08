# 01 - Deployment
 
Installation of Proxmox VE inside a virtual machine using nested virtualization, and creation of the first container to validate the setup. This phase is the MVP of the project.
 
## Goal
 
Have a working Proxmox VE server that can be managed from the web interface and run at least one guest.
 
## Environment
 
| Item | Value |
| ---- | ----- |
| Host operating system | `<Windows 11 / Linux / macOS>` |
| Hypervisor | `<VirtualBox x.x / VMware Workstation x.x>` |
| Host RAM | `<8 GB / 16 GB>` |
| Proxmox VE version | `<run pveversion>` |
 
Resources assigned to the Proxmox VE virtual machine:
 
| Resource | Value |
| -------- | ----- |
| vCPU | `<2-4 cores>` |
| RAM | `<4-8 GB>` |
| Disk | `<32-60 GB>` |
| Network | 1 adapter (`<NAT / Bridged>`) |
 
## Prerequisites
 
- Virtualization (Intel VT-x / AMD-V) enabled in the BIOS/UEFI.
- Nested virtualization enabled in the hypervisor:
  - **VirtualBox:** VM Settings → System → Processor → *Enable Nested VT-x/AMD-V*.
  - **VMware Workstation:** VM Settings → Processors → *Virtualize Intel VT-x/EPT or AMD-V/RVI*.
- Proxmox VE ISO downloaded from the [official website](https://www.proxmox.com/en/downloads).
 
## Steps
 
### 1. Create the virtual machine
 
Create a new VM, attach the Proxmox VE ISO and assign the resources listed above. Enable nested virtualization before the first boot.
 
![VM settings](screenshots/01-vm-settings.png)
 
### 2. Install Proxmox VE
 
Boot from the ISO and follow the installer:
 
1. Select **Install Proxmox VE (Graphical)**.
2. Accept the license agreement.
3. Choose the target disk.
4. Set country, time zone and keyboard layout.
5. Set the `root` password and an email address.
6. Configure the network: hostname (FQDN), IP address, gateway and DNS.
7. Review the summary and start the installation.
 
![Installer summary](screenshots/02-installer-summary.png)
 
### 3. Access the web interface
 
After rebooting, open the following address in the browser of the host machine:
 
```
https://<PROXMOX_IP>:8006
```
 
The browser will show a certificate warning because the certificate is self-signed. Accept it and log in as `root` (realm *Linux PAM*).
 
![Proxmox web login](screenshots/03-web-login.png)
 
### 4. Post-installation configuration
 
Without a subscription, the enterprise repository must be replaced by the free one:
 
1. Go to **Node → Updates → Repositories**.
2. Disable the *enterprise* repository.
3. Add the **No-Subscription** repository.
4. Go to **Node → Updates**, click **Refresh** and then **Upgrade**.
 
![Repositories](screenshots/04-repositories.png)
 
### 5. Create the first container (LXC)
 
1. Go to **local (node) → CT Templates → Templates** and download a Debian template.
2. Click **Create CT** and set hostname, password, template, disk, CPU and memory.
3. Start the container and open its console.
 
![Container created](screenshots/05-first-container.png)
 
## Verification
 
Check that hardware virtualization is exposed to Proxmox VE (the result must be greater than 0):
 
```bash
egrep -c '(vmx|svm)' /proc/cpuinfo
```
 
Check the installed version and the container status:
 
```bash
pveversion
pct list
```
 
![Verification](screenshots/06-verification.png)
 
Checklist:
 
- [ ] The web interface is reachable on port 8006.
- [ ] The system is updated.
- [ ] The first container starts and shows a console.
 
## Notes
 
Problems found during the installation and how they were solved:
 
- `<Problem 1 and solution>`
- `<Problem 2 and solution>`
 
## References
 
- Taboada Gómez, E. (2024). *Proxmox. Curso práctico*. RA-MA Editorial.
- [Proxmox VE Administration Guide](https://pve.proxmox.com/pve-docs/)
- [Proxmox VE Wiki: Nested Virtualization](https://pve.proxmox.com/wiki/Nested_Virtualization)

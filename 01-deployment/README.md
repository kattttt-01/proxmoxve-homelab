# 01 - Deployment

Installation of Proxmox VE inside a virtual machine using nested virtualization, and creation of the first container to validate the setup. This phase is the MVP of the project.

## Goal

Have a working Proxmox VE server that can be managed from the web interface and run at least one guest.

## Environment

| Item | Value |
| ---- | ----- |
| Host operating system | Windows 11 Home |
| Host CPU / RAM | Intel Core i5-10300H / 16 GB |
| Hypervisor | VirtualBox |
| Proxmox VE version | 9.3.1 (Debian 13 "trixie") |

Configuration of the Proxmox VE virtual machine:

| Setting | Value |
| ------- | ----- |
| Name | `pve` |
| Type / version | Linux / Debian (64-bit) |
| Chipset | ICH9 |
| vCPU | 4 |
| RAM | 9515 MB |
| Disk | VDI, 131.82 GB |
| Storage controller | IDE (disk and ISO) |
| Graphics | VMSVGA, 128 MB |
| Nested VT-x/AMD-V | Enabled |
| Network | 1 adapter, bridged (see [02-networking](../02-networking/)) |

## Prerequisites

- Virtualization (Intel VT-x / AMD-V) enabled in the BIOS/UEFI.
- Nested virtualization enabled in the hypervisor:
  - **VirtualBox:** VM Settings → System → Processor → *Enable Nested VT-x/AMD-V*.
  - **VMware Workstation:** VM Settings → Processors → *Virtualize Intel VT-x/EPT or AMD-V/RVI*.
- Proxmox VE ISO downloaded from the [official website](https://www.proxmox.com/en/downloads).

## Steps

### 1. Check that virtualization is enabled on the host

From PowerShell on the Windows host:

```powershell
Get-CimInstance Win32_Processor | Select-Object Name, VirtualizationFirmwareEnabled, VMMonitorModeExtensions, SecondLevelAddressTranslationExtensions
```

All three properties must be `True`.

![Virtualization check](screenshots/07-virtualization-check.png)

### 2. Enable nested virtualization in VirtualBox

With the VM powered off, go to **Settings → System → Processor** and tick **Nested VT-x/AMD-V**.

![Nested VT-x setting](screenshots/08-nested-vtx-setting.png)

If the option is greyed out or cannot be selected, it can be forced from PowerShell (replace `pve` with the name of the VM) and then checked:

```powershell
& "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" modifyvm "pve" --nested-hw-virt on
& "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" showvminfo "pve" | Select-String "nested" -CaseSensitive:$false
```

The output must show `Nested VT-x/AMD-V: enabled` and `Nested Paging: enabled`.

![Nested virtualization forced from PowerShell](screenshots/09-nested-powershell.png)

### 3. Download the Proxmox VE ISO

Download the *Proxmox VE 9.3 ISO Installer* (version 9.3-1, 1.80 GB) from the official website. The page also shows its SHA256 checksum, which can be compared with the downloaded file:

```powershell
Get-FileHash "<path-to-iso>" -Algorithm SHA256
```

![ISO download](screenshots/10-iso-download.png)

### 4. Create the virtual machine

Create a new VM with the settings listed in the [Environment](#environment) section and attach the ISO as optical drive. Nested virtualization must be enabled before the first boot.

![VM settings](screenshots/01-vm-settings.png)

### 5. Install Proxmox VE

Boot from the ISO and follow the installer. The values used were:

| Option | Value |
| ------ | ----- |
| Filesystem | ext4 |
| Target disk | `/dev/sda` |
| Country / time zone / keymap | Spain / Europe/Madrid / es |
| Management interface | `nic0` |
| Hostname | `homelab` |
| IP address / gateway / DNS | 192.168.1.142/24 / 192.168.1.1 / 1.0.0.1 |

The `root` password and an e-mail address are also requested. Review the summary and start the installation.

![Installer summary](screenshots/02-installer-summary.png)

### 6. Access the web interface

After rebooting, open the following address in the browser of the host machine:

```
https://192.168.1.142:8006
```

The browser shows a certificate warning because the certificate is self-signed. Accept it and log in as `root` (realm *Linux PAM*).

![Proxmox web interface](screenshots/03-web-login.png)

### 7. Post-installation configuration

Without a subscription, the enterprise repository must be replaced by the free one:

1. Go to **Node → Updates → Repositories**.
2. Disable the *enterprise* repository.
3. Add the **No-Subscription** repository (`pve-no-subscription`, suite `trixie`).
4. Go to **Node → Updates**, click **Refresh** and then **Upgrade**.

The interface shows a warning on the no-subscription repository because it is not intended for production use. It is acceptable for a lab.

![Repositories](screenshots/04-repositories.png)

![System up to date](screenshots/11-system-update.png)

### 8. Create the first container (LXC)

1. Go to **local (node) → CT Templates → Templates** and download the latest Debian template (`debian-13-standard_13.6-1_amd64.tar.zst`).
2. Click **Create CT** (top right corner) and set hostname (`debian-test`), password, template, disk, CPU, memory and network.
3. Start the container and open its console.

![Template download](screenshots/12-template-download.png)

![Create CT wizard](screenshots/13-ct-create.png)

![Container console](screenshots/05-first-container.png)

## Verification

Check that hardware virtualization is exposed to Proxmox VE (the result must be greater than 0) and that KVM is available:

```bash
egrep -c '(vmx|svm)' /proc/cpuinfo
ls /dev/kvm
```

Check the installed version and the container status:

```bash
pveversion
pct list
```

![Verification](screenshots/06-verification.png)

Checklist:

- [x] The web interface is reachable on port 8006.
- [x] The system is updated.
- [x] The first container (Debian 13) starts and shows a console.

## Notes

- **Nested VT-x/AMD-V option unavailable:** the checkbox could not be selected in the VirtualBox interface. It was solved by forcing it with `VBoxManage modifyvm ... --nested-hw-virt on` (see step 2).
- **No-subscription repository warning:** expected, since Proxmox VE shows it for any repository not intended for production.
- **LXC does not need nested virtualization:** containers work even if the nested option fails. It is only required for full virtual machines (KVM) inside Proxmox VE.

## References

- Taboada Gómez, E. (2024). *Proxmox. Curso práctico*. RA-MA Editorial.
- [Proxmox VE Administration Guide](https://pve.proxmox.com/pve-docs/)
- [Proxmox VE Wiki: Nested Virtualization](https://pve.proxmox.com/wiki/Nested_Virtualization)

Proxmox VE Homelab

A lightweight, reproducible virtualized infrastructure built on Proxmox VE with nested virtualization, using only free and open-source software.

Mostrar imagen Mostrar imagen Mostrar imagen

Overview

This project documents the design and deployment of a small but complete IT infrastructure that runs on a single personal computer. Proxmox VE is installed inside a virtual machine (nested virtualization), which makes it possible to build and test a multi-server environment without dedicated hardware.

The infrastructure is built incrementally, with each phase documented and reproducible, covering the full lifecycle: deployment, networking, security, services, data and observability.

Use cases
Learning and training: a safe sandbox to practice virtualization, networking, Linux administration and security without risking real systems.
Testing and staging: validate configurations, updates and deployments before applying them to production.
Small business infrastructure prototype: a low-cost blueprint for hosting a website and database with basic monitoring.
Self-hosting foundation: a base to deploy personal services (web apps, internal tools, file sharing, etc.).
Technical portfolio: documented, hands-on evidence of sysadmin and infrastructure skills.
Teaching resource: a ready-to-follow lab for classrooms or workshops with limited resources.
Architecture
Physical computer
└── Hypervisor (VirtualBox / VMware Workstation)
    └── Proxmox VE (nested virtualization)
        ├── Web server       → NGINX
        ├── Database server  → relational database
        └── Monitoring       → metrics and alerts

All guests communicate through an internal virtual network managed by Proxmox VE.

Roadmap
Phase	Description	Status
1	Proxmox VE deployment (MVP)	Planned
2	Network configuration	Planned
3	Basic security hardening	Planned
4	Web service (NGINX)	Planned
5	Database	Planned
6	Monitoring	Planned

Each phase will be documented in docs/ with step-by-step instructions, configuration files and screenshots.

Design principles
Simplicity: each step is kept as simple as possible.
Low resource usage: lightweight containers (LXC) are preferred over full VMs where possible.
Reproducibility: every configuration is documented and versioned.
Open source only: no paid licenses required.
Requirements
Resource	Minimum	Recommended
CPU	4 cores with VT-x / AMD-V	6+ cores
RAM	8 GB	16 GB
Disk	60 GB free	100 GB SSD
Hypervisor	Nested virtualization enabled	VirtualBox or VMware Workstation
Repository structure
.
├── README.md
├── docs/          # Step-by-step guides for each phase
├── configs/       # Configuration files (NGINX, network, etc.)
└── screenshots/   # Visual evidence of each phase
Contributing

This is a personal learning project, but suggestions and feedback are welcome. Feel free to open an issue.

License

Distributed under the MIT License.

#!/usr/bin/env bash
# 00-preflight.sh - checks that it is safe to start. Changes nothing.
# Usage: bash 00-preflight.sh        (DRY_RUN=1 skips the system checks)
. "$(dirname "$0")/lib.sh"

FAIL=0
ok()   { log "[ OK ] $*"; }
bad()  { log "[FAIL] $*"; FAIL=$((FAIL + 1)); }

need_root
if [ "$DRY_RUN" = 1 ]; then log "dry-run: system checks skipped"; exit 0; fi

have pveversion && ok "Proxmox VE: $(pveversion | head -1)" || bad "pveversion not found (run this on the node)"
[ "$(. /etc/os-release && echo "${VERSION_CODENAME:-}")" = trixie ] && ok "Debian 13 (trixie)" || warn "Not Debian 13: templates assume trixie"
ip -br a | grep -q "${NODE_IP}" && ok "Node address ${NODE_IP} present" || bad "${NODE_IP} is not configured on this node (set NODE_IP)"
getent hosts deb.debian.org >/dev/null && ok "DNS and Internet reachable" || bad "Cannot resolve deb.debian.org"
[ -n "$ADMIN_IP" ] && ok "Admin IP: ${ADMIN_IP} (must be reserved in the router)" || bad "ADMIN_IP not set"
[ -d "$CONF/firewall" ] && ok "Configuration templates found" || bad "Templates not found in $CONF"
for id in 100 101; do ct_exists "$id" && ok "CT $id exists" || warn "CT $id not found (container steps will skip it)"; done

echo
log "Before continuing, take a VirtualBox snapshot (rollback point):"
echo '  & "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" snapshot "pve" take "pre-security" --live'
confirm "Snapshot taken?" || bad "Take the snapshot first"

[ "$FAIL" -eq 0 ] && log "Preflight passed." || die "$FAIL blocking problem(s)."

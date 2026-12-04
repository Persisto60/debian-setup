#!/bin/bash
# =================================================================
# DEBIAN 13 (TRIXIE) UNIFIED SETUP - main entry point
# Version: 2026-12-04   (replaces 20260916_post_install)
# Machines: HP Z640, HP Z420, Dell Precision M4800, Dell Precision 7530
#
# Usage:
#   sudo ./setup.sh                 run every section, in order
#   sudo ./setup.sh 60-network      run one section (name or prefix)
#   sudo ./setup.sh 60+             run section 60 and everything after it
#   sudo MACHINE=p7530 ./setup.sh   force the machine config
#
# Layout:
#   config/common.conf     settings shared by all machines (LAN, shares, NTP)
#   machines/<name>.conf   per-machine data only (UUIDs, MACs, GPU, roles)
#   sections/NN-*.sh       the actual work, same code on every machine
# =================================================================
set -e
SETUP_VERSION="2026-12-04"
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- Helpers used by all sections ---------------------------------
log()  { echo "--> $*"; }
warn() {
    echo "############################################################"
    printf 'WARNING: %s\n' "$@"
    echo "############################################################"
}
# true if apt knows the package (lets us try optional packages safely)
pkg_available() { apt-cache show "$1" >/dev/null 2>&1; }
# install only the packages from the list that exist in the archive
apt_install_available() {
    local p ok=()
    for p in "$@"; do
        if pkg_available "$p"; then ok+=("$p"); else log "  (package $p not available - skipped)"; fi
    done
    [ ${#ok[@]} -gt 0 ] && apt install -y "${ok[@]}"
    return 0
}

# --- Load shared config --------------------------------------------
# shellcheck source=config/common.conf
source "$SETUP_DIR/config/common.conf"

# --- Work out the target user (sudo or su - bootstrap) -------------
if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
    TARGET_USER="$SUDO_USER"
elif [ "$(id -u)" -eq 0 ]; then
    TARGET_USER="${TARGET_USER_OVERRIDE:-$(logname 2>/dev/null || true)}"
    if [ -z "$TARGET_USER" ] || [ "$TARGET_USER" = "root" ]; then
        echo "ERROR: Running as root but could not determine the target user."
        echo "       Set TARGET_USER_OVERRIDE in config/common.conf and re-run."
        exit 1
    fi
    log "Running as root directly - treating '$TARGET_USER' as the target user."
else
    echo "ERROR: Run with root privileges: sudo ./setup.sh"
    echo "       (brand-new install with no sudo yet: su -, then bash setup.sh)"
    exit 1
fi
USER_HOME=$(eval echo "~$TARGET_USER")
TARGET_UID=$(id -u "$TARGET_USER")
TARGET_GID=$(id -g "$TARGET_USER")

# --- Detect the machine and load its config ------------------------
# Read from /sys so it works before dmidecode is installed.
SYS_PRODUCT=$(cat /sys/class/dmi/id/product_name 2>/dev/null || true)
if [ -z "${MACHINE:-}" ]; then
    case "$SYS_PRODUCT" in
        *Z640*)  MACHINE=z640 ;;
        *Z420*)  MACHINE=z420 ;;
        *M4800*) MACHINE=m4800 ;;
        *7530*)  MACHINE=p7530 ;;
        *) echo "ERROR: Unknown machine '$SYS_PRODUCT'."
           echo "       Add a file in machines/ and run: sudo MACHINE=<name> ./setup.sh"
           exit 1 ;;
    esac
fi
MACHINE_CONF="$SETUP_DIR/machines/$MACHINE.conf"
[ -f "$MACHINE_CONF" ] || { echo "ERROR: $MACHINE_CONF not found"; exit 1; }
# shellcheck source=/dev/null
source "$MACHINE_CONF"

GPU_INFO=$(lspci 2>/dev/null | grep -iE 'vga|3d controller|display controller' || true)

echo "================================================================="
echo " Setup version $SETUP_VERSION"
echo " Machine : $MACHINE ($SYS_PRODUCT) - $MACHINE_DESC"
echo " User    : $TARGET_USER"
echo " GPU     : ${GPU_INFO:-none detected}"
echo "================================================================="

# --- Run sections --------------------------------------------------
ONLY="${1:-}"
FROM=""
if [[ "$ONLY" == *+ ]]; then FROM="${ONLY%+}"; ONLY=""; fi
ran=0
for section in "$SETUP_DIR"/sections/[0-9][0-9]-*.sh; do
    name=$(basename "$section" .sh)
    if [ -n "$FROM" ] && [[ "$name" < "$FROM" ]]; then continue; fi
    if [ -n "$ONLY" ] && [[ "$name" != "$ONLY"* ]]; then continue; fi
    echo
    echo "=========== $name ==========="
    # shellcheck source=/dev/null
    source "$section"
    ran=$((ran + 1))
done
[ "$ran" -gt 0 ] || { echo "ERROR: no section matches '${1:-}'"; exit 1; }

if [ -z "$ONLY" ]; then
    echo "================================================================="
    echo " SETUP COMPLETE ($SETUP_VERSION, $MACHINE)"
    echo " 1. Set your Samba password:   sudo smbpasswd -a $TARGET_USER"
    echo " 2. Check CIFS credentials in: $CIFS_CREDENTIALS"
    echo " 3. Reboot (sudo group, network and GPU changes need it)."
    echo "================================================================="
fi

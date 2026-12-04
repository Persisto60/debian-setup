# =================================================================
# 10 - BASE: repositories, core utilities, firmware, clock, user dirs
# Version: 2026-12-02
# =================================================================

log "Configuring repositories (contrib, non-free, non-free-firmware)..."
DEB822_FILE="/etc/apt/sources.list.d/debian.sources"
LEGACY_FILE="/etc/apt/sources.list"
if [ -f "$DEB822_FILE" ]; then
    sed -i -E 's/^Components:.*/Components: main contrib non-free non-free-firmware/' "$DEB822_FILE"
fi
if [ -f "$LEGACY_FILE" ] && grep -q '^deb ' "$LEGACY_FILE"; then
    sed -i -E '/^deb / { /contrib/! s/$/ contrib/ }' "$LEGACY_FILE"
    sed -i -E '/^deb / { /non-free-firmware/! s/$/ non-free-firmware/ }' "$LEGACY_FILE"
    sed -i -E '/^deb / { /non-free([^-]|$)/! s/$/ non-free/ }' "$LEGACY_FILE"
fi

# No Recommends/Suggests (keeps Firefox & co out). Side effect: anything
# normally pulled in as a Recommend must be listed explicitly below.
cat > /etc/apt/apt.conf.d/99no-recommends <<'EOF'
APT::Install-Recommends "0";
APT::Install-Suggests "0";
EOF
apt update

log "Installing core utilities..."
# pipewire-pulse/wireplumber are Recommends of pipewire -> listed explicitly.
# systemd-timesyncd listed explicitly (time sync was missing/idle on P7530).
apt install -y curl gpg wget dkms linux-headers-amd64 firmware-misc-nonfree \
    git sqlite3 micro ffmpegthumbnailer gstreamer1.0-plugins-ugly \
    xprintidle x11-xserver-utils pipewire pipewire-audio-client-libraries \
    pipewire-pulse pipewire-alsa wireplumber \
    alsa-utils pavucontrol mediainfo mkvtoolnix mkvtoolnix-gui dconf-cli sudo \
    efibootmgr xdg-user-dirs dmidecode pciutils usbutils systemd-timesyncd

# --- Firmware by detected hardware --------------------------------
# Debian 13 split Intel GPU firmware out of firmware-misc-nonfree into
# firmware-intel-graphics; Wi-Fi and Realtek (dock NIC) are separate too.
FW=()
lspci | grep -iE 'vga|display' | grep -qi intel    && FW+=(firmware-intel-graphics)
lspci | grep -iE 'network|wireless' | grep -qi intel && FW+=(firmware-iwlwifi)
{ lspci; lsusb 2>/dev/null; } | grep -qi realtek    && FW+=(firmware-realtek)
if [ ${#FW[@]} -gt 0 ]; then
    log "Installing detected firmware: ${FW[*]}"
    apt_install_available "${FW[@]}"
fi

# --- Micro as default editor --------------------------------------
update-alternatives --install /usr/bin/editor editor /usr/bin/micro 50
update-alternatives --set editor /usr/bin/micro
if ! grep -q "export EDITOR=micro" "$USER_HOME/.bashrc"; then
    echo 'export EDITOR=micro' >> "$USER_HOME/.bashrc"
    echo 'export VISUAL=micro' >> "$USER_HOME/.bashrc"
fi

# --- Clock: NTP sync, RTC in UTC ----------------------------------
# RTC stays UTC on Linux - never set-local-rtc 1. Windows side is fixed
# with RealTimeIsUniversal=1 (see config/common.conf).
log "Configuring clock (timezone $TIMEZONE, NTP $NTP_SERVER, RTC in UTC)..."
mkdir -p /etc/systemd/timesyncd.conf.d
cat > /etc/systemd/timesyncd.conf.d/local.conf <<EOF
[Time]
NTP=$NTP_SERVER
FallbackNTP=$NTP_FALLBACK
EOF
timedatectl set-timezone "$TIMEZONE"
timedatectl set-local-rtc 0
timedatectl set-ntp true
systemctl restart systemd-timesyncd
for _ in $(seq 30); do
    [ "$(timedatectl show -p NTPSynchronized --value)" = "yes" ] && break
    sleep 1
done
if [ "$(timedatectl show -p NTPSynchronized --value)" = "yes" ]; then
    hwclock --systohc --utc
    log "Clock synchronised: $(date)"
else
    warn "NTP not synchronised yet. Check: timedatectl timesync-status" \
         "Then run: sudo hwclock --systohc --utc"
fi

# --- Standard home folders (English names on every machine) -------
USER_CONFIG_DIR="$USER_HOME/.config"
mkdir -p "$USER_CONFIG_DIR"
if [ ! -f "$USER_CONFIG_DIR/user-dirs.dirs" ]; then
    cat > "$USER_CONFIG_DIR/user-dirs.dirs" <<'EOF'
XDG_DESKTOP_DIR="$HOME/Desktop"
XDG_DOWNLOAD_DIR="$HOME/Downloads"
XDG_TEMPLATES_DIR="$HOME/Templates"
XDG_PUBLICSHARE_DIR="$HOME/Public"
XDG_DOCUMENTS_DIR="$HOME/Documents"
XDG_MUSIC_DIR="$HOME/Music"
XDG_PICTURES_DIR="$HOME/Pictures"
XDG_VIDEOS_DIR="$HOME/Videos"
EOF
fi
for XDG_DIR in Desktop Documents Downloads Music Pictures Public Templates Videos; do
    mkdir -p "$USER_HOME/$XDG_DIR"
    chown "$TARGET_USER:$TARGET_USER" "$USER_HOME/$XDG_DIR"
    chmod 0755 "$USER_HOME/$XDG_DIR"
done
chown "$TARGET_USER:$TARGET_USER" "$USER_CONFIG_DIR" "$USER_CONFIG_DIR/user-dirs.dirs"

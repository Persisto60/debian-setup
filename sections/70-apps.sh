# =================================================================
# 70 - USER APPLICATIONS (no Firefox / no Plex)
# Version: 2026-12-02
# =================================================================

log "Adding repositories: Chrome, VS Code, Claude Desktop, NAPS2..."
# --batch --yes: overwrite existing keyrings so a re-run doesn't abort
mkdir -p /etc/apt/keyrings
wget -qO- https://dl.google.com/linux/linux_signing_key.pub \
    | gpg --batch --yes --dearmor -o /usr/share/keyrings/google-chrome.gpg
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/google-chrome.gpg] http://dl.google.com/linux/chrome/deb/ stable main" \
    > /etc/apt/sources.list.d/google-chrome.list

wget -qO- https://packages.microsoft.com/keys/microsoft.asc \
    | gpg --batch --yes --dearmor -o /usr/share/keyrings/packages.microsoft.gpg
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/packages.microsoft.gpg] https://packages.microsoft.com/repos/code stable main" \
    > /etc/apt/sources.list.d/vscode.list

# Claude Desktop (key fingerprint 31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE)
curl -fsSLo /usr/share/keyrings/claude-desktop-archive-keyring.asc \
    https://downloads.claude.ai/claude-desktop/key.asc
echo "deb [arch=amd64,arm64 signed-by=/usr/share/keyrings/claude-desktop-archive-keyring.asc] https://downloads.claude.ai/claude-desktop/apt/stable stable main" \
    > /etc/apt/sources.list.d/claude-desktop.list

curl -fsSL https://www.naps2.com/naps2-public.pgp \
    | gpg --batch --yes --dearmor -o /etc/apt/keyrings/naps2.gpg
echo "deb [signed-by=/etc/apt/keyrings/naps2.gpg] https://downloads.naps2.com ./" \
    > /etc/apt/sources.list.d/naps2.list

apt update
apt install -y --no-install-recommends \
    google-chrome-stable code vlc gedit thunderbird flameshot \
    dupeguru timeshift mc net-tools gnome-system-monitor \
    gnome-disk-utility gparted htop ufw python3-pip python3-venv \
    python3-full okular kio-extras \
    asunder audacity clementine gsmartcontrol guvcview \
    claude-desktop naps2 \
    geeqie kolourpaint rapid-photo-downloader \
    p7zip-full rclone rename xclip xdotool flac \
    grub-customizer flatpak

log "Flatpaks: Video Downloader, MakeMKV..."
flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
flatpak install -y flathub com.github.unrud.VideoDownloader
# MakeMKV: community Flatpak; sandboxed to $HOME + optical drives
# (rip to Home, then move to Media/Private).
flatpak install -y flathub com.makemkv.MakeMKV

# Chrome cache in RAM. Note: a Chrome update rewrites this .desktop file;
# re-run "sudo ./setup.sh 70-apps" if the cache moves back to disk.
TARGET_CHROME="/usr/share/applications/google-chrome.desktop"
if [ -f "$TARGET_CHROME" ]; then
    sed -i 's|Exec=/usr/bin/google-chrome-stable %U|Exec=/usr/bin/google-chrome-stable --disk-cache-dir="/tmp/chrome-cache" %U|g' "$TARGET_CHROME"
fi

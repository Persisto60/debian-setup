# =================================================================
# 40 - DESKTOP: minimal Cinnamon + LightDM (slick-greeter), NumLock
# Version: 2026-12-02
# =================================================================

log "Installing minimal Cinnamon desktop..."
apt install -y --no-install-recommends \
    cinnamon-core lightdm slick-greeter xorg \
    file-roller ntfs-3g dosfstools numlockx

mkdir -p /etc/lightdm/lightdm.conf.d/
{
    echo "[Seat:*]"
    echo "greeter-session=slick-greeter"
    echo "user-session=cinnamon"
    echo "greeter-show-manual-login=false"
    echo "greeter-hide-users=false"
    # NumLock at the login screen (the session side is in 99-user-session)
    if [ "$NUMLOCK" = "on" ]; then echo "greeter-setup-script=/usr/bin/numlockx on"; fi
} > /etc/lightdm/lightdm.conf.d/70-custom-greeter.conf

systemctl set-default graphical.target
systemctl enable lightdm

# Hide unused session entries
mkdir -p /usr/share/xsessions/unused
mv /usr/share/xsessions/debian-*.desktop /usr/share/xsessions/unused/ 2>/dev/null || true
mv /usr/share/xsessions/xterm.desktop /usr/share/xsessions/unused/ 2>/dev/null || true

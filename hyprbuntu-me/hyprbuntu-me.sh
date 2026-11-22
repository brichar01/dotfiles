#!/usr/bin/env bash
#
# Personalised hyprbuntu for Ubuntu 26.04.
#
# Builds the hyprwm stack from source as https://gitlab.com/kralos/hyprbuntu does,
# installs what the stowed config in this dotfiles repo launches, then stows it.
#
# usage: hyprbuntu-me.sh [--yes] BUILD_DIR
#
#   BUILD_DIR   where sources are cloned and built, reused on later runs to upgrade
#   --yes       skip the confirmation prompt
#
# NVIDIA_SETUP=true|false, TUIGREET_SETUP=true|false and KEYRING=kwallet|gnome skip
# those prompts. KEYRING is also written to the uwsm env so the session can read it.

set -e

STOW_PACKAGES=(hypr waybar rofi kitty xdg-desktop-portal gtk-3.0 gtk-4.0)

usage() {
    echo "usage: $0 [--yes] BUILD_DIR"
}

DISABLE_CONFIRM=false
BUILD_DIR=""
while [ $# -gt 0 ]; do
    case "$1" in
        -y|--yes) DISABLE_CONFIRM=true ;;
        -h|--help) usage; exit 0 ;;
        -*) usage; exit 1 ;;
        *)
            if [ -n "$BUILD_DIR" ]; then
                usage
                exit 1
            fi
            BUILD_DIR="$1"
            ;;
    esac
    shift
done
if [ -z "$BUILD_DIR" ]; then
    usage
    exit 1
fi
BUILD_DIR=$(realpath -m "$BUILD_DIR")
DOTFILES_DIR=$(realpath "$(dirname "${BASH_SOURCE[0]}")/..")

MAKE_THREADS=$(( ( $(nproc) + 1 ) / 2 )) # ceil(nproc / 2), so a build never runs a job per hyperthread

ask_yes_no() {
    local PROMPT="$1"
    local VAR_NAME="$2"
    local DEFAULT_VAL="$3"

    if [[ -n "${!VAR_NAME}" ]]; then
        return
    fi

    if [[ "$DEFAULT_VAL" == "true" ]]; then
        read -p "$PROMPT [Y/n] " -r
    else
        read -p "$PROMPT [y/N] " -r
    fi
    if [[ $REPLY =~ ^[Nn] ]]; then
        printf -v "$VAR_NAME" "%s" "false"
    else
        printf -v "$VAR_NAME" "%s" "true"
    fi
}

apt_install() {
    if [ $# -eq 0 ]; then
        return
    fi

    echo "Installing apt dependencies: $*"
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$@"
}

UPGRADES=()
install_hyprwm_package() {
    local PACKAGE_NAME="$1"
    local GIT_REF="$2" # A specific tag or branch, or "@stable" for latest tag
    shift 2
    local DEPS=("$@")
    echo "------------------------------------------------"
    echo "Installing hyprwm/$PACKAGE_NAME..."
    echo "------------------------------------------------"
    if [ ! -d "$BUILD_DIR/$PACKAGE_NAME" ]; then
        git clone --recursive "https://github.com/hyprwm/$PACKAGE_NAME.git" "$BUILD_DIR/$PACKAGE_NAME"
    fi
    cd "$BUILD_DIR/$PACKAGE_NAME"
    local OLD_REF=$(git rev-parse HEAD)
    local OLD_VERSION=$(git describe --tags --exact-match 2>/dev/null || git symbolic-ref -q --short HEAD 2>/dev/null || git rev-parse --short HEAD)
    git fetch --all --tags --prune --recurse-submodules
    local LATEST_TAG=$(git tag --sort=-v:refname | head -n 1)
    local LATEST_REF=$(git rev-parse "$LATEST_TAG")
    if [ "@stable" = "$GIT_REF" ]; then
        if [ -z "$LATEST_TAG" ]; then
            echo "hyprwm/$PACKAGE_NAME has no tags"
            exit 1
        fi
        echo "Checking out latest tag: $LATEST_TAG"
        TARGET="$LATEST_TAG"
    else
        echo "Manual override: Checking out $GIT_REF"
        TARGET="$GIT_REF"
    fi
    git checkout "$TARGET"
    if git show-ref --verify --quiet "refs/remotes/origin/$TARGET"; then
        echo "Resetting branch $TARGET to remote state..."
        git reset --hard "origin/$TARGET"
    fi
    git submodule sync --recursive
    git submodule update --init --force --recursive
    local NEW_REF=$(git rev-parse HEAD)
    local NEW_VERSION=$(git describe --tags --exact-match 2>/dev/null || git symbolic-ref -q --short HEAD 2>/dev/null || git rev-parse --short HEAD)
    if [ "$LATEST_REF" != "$NEW_REF" ]; then
        UPGRADES+=("hyprwm/$PACKAGE_NAME Built $NEW_VERSION although $LATEST_TAG is the latest")
    fi
    if [ "$OLD_REF" != "$NEW_REF" ]; then
        git clean -ffdx
        UPGRADES+=("hyprwm/$PACKAGE_NAME Upgraded $OLD_VERSION -> $NEW_VERSION")
    else
        git clean -ffdx -e build/
    fi
    git reset --hard HEAD
    git submodule foreach --recursive git reset --hard
    git submodule foreach --recursive git clean -ffdx
    if [ ${#DEPS[@]} -gt 0 ]; then
        apt_install "${DEPS[@]}"
    fi
    # Hyprland 0.56.0 uses std::ranges::starts_with (C++23), which only landed in
    # libstdc++ with GCC 16. 26.04 defaults to GCC 15.
    cmake -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER="${CC:-cc}" -DCMAKE_CXX_COMPILER="${CXX:-c++}" --fresh -B build
    cmake --build build -j $MAKE_THREADS
    sudo cmake --install build
}

# Clones or updates a git repo in $BUILD_DIR/$1 and checks out its newest tag.
# An optional third argument is an extended regex that tags must match.
checkout_latest_tag() {
    local NAME="$1"
    local URL="$2"
    local TAG_PATTERN="${3:-.}"
    mkdir -p "$BUILD_DIR/$NAME"
    cd "$BUILD_DIR/$NAME"
    if [ ! -d .git ]; then
        git clone "$URL" .
    fi
    git fetch --tags
    local TAG
    TAG=$(git tag --sort=-v:refname | grep -E "$TAG_PATTERN" | head -n 1)
    if [ -z "$TAG" ]; then
        echo "Error: $NAME has no tag matching $TAG_PATTERN"
        exit 1
    fi
    git checkout "$TAG"
}

has_nvidia() { lspci | grep -qi nvidia; }
has_battery() { ls /sys/class/power_supply/BAT* &> /dev/null; }
has_bluetooth() {
    modprobe -q btusb || true
    [ -d /sys/class/bluetooth ] && [ -n "$(ls /sys/class/bluetooth)" ]
}

# ------- Checks -------

if [ "$EUID" -eq 0 ]; then
    echo "Error: Please run this script as your normal user, not directly as root or with sudo."
    echo "The script will ask for your sudo password when it needs to install packages."
    exit 1
fi
if ! sudo -v &> /dev/null; then
    echo "Error: You need sudo privileges to run this script."
    exit 1
fi

while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

for PACKAGE in "${STOW_PACKAGES[@]}"; do
    if [ ! -d "$DOTFILES_DIR/$PACKAGE" ]; then
        echo "Error: stow package $PACKAGE is missing from $DOTFILES_DIR"
        exit 1
    fi
done

apt_install pciutils stow

# Stow runs last, so a conflict found then would waste the whole build.
if ! stow --no --dir "$DOTFILES_DIR" --target "$HOME" --restow "${STOW_PACKAGES[@]}"; then
    echo "Error: stow conflicts with existing files in $HOME (listed above)."
    echo "Move them aside and run again."
    exit 1
fi

# ------- Questions -------

if has_nvidia; then
    ask_yes_no "Would you like to install nvidia proprietary drivers" "NVIDIA_SETUP" "true"
fi

if [ -z "${KEYRING}" ]; then
    echo "Which keyring should hold secrets on this PC?"
    echo "1) kwallet"
    echo "2) gnome-keyring"
    read -p "Select an option [1-2, default 1]: " -r
    case $REPLY in
        2) KEYRING="gnome" ;;
        *) KEYRING="kwallet" ;;
    esac
fi
if [[ "$KEYRING" != "kwallet" && "$KEYRING" != "gnome" ]]; then
    echo "Error: KEYRING must be kwallet or gnome, not $KEYRING"
    exit 1
fi

ACTIVE_DESKTOP_MANAGER_SERVICES=()
for SERVICE in gdm.service gdm3.service greetd.service lightdm.service lxdm.service ly.service plasmalogin.service sddm.service slim.service xdm.service; do
    if systemctl is-active --quiet "$SERVICE" || systemctl is-enabled --quiet "$SERVICE" 2>/dev/null; then
        ACTIVE_DESKTOP_MANAGER_SERVICES+=("$SERVICE")
    fi
done
has_desktop_manager() { [ "${#ACTIVE_DESKTOP_MANAGER_SERVICES[@]}" -gt 0 ]; }

if command -v tuigreet &> /dev/null; then
    echo "tuigreet is already set up, skipping login manager setup"
    TUIGREET_SETUP=false
elif has_desktop_manager; then
    echo "The following login manager(s) are active or enabled:"
    printf "  %s\n" "${ACTIVE_DESKTOP_MANAGER_SERVICES[@]}"
    echo "Remove it to use tuigreet instead."
    TUIGREET_SETUP=false
else
    ask_yes_no "No desktop manager detected, would you like to setup tuigreet" "TUIGREET_SETUP" "true"
fi

cat << EOF

-----------------------------------------------
Hyprbuntu (personalised) setup environment
-----------------------------------------------

NVIDIA_SETUP="$NVIDIA_SETUP"
KEYRING="$KEYRING"
TUIGREET_SETUP="$TUIGREET_SETUP"
BUILD_DIR="$BUILD_DIR"
DOTFILES_DIR="$DOTFILES_DIR"
STOW_PACKAGES="${STOW_PACKAGES[*]}"

EOF
if [[ "$DISABLE_CONFIRM" != "true" ]]; then
    read -p "Are you happy to continue with this configuration? [y/N] " -r
    if [[ ! $REPLY =~ ^[Yy] ]]; then
        echo "Aborting setup..."
        exit 0
    fi
fi

# ------- Base system -------

mkdir -p "$BUILD_DIR" "$HOME/.local/bin"
XDG_CONFIG_HOME="$HOME/.config"

sudo DEBIAN_FRONTEND=noninteractive add-apt-repository -y universe
sudo DEBIAN_FRONTEND=noninteractive apt-get update

apt_install \
    build-essential \
    cmake \
    cmake-extras \
    curl \
    g++-16 \
    gcc-16 \
    git \
    meson \
    ninja-build \
    pkg-config \
    xz-utils \

apt_install \
    adwaita-icon-theme \
    dbus-daemon \
    fontconfig \
    fonts-adwaita \
    fonts-font-awesome \
    fonts-jetbrains-mono \
    fonts-noto-cjk \
    fonts-noto-color-emoji \
    gsettings-desktop-schemas \

# rofi and waybar ask for the Nerd Font build, which apt does not ship.
if ! fc-list | grep -qi "JetBrainsMono Nerd Font"; then
    NERD_FONT_DIR="$HOME/.local/share/fonts/JetBrainsMonoNerd"
    mkdir -p "$NERD_FONT_DIR"
    curl -fL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz \
        | tar -xJ -C "$NERD_FONT_DIR"
fi
fc-cache -f

apt_install \
    qt6-wayland \
    qtwayland5 \
    rtkit \

UWSM_ENV_FILE="$XDG_CONFIG_HOME/uwsm/env"
mkdir -p "$(dirname "$UWSM_ENV_FILE")"
touch "$UWSM_ENV_FILE"

# Both daemons claim org.freedesktop.secrets, so only one is installed.
GCR_SSH_LINE="export SSH_AUTH_SOCK=\${XDG_RUNTIME_DIR}/gcr/ssh"
if [ "kwallet" = "$KEYRING" ]; then
    apt_install \
        kwalletmanager \
        libpam-kwallet5 \

    # startup.lua runs the Arch path for pam_kwallet_init.
    if [ ! -e /usr/lib/pam_kwallet_init ]; then
        KWALLET_INIT=$(dpkg -L libpam-kwallet5 | grep '/pam_kwallet_init$' | head -n 1)
        if [ -n "$KWALLET_INIT" ]; then
            sudo ln -s "$KWALLET_INIT" /usr/lib/pam_kwallet_init
        fi
    fi
    sed -i "\|^${GCR_SSH_LINE//\$/\\\$}\$|d" "$UWSM_ENV_FILE"
else
    apt_install \
        gnome-keyring \
        libpam-gnome-keyring \

    if ! grep -q "^export SSH_AUTH_SOCK=" "$UWSM_ENV_FILE"; then
        echo "$GCR_SSH_LINE" >> "$UWSM_ENV_FILE"
    fi
fi
if grep -q "^export KEYRING=" "$UWSM_ENV_FILE"; then
    sed -i "s|^export KEYRING=.*|export KEYRING=$KEYRING|" "$UWSM_ENV_FILE"
else
    echo "export KEYRING=$KEYRING" >> "$UWSM_ENV_FILE"
fi
envs=(
    "export QT_AUTO_SCREEN_SCALE_FACTOR=1"
    "export QT_WAYLAND_DISABLE_WINDOWDECORATION=1"
    "export QT_QPA_PLATFORM=\"wayland;xcb\""
    "export QT_QPA_PLATFORMTHEME=qt6ct"
    "export ELECTRON_OZONE_PLATFORM_HINT=auto"
    "export XDG_PICTURES_DIR=\${HOME}/Pictures"
    "export GTK_THEME=Adwaita:dark"
    "export HYPRCURSOR_SIZE=24"
    "export HYPRCURSOR_THEME=Adwaita"
    "export XCURSOR_SIZE=24"
    "export XCURSOR_THEME=Adwaita"
)
echo "Checking environment variables in $UWSM_ENV_FILE..."
for LINE in "${envs[@]}"; do
    VARNAME=$(echo "$LINE" | sed -E 's/^export ([^= ]+)=.*/\1/')
    if ! grep -qF "$VARNAME" "$UWSM_ENV_FILE"; then
        echo "$LINE" >> "$UWSM_ENV_FILE"
        echo "  + Added missing $VARNAME"
    else
        echo "  . $VARNAME already set"
    fi
done

dbus-run-session bash << 'EOF'
gsettings set org.gnome.desktop.interface color-scheme prefer-dark
gsettings set org.gnome.desktop.interface gtk-theme Adwaita
gsettings set org.gnome.desktop.interface icon-theme Adwaita
gsettings set org.gnome.desktop.interface cursor-theme Adwaita
EOF

if [[ $NVIDIA_SETUP == "true" ]]; then
    echo "Installing proprietary nvidia drivers"
    sudo ubuntu-drivers install
    apt_install nvidia-vaapi-driver
    if ! grep -q "nvidia" "$UWSM_ENV_FILE"; then
        cat << 'EOF' >> "$UWSM_ENV_FILE"
export LIBVA_DRIVER_NAME=nvidia
export __GLX_VENDOR_LIBRARY_NAME=nvidia
export NVD_BACKEND=direct
export MOZ_DISABLE_RDD_SANDBOX=1
EOF
    fi
fi

if has_bluetooth; then
    echo "Bluetooth hardware detected. Installing bluez and bluetui..."
    apt_install \
        bluez \
        cargo \
        libdbus-1-dev \
        libspa-0.2-bluetooth \

    cargo install bluetui
    if ! grep -qF .cargo "$HOME/.zshrc" 2>/dev/null; then
        echo "Add \$HOME/.cargo/bin to PATH in your zshrc to run bluetui."
    fi
fi

# ------- Hyprland stack -------

install_hyprwm_package hyprwayland-scanner "@stable" \
    libpugixml-dev \

install_hyprwm_package hyprutils "@stable" \
    libpixman-1-dev \

install_hyprwm_package hyprland-protocols "main"

install_hyprwm_package hyprlang "@stable"

install_hyprwm_package hyprcursor "@stable" \
    libcairo2-dev \
    librsvg2-dev \
    libtomlplusplus-dev \
    libzip-dev \

install_hyprwm_package hyprgraphics "@stable" \
    libdrm-dev \
    libgles2-mesa-dev \
    libheif-dev \
    libjpeg-dev \
    libjxl-dev \
    libmagic-dev \
    libwebp-dev \

install_hyprwm_package aquamarine "@stable" \
    libdisplay-info-dev \
    libgbm-dev \
    libgles-dev \
    libinput-dev \
    libseat-dev \
    libwayland-dev \
    wayland-protocols \

install_hyprwm_package hyprwire "@stable" \
    libabsl-dev \

install_hyprwm_package hyprtoolkit "@stable" \
    libiniparser-dev \
    libxkbcommon-dev \

install_hyprwm_package hyprland-guiutils "@stable"

install_hyprwm_package hyprpolkitagent "@stable" \
    libpolkit-agent-1-dev \
    libpolkit-qt6-1-dev \
    libsdbus-c++-dev \
    qml6-module-qtquick-controls \
    qml6-module-qtquick-layouts \
    qt6-base-dev \
    qt6-declarative-dev \

XDG_RUNTIME_DIR="/run/user/$(id -u)" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus" systemctl --user enable hyprpolkitagent.service

install_hyprwm_package xdg-desktop-portal-hyprland "@stable" \
    libpipewire-0.3-dev \
    libspa-0.2-dev \
    libsystemd-dev \

# 26.04's libre2-dev is too old for Hyprland (checked 2026-02-19).
echo "------------------------------------------------"
echo "Installing re2 from source..."
echo "------------------------------------------------"
(
    # re2 also has non-release tags such as abseil.old, which sort above the dates.
    checkout_latest_tag re2 https://github.com/google/re2.git '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
    cmake -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_CXX_STANDARD=20 -DBUILD_SHARED_LIBS=ON -B build
    cmake --build build -j $MAKE_THREADS
    sudo cmake --install build
)

# 26.04's wayland-scanner 1.24.0 has a stale protocol DTD, which wayland-protocols'
# --strict build turns into a hard failure (checked 2026-07-21).
echo "------------------------------------------------"
echo "Installing wayland from source..."
echo "------------------------------------------------"
(
    apt_install libexpat1-dev libffi-dev libxml2-dev
    checkout_latest_tag wayland https://gitlab.freedesktop.org/wayland/wayland.git
    rm -rf build
    meson setup build --prefix=/usr/local -Dtests=false -Ddocumentation=false
    ninja -C build
    sudo ninja -C build install
)

# 26.04's wayland-protocols is too old for Hyprland (checked 2026-07-21).
echo "------------------------------------------------"
echo "Installing wayland-protocols from source..."
echo "------------------------------------------------"
(
    checkout_latest_tag wayland-protocols https://gitlab.freedesktop.org/wayland/wayland-protocols.git
    rm -rf build
    meson setup build --prefix=/usr/local -Dtests=false
    ninja -C build
    sudo ninja -C build install
)

CC=gcc-16 CXX=g++-16 install_hyprwm_package Hyprland "@stable" \
    glslang-dev \
    glslang-tools \
    libcanberra-dev \
    libeis-dev \
    libglaze-dev \
    liblua5.5-dev \
    libmuparser-dev \
    libudis86-dev \
    libxcb-composite0-dev \
    libxcb-errors-dev \
    libxcb-icccm4-dev \
    libxcb-res0-dev \
    libxcb-xfixes0-dev \
    libxcursor-dev \
    libxkbcommon-dev \

install_hyprwm_package hyprshutdown "@stable"

install_hyprwm_package hyprpaper "@stable"

install_hyprwm_package hyprlock "@stable" \
    libaudit-dev \
    libpam0g-dev \
    libsdbus-c++-dev \

install_hyprwm_package hypridle "@stable"

# apt's hyprpicker links the apt hyprutils, which the build above replaces.
install_hyprwm_package hyprpicker "@stable"

# startup.lua starts hyprpaper, hypridle and waybar, so their user units stay disabled.

# ------- Applications -------

apt_install \
    alsa-ucm-conf \
    alsa-utils \
    at-spi2-core \
    brightnessctl \
    cliphist \
    dolphin \
    dunst \
    fcitx5 \
    fcitx5-config-qt \
    fcitx5-frontend-gtk3 \
    fcitx5-frontend-gtk4 \
    fcitx5-frontend-qt5 \
    fcitx5-frontend-qt6 \
    fcitx5-mozc \
    flatpak \
    grim \
    kitty \
    libmtp-runtime \
    libnotify-bin \
    libspa-0.2-libcamera \
    pipewire \
    pipewire-audio-client-libraries \
    pipewire-pulse \
    qalc \
    rofi \
    slurp \
    swappy \
    upower \
    usbutils \
    waybar \
    wireplumber \
    wl-clipboard \
    xdg-desktop-portal \
    xdg-desktop-portal-gtk \
    xwayland \

systemctl --user enable dunst.service

# brightnessctl expects video group membership.
sudo usermod -aG video "$USER"

# Not packaged for Ubuntu.
echo "------------------------------------------------"
echo "Installing rofi-calc from source..."
echo "------------------------------------------------"
(
    apt_install rofi-dev libqalculate-dev libglib2.0-dev libcairo2-dev
    checkout_latest_tag rofi-calc https://github.com/svenstaro/rofi-calc.git
    rm -rf build
    meson setup build --prefix=/usr
    ninja -C build
    sudo ninja -C build install
)

# startup.lua starts Nextcloud, and the waybar pulseaudio module opens pwvucontrol.
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
sudo flatpak install -y --noninteractive flathub \
    com.nextcloud.desktopclient.nextcloud \
    com.saivert.pwvucontrol \

# ------- Session -------

apt_install \
    python3-setuptools \
    python3-xdg \
    scdoc \

(
    checkout_latest_tag uwsm https://github.com/Vladimir-csp/uwsm.git
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib/$(dpkg-architecture -qDEB_HOST_MULTIARCH)
    sudo meson install -C build
)

if [[ $TUIGREET_SETUP == "true" ]]; then
    apt_install \
        greetd \
        tuigreet \

    if [[ -f /etc/greetd/config.toml && ! -f /etc/greetd/config.toml.original ]]; then
        sudo mv /etc/greetd/config.toml /etc/greetd/config.toml.original
        sudo tee /etc/greetd/config.toml > /dev/null << 'EOF'
[terminal]
vt = 7

[default_session]
user = "_greetd"
command = "tuigreet --time --asterisks --remember --cmd 'uwsm start hyprland-uwsm.desktop'"
EOF
    fi
    sudo systemctl enable greetd.service
    sudo systemctl set-default graphical.target
fi

if [ -f /usr/share/wayland-sessions/hyprland-uwsm.desktop ]; then
    sudo sed -i '/^TryExec=/d' /usr/share/wayland-sessions/hyprland-uwsm.desktop
fi

if [ -f /etc/netplan/00-installer-config.yaml ]; then
    sudo mv /etc/netplan/00-installer-config.yaml /etc/netplan/00-installer-config.yaml.disabled
fi
apt_install network-manager
sudo DEBIAN_FRONTEND=noninteractive apt-get remove -y --purge networkd-dispatcher
if [[ ! -f /etc/netplan/01-network-manager-all.yaml ]]; then
    sudo tee /etc/netplan/01-network-manager-all.yaml > /dev/null << 'EOF'
network:
  version: 2
  renderer: NetworkManager
EOF
    sudo chmod 600 /etc/netplan/01-network-manager-all.yaml
    sudo netplan generate
    sudo netplan apply
fi
sudo systemctl disable NetworkManager-wait-online.service
sudo systemctl disable systemd-networkd-wait-online.service
sudo systemctl mask systemd-networkd-wait-online.service

# ------- Dotfiles -------

stow --dir "$DOTFILES_DIR" --target "$HOME" --restow "${STOW_PACKAGES[@]}"

# ------- Summary -------

cat << EOF

-------------------------
Hyprbuntu setup complete!
-------------------------

EOF
if [ ${#UPGRADES[@]} -gt 0 ]; then
    echo "Upgrades"
    echo "-------------------------"
    printf "%s\n" "${UPGRADES[@]}"
    echo "-------------------------"
    echo
fi
if [ ! -d "$HOME/Backgrounds" ]; then
    echo "hyprpaper.conf and hyprlock.conf read wallpapers from ~/Backgrounds, which does not exist."
fi
if [ "kwallet" = "$KEYRING" ] && [ ! -e /usr/lib/pam_kwallet_init ]; then
    echo "pam_kwallet_init was not found, so the call in startup.lua will fail."
fi
if ! has_desktop_manager && [[ $TUIGREET_SETUP != "true" ]]; then
    echo "No login manager is set up. Start Hyprland with 'uwsm start hyprland-uwsm.desktop'."
fi
if [[ $NVIDIA_SETUP == "true" ]]; then
    echo "nvidia drivers are installed and their environment is in $UWSM_ENV_FILE."
fi
cat << EOF
Environment variables live in $UWSM_ENV_FILE.
Run this script again with the same BUILD_DIR to upgrade Hyprland.
Reboot to start Hyprland.
EOF

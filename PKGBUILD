# Maintainer: jBot

pkgname=plasma6-applets-pacman-updates
pkgver=1.1.1
pkgrel=1
pkgdesc='Plasma 6 applet that lists pending pacman updates and installs them'
arch=('any')
license=('GPL-3.0-or-later')
depends=('bash' 'pacman' 'plasma-workspace' 'plasma5support')
optdepends=(
    'polkit: run the upgrade inside the updates window'
    'sudo: run the upgrade in a terminal'
    'libnotify: send notifications with notify-send'
    'kdialog: notification fallback'
    'fakeroot: prepare fresh sync databases without root'
    'konsole: terminal used for the terminal upgrade mode'
)
options=(!strip)

# The applet is packaged from the checkout it is built in instead of a remote
# tarball, so makepkg has no sources to fetch or verify.
package() {
    local appletdir="$pkgdir/usr/share/plasma/plasmoids/io.github.pacman.updates"

    install -d "$appletdir"
    cp -a "$startdir/metadata.json" "$startdir/contents" \
        "$startdir/README.md" "$startdir/LICENSE" "$appletdir/"

    # QML and data files are read-only for the user; the helper scripts keep
    # their executable bit.
    find "$appletdir" -type f -exec chmod 644 {} +
    chmod 755 "$appletdir"/contents/bin/*
}

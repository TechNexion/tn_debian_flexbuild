#!/bin/bash
# Cache only mmdebstrap output, before board setup and hardware libraries.
# Called in a subshell so locks and cleanup are scoped to this operation.
rootfs_cached_bootstrap() (
    set -euo pipefail
    local target=$1 script=$2
    shift 2
    if [ "${RFS_CACHE:-1}" = 0 ]; then
        /bin/bash "$script" "$target" "$@"
        exit
    fi
    local cache="$FBOUTDIR/rfs-cache" key archive temporary=''
    mkdir -p "$cache"
    # The global lock also serializes explicit cache cleanup.
    exec 9>"$cache/.lock"
    flock 9
    key=$({
        printf '%s\0' 'rootfs-cache-v1' "${DISTRIB_VERSION:-}" \
            "${DISTROVARIANT:-server}" "${DEBIAN_MIRRORS:-}" "$@"
        sha256sum "$script" "$FBDIR/tools/rootfs-cache.sh" \
            "$FBDIR/configs/debian/extra_packages_list"
        if [ -f /usr/share/keyrings/debian-archive-keyring.gpg ]; then
            sha256sum /usr/share/keyrings/debian-archive-keyring.gpg
        fi
    } | sha256sum | cut -d' ' -f1)
    archive="$cache/$key.tar"
    trap '[ -z "$temporary" ] || rm -f "$temporary"' EXIT
    if [ -s "$archive" ]; then
        echo "[INFO] Restoring Debian base cache: $key"
        tar --acls --xattrs --numeric-owner -xpf "$archive" -C "$target"
        # Host identity must not be shared between images.
        if [ -x "$target/usr/bin/ssh-keygen" ]; then
            chroot "$target" /usr/bin/ssh-keygen -A
        fi
    else
        echo "[INFO] Building Debian base cache: $key"
        /bin/bash "$script" "$target" "$@"
        temporary=$(mktemp "$cache/.partial.XXXXXX")
        tar --acls --xattrs --numeric-owner \
            --exclude='./etc/ssh/ssh_host_*' \
            -cpf "$temporary" -C "$target" .
        mv "$temporary" "$archive"
        temporary=''
    fi
    if [ -f "$target/etc/machine-id" ]; then
        truncate -s 0 "$target/etc/machine-id"
    fi
    if [ -f "$target/var/lib/dbus/machine-id" ] && \
       [ ! -L "$target/var/lib/dbus/machine-id" ]; then
        rm -f "$target/var/lib/dbus/machine-id"
    fi
)

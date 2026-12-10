#!/usr/bin/env bash
# Rootless alternative to `lfs.sh chroot`: enters system-root/ inside new user, mount and PID namespaces.
# The invoking user is mapped to root; all mounts are private to the namespace and vanish on exit.

set -e

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <build-root> [command...]"
  exit 1
fi

ROOT=$(realpath "$1")/system-root
shift

if [ "$UNSHARE_CHROOT_INNER" != 1 ]; then
  UNSHARE_CHROOT_INNER=1 exec unshare --map-root-user --mount --pid --fork --kill-child \
    "$0" "$(dirname "$ROOT")" "$@"
fi
unset UNSHARE_CHROOT_INNER

# Directories might be missing from a freshly installed sysroot.
mkdir -p "$ROOT"/{dev,proc,sys,run}

# sysfs cannot be freshly mounted without a new network namespace, hence the bind mount.
mount --rbind /dev "$ROOT/dev"
mount -t proc proc "$ROOT/proc"
mount --rbind /sys "$ROOT/sys"
mount -t tmpfs tmpfs "$ROOT/run"

if [ "$#" -eq 0 ]; then
  set -- /bin/bash --login
fi

exec /usr/sbin/chroot "$ROOT" /usr/bin/env -i HOME=/root TERM="$TERM" PATH=/usr/bin:/usr/sbin "$@"

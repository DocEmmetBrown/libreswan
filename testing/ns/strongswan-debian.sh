#!/bin/sh

# Run Debian/Ubuntu's strongSwan as if it were Fedora's
#
# The interop-*-strongswan-* tests and their reference output expect
# Fedora's strongSwan: the commands /usr/sbin/strongswan (the "ipsec"
# script, renamed), /usr/libexec/strongswan/charon and swanctl, the
# configuration in /etc/strongswan/ (strongswan.conf, swanctl/,
# ipsec.*) and charon's pid file and sockets in /run/strongswan/ (which
# swan-prep makes private to each namespace test host).
#
# Debian's programs use /etc/strongswan.conf, /etc/swanctl/,
# /etc/ipsec.* and /run/charon.*, so prepare-host.sh links the Fedora
# commands to this script, which runs the Debian program with Fedora's
# paths:
#
#   /usr/sbin/strongswan            -> /usr/sbin/ipsec
#   /usr/libexec/strongswan/charon  -> /usr/lib/ipsec/charon
#   /usr/local/sbin/swanctl         -> /usr/sbin/swanctl
#
# (/usr/local/sbin comes before /usr/sbin in PATH, as libreswan's
# "ipsec" must come before Debian's).
#
# This program is free software; you can redistribute it and/or modify it
# under the terms of the GNU General Public License as published by the
# Free Software Foundation; either version 2 of the License, or (at your
# option) any later version.  See <https://www.gnu.org/licenses/gpl2.txt>.
#
# This program is distributed in the hope that it will be useful, but
# WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
# or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License
# for more details.

set -eu

case $(basename "$0") in
    strongswan ) exe=/usr/sbin/ipsec ;;
    charon ) exe=/usr/lib/ipsec/charon ;;
    swanctl ) exe=/usr/sbin/swanctl ;;
    * )
	echo "$0: must be run as strongswan, charon or swanctl, see testing/ns/prepare-host.sh" 1>&2
	exit 1
	;;
esac

STRONGSWAN_CONF=$(dirname "$(realpath "$0")")/strongswan-debian.conf
SWANCTL_DIR=/etc/strongswan/swanctl
export STRONGSWAN_CONF SWANCTL_DIR

if test "$(id -u)" -ne 0 ; then
    exec "${exe}" "$@"
fi

# Run in a mount namespace of its own where /run/strongswan is mounted
# on /run (Debian's /run/charon.* become Fedora's
# /run/strongswan/charon.*), and /etc/strongswan/ipsec.* on /etc/ipsec.*
# (or, when the test has none, /dev/null so that libreswan's
# ipsec.conf and ipsec.secrets aren't read).

mkdir -p /run/strongswan

exec unshare --mount --propagation private -- sh -c '
set -e
mount --bind /run/strongswan /run
for f in ipsec.conf ipsec.secrets ipsec.d ; do
    test -e /etc/${f} || continue
    if test -e /etc/strongswan/${f} ; then
	mount --bind /etc/strongswan/${f} /etc/${f}
    elif test -f /etc/${f} ; then
	mount --bind /dev/null /etc/${f}
    fi
done
exec "$0" "$@"
' "${exe}" "$@"

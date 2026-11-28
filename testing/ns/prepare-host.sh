#!/bin/sh

# Prepare the host for namespace (nsrun) testing; run as root
#
# Loads the kernel modules used by the tests (best effort, most are
# auto-loaded anyway).
#
# When Debian/Ubuntu's strongSwan is installed, makes it look like
# Fedora's, as the interop-*-strongswan-* tests expect (see
# strongswan-debian.sh).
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

if test "$(id -u)" -ne 0 ; then
    echo "$0: must be run as root" 1>&2
    exit 1
fi

for m in xfrm_user xfrm_interface esp4 esp6 ah4 ah6 \
	 xfrm_ipcomp ipcomp ipcomp6 veth bridge \
	 ccm gcm des_generic xcbc cmac chacha20poly1305 ; do
    modprobe -q ${m} 2>/dev/null || true
done

# Debian/Ubuntu's strongSwan; Fedora's has /usr/libexec/strongswan/charon

if test -x /usr/lib/ipsec/charon && \
   { test -L /usr/libexec/strongswan/charon || test ! -e /usr/libexec/strongswan/charon ; } ; then

    wrapper=$(realpath "$(dirname "$0")")/strongswan-debian.sh
    mkdir -p /usr/libexec/strongswan
    ln -sfn "${wrapper}" /usr/sbin/strongswan
    ln -sfn "${wrapper}" /usr/libexec/strongswan/charon
    ln -sfn "${wrapper}" /usr/local/sbin/swanctl

    # the tests start their own charon in each namespace test host
    if test -d /run/systemd/system ; then
	systemctl disable --now strongswan-starter.service strongswan.service 2>/dev/null || true
    fi

    # the AppArmor profiles only allow Debian's paths
    if test -d /sys/kernel/security/apparmor && command -v apparmor_parser > /dev/null ; then
	for p in usr.lib.ipsec.charon usr.lib.ipsec.stroke usr.lib.ipsec.lookip usr.sbin.swanctl ; do
	    if test -r /etc/apparmor.d/${p} ; then
		apparmor_parser --remove /etc/apparmor.d/${p} 2>/dev/null || true
	    fi
	done
    fi

    strongswan version
fi

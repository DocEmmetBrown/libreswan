# strongSwan before 6.0.7: rewrite the ESP/AH SAs used with IPComp as
# 6.0.7 shows them
#
# 6.0.7 ("Enable mixed-family IPComp configs on Linux 6.3 and newer")
# sets XFRM_STATE_AF_UNSPEC, and no selector, on the transport mode
# SAs used with IPComp; older versions set the IPv4 wildcard selector:
#
#	replay-window 0                     replay-window 0 flag af-unspec
#	...                           ->    ...
#	sel src 0.0.0.0/0 dst 0.0.0.0/0
#
# Only "ipsec _kernel state" output on hosts running strongSwan
# (swan-prep --userland strongswan) is changed, and only SAs with both
# lines; this matches neither 6.0.7 nor libreswan's output.

function flush(  i, replay, sel)
{
    replay = 0
    sel = 0
    if (sa[1] ~ /^\tproto (esp|ah) .* mode transport$/) {
	for (i = 2; i <= n; i++) {
	    if (sa[i] ~ /^\treplay-window [0-9]+ $/) {
		replay = i
	    } else if (sa[i] == "\tsel src 0.0.0.0/0 dst 0.0.0.0/0 ") {
		sel = i
	    }
	}
	if (replay && sel) {
	    sa[replay] = sa[replay] "flag af-unspec"
	}
    }
    for (i = 1; i <= n; i++) {
	if (!(replay && sel && i == sel)) {
	    print sa[i]
	}
    }
    n = 0
}

/swan-prep .*--userland strongswan/ {
    strongswan = 1
}

/ ipsec _kernel state/ {
    flush()
    print
    state = strongswan
    next
}

state && /^[a-z][a-z]* #$/ {
    flush()
    state = 0
}

# each SA starts with "src <address> dst <address>"
state && /^src / {
    flush()
    print
    next
}

state {
    sa[++n] = $0
    next
}

{
    print
}

END {
    flush()
}

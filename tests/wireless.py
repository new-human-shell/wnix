"""Exercise the installed TTY Wi-Fi flow with two in-guest simulated radios."""


def verify_wifi(vm):
    """Use an idle wnix shell in a disposable mac80211_hwsim.radios=2 VM."""
    prompt = "wnix # "

    def run(command):
        # Split the literal markers so terminal echo can't satisfy the check.
        vm.sendline(command + " && echo RADIO-'OK' || echo RADIO-'ERROR'")
        failed = vm.expect_exact(["RADIO-OK", "RADIO-ERROR"], timeout=20)
        output = vm.before
        vm.expect_exact(prompt)
        if failed:
            raise AssertionError(f"Guest command failed: {command}\n{output}")

    run("grep -q 'mac80211_hwsim.radios=2' /proc/cmdline && "
        "test -d /sys/class/net/wlan0/phy80211 && test -d /sys/class/net/wlan1/phy80211")
    # A one-address pool makes the expected DHCP result unambiguous. Omit
    # router and DNS options so the e1000 connection keeps its default route.
    run("d=$(mktemp -d /tmp/wnix-radio.XXXXXX)")
    try:
        run("printf '%s\\n' 'ctrl_interface='$d/ctrl ap_scan=2 'network={' "
            "'ssid=\"Wnix Radio\"' mode=2 frequency=2412 proto=RSN key_mgmt=WPA-PSK "
            "pairwise=CCMP group=CCMP 'psk=\"test-radio-only\"' '}' >$d/ap")
        run("printf '%s\\n' 'start 192.0.2.7' 'end 192.0.2.7' 'max_leases 1' "
            "'option subnet 255.255.255.0' 'pidfile '$d/pid 'lease_file '$d/leases >$d/dhcp")
        run("wpa_supplicant -B -D nl80211 -i wlan1 -c $d/ap")
        run("for i in 1 2 3 4 5; do sleep 1; wpa_cli -p $d/ctrl -i wlan1 status "
            "| grep -q '^wpa_state=COMPLETED' && break; done")
        run("ifconfig wlan1 192.0.2.1 netmask 255.255.255.0 up")
        run("dhcpd -4 -i wlan1 $d/dhcp && sleep 1 && kill -0 \"$(cat $d/pid)\"")

        vm.sendline("lord wifi")
        vm.expect_exact("1  Wnix Radio", timeout=25)
        vm.expect_exact("Network number [Enter to cancel] > ")
        vm.sendline("1")
        vm.expect_exact("WPA2 passphrase: ")
        vm.sendline("test-radio-only")
        vm.expect_exact("WPA2 connected on wlan0", timeout=40)
        if "test-radio-only" in vm.before:
            raise AssertionError("The TTY echoed the WPA2 passphrase")
        vm.expect_exact("wlan0 192.0.2.7", timeout=30)
        vm.expect_exact(prompt)
        run("ifconfig wlan0 | grep -F 192.0.2.7")
    finally:
        # Even on a menu timeout, return to the shell before sending cleanup.
        vm.sendcontrol("c")
        vm.expect_exact(prompt, timeout=15)
        run("wifi -i wlan0 down; test ! -f $d/pid || kill \"$(cat $d/pid)\"")
        run("wpa_cli -p $d/ctrl -i wlan1 terminate; sleep 1; ifconfig wlan1 down")
        run("rm -r \"$d\" && unset d")

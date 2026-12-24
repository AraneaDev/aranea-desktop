#!/usr/bin/env python3
"""Sandbox command boundary for real Network telemetry, never host networking."""
import fcntl
import json
import os
from pathlib import Path
import sys
import tempfile
import time

root = Path(os.environ["ARANEA_TEST_SANDBOX"]) / "network-fixture"
root.mkdir(exist_ok=True)
name = Path(sys.argv[0]).name
args = sys.argv[1:]


def update(fn, *, read_only=False):
    with (root / "lock").open("w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        path = root / "state.json"
        state = json.loads(path.read_text()) if path.exists() else {
            "response": "", "delay": 0, "started": 0, "finished": 0,
        }
        result = fn(state)
        if read_only:
            return result
        temporary = None
        try:
            with tempfile.NamedTemporaryFile(
                mode="w", dir=root, prefix=".state-", delete=False,
            ) as stream:
                temporary = Path(stream.name)
                json.dump(state, stream)
            temporary.replace(path)
        finally:
            if temporary is not None:
                temporary.unlink(missing_ok=True)
        return result


if name == "network-fixture":
    def configure(state):
        state.update(json.loads(args[1]))
        if "vpnApps" in state:
            config = Path(os.environ["XDG_CONFIG_HOME"]) / "aranea"
            config.mkdir(parents=True, exist_ok=True)
            (config / "vpn-apps.json").write_text(json.dumps(state["vpnApps"]))
        return state
    if args[0] == "configure":
        print(json.dumps(update(configure)))
    else:
        print(json.dumps(update(lambda state: state, read_only=True)))
elif name == "omarchy-network-status" and args == ["--verbose"]:
    def accept(state):
        state["started"] += 1
        return state["delay"], state["response"]
    delay, response = update(accept)
    time.sleep(delay)
    print(response)
    def finish(state):
        state["finished"] += 1
    update(finish)

elif name == "omarchy-network-captive-portal":
    update(lambda state: state.update(portalArgv=args))
elif name == "omarchy-dns":
    if args:
        delay, code = update(lambda state: (state.get("dnsDelay", 0), state.get("dnsExit", 0)), read_only=True)
        time.sleep(delay)
        def set_dns(state):
            state.setdefault("log", []).append("dns " + args[0])
            if code == 0:
                state["dns"] = args[0]
        update(set_dns)
        sys.exit(code)
    print(update(lambda state: state.get("dns", "DHCP"), read_only=True))
elif name == "omarchy-network-band":
    if args:
        delay, code = update(lambda state: (state.get("bandDelay", 0), state.get("bandExit", 0)), read_only=True)
        time.sleep(delay)
        def set_band(state):
            state.setdefault("log", []).append("band " + args[0])
            if code == 0:
                state["band"]["selected"] = args[0]
        update(set_band)
        sys.exit(code)
    band = update(lambda state: state.get("band"), read_only=True)
    if band:
        print("\n".join(f"{key}\t{value}" for key, value in band.items()))
elif name == "nmcli":
    profiles = update(lambda state: state.get("profiles", []), read_only=True)
    if "DEVICE,TYPE,STATE,CONNECTION" in args:
        print("wlan0:wifi:connected:Home")
    elif args[:3] == ["-t", "-f", "NAME,UUID,TYPE,DEVICE,ACTIVE,TIMESTAMP,STATE"]:
        for profile in profiles:
            print(f"{profile['name']}:{profile['uuid']}:802-11-wireless::no:{profile['timestamp']}:")
    elif args[:2] == ["-g", "802-11-wireless.ssid"]:
        print(next((p["ssid"] for p in profiles if p["uuid"] == args[-1]), ""))
    elif args[:3] == ["connection", "delete", "uuid"]:
        delay, code = update(lambda state: (state.get("deleteDelay", 0), state.get("deleteExit", 0)), read_only=True)
        time.sleep(delay)
        def delete(state):
            state.setdefault("log", []).append("delete " + args[3])
            if code == 0:
                state["profiles"] = [p for p in state["profiles"] if p["uuid"] != args[3]]
        update(delete)
        sys.exit(code)
    elif args[:2] == ["connection", "edit"]:
        text = sys.stdin.read()
        update(lambda state: state.update(enterpriseInput=text))
    elif args[:2] == ["connection", "add"]:
        update(lambda state: state.update(enterpriseArgv=args))
elif name == "ip":
    print(json.dumps(update(lambda state: state.get("links", []), read_only=True)))

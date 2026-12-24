"""Session ownership, monitor placement and readiness through real child processes."""

import importlib
import json
import multiprocessing
import os
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path
from unittest.mock import patch

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO))


def wait_for(check, timeout=5):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        value = check()
        if value:
            return value
        time.sleep(0.025)
    raise AssertionError("condition did not become true")


class Compositor:
    """Only native compositor I/O is replaced; supervisor/children/HTTP stay real."""

    def __init__(self, root):
        self.root = root
        self.focus = "DP-1"

    def read(self, name):
        return json.loads((self.root / name).read_text())

    def locked(self):
        delay = self.root / "lock-delay"
        if delay.exists():
            seconds = float(delay.read_text())
            delay.unlink()  # Delay this preflight observation, not every later poll.
            time.sleep(seconds)
        value = self.read("locked")
        if type(value) is not bool:
            raise ValueError("Lock state unavailable")
        if value:
            (self.root / "lock-observed").write_text(str(time.monotonic()))
        return value

    def monitors(self):
        return self.read("monitors")

    def active_window(self):
        return {"address": "0xface", "monitor": 1}

    def subscribe(self):
        (self.root / "subscribed").touch()

    def events(self):
        path = self.root / "events"
        if path.exists():
            events = json.loads(path.read_text())
            path.unlink()
            return events
        return []

    def clients(self):
        result = [
            {"address": "0xface", "monitor": 1, "class": "terminal", "mapped": True}
        ]
        for file in self.root.glob("child-*"):
            child = json.loads(file.read_text())
            try:
                os.kill(child["pid"], 0)
            except ProcessLookupError:
                continue
            pending = self.root / ("fullscreen-pending-" + child["screen"])
            if pending.exists() and time.monotonic() >= float(pending.read_text()):
                child["fullscreen"] = 2
                temporary = file.with_name("." + file.name + ".pending")
                temporary.write_text(json.dumps(child))
                temporary.replace(file)
                pending.unlink()
            if child.get("mapped", True):
                result.append(child)
        return result

    def layers(self):
        result = []
        extra = self.root / "extra-layers"
        if extra.exists():
            result.extend(json.loads(extra.read_text()))
        for file in self.root.glob("layer-*"):
            layer = json.loads(file.read_text())
            try:
                os.kill(layer["pid"], 0)
            except ProcessLookupError:
                continue
            result.append(layer)
        return result

    def dispatch(self, name, value):
        with (self.root / "dispatches").open("a") as stream:
            stream.write(json.dumps([name, value]) + "\n")
        if name == "movetoworkspacesilent":
            workspace, address = value.split(",address:")
            for file in self.root.glob("child-*"):
                child = json.loads(file.read_text())
                if child["address"] == address:
                    child["workspace"] = {"name": workspace}
                    temporary = file.with_name("." + file.name + ".pending")
                    temporary.write_text(json.dumps(child))
                    temporary.replace(file)
        if name == "fullscreen":
            address = value.removeprefix("address:")
            for file in self.root.glob("child-*"):
                child = json.loads(file.read_text())
                if child["address"] != address:
                    continue
                behavior = self.root / "fullscreen-behavior"
                behavior = json.loads(behavior.read_text()) if behavior.exists() else "set"
                if behavior == "reject":
                    continue
                if behavior == "delay":
                    (self.root / ("fullscreen-pending-" + child["screen"])).write_text(str(time.monotonic() + 0.35))
                    continue
                child["fullscreen"] = 2
                temporary = file.with_name("." + file.name + ".pending")
                temporary.write_text(json.dumps(child))
                temporary.replace(file)
        if name == "focusmonitor":
            self.focus = value
            (self.root / "focus").write_text(value)

    def cursor_invisible(self):
        if (self.root / "cursor-read-failure").exists():
            raise ValueError("Cursor option unavailable")
        path = self.root / "cursor-invisible"
        return json.loads(path.read_text()) if path.exists() else False

    def set_cursor_invisible(self, invisible):
        history = self.root / "state/aranea/screensaver-last.json"
        record = {
            "invisible": invisible,
            "history": json.loads(history.read_text()) if history.exists() else None,
        }
        with (self.root / "cursor-updates").open("a") as stream:
            stream.write(json.dumps(record) + "\n")
        failure = self.root / "cursor-failure"
        if failure.exists() and len(
            (self.root / "cursor-updates").read_text().splitlines()
        ) == int(failure.read_text() or "1"):
            raise ValueError("Cursor visibility update unavailable")
        (self.root / "cursor-invisible").write_text(json.dumps(invisible))
        return True

    def close(self):
        (self.root / "event-closed").touch()


RENDERER = r"""#!/usr/bin/env python3
import json, os, pathlib, select, signal, subprocess, sys, threading, time, urllib.parse, urllib.request
root = pathlib.Path(os.environ["FIXTURE_ROOT"])
assert (root / "subscribed").exists()
assert "--kiosk" in sys.argv
assert not any(x.startswith("--app=") for x in sys.argv)
url = sys.argv[sys.argv.index("--kiosk") + 1]
query = urllib.parse.parse_qs(urllib.parse.urlsplit(url).query)
screen = query["screen"][0]
behavior = json.loads((root / "behavior").read_text())
def page_ready():
    req = urllib.request.Request(url.split("/live/")[0]+"/__ready", data=json.dumps({"screenId":screen}).encode(), headers={"X-Aranea-Session":query["session"][0]})
    urllib.request.urlopen(req,timeout=2).close()
wire_lock = threading.Lock()
def browser_event(value):
    with wire_lock: os.write(4, json.dumps(value).encode()+b"\0")
def browser_protocol():
    pending = b""
    while True:
        chunk = os.read(3, 65536)
        if not chunk: return
        pending += chunk
        while b"\0" in pending:
            raw, pending = pending.split(b"\0", 1)
            request = json.loads(raw)
            method = request["method"]
            with (root / ("browser-commands-"+screen)).open("a") as log: log.write(json.dumps(request)+"\n")
            if method == "Target.setDiscoverTargets":
                browser_event({"method":"Target.targetCreated","params":{"targetInfo":{"targetId":"owned-page","type":"page"}}})
                browser_event({"id":request["id"],"result":{}})
            elif method == "Target.attachToTarget":
                browser_event({"id":request["id"],"result":{"sessionId":"owned-session"}})
            elif method == "Page.reload":
                with (root / ("reloads-"+screen)).open("a") as log: log.write("reload\n")
                browser_event({"id":request["id"],"result":{}})
                if behavior != "reload-no-ready": page_ready()
if "--remote-debugging-pipe" in sys.argv and behavior != "no-control":
    threading.Thread(target=browser_protocol, daemon=True).start()

if behavior == "slow-map" or (behavior == "second-slow" and screen == "HDMI-A-1"): time.sleep(3)
child = {"pid":os.getpid(),"address":hex(os.getpid()),"class":"org.omarchy.screensaver","mapped":behavior != "no-map","fullscreen":0,"monitor":1 if screen == "DP-1" else 2,"workspace":{"name":"special:screensaver-" + screen},"screen":screen,"url":url}
client_path = root / ("child-"+screen)
pending_client = client_path.with_name("."+client_path.name+".pending")
with pending_client.open("w") as record:
    if behavior == "pause-client":
        (root / ("client-pending-"+screen)).touch()
        deadline = time.monotonic()+2
        while not (root / ("client-allow-"+screen)).exists():
            assert time.monotonic()<deadline
            time.sleep(.01)
    record.write(json.dumps(child))
pending_client.replace(client_path)
if behavior == "stubborn-removed" and screen == "HDMI-A-1":
    signal.signal(signal.SIGTERM, lambda *_: (root / "removed-term").write_text(str(time.monotonic())))
if behavior == "orphan":
    p = subprocess.Popen([sys.executable,"-c","import signal,time;signal.signal(signal.SIGTERM,signal.SIG_IGN);time.sleep(90)"])
    (root / "descendant").write_text(str(p.pid))
    time.sleep(.1)
    sys.exit(0)
if behavior not in ("no-ready", "no-map", "slow-map"):
    time.sleep(.15)
    page_ready()
while True:
    crash = root / ("crash-"+screen)
    if crash.exists() and "--remote-debugging-pipe" in sys.argv:
        details = json.loads(crash.read_text()); crash.unlink()
        browser_event({"method":"Target.targetCrashed","params":{"targetId":"owned-page",**details}})
    time.sleep(.025)
"""


VIDEO_RENDERER = r"""#!/usr/bin/env python3
import json, os, pathlib, signal, socket, sys, time
root = pathlib.Path(os.environ["FIXTURE_ROOT"])
screen = (root / "focus").read_text()
ipc = next(x.removeprefix("--input-ipc-server=") for x in sys.argv if x.startswith("--input-ipc-server="))
child = {"pid":os.getpid(),"address":hex(os.getpid()),"class":"org.omarchy.screensaver","mapped":True,"fullscreen":0,"monitor":1 if screen == "DP-1" else 2,"workspace":{"name":"special:screensaver-" + screen},"screen":screen}
client_path = root / ("child-"+screen)
pending_client = client_path.with_name("."+client_path.name+".pending")
pending_client.write_text(json.dumps(child))
pending_client.replace(client_path)
signal.signal(signal.SIGUSR1, lambda *_: sys.exit(0))
server = socket.socket(socket.AF_UNIX)
server.bind(ipc)
server.listen()
while True:
    client, _ = server.accept()
    with client:
        stream = client.makefile("rb")
        while line := stream.readline():
            request = json.loads(line)
            value = True if request["command"][1] == "vo-configured" else 1
            client.sendall(json.dumps({"request_id":request["request_id"],"error":"success","data":value}).encode()+b"\n")
"""


LUA_DISPATCH = r"""local seen = false
local function fields(value, names)
  assert(type(value) == "table")
  local count = 0
  for key, _ in pairs(value) do
    assert(names[key], "unexpected constructor field")
    count = count + 1
  end
  local wanted = 0
  for key, expected in pairs(names) do
    assert(type(value[key]) == expected, "incorrect typed field")
    wanted = wanted + 1
  end
  assert(count == wanted)
end
local hl = { dsp = { window = {}, workspace = {} } }
function hl.dsp.focus(value)
  if value.monitor ~= nil then
    fields(value, {monitor="string"})
    return {"focusmonitor", value.monitor}
  end
  fields(value, {window="string"})
  return {"focuswindow", value.window}
end
function hl.dsp.window.move(value)
  fields(value, {workspace="string",follow="boolean",window="string"})
  assert(value.follow == false)
  return {"movetoworkspacesilent", value.workspace .. "," .. value.window}
end
function hl.dsp.window.fullscreen(value)
  fields(value, {mode="string",action="string",window="string"})
  assert(value.mode == "fullscreen")
  assert(value.action == "set")
  assert(value.window:match("^address:0x%x+$"))
  return {"fullscreen", value.window}
end
function hl.dsp.workspace.toggle_special(value)
  assert(type(value) == "string")
  return {"togglespecialworkspace", value}
end
function hl.dispatch(action)
  assert(not seen, "multiple dispatches from one expression")
  seen = true
  for _, value in ipairs(action) do
    io.write(tostring(#value), ":", value)
  end
end
local chunk, problem = load("return hl.dispatch(" .. arg[1] .. ")", "hyprctl-dispatch", "t", {hl=hl})
assert(chunk, problem)
chunk()
assert(seen)
"""


LUA_CURSOR = r"""local seen = false
local hl = {}
function hl.config(value)
  assert(not seen, "multiple config updates from one expression")
  assert(type(value) == "table")
  local count = 0
  for key in pairs(value) do
    assert(key == "cursor", "unexpected config section")
    count = count + 1
  end
  assert(count == 1)
  assert(type(value.cursor) == "table")
  local inner = 0
  for key in pairs(value.cursor) do
    assert(key == "invisible", "unexpected cursor option")
    inner = inner + 1
  end
  assert(inner == 1)
  assert(type(value.cursor.invisible) == "boolean", "cursor.invisible must be boolean")
  seen = true
  io.write("CURSOR ", value.cursor.invisible and "true" or "false", "\n")
end
local chunk, problem = load(arg[1], "hyprctl-eval", "t", {hl=hl})
assert(chunk, problem)
chunk()
assert(seen)
"""


def native_eval(compositor, argv):
    """Run the production eval chunk in a typed compositor fixture using real Lua."""
    assert len(argv) == 3
    with (compositor.root / "eval-argv").open("a") as stream:
        stream.write(json.dumps(argv[1:]) + "\n")
    result = subprocess.run(
        ["lua", str(compositor.root / "cursor.lua"), argv[2]],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode:
        sys.stderr.write(result.stderr)
        raise SystemExit(7)
    for line in result.stdout.splitlines():
        if line.startswith("CURSOR "):
            value = line.removeprefix("CURSOR ") == "true"
            compositor.set_cursor_invisible(value)
            with (compositor.root / "cursor-evals").open("a") as stream:
                stream.write(json.dumps(value) + "\n")
    print("ok")


def native_dispatch(compositor, argv):
    """Fake Hyprland's Lua-only constructor boundary, using the real parser."""
    if len(argv) != 3:
        print("return hl.dispatch(focusmonitor eDP-1): ')' expected near 'eDP'")
        raise SystemExit(7)
    with (compositor.root / "dispatch-argv").open("a") as stream:
        stream.write(json.dumps(argv[1:]) + "\n")
    result = subprocess.run(
        ["lua", str(compositor.root / "dispatch.lua"), argv[2]],
        capture_output=True,
        check=False,
    )
    if result.returncode:
        sys.stderr.buffer.write(result.stderr)
        raise SystemExit(7)
    pending = result.stdout
    decoded = []
    while pending:
        count, pending = pending.split(b":", 1)
        length = int(count)
        decoded.append(pending[:length].decode("utf-8"))
        pending = pending[length:]
    compositor.dispatch(*decoded)


def run_session(root, preview, ready_timeout, map_timeout=None):
    from tools.screensaver import session

    session.READY_TIMEOUT = ready_timeout
    if map_timeout is not None:
        session.FIRST_MAP_TIMEOUT = map_timeout
    try:
        session.start_session(preview=preview, hyprland=Compositor(Path(root)))
    except (OSError, ValueError) as error:
        (Path(root) / "error").write_text(str(error))


class SessionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        assert (REPO / "tools/screensaver/session.py").exists(), (
            "session supervisor is missing"
        )
        cls.api = importlib.import_module("tools.screensaver.session")

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="ss-", dir="/tmp")
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.env = patch.dict(
            os.environ,
            {
                "HOME": str(self.root / "home"),
                "XDG_RUNTIME_DIR": str(self.root / "run"),
                "XDG_CONFIG_HOME": str(self.root / "config"),
                "XDG_STATE_HOME": str(self.root / "state"),
                "FIXTURE_ROOT": str(self.root),
                "ARANEA_SCREENSAVER_WEB_BACKEND": "chromium",
                "PATH": str(self.root / "bin") + os.pathsep + os.environ["PATH"],
            },
        )
        self.env.start()
        self.addCleanup(self.env.stop)
        (self.root / "run").mkdir(mode=0o700)
        (self.root / "bin").mkdir()
        (self.root / "bin/chromium").write_text(RENDERER)
        (self.root / "bin/chromium").chmod(0o755)
        self.write("locked", False)
        self.write("behavior", "normal")
        self.write(
            "monitors",
            [
                {
                    "id": 1,
                    "name": "DP-1",
                    "focused": True,
                    "activeWorkspace": {"id": 2, "name": "2"},
                    "specialWorkspace": {"id": -1, "name": "special:scratch"},
                },
                {
                    "id": 2,
                    "name": "HDMI-A-1",
                    "focused": False,
                    "activeWorkspace": {"id": 3, "name": "3"},
                    "specialWorkspace": {"id": 0, "name": ""},
                },
            ],
        )
        # Lifecycle tests retain all supported renderers independently of the shipped collection.
        fixture_repo = self.root / "renderer-fixture"
        fixture_catalog = fixture_repo / "branding/screensavers/catalog.json"
        fixture_catalog.parent.mkdir(parents=True)
        fixture_catalog.write_text((REPO / "tests/fixtures/screensaver-catalog.json").read_text())
        for name in ("live/index.html", "live/preview.png", "aranea-spider.glb", "silk-chamber.mp4", "silk-chamber.png"):
            asset = fixture_repo / "branding/3d" / name
            asset.parent.mkdir(parents=True, exist_ok=True)
            asset.write_bytes(b"renderer fixture")
        from tools.screensaver.catalog import load_catalog

        self.enterContext(patch.object(self.api, "load_catalog", lambda _: load_catalog(fixture_repo)))
        self.guard = Path(os.environ["ARANEA_TEST_SANDBOX"]) / "guard.log"
        self.guard_before = self.guard.read_bytes() if self.guard.exists() else b""
        self.processes = []
        self.addCleanup(self.cleanup)

    def write(self, name, value):
        temporary = self.root / (name + ".tmp")
        temporary.write_text(json.dumps(value))
        temporary.replace(self.root / name)

    def tearDown(self):
        self.assertEqual(
            self.guard.read_bytes() if self.guard.exists() else b"",
            self.guard_before,
            "unexpected external effect reached a guard",
        )

    def cleanup(self):
        self.api.stop_session()
        for process in self.processes:
            process.join(5)
            if process.is_alive():
                process.kill()
                process.join()

    def start(self, preview=False, timeout=20, map_timeout=None):
        process = multiprocessing.get_context("fork").Process(
            target=run_session, args=(str(self.root), preview, timeout, map_timeout)
        )
        process.start()
        self.processes.append(process)
        return process

    def ready(self):
        return wait_for(lambda: self.api.session_status().get("ready"))

    def assert_closed(self, process):
        process.join(6)
        self.assertFalse(process.is_alive())
        self.assertFalse(self.api.session_status()["running"])
        self.assertEqual(
            list((self.root / "run/aranea-screensaver").glob("session-*")), []
        )
        self.assertFalse((self.root / "run/aranea-screensaver/control.sock").exists())
        for file in self.root.glob("child-*"):
            pid = json.loads(file.read_text())["pid"]
            with self.assertRaises(ProcessLookupError):
                os.kill(pid, 0)

    def event(self, kind, screen="DP-1"):
        import urllib.parse
        import urllib.request

        child = json.loads((self.root / ("child-" + screen)).read_text())
        query = urllib.parse.parse_qs(urllib.parse.urlsplit(child["url"]).query)
        req = urllib.request.Request(
            child["url"].split("/live/")[0] + "/__" + kind,
            data=json.dumps({"screenId": screen}).encode(),
            headers={"X-Aranea-Session": query["session"][0]},
        )
        try:
            urllib.request.urlopen(req, timeout=2).close()
        except OSError as error:
            state = self.api.session_status()
            saved = self.root / "error"
            reason = saved.read_text()[:512] if saved.exists() else state.get("error")
            raise AssertionError(f"Scene event {kind} failed; supervisor={reason!r}, running={state.get('running')}, ready={state.get('ready')}") from error

    def test_client_record_is_not_visible_until_publish_completes(self):
        self.write("monitors", [json.loads((self.root / "monitors").read_text())[0]])
        self.write("behavior", "pause-client")
        process = self.start()
        wait_for(lambda: (self.root / "client-pending-DP-1").exists())
        self.assertFalse((self.root / "child-DP-1").exists(), "Unfinished client record became visible")
        (self.root / "client-allow-DP-1").touch()
        self.ready()
        self.event("dismiss")
        self.assert_closed(process)

    def test_client_update_keeps_previous_json_visible_until_commit(self):
        path = self.root / "child-DP-1"
        old = {"address": "0xbeef", "workspace": {"name": "special:old"}}
        path.write_text(json.dumps(old))
        entered, release = threading.Event(), threading.Event()
        original = Path.write_text
        def delayed(file, value, *args, **kwargs):
            if "child-" not in file.name:
                return original(file, value, *args, **kwargs)
            with file.open("w") as stream:
                entered.set()
                if not release.wait(2):
                    raise ValueError("Fixture writer was not released")
                return stream.write(value)
        with patch.object(Path, "write_text", delayed):
            writer = threading.Thread(target=Compositor(self.root).dispatch, args=("movetoworkspacesilent", "special:new,address:0xbeef"))
            writer.start()
            try:
                self.assertTrue(entered.wait(1))
                self.assertEqual(json.loads(path.read_text()), old)
            finally:
                release.set(); writer.join(2)
        self.assertFalse(writer.is_alive())
        self.assertEqual(json.loads(path.read_text())["workspace"]["name"], "special:new")

    def test_shared_session_readiness_dismissal_and_restoration(self):
        process = self.start()
        self.ready()
        self.assertEqual(len(list(self.root.glob("child-*"))), 2)
        self.assertEqual(
            json.loads((self.root / "state/aranea/screensaver-last.json").read_text())[
                "lastId"
            ],
            "silk-journey",
        )
        self.event("dismiss")
        self.assert_closed(process)
        calls = [
            json.loads(line)
            for line in (self.root / "dispatches").read_text().splitlines()
        ]
        self.assertIn(
            [
                "movetoworkspacesilent",
                "special:scratch,address:"
                + json.loads((self.root / "child-DP-1").read_text())["address"],
            ],
            calls,
        )
        self.assertEqual(calls[-1], ["focuswindow", "address:0xface"])
        self.assertTrue((self.root / "event-closed").exists())

    def test_browser_tab_crash_reloads_once_and_retains_code(self):
        process = self.start()
        self.ready()
        original = json.loads((self.root / "child-DP-1").read_text())
        self.write("crash-DP-1", {"status": "killed", "errorCode": 9})
        wait_for(lambda: (self.root / "reloads-DP-1").exists(), timeout=2)
        self.ready()
        current = json.loads((self.root / "child-DP-1").read_text())
        self.assertEqual(current["pid"], original["pid"])
        self.assertFalse((self.root / "reloads-HDMI-A-1").exists())
        crash = self.api.session_status()["lastCrash"]
        self.assertEqual((crash["status"], crash["errorCode"], crash["screenId"], crash["recovery"]), ("killed", 9, "DP-1", "reload"))
        self.assertEqual((self.root / "run/aranea-screensaver/last-crash.json").stat().st_mode & 0o777, 0o600)
        self.write("crash-DP-1", {"status": "crashed", "errorCode": 11})
        self.assert_closed(process)
        self.assertEqual((self.root / "reloads-DP-1").read_text().splitlines(), ["reload"])
        stopped = self.api.session_status()
        self.assertIn("crash", stopped["error"].lower())
        self.assertEqual((stopped["lastCrash"]["errorCode"], stopped["lastCrash"]["recovery"]), (11, "stopped"))

    def test_overlapping_recovery_does_not_extend_first_monitors_deadline(self):
        self.write("behavior", "reload-no-ready")
        process = self.start(timeout=2)
        self.ready()
        self.write("crash-DP-1", {"status": "killed", "errorCode": 9})
        wait_for(lambda: (self.root / "reloads-DP-1").exists(), timeout=2)
        time.sleep(1.5)
        self.write("crash-HDMI-A-1", {"status": "killed", "errorCode": 9})
        wait_for(lambda: (self.root / "reloads-HDMI-A-1").exists(), timeout=1)
        process.join(1.1)
        self.assertFalse(process.is_alive(), "Second monitor extended the first monitor's ready deadline")
        self.assertIn("ready deadline", self.api.session_status()["error"])

    def test_recovered_browser_crash_survives_later_successful_session(self):
        first = self.start(preview=True)
        self.ready()
        self.write("crash-DP-1", {"status": "oom", "errorCode": -1})
        wait_for(lambda: (self.root / "reloads-DP-1").exists(), timeout=2)
        self.ready()
        self.event("dismiss")
        self.assert_closed(first)
        second = self.start(preview=True)
        self.ready()
        retained = self.api.session_status()["lastCrash"]
        self.assertEqual((retained["status"], retained["errorCode"]), ("oom", -1))
        self.event("dismiss")
        self.assert_closed(second)
        self.assertFalse((self.root / "config").exists())
        self.assertFalse((self.root / "state").exists())

    def test_browser_recovery_requires_fresh_scene_ready(self):
        self.write("behavior", "reload-no-ready")
        process = self.start(timeout=.7)
        self.ready()
        self.write("crash-DP-1", {"status": "crashed", "errorCode": 11})
        wait_for(lambda: (self.root / "reloads-DP-1").exists(), timeout=2)
        self.assertFalse(self.api.session_status()["ready"])
        self.assert_closed(process)
        self.assertIn("ready deadline", self.api.session_status()["error"])
        self.assertEqual(self.api.session_status()["lastCrash"]["errorCode"], 11)

    def test_browser_ready_requires_private_control_discovery(self):
        self.write("behavior", "no-control")
        process = self.start(timeout=.7)
        wait_for(lambda: len(list(self.root.glob("child-*"))) == 2)
        self.assertFalse(self.api.session_status()["ready"])
        self.assert_closed(process)
        self.assertIn("ready deadline", self.api.session_status()["error"])

    def test_retained_crash_metadata_rejects_untrusted_files_and_fields(self):
        path = self.root / "last-crash.json"
        valid = {"schema": 1, "sceneId": "silk-journey", "screenId": "DP-1", "status": "killed", "errorCode": 9, "recovery": "reload", "timestamp": 100}
        path.write_text(json.dumps(valid)); path.chmod(0o600)
        self.assertEqual(self.api.read_last_crash(self.root), valid)
        for changes in ({"schema": True}, {"timestamp": 2**80}, {"errorCode": True}, {"status": "bad\nstatus"}, {"recovery": "shell command"}):
            path.write_text(json.dumps({**valid, **changes}))
            self.assertIsNone(self.api.read_last_crash(self.root), changes)
        path.write_text(json.dumps(valid)); path.chmod(0o644)
        self.assertIsNone(self.api.read_last_crash(self.root))
        path.chmod(0o600); path.write_text(json.dumps(valid) + " " * 5000)
        self.assertIsNone(self.api.read_last_crash(self.root))
        target = self.root / "private-crash-target"
        target.write_text(json.dumps(valid)); target.chmod(0o600)
        path.unlink(); path.symlink_to(target)
        self.assertIsNone(self.api.read_last_crash(self.root))

    def test_explicit_dismissal_wins_over_queued_browser_crash(self):
        from types import SimpleNamespace
        owner = object.__new__(self.api.Supervisor)
        owner.stop = threading.Event()
        owner.expected = {"DP-1": None}
        owner.server = SimpleNamespace(drain_events=lambda: [{"kind": "dismiss", "screenId": "DP-1"}])
        # Accessing children would fail; dismissal must return before any reload/poll.
        self.assertFalse(owner.renderer_events())

    def test_ipc_stop_wins_before_browser_crash_polling(self):
        owner = object.__new__(self.api.Supervisor)
        owner.stop = threading.Event(); owner.stop.set()
        # A stop must return without touching browser controls or HTTP state.
        self.assertFalse(owner.renderer_events())

    def test_preview_never_writes_preferences_or_history(self):
        process = self.start(preview=True)
        self.ready()
        self.api.stop_session()
        self.assert_closed(process)
        self.assertFalse((self.root / "config").exists())
        self.assertFalse((self.root / "state").exists())

    def test_duplicate_start_refused_without_replacing_owner(self):
        first = self.start()
        self.ready()
        second = self.start()
        second.join(3)
        self.assertFalse(second.is_alive())
        self.assertIn("busy", (self.root / "error").read_text().lower())
        self.assertTrue(first.is_alive())
        self.assertEqual(len(list(self.root.glob("child-*"))), 2)

    def test_locked_or_unknown_state_refuses_even_for_preview(self):
        for value in (True, None):
            self.write("locked", value)
            process = self.start(preview=True)
            process.join(3)
            self.assertFalse(process.is_alive())
            self.assertFalse(list(self.root.glob("child-*")))
            self.assertIn("lock", (self.root / "error").read_text().lower())

    def test_lock_or_unknown_during_run_ends_all_children(self):
        for value in (True, None):
            self.write("locked", False)
            process = self.start()
            self.ready()
            self.write("locked", value)
            self.assert_closed(process)
            for file in self.root.glob("child-*"):
                file.unlink()

    def test_monitor_removed_preserves_remaining_surface(self):
        process = self.start()
        self.ready()
        self.write("monitors", [Compositor(self.root).monitors()[0]])
        pid = json.loads((self.root / "child-HDMI-A-1").read_text())["pid"]

        def gone():
            try:
                os.kill(pid, 0)
                return False
            except ProcessLookupError:
                return True

        wait_for(gone)
        self.assertTrue(process.is_alive())
        self.assertTrue(self.api.session_status()["ready"])
        self.event("dismiss")
        self.assert_closed(process)

    def test_removed_stubborn_renderer_does_not_delay_lock_observation(self):
        self.write("behavior", "stubborn-removed")
        process = self.start()
        self.ready()
        survivor = json.loads((self.root / "child-DP-1").read_text())["pid"]
        removed = json.loads((self.root / "child-HDMI-A-1").read_text())["pid"]
        self.write("monitors", [Compositor(self.root).monitors()[0]])
        wait_for(lambda: (self.root / "removed-term").exists())
        # The removed real child received TERM but ignores it. A surviving
        # surface is still running when the lock changes during its grace.
        os.kill(removed, 0)
        os.kill(survivor, 0)
        changed = time.monotonic()
        self.write("locked", True)
        wait_for(lambda: (self.root / "lock-observed").exists(), timeout=2)
        observed = float((self.root / "lock-observed").read_text())
        self.assertLess(observed - changed, 0.9)
        self.assert_closed(process)
        self.assertIn("locked", (self.root / "error").read_text().lower())

    def test_failure_exit_and_sigterm_cleanup(self):
        for action in ("failed", "exit", "signal"):
            process = self.start()
            self.ready()
            if action == "failed":
                self.event("failed")
            elif action == "exit":
                os.kill(
                    json.loads((self.root / "child-DP-1").read_text())["pid"],
                    signal.SIGTERM,
                )
            else:
                process.terminate()
            self.assert_closed(process)
            for file in self.root.glob("child-*"):
                file.unlink()

    def test_owned_close_event_ends_session_even_with_browser_alive(self):
        process = self.start()
        self.ready()
        address = json.loads((self.root / "child-DP-1").read_text())["address"]
        self.write("events", ["closewindow>>" + address.removeprefix("0x")])
        self.assert_closed(process)

    def test_orphan_descendant_is_terminated(self):
        self.write("behavior", "orphan")
        process = self.start()
        wait_for(lambda: (self.root / "descendant").exists())
        pid = int((self.root / "descendant").read_text())
        self.assert_closed(process)
        # The descendant may be reaped between opening and reading its stat file.
        try:
            exited = Path(f"/proc/{pid}/stat").read_text().split()[2] == "Z"
        except (FileNotFoundError, ProcessLookupError):
            exited = True
        self.assertTrue(exited)

    def session_cli_fixture(self):
        """Run the shipped entry points from a catalog that cannot be loaded."""
        fixture = self.root / "renderer-fixture"
        package = fixture / "tools/screensaver"
        shutil.copytree(REPO / "tools/screensaver", package, ignore=shutil.ignore_patterns("__pycache__"))
        launcher = fixture / "scripts/aranea-screensaver"
        launcher.parent.mkdir()
        shutil.copy2(REPO / "scripts/aranea-screensaver", launcher)
        (fixture / "branding/screensavers/catalog.json").write_text("invalid catalog")
        config = self.root / "config/aranea/screensaver.json"
        config.parent.mkdir(parents=True, exist_ok=True)
        config.write_text('{"version":1,"selectedId":"removed-scene","mode":"single"}')
        return package / "cli.py", launcher

    def test_session_cli_reads_live_preview_without_catalog_or_preferences(self):
        process = self.start(preview=True)
        self.ready()
        expected = self.api.session_status()
        cli, launcher = self.session_cli_fixture()
        watched = [self.root / "config", self.root / "run"]
        def contents():
            return {str(path): path.read_bytes() for root in watched for path in root.rglob("*") if path.is_file()}
        before = contents()
        for command in ([sys.executable, str(cli)], ["bash", str(launcher)]):
            with self.subTest(command=command):
                result = subprocess.run(command + ["session", "--json"], capture_output=True, text=True, timeout=5, check=False)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(json.loads(result.stdout), {"session": expected})
                self.assertEqual(result.stderr, "")
                self.assertEqual(contents(), before)
        self.api.stop_session()
        self.assert_closed(process)

    def test_session_cli_without_runtime_returns_empty_without_creating_paths(self):
        cli, launcher = self.session_cli_fixture()
        runtime = self.root / "absent-runtime"
        for command in ([sys.executable, str(cli)], ["bash", str(launcher)]):
            with self.subTest(command=command), patch.dict(os.environ, {"XDG_RUNTIME_DIR": str(runtime)}):
                result = subprocess.run(command + ["session", "--json"], capture_output=True, text=True, timeout=5, check=False)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(json.loads(result.stdout), {"session": {"running": False, "ready": False, "sceneId": None, "preview": False}})
                self.assertEqual(result.stderr, "")
                self.assertFalse(runtime.exists())

    def test_owner_cli_routes_and_invalid_preview(self):
        self.native_boundary()
        result = subprocess.run(
            [
                sys.executable,
                str(REPO / "tools/screensaver/cli.py"),
                "preview-scene",
                "unknown",
                "--json",
            ],
            capture_output=True,
            text=True,
            check=False,
            timeout=5,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Unknown", json.loads(result.stdout)["error"])
        result = subprocess.run(
            [sys.executable, str(REPO / "tools/screensaver/cli.py"), "stop", "--json"],
            capture_output=True,
            text=True,
            check=False,
            timeout=5,
        )
        self.assertEqual(result.returncode, 0, result.stderr)

    def native_boundary(self):
        (self.root / "dispatch.lua").write_text(LUA_DISPATCH)
        (self.root / "cursor.lua").write_text(LUA_CURSOR)
        command = (
            "#!/usr/bin/env python3\n"
            + "import importlib.util, json, os, pathlib, sys\n"
            + f"spec=importlib.util.spec_from_file_location('fixture', {str(Path(__file__).resolve())!r})\n"
            + "module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)\nroot=pathlib.Path(os.environ['FIXTURE_ROOT']);compositor=module.Compositor(root)\n"
            + "name=pathlib.Path(sys.argv[0]).name\nif name == 'omarchy-shell':\n print(json.dumps(compositor.read('locked')))\nelif sys.argv[1] == 'monitors': print(json.dumps(compositor.monitors()))\nelif sys.argv[1] == 'clients': print(json.dumps(compositor.clients()))\nelif sys.argv[1] == 'layers':\n nested = {}\n for item in compositor.layers():\n  m = item['monitor']; lvl = str(item.get('level', '3'))\n  nested.setdefault(m, {'levels': {'0': [], '1': [], '2': [], '3': []}})['levels'].setdefault(lvl, []).append({k: v for k, v in item.items() if k not in ('monitor', 'level')})\n print(json.dumps(nested))\nelif sys.argv[1] == 'activewindow': print(json.dumps(compositor.active_window()))\nelif sys.argv[1:4] == ['getoption', 'cursor:invisible', '-j']: print(json.dumps({'option': 'cursor:invisible', 'bool': compositor.cursor_invisible(), 'set': False}))\nelif sys.argv[1] == 'dispatch': module.native_dispatch(compositor, sys.argv)\nelif sys.argv[1] == 'eval': module.native_eval(compositor, sys.argv)\nelse: sys.exit(19)\n"
        )
        for name in ("hyprctl", "omarchy-shell"):
            path = self.root / "bin" / name
            path.write_text(command)
            path.chmod(0o755)
        os.environ["HYPRLAND_INSTANCE_SIGNATURE"] = "fixture"
        self.addCleanup(os.environ.pop, "HYPRLAND_INSTANCE_SIGNATURE", None)
        path = self.root / "run/hypr/fixture/.socket2.sock"
        path.parent.mkdir(parents=True)
        server = socket.socket(socket.AF_UNIX)
        server.bind(str(path))
        server.listen()
        server.settimeout(0.1)
        stop = threading.Event()

        def serve():
            while not stop.is_set():
                try:
                    client, _ = server.accept()
                except TimeoutError:
                    continue
                with client:
                    (self.root / "subscribed").touch()
                    stop.wait(10)

        thread = threading.Thread(target=serve, daemon=True)
        thread.start()

        def close():
            stop.set()
            thread.join(2)
            server.close()

        self.addCleanup(close)

    def test_native_lua_dispatch_templates(self):
        from tools.screensaver.hyprland import Hyprland

        self.native_boundary()
        adapter = Hyprland()
        cases = [
            (
                "fullscreen",
                "address:0xbeef",
                'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = "address:0xbeef" })',
            ),
            ("focusmonitor", "eDP-1", 'hl.dsp.focus({ monitor = "eDP-1" })'),
            (
                "focuswindow",
                "address:0xface",
                'hl.dsp.focus({ window = "address:0xface" })',
            ),
            (
                "movetoworkspacesilent",
                "special:work notes,address:0xbeef",
                'hl.dsp.window.move({ workspace = "special:work notes", follow = false, window = "address:0xbeef" })',
            ),
            (
                "togglespecialworkspace",
                "work notes",
                'hl.dsp.workspace.toggle_special("work notes")',
            ),
        ]
        for operation, value, _ in cases:
            adapter.dispatch(operation, value)
        calls = [
            json.loads(line)
            for line in (self.root / "dispatch-argv").read_text().splitlines()
        ]
        self.assertEqual(
            calls, [["dispatch", expression] for _, _, expression in cases]
        )
        actual = [
            json.loads(line)
            for line in (self.root / "dispatches").read_text().splitlines()
        ]
        self.assertEqual(actual, [[operation, value] for operation, value, _ in cases])

    def test_native_lua_string_data_cannot_become_dispatch_code(self):
        from tools.screensaver.hyprland import Hyprland

        self.native_boundary()
        adapter = Hyprland()
        values = [
            'quote " and backslash \\',
            "東京 🕷",
            "line\nreturn\rtab\t",
            "\x0099\x0199\x7f",
            '"); hl.dispatch(hl.dsp.workspace.toggle_special("INJECTED")); --',
        ]
        expected = []
        for value in values:
            for operation in (
                "focusmonitor",
                "togglespecialworkspace",
                "movetoworkspacesilent",
            ):
                argument = (
                    "special:" + value + ",address:0xbeef"
                    if operation == "movetoworkspacesilent"
                    else value
                )
                adapter.dispatch(operation, argument)
                expected.append([operation, argument])
        actual = [
            json.loads(line)
            for line in (self.root / "dispatches").read_text().splitlines()
        ]
        self.assertEqual(actual, expected)
        for operation, value in [
            ("exec", "anything"),
            ("fullscreen", 'address:0x1"});evil()'),
            ("fullscreen", "activewindow"),
            ("focuswindow", 'address:0x1"});evil()'),
            ("movetoworkspacesilent", "special:x"),
            ("focusmonitor", None),
        ]:
            with self.assertRaises((ValueError, TypeError)):
                adapter.dispatch(operation, value)
        self.assertEqual(
            len((self.root / "dispatch-argv").read_text().splitlines()), len(expected)
        )

    def test_cursor_hidden_once_on_placement_and_restored_on_dismiss(self):
        self.write("behavior", "no-ready")
        history = self.root / "state/aranea/screensaver-last.json"
        history.parent.mkdir(parents=True)
        previous = {"version": 1, "lastId": "silk-chamber"}
        history.write_text(json.dumps(previous))
        process = self.start()
        wait_for(lambda: len(list(self.root.glob("child-*"))) == 2)
        updates = lambda: [
            json.loads(line)
            for line in (self.root / "cursor-updates").read_text().splitlines()
        ]
        wait_for(
            lambda: (self.root / "cursor-updates").exists() and len(updates()) == 1
        )
        self.assertEqual(updates()[0]["invisible"], True)
        self.assertEqual(updates()[0]["history"], previous)
        self.event("ready", "DP-1")
        time.sleep(0.1)
        self.assertFalse(self.api.session_status()["ready"])
        self.assertEqual(len(updates()), 1)
        self.event("ready", "HDMI-A-1")
        self.ready()
        self.assertEqual(len(updates()), 1)
        self.event("dismiss")
        self.assert_closed(process)
        self.assertEqual([item["invisible"] for item in updates()], [True, False])

    def test_preexisting_invisible_cursor_is_preserved_on_exit(self):
        self.write("cursor-invisible", True)
        process = self.start()
        self.ready()
        self.assertFalse((self.root / "cursor-updates").exists())
        self.event("dismiss")
        self.assert_closed(process)
        self.assertFalse((self.root / "cursor-updates").exists())
        self.assertTrue(json.loads((self.root / "cursor-invisible").read_text()))

    def test_cursor_hide_failure_cleans_up_before_ready_or_history(self):
        (self.root / "cursor-failure").touch()
        process = self.start()
        wait_for(
            lambda: (
                self.api.session_status().get("ready") or (self.root / "error").exists()
            )
        )
        self.assertFalse(self.api.session_status()["ready"])
        self.assert_closed(process)
        self.assertIn(
            "Cursor visibility update unavailable", (self.root / "error").read_text()
        )
        self.assertFalse((self.root / "state/aranea/screensaver-last.json").exists())
        self.assertEqual(
            [
                json.loads(line)["invisible"]
                for line in (self.root / "cursor-updates").read_text().splitlines()
            ],
            [True],
        )
        self.assertTrue((self.root / "event-closed").exists())

    def test_cursor_restored_when_readiness_times_out(self):
        self.write("behavior", "no-ready")
        # Only the readiness limit is under test: windows may map slowly, and
        # the second one maps within the readiness limit.
        process = self.start(timeout=4, map_timeout=15)
        process.join(25)
        self.assertFalse(process.is_alive())
        self.assertIn("ready", (self.root / "error").read_text().lower())
        updates = [
            json.loads(line)["invisible"]
            for line in (self.root / "cursor-updates").read_text().splitlines()
        ]
        self.assertEqual(updates, [True, False])

    def test_native_cursor_visibility_uses_typed_lua_config_without_pointer_motion(self):
        from tools.screensaver.hyprland import Hyprland

        self.native_boundary()
        adapter = Hyprland()
        self.assertFalse(adapter.cursor_invisible())
        adapter.set_cursor_invisible(True)
        self.assertTrue(adapter.cursor_invisible())
        adapter.set_cursor_invisible(False)
        self.assertFalse(adapter.cursor_invisible())
        evals = [
            json.loads(line)
            for line in (self.root / "cursor-evals").read_text().splitlines()
        ]
        self.assertEqual(evals, [True, False])
        calls = [
            json.loads(line)
            for line in (self.root / "eval-argv").read_text().splitlines()
        ]
        self.assertEqual(len(calls), 2)
        self.assertTrue(all(call[0] == "eval" and len(call) == 2 for call in calls))
        self.assertFalse((self.root / "dispatch-argv").exists())

    def test_native_cursor_visibility_rejects_non_boolean_before_ipc(self):
        from tools.screensaver.hyprland import Hyprland

        self.native_boundary()
        adapter = Hyprland()
        for invalid in (1, 0, "true", "false", None, []):
            with self.subTest(invalid=invalid), self.assertRaises(TypeError):
                adapter.set_cursor_invisible(invalid)
        self.assertFalse((self.root / "eval-argv").exists())

    def test_native_layers_observation_flattens_monitors_and_levels(self):
        from tools.screensaver.hyprland import Hyprland

        self.native_boundary()
        self.write(
            "extra-layers",
            [
                {
                    "monitor": "DP-1",
                    "level": "3",
                    "address": "0xaa11",
                    "namespace": "org.omarchy.screensaver",
                    "pid": 4242,
                },
                {
                    "monitor": "HDMI-A-1",
                    "level": "2",
                    "address": "0xbb22",
                    "namespace": "omarchy-bar",
                    "pid": 1001,
                },
            ],
        )
        layers = Hyprland().layers()
        self.assertEqual(len(layers), 2)
        self.assertEqual(layers[0]["monitor"], "DP-1")
        self.assertEqual(layers[0]["level"], "3")
        self.assertEqual(layers[0]["namespace"], "org.omarchy.screensaver")
        self.assertEqual(layers[1]["monitor"], "HDMI-A-1")
        self.assertEqual(layers[1]["level"], "2")

    def test_busy_refuses_existing_unowned_screensaver_layer_surface(self):
        self.write(
            "extra-layers",
            [
                {
                    "monitor": "DP-1",
                    "level": "3",
                    "address": "0xdead",
                    "namespace": "org.omarchy.screensaver",
                    "pid": 999999,
                }
            ],
        )
        process = self.start()
        process.join(3)
        self.assertFalse(process.is_alive())
        self.assertIn("busy", (self.root / "error").read_text().lower())

    def test_layer_web_maps_overlay_without_workspace_or_focus_dispatches(self):
        layer_script = self.root / "fake-layer-web.py"
        layer_script.write_text(
            "import json, os, pathlib, sys, time, urllib.parse, urllib.request\n"
            "root = pathlib.Path(os.environ['FIXTURE_ROOT'])\n"
            "screen = sys.argv[sys.argv.index('--screen') + 1]\n"
            "ns = sys.argv[sys.argv.index('--namespace') + 1]\n"
            "url = sys.argv[sys.argv.index('--url') + 1]\n"
            "query = urllib.parse.parse_qs(urllib.parse.urlsplit(url).query)\n"
            "record = {'pid': os.getpid(), 'address': hex(os.getpid()), 'namespace': ns, 'monitor': screen, 'level': '3', 'url': url}\n"
            "tmp = root / ('.layer-' + screen + '.tmp')\n"
            "tmp.write_text(json.dumps(record))\n"
            "tmp.replace(root / ('layer-' + screen))\n"
            "req = urllib.request.Request(url.split('/live/')[0] + '/__ready', data=json.dumps({'screenId': screen}).encode(), headers={'X-Aranea-Session': query['session'][0]})\n"
            "urllib.request.urlopen(req, timeout=2).close()\n"
            "while True: time.sleep(0.05)\n"
        )

        from tools.screensaver.renderers import OwnedProcess

        def fake_launch_layer(url, screen_name, app_id, *, popen=subprocess.Popen):
            proc = popen(
                [
                    sys.executable,
                    str(layer_script),
                    "--screen",
                    screen_name,
                    "--namespace",
                    app_id,
                    "--url",
                    url,
                ],
                start_new_session=True,
            )
            return OwnedProcess(proc, proc.pid)

        with (
            patch.dict(os.environ, ARANEA_SCREENSAVER_WEB_BACKEND="layer"),
            patch.object(self.api, "launch_layer_web", fake_launch_layer),
        ):
            process = self.start()
            self.ready()
            self.assertFalse((self.root / "dispatches").exists())
            self.assertEqual(len(list(self.root.glob("layer-*"))), 2)
            self.assertEqual(
                [
                    json.loads(line)["invisible"]
                    for line in (self.root / "cursor-updates").read_text().splitlines()
                ],
                [True],
            )
            self.api.stop_session()
            self.assert_closed(process)
            self.assertEqual(
                [
                    json.loads(line)["invisible"]
                    for line in (self.root / "cursor-updates").read_text().splitlines()
                ],
                [True, False],
            )

    def test_layer_web_cli_argument_validation(self):
        from tools.screensaver.layer_web import parse_args

        parsed = parse_args(
            [
                "--screen",
                "eDP-1",
                "--namespace",
                "org.omarchy.screensaver",
                "--url",
                "http://127.0.0.1:41234/live/?session=abc&screen=eDP-1",
            ]
        )
        self.assertEqual(parsed.screen, "eDP-1")
        for bad_args in (
            ["--screen", "bad screen", "--namespace", "org.omarchy.screensaver", "--url", "http://127.0.0.1:1/"],
            ["--screen", "eDP-1", "--namespace", "bad/ns", "--url", "http://127.0.0.1:1/"],
            ["--screen", "eDP-1", "--namespace", "org.omarchy.screensaver", "--url", "https://example.com/"],
            ["--screen", "eDP-1", "--namespace", "org.omarchy.screensaver", "--url", "file:///etc/passwd"],
        ):
            with self.subTest(bad_args=bad_args), self.assertRaises(ValueError):
                parse_args(bad_args)

    def test_detached_preview_accepts_before_ready_and_reports_live_state(self):
        self.native_boundary()
        self.write("behavior", "no-ready")
        # Every fake compositor call starts Python, which on a busy machine
        # uses up the real limits per call, for mapping a window and for
        # accepting the preview. None of them is under test here.
        hooks = self.root / "hooks"
        hooks.mkdir()
        (hooks / "sitecustomize.py").write_text(
            "import sys\n"
            "if any(arg.endswith('screensaver/cli.py') for arg in sys.orig_argv):\n"
            f"    sys.path.insert(0, {str(REPO)!r})\n"
            "    import select, subprocess, types\n"
            "    from tools.screensaver import hyprland, session\n"
            "    session.FIRST_MAP_TIMEOUT = 15\n"
            "    def patient(*args, timeout, **options):\n"
            "        return subprocess.run(*args, timeout=10, **options)\n"
            "    hyprland.subprocess = types.SimpleNamespace(\n"
            "        run=patient, TimeoutExpired=subprocess.TimeoutExpired)\n"
            "    session.select = types.SimpleNamespace(select=lambda r, w, x, t:\n"
            "        select.select(r, w, x, 12 if t == 4 else t))\n"
        )
        os.environ["PYTHONPATH"] = str(hooks)
        self.addCleanup(os.environ.pop, "PYTHONPATH", None)
        before = time.monotonic()
        result = subprocess.run(
            [
                sys.executable,
                str(REPO / "tools/screensaver/cli.py"),
                "preview-scene",
                "silk-journey",
                "--json",
            ],
            capture_output=True,
            text=True,
            check=False,
            timeout=20,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        # Accepted without waiting for readiness, which never comes (20 s).
        self.assertLess(time.monotonic() - before, 15)
        acknowledgement = json.loads(result.stdout)
        self.assertTrue(acknowledgement["accepted"])
        self.assertIsInstance(acknowledgement["sessionId"], str)
        status = self.api.session_status()
        self.assertTrue(status["running"])
        self.assertFalse(status["ready"])
        self.assertEqual(status["sessionId"], acknowledgement["sessionId"])
        wait_for(lambda: len(list(self.root.glob("child-*"))) == 2, 15)
        self.api.stop_session()
        wait_for(lambda: not self.api.session_status()["running"])
        self.assertFalse((self.root / "state").exists())
        # The detached owner reports stopped before it removes its socket, and
        # there is no process handle here to join first.
        control = self.root / "run/aranea-screensaver/control.sock"
        wait_for(lambda: not control.exists())

    def test_stock_window_blocks_custom_ownership(self):
        with patch.object(
            Compositor,
            "clients",
            return_value=[
                {"class": "org.omarchy.screensaver", "mapped": True, "pid": os.getpid()}
            ],
        ):
            process = self.start()
            process.join(3)
            self.assertFalse(process.is_alive())
            self.assertIn("busy", (self.root / "error").read_text().lower())
            self.assertFalse(list(self.root.glob("child-*")))

    def test_shuffle_chooses_once_and_persists_only_after_readiness(self):
        config = self.root / "config/aranea/screensaver.json"
        config.parent.mkdir(parents=True)
        config.write_text('{"version":1,"selectedId":"silk-chamber","mode":"shuffle"}')
        history = self.root / "state/aranea/screensaver-last.json"
        history.parent.mkdir(parents=True)
        history.write_text('{"version":1,"lastId":"silk-chamber"}')
        self.write("behavior", "no-ready")
        process = self.start()
        wait_for(lambda: len(list(self.root.glob("child-*"))) == 2)
        self.assertEqual(json.loads(history.read_text())["lastId"], "silk-chamber")
        self.event("ready", "DP-1")
        time.sleep(0.1)
        self.assertFalse(self.api.session_status()["ready"])
        self.assertEqual(json.loads(history.read_text())["lastId"], "silk-chamber")
        self.event("ready", "HDMI-A-1")
        self.ready()
        self.assertEqual(json.loads(history.read_text())["lastId"], "silk-journey")
        self.assertEqual(json.loads(config.read_text())["selectedId"], "silk-chamber")
        self.event("dismiss")
        self.assert_closed(process)

    def test_unavailable_collection_delegates_without_stock_picker_entry(self):
        scenes = [scene for scene in self.api.load_catalog(REPO) if scene.renderer == "web"]
        from dataclasses import replace

        scenes = [replace(scene, available=False, reason="Chromium missing") for scene in scenes]
        stock = self.root / "stock"
        stock.write_text('#!/bin/sh\ntouch "$FIXTURE_ROOT/stock-called"\n')
        stock.chmod(0o755)
        with (
            patch.object(self.api, "STOCK_LAUNCHER", str(stock)),
            patch.object(self.api, "load_catalog", return_value=scenes),
        ):
            process = self.start()
            process.join(3)
            self.assertFalse(process.is_alive())
            self.assertTrue((self.root / "stock-called").exists())

    def test_preflight_availability_only_delegates_to_fixed_stock_launcher(self):
        stock = self.root / "stock"
        stock.write_text('#!/bin/sh\ntouch "$FIXTURE_ROOT/stock-called"\n')
        stock.chmod(0o755)
        with patch.object(self.api, "STOCK_LAUNCHER", str(stock)):
            # Remove the catalog's supported binary without exposing the real one.
            with patch("tools.screensaver.catalog.shutil.which", return_value=None):
                process = self.start()
                process.join(3)
                self.assertFalse(process.is_alive())
                self.assertTrue((self.root / "stock-called").exists())
                (self.root / "stock-called").unlink()
            self.write("locked", None)
            process = self.start()
            process.join(3)
            self.assertFalse((self.root / "stock-called").exists())
            self.write("locked", False)
            self.write("behavior", "no-ready")
            process = self.start(timeout=0.5)
            self.assert_closed(process)
            self.assertFalse((self.root / "stock-called").exists())

    def test_screensaver_off_refuses_automatic_but_allows_preview(self):
        toggle = self.root / "home/.local/state/omarchy/toggles/screensaver-off"
        toggle.parent.mkdir(parents=True)
        toggle.touch()
        process = self.start()
        process.join(3)
        self.assertIn("disabled", (self.root / "error").read_text().lower())
        self.assertFalse(list(self.root.glob("child-*")))
        process = self.start(preview=True)
        self.ready()
        self.api.stop_session()
        self.assert_closed(process)

    def test_adapter_bounds_unresponsive_lock_command(self):
        from tools.screensaver.hyprland import Hyprland

        executable = self.root / "bin/omarchy-shell"
        executable.write_text("#!/usr/bin/env python3\nimport time\ntime.sleep(4)\n")
        executable.chmod(0o755)
        before = time.monotonic()
        with self.assertRaisesRegex(ValueError, "timed out"):
            Hyprland().locked()
        self.assertLess(time.monotonic() - before, 0.7)

    def test_first_surface_input_during_later_mapping_dismisses_promptly(self):
        self.write("behavior", "second-slow")
        process = self.start()
        wait_for(lambda: (self.root / "child-DP-1").exists())
        before = time.monotonic()
        self.event("dismiss")
        self.assert_closed(process)
        self.assertLess(time.monotonic() - before, 1.5)
        self.assertFalse((self.root / "state").exists())

    def test_windowed_preview_is_fullscreen_before_ready(self):
        process = self.start(preview=True)
        self.ready()
        clients = [json.loads(path.read_text()) for path in self.root.glob("child-*")]
        self.assertEqual(len(clients), 2)
        self.assertEqual([client["fullscreen"] for client in clients], [2, 2])
        # The terminal and any other foreign surface must never be a target.
        calls = [json.loads(line) for line in (self.root / "dispatches").read_text().splitlines()]
        fullscreen = [value for name, value in calls if name == "fullscreen"]
        self.assertCountEqual(fullscreen, ["address:" + client["address"] for client in clients])
        self.api.stop_session()
        self.assert_closed(process)

    def test_fullscreen_settlement_waits_before_preview_readiness(self):
        self.write("fullscreen-behavior", "delay")
        process = self.start(preview=True)
        wait_for(lambda: list(self.root.glob("fullscreen-pending-*")) or self.api.session_status().get("ready"))
        self.assertFalse(self.api.session_status()["ready"])
        self.ready()
        self.assertFalse(list(self.root.glob("fullscreen-pending-*")))
        self.assertTrue(all(json.loads(path.read_text())["fullscreen"] == 2 for path in self.root.glob("child-*")))
        self.api.stop_session()
        self.assert_closed(process)

    def test_rejected_fullscreen_never_reports_preview_ready(self):
        self.write("fullscreen-behavior", "reject")
        process = self.start(preview=True, timeout=0.8)
        wait_for(lambda: (self.root / "error").exists() or self.api.session_status().get("ready"))
        self.assertFalse(self.api.session_status()["ready"])
        self.assert_closed(process)
        self.assertIn("fullscreen", (self.root / "error").read_text().lower())
        self.assertFalse((self.root / "state").exists())

    def test_placement_readback_must_match_saved_special_workspace(self):
        original = Compositor.dispatch

        def ignore_move(compositor, name, value):
            if name != "movetoworkspacesilent":
                original(compositor, name, value)

        with patch.object(Compositor, "dispatch", ignore_move):
            process = self.start(timeout=0.8)
            process.join(3)
            self.assertFalse(process.is_alive())
            self.assertIn("workspace", (self.root / "error").read_text().lower())

    def test_video_first_frame_readiness_and_input_close_share_lifecycle(self):
        mpv = self.root / "bin/mpv"
        mpv.write_text(VIDEO_RENDERER)
        mpv.chmod(0o755)
        config = self.root / "config/aranea/screensaver.json"
        config.parent.mkdir(parents=True)
        config.write_text('{"version":1,"selectedId":"silk-chamber","mode":"single"}')
        process = self.start()
        self.ready()
        self.assertEqual(
            [
                json.loads(line)["invisible"]
                for line in (self.root / "cursor-updates").read_text().splitlines()
            ],
            [True],
        )
        self.assertEqual(self.api.session_status()["sceneId"], "silk-chamber")
        self.assertEqual(len(list(self.root.glob("child-*"))), 2)
        os.kill(
            json.loads((self.root / "child-DP-1").read_text())["pid"], signal.SIGUSR1
        )
        self.assert_closed(process)
        self.assertEqual(
            [
                json.loads(line)["invisible"]
                for line in (self.root / "cursor-updates").read_text().splitlines()
            ],
            [True, False],
        )

    def test_stock_rechecks_lock_after_availability_preflight(self):
        stock = self.root / "stock"
        stock.write_text('#!/bin/sh\ntouch "$FIXTURE_ROOT/stock-called"\n')
        stock.chmod(0o755)
        with (
            patch.object(self.api, "STOCK_LAUNCHER", str(stock)),
            patch("tools.screensaver.catalog.shutil.which", return_value=None),
            patch.object(Compositor, "locked", side_effect=[False, True]),
        ):
            process = self.start()
            process.join(3)
            self.assertFalse((self.root / "stock-called").exists())
            self.assertIn("locked", (self.root / "error").read_text().lower())

    def test_existing_special_workspace_with_spaces_is_preserved(self):
        monitors = Compositor(self.root).monitors()
        monitors[0]["specialWorkspace"]["name"] = "special:work notes"
        self.write("monitors", monitors)
        process = self.start()
        self.ready()
        self.event("dismiss")
        self.assert_closed(process)
        calls = [
            json.loads(line)
            for line in (self.root / "dispatches").read_text().splitlines()
        ]
        self.assertNotIn(["togglespecialworkspace", "work notes"], calls)
        self.assertEqual(
            json.loads((self.root / "child-DP-1").read_text())["workspace"]["name"],
            "special:work notes",
        )

    def test_first_map_deadline_is_inside_upstream_grace(self):
        self.write("behavior", "slow-map")
        before = time.monotonic()
        process = self.start()
        self.assert_closed(process)
        self.assertLess(time.monotonic() - before, 3.0)
        self.assertIn("mapping", (self.root / "error").read_text())
        self.assertFalse((self.root / "state").exists())

    def test_first_map_budget_includes_preflight_observation(self):
        (self.root / "lock-delay").write_text("0.4")
        self.write("behavior", "slow-map")
        before = time.monotonic()
        process = self.start()
        self.assert_closed(process)
        self.assertLess(time.monotonic() - before, 3.0)

    def test_renderer_ready_timeout_is_separate_from_mapping(self):
        self.write("behavior", "no-ready")
        process = self.start(timeout=0.7)
        wait_for(lambda: len(list(self.root.glob("child-*"))) == 2)
        self.assertFalse(self.api.session_status()["ready"])
        self.assert_closed(process)
        self.assertIn("ready", (self.root / "error").read_text())
        self.assertFalse((self.root / "state").exists())

    def test_status_and_stop_without_owner_are_side_effect_free(self):
        before = sorted(str(p) for p in self.root.rglob("*"))
        with patch(
            "subprocess.Popen", side_effect=AssertionError("read started a process")
        ):
            self.assertFalse(self.api.session_status()["running"])
            self.api.stop_session()
        self.assertEqual(before, sorted(str(p) for p in self.root.rglob("*")))


if __name__ == "__main__":
    unittest.main(verbosity=2)

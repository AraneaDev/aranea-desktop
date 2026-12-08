"""Single-owner screensaver supervision, private control IPC and grouped cleanup."""

import contextlib
import fcntl
import json
import os
import random
import re
import secrets
import select
import signal
import socket
import stat
import struct
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from tools.screensaver.catalog import choose_scene, load_catalog, validate_id
from tools.screensaver.http_server import SceneServer
from tools.screensaver.telemetry import AudioEnergyTracker
from tools.screensaver.hyprland import APP_ID, Hyprland
from tools.screensaver.preferences import (
    read_last_scene,
    read_options,
    read_preferences,
    write_last_scene,
)
from tools.screensaver.renderers import (
    launch_layer_web,
    launch_video,
    launch_web,
    layer_web_available,
    terminate_group,
    video_ready,
)

FIRST_MAP_TIMEOUT = 2.5
READY_TIMEOUT = 20.0
STOCK_LAUNCHER = "/usr/share/omarchy/bin/omarchy-launch-screensaver"
REPO = Path(__file__).resolve().parents[2]
EMPTY = {"running": False, "ready": False, "sceneId": None, "preview": False}


def runtime_directory():
    value = os.environ.get("XDG_RUNTIME_DIR")
    if not value:
        raise ValueError("User runtime directory unavailable")
    return Path(value) / "aranea-screensaver"


def private_directory(path, create=False):
    if create:
        path.mkdir(mode=0o700, exist_ok=True)
    info = path.lstat()
    if (
        not stat.S_ISDIR(info.st_mode)
        or info.st_uid != os.getuid()
        or info.st_mode & 0o077
    ):
        raise ValueError("Screensaver runtime directory is not private")


def control_request(action):
    root = runtime_directory()
    private_directory(root)
    with socket.socket(socket.AF_UNIX) as client:
        client.settimeout(0.5)
        client.connect(str(root / "control.sock"))
        _, uid, _ = struct.unpack(
            "3i", client.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12)
        )
        if uid != os.getuid():
            raise ValueError("Screensaver control owner mismatch")
        client.sendall(json.dumps({"version": 1, "action": action}).encode() + b"\n")
        response = client.recv(8193)
        if len(response) > 8192:
            raise ValueError("Oversized screensaver status")
        result = json.loads(response)
        if not isinstance(result, dict) or result.get("version") != 1:
            raise ValueError("Invalid screensaver status")
        return result


def session_status():
    """Read existing owned IPC/state without launching processes or creating paths."""
    try:
        return control_request("status")
    except (OSError, ValueError):
        try:
            root = runtime_directory()
            private_directory(root)
            path = root / "last.json"
            if path.is_symlink() or path.stat().st_size > 8192:
                return dict(EMPTY)
            result = json.loads(path.read_text())
            if (
                isinstance(result, dict)
                and result.get("version") == 1
                and result.get("running") is False
            ):
                return result
        except (OSError, ValueError):
            pass
        return dict(EMPTY)


def stop_session():
    """Ask the live owned supervisor to stop; never signal a persisted PID."""
    try:
        return control_request("stop")
    except (
        FileNotFoundError,
        ConnectionRefusedError,
        ConnectionResetError,
        BrokenPipeError,
    ):
        return dict(EMPTY)
    except ValueError:
        return dict(EMPTY)


def read_last_crash(root):
    """Read only bounded, private diagnostic fields retained across later sessions."""
    try:
        descriptor = os.open(root / "last-crash.json", os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        with os.fdopen(descriptor) as stream:
            info = os.fstat(stream.fileno())
            if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077 or info.st_size > 4096:
                return None
            value = json.loads(stream.read(4097))
        if not isinstance(value, dict) or type(value.get("schema")) is not int or value["schema"] != 1:
            return None
        validate_id(value.get("sceneId"))
        if (
            not isinstance(value.get("screenId"), str)
            or not re.fullmatch(r"[A-Za-z0-9_.:-]{1,128}", value["screenId"])
            or not isinstance(value.get("status"), str)
            or not re.fullmatch(r"[A-Za-z0-9 _-]{1,64}", value["status"])
            or type(value.get("errorCode")) is not int
            or not -(2**31) <= value["errorCode"] < 2**31
            or value.get("recovery") not in ("reload", "stopped")
            or type(value.get("timestamp")) is not int
            or not 0 <= value["timestamp"] < 2**63
        ):
            return None
        return {key: value[key] for key in ("schema", "sceneId", "screenId", "status", "errorCode", "recovery", "timestamp")}
    except (OSError, ValueError, TypeError, UnicodeError, RecursionError):
        return None


class Supervisor:
    def __init__(self, scene, preview, root, hyprland, started, runtime_options=None):
        self.started = started
        self.runtime_options = dict(runtime_options or {})
        self.addresses = {}
        self.workspaces = {}
        self.scene = scene
        self.root = root
        self.hypr = hyprland
        self.stop = threading.Event()
        self.control_done = threading.Event()
        self.children = {}
        self.retired = {}
        # At most 64 validated monitors; retirement waits must never block the
        # observation loop or queue behind another removed monitor's grace.
        self.retirement_pool = ThreadPoolExecutor(max_workers=64)
        self.expected = {}
        self.ready = set()
        self.recoveries = {}
        self.recovery_deadlines = {}
        self.ready_deadline = None
        self.server = None
        self.control = None
        self.thread = None
        self.monitors = []
        self.focus = {}
        self.shown = set()
        self.use_layer_web = scene.renderer == "web" and layer_web_available()
        self.cursor_checked = False
        self.hid_cursor = False
        self.state = dict(
            EMPTY,
            version=1,
            sessionId=secrets.token_hex(16),
            running=True,
            sceneId=scene.id,
            preview=preview,
            error=None,
        )
        last_crash = read_last_crash(root)
        if last_crash is not None:
            self.state["lastCrash"] = last_crash

    def serve_control(self):
        while not self.control_done.is_set():
            try:
                client, _ = self.control.accept()
            except TimeoutError:
                continue
            except OSError:
                break
            with client:
                client.settimeout(0.1)
                try:
                    _, uid, _ = struct.unpack(
                        "3i",
                        client.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12),
                    )
                    request = json.loads(client.recv(1024))
                    if (
                        uid != os.getuid()
                        or not isinstance(request, dict)
                        or request.get("version") != 1
                    ):
                        continue
                    if request.get("action") == "stop":
                        self.stop.set()
                    elif request.get("action") != "status":
                        continue
                    client.sendall(json.dumps(self.state).encode() + b"\n")
                except (OSError, ValueError):
                    continue

    def open_control(self):
        path = self.root / "control.sock"
        path.unlink(missing_ok=True)
        self.control = socket.socket(socket.AF_UNIX)
        self.control.bind(str(path))
        self.control.listen(4)
        self.control.settimeout(0.1)
        self.thread = threading.Thread(target=self.serve_control, daemon=True)
        self.thread.start()

    def observe(self):
        if self.hypr.locked():
            raise ValueError("Session locked")
        current = {(m["name"], m["id"]) for m in self.hypr.monitors()}
        for name, monitor in list(self.expected.items()):
            if (name, monitor["id"]) not in current:
                del self.expected[name]
                self.ready.discard(name)
                self.recovery_deadlines.pop(name, None)
                child = self.children.get(name)
                if child:
                    self.retired[name] = self.retirement_pool.submit(
                        terminate_group, child
                    )
        return bool(self.expected)

    def mapped_client(self, owned, address=None):
        for client in self.hypr.clients():
            if client.get("class") != APP_ID or not client.get("mapped"):
                continue
            pid = client.get("pid")
            client_address = client.get("address", "")
            if address is not None and client_address != address:
                continue
            if type(pid) is not int or not re.fullmatch(r"0x[0-9a-fA-F]+", client_address):
                continue
            try:
                if os.getpgid(pid) == owned.pgid:
                    return client
            except ProcessLookupError:
                continue
        return None

    def mapped_layer(self, owned, monitor_name, address=None):
        for layer in self.hypr.layers():
            if (
                layer.get("namespace") != APP_ID
                or layer.get("monitor") != monitor_name
                or layer.get("level") != "3"
            ):
                continue
            pid = layer.get("pid")
            layer_address = layer.get("address", "")
            if address is not None and layer_address != address:
                continue
            if type(pid) is not int or not re.fullmatch(
                r"0x[0-9a-fA-F]+", layer_address
            ):
                continue
            try:
                if os.getpgid(pid) == owned.pgid:
                    return layer
            except ProcessLookupError:
                continue
        return None

    def hide_cursor(self):
        """Hide the compositor cursor once without synthesizing pointer motion."""
        if self.cursor_checked:
            return
        if not self.hypr.cursor_invisible():
            self.hypr.set_cursor_invisible(True)
            self.hid_cursor = True
        self.cursor_checked = True

    def restore_cursor(self):
        """Restore cursor visibility if this session hid it."""
        if not self.hid_cursor:
            return
        try:
            self.hypr.set_cursor_invisible(False)
        except (OSError, ValueError):
            pass  # A lost compositor must not prevent workspace and IPC cleanup.
        finally:
            self.hid_cursor = False

    def restore(self):
        if self.use_layer_web:
            return
        try:
            current = {m["name"]: m for m in self.hypr.monitors()}
            for saved in self.monitors:
                now = current.get(saved["name"])
                if not now or now["id"] != saved["id"]:
                    continue
                special = "special:screensaver-" + saved["name"]
                if (
                    saved["name"] in self.shown
                    and now["specialWorkspace"].get("name") == special
                ):
                    self.hypr.dispatch("focusmonitor", saved["name"])
                    self.hypr.dispatch(
                        "togglespecialworkspace", special.removeprefix("special:")
                    )
            focused = next((m for m in self.monitors if m.get("focused")), None)
            if (
                focused
                and focused["name"] in current
                and current[focused["name"]]["id"] == focused["id"]
            ):
                self.hypr.dispatch("focusmonitor", focused["name"])
                address = self.focus.get("address")
                if address and any(
                    c.get("address") == address and c.get("monitor") == focused["id"]
                    for c in self.hypr.clients()
                ):
                    self.hypr.dispatch("focuswindow", "address:" + address)
        except (OSError, ValueError):
            pass  # A lost compositor must not prevent process and IPC cleanup.

    def cleanup_children(self):
        # Stop surviving surfaces first. Retirement jobs exclusively own their
        # records until complete; join them before profiles/sockets disappear.
        for name, child in self.children.items():
            if name not in self.retired:
                terminate_group(child)
        for retirement in self.retired.values():
            retirement.result()

    @contextlib.contextmanager
    def resources(self):
        with tempfile.TemporaryDirectory(prefix="session-", dir=self.root) as temporary:
            try:
                yield Path(temporary)
            finally:
                self.cleanup_children()
                if self.server:
                    self.server.shutdown()

    def closed_window(self, events):
        addresses = {
            self.addresses[name].removeprefix("0x")
            for name in self.expected
            if name in self.addresses
        }
        return any(
            event.startswith("closewindow>>")
            and event.split(">>", 1)[1].removeprefix("0x") in addresses
            for event in events
        )

    def surface_placed(self, name):
        """Observe the exact owned mapped surface after asynchronous placement."""
        if self.use_layer_web:
            return bool(
                self.mapped_layer(self.children[name], name, self.addresses[name])
            )
        client = self.mapped_client(self.children[name], self.addresses[name])
        return bool(
            client
            and client.get("monitor") == self.expected[name]["id"]
            and client.get("workspace", {}).get("name") == self.workspaces[name]
            and client.get("fullscreen") == 2
        )

    def surface_ready(self, name):
        """Require both page readiness and its private crash observation channel."""
        child = self.children[name]
        return name in self.ready and (
            child.browser_control is None or child.browser_control.connected
        ) and name in self.addresses and self.surface_placed(name)

    def recover_browser(self, name, control, crash):
        """Reload a ready owned tab once; never loop on repeated/startup crashes."""
        if self.stop.is_set():
            return
        recover = name in self.ready and not self.recoveries.get(name)
        record = {
            "schema": 1,
            "sceneId": self.scene.id,
            "screenId": name,
            "status": crash.status,
            "errorCode": crash.error_code,
            "recovery": "reload" if recover else "stopped",
            "timestamp": int(time.time()),
        }
        self.state["lastCrash"] = record
        temporary = None
        try:
            with tempfile.NamedTemporaryFile(mode="w", prefix="crash-", dir=self.root, delete=False) as stream:
                temporary = Path(stream.name)
                json.dump(record, stream)
            temporary.replace(self.root / "last-crash.json")
        finally:
            if temporary is not None:
                temporary.unlink(missing_ok=True)
        if not recover:
            raise ValueError(f"Browser tab crashed ({crash.status}, code {crash.error_code})")
        self.recoveries[name] = 1
        self.ready.discard(name)
        self.state["ready"] = False
        self.recovery_deadlines[name] = time.monotonic() + READY_TIMEOUT
        self.server.rearm(name)
        if not self.stop.is_set():
            control.reload(crash.target_id)

    def renderer_events(self):
        if self.stop.is_set():
            return False
        # Explicit dismissal wins over recovery: do not reload after user input.
        if self.server:
            for event in self.server.drain_events():
                if event["screenId"] not in self.expected:
                    continue
                if event["kind"] == "ready":
                    self.ready.add(event["screenId"])
                elif event["kind"] == "failed":
                    raise ValueError("Renderer failed")
                else:
                    return False
        for name, child in self.children.items():
            if name not in self.expected:
                continue
            if child.process.poll() is not None:
                if child.process.returncode:
                    raise ValueError("Renderer exited with an error")
                return False
            if child.browser_control is not None:
                for crash in child.browser_control.poll():
                    if self.stop.is_set():
                        return False
                    self.recover_browser(name, child.browser_control, crash)
        for name in list(self.recovery_deadlines):
            if name not in self.expected or self.surface_ready(name):
                self.recovery_deadlines.pop(name)
        return True

    def _launch_renderer(self, name, index, directory):
        """Launch and retain the renderer for one observed monitor."""
        if self.use_layer_web:
            child = launch_layer_web(self.server.url(name), name, APP_ID)
            self.children[name] = child
            return child
        self.hypr.dispatch("focusmonitor", name)
        if self.scene.renderer == "web":
            child = launch_web(
                self.server.url(name),
                directory / f"profile-{index}",
                APP_ID,
                kiosk=True,
            )
        else:
            child = launch_video(
                self.scene.asset,
                directory / f"video-{index}.sock",
                APP_ID,
                REPO / "branding/3d/preview.lua",
            )
        self.children[name] = child
        return child

    def _pump_events(self, observed):
        """Drain events and return their observation time and monitor status.

        Setup waits ignore observation's false result until after close/renderer
        handling; the steady-state loop exits on it before either check. This
        helper deliberately leaves those termination policies with its callers.
        """
        events = self.hypr.events()
        active = True
        if events or time.monotonic() - observed >= 0.5:
            observed = time.monotonic()
            active = self.observe()
        return events, observed, active

    def _wait_for_mapping(self, name, child, deadline, observed):
        """Return client, observation time and whether setup may continue."""
        client = None
        while not self.stop.is_set() and time.monotonic() < deadline:
            events, observed, _ = self._pump_events(observed)
            if self.closed_window(events) or not self.renderer_events():
                return None, observed, False
            if name not in self.expected:
                break
            if child.process.poll() is not None:
                raise ValueError("Renderer exited before mapping")
            client = (
                self.mapped_layer(child, name)
                if self.use_layer_web
                else self.mapped_client(child)
            )
            if client:
                break
            time.sleep(0.025)
        return client, observed, True

    def _place_surface(self, name, monitor, client):
        """Validate and place the exact owned address on its saved workspace."""
        workspace = (
            monitor["specialWorkspace"].get("name")
            or "special:screensaver-" + name
        )
        if (
            not isinstance(workspace, str)
            or not workspace.startswith("special:")
            or not 8 < len(workspace) <= 168
            or any(
                ord(char) < 32 or ord(char) == 127 or char == ","
                for char in workspace
            )
        ):
            raise ValueError("Invalid special workspace identity")
        self.hypr.dispatch(
            "movetoworkspacesilent",
            workspace + ",address:" + client["address"],
        )
        if not monitor["specialWorkspace"].get("name"):
            self.hypr.dispatch(
                "togglespecialworkspace", workspace.removeprefix("special:")
            )
            self.shown.add(name)
        self.workspaces[name] = workspace
        # Kiosk flags and window rules are advisory. Set, never toggle,
        # fullscreen on this exact owned address after showing its workspace.
        self.hypr.dispatch("fullscreen", "address:" + client["address"])

    def _wait_for_placement(self, name, observed):
        """Return observation time and whether setup may continue after placement."""
        while not self.stop.is_set():
            events, observed, _ = self._pump_events(observed)
            if self.closed_window(events) or not self.renderer_events():
                return observed, False
            if name not in self.expected or self.surface_placed(name):
                break
            if time.monotonic() >= self.ready_deadline:
                raise ValueError("Renderer fullscreen monitor/workspace placement deadline exceeded")
            time.sleep(0.025)
        return observed, True

    def _update_readiness(self, directory):
        """Probe readiness and publish only after placement and pointer settling."""
        if not self.server:
            probe_deadline = time.monotonic() + 0.15
            for index, monitor in enumerate(self.monitors):
                if time.monotonic() >= probe_deadline:
                    break
                name = monitor["name"]
                if (
                    name in self.expected
                    and name not in self.ready
                    and video_ready(
                        directory / f"video-{index}.sock", timeout=0.05
                    )
                ):
                    self.ready.add(name)
        if not self.state["ready"]:
            if all(self.surface_ready(name) for name in self.expected):
                if not self.state["preview"]:
                    write_last_scene(None, self.scene.id)
                self.state["ready"] = True
            elif any(
                not self.surface_ready(name)
                and time.monotonic() >= self.recovery_deadlines.get(name, self.ready_deadline)
                for name in self.expected
            ):
                raise ValueError("Renderer ready deadline exceeded")

    def run(self, accepted=None):
        previous = {}
        try:
            for sig in (signal.SIGTERM, signal.SIGINT):
                previous[sig] = signal.signal(sig, lambda *_: self.stop.set())
            self.monitors = self.hypr.monitors()
            if not self.monitors:
                raise ValueError("No active monitors")
            self.expected = {m["name"]: m for m in self.monitors}
            if not self.use_layer_web:
                self.focus = self.hypr.active_window()
            self.hypr.subscribe()
            self.open_control()
            if accepted:
                accepted({"accepted": True, "sessionId": self.state["sessionId"]})
            with self.resources() as directory:
                if self.scene.renderer == "web":
                    tracker = None
                    if self.runtime_options.get("audioReactive"):
                        tracker = AudioEnergyTracker(enabled=True)
                        tracker.start()
                    self.server = SceneServer(
                        self.scene,
                        secrets.token_urlsafe(32),
                        list(self.expected),
                        runtime_options=self.runtime_options,
                        audio_tracker=tracker,
                    )
                    self.server.__enter__()
                start = time.monotonic()
                self.ready_deadline = start + READY_TIMEOUT
                observed = start
                mapped_any = False
                for index, monitor in enumerate(self.monitors):
                    name = monitor["name"]
                    if self.stop.is_set() or not self.observe():
                        return
                    if name not in self.expected:
                        continue
                    if (
                        not mapped_any
                        and time.monotonic() >= self.started + FIRST_MAP_TIMEOUT
                    ):
                        raise ValueError("Renderer mapping deadline exceeded")
                    child = self._launch_renderer(name, index, directory)
                    deadline = (
                        self.ready_deadline
                        if mapped_any
                        else self.started + FIRST_MAP_TIMEOUT
                    )
                    client, observed, continuing = self._wait_for_mapping(
                        name, child, deadline, observed
                    )
                    if not continuing:
                        return
                    if self.stop.is_set():
                        return
                    if name not in self.expected:
                        continue
                    if not client or time.monotonic() >= deadline:
                        raise ValueError("Renderer mapping deadline exceeded")
                    mapped_any = True
                    self.hypr.deadline = None
                    self.addresses[name] = client["address"]
                    if not self.use_layer_web:
                        self._place_surface(name, monitor, client)
                        observed, continuing = self._wait_for_placement(name, observed)
                        if not continuing:
                            return
                        if self.stop.is_set():
                            return
                        if name not in self.expected:
                            continue
                    self.hide_cursor()
                while not self.stop.is_set() and self.expected:
                    events, observed, active = self._pump_events(observed)
                    if not active:
                        break
                    if self.closed_window(events):
                        return
                    if not self.renderer_events():
                        return
                    self._update_readiness(directory)
                    time.sleep(0.025)
        except (OSError, ValueError, TypeError) as error:
            self.state["error"] = str(error)
            raise
        finally:
            self.stop.set()
            try:
                self.cleanup_children()
            finally:
                self.retirement_pool.shutdown(wait=True)
            if self.server:
                self.server.shutdown()
            self.hypr.deadline = None
            self.restore_cursor()
            self.restore()
            self.hypr.close()
            self.state.update(running=False, ready=False)
            temporary_state = self.root / "last.tmp"
            temporary_state.write_text(json.dumps(self.state))
            temporary_state.replace(self.root / "last.json")
            self.control_done.set()
            if self.control:
                self.control.close()
                (self.root / "control.sock").unlink(missing_ok=True)
            if self.thread:
                self.thread.join(0.5)
            for sig, handler in previous.items():
                signal.signal(sig, handler)


def start_session(
    scene_id=None, preview=False, force=False, *, hyprland=None, accepted=None
):
    """Block until the owned session ends; only preflight availability falls back."""
    started = time.monotonic()
    root = runtime_directory()
    private_directory(root, create=True)
    descriptor = os.open(
        root / "owner.lock", os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600
    )
    with os.fdopen(descriptor, "w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError as error:
            raise ValueError("Screensaver busy") from error
        hypr = hyprland or Hyprland()
        hypr.deadline = started + FIRST_MAP_TIMEOUT
        if hypr.locked():
            raise ValueError("Session locked")
        if (
            not (preview or force)
            and (Path.home() / ".local/state/omarchy/toggles/screensaver-off").exists()
        ):
            raise ValueError("Screensaver disabled")
        if any(
            c.get("class") == APP_ID and c.get("mapped") for c in hypr.clients()
        ) or any(layer.get("namespace") == APP_ID for layer in hypr.layers()):
            raise ValueError("Screensaver busy: existing packaged or unowned surface")
        catalog = load_catalog(REPO)
        prefs = read_preferences(catalog=catalog)
        opts = read_options()
        runtime_options = {
            "batterySaver": opts["batterySaver"],
            "hud": opts["hud"],
            "audioReactive": opts["audioReactive"],
        }
        if scene_id is not None:
            validate_id(scene_id)
            prefs = {"selectedId": scene_id, "mode": "single"}
        else:
            prefs = {**prefs, "shuffleGroup": opts["shuffleGroup"]}
        if not any(scene.id == prefs["selectedId"] for scene in catalog):
            raise ValueError("Unknown screensaver selection")
        try:
            last = read_last_scene() if not preview else None
        except ValueError:
            last = None
        try:
            scene = choose_scene(catalog, prefs, last, random)
        except ValueError:
            if preview:
                raise
            scene = next((s for s in catalog if s.renderer == "stock"), None)
        if scene is None or scene.renderer == "stock":
            if hypr.locked():
                raise ValueError("Session locked")
            if not os.access(STOCK_LAUNCHER, os.X_OK):
                raise ValueError("Packaged screensaver launcher unavailable")
            if accepted:
                accepted({"accepted": True, "sessionId": None, "delegated": "stock"})
            result = subprocess.run(
                [STOCK_LAUNCHER, *(["force"] if preview or force else [])], check=False
            )
            if result.returncode:
                raise ValueError("Packaged screensaver launch failed")
            return
        Supervisor(scene, preview, root, hypr, started, runtime_options=runtime_options).run(accepted)


def preview_scene(scene_id):
    """Detach a supervisor and return bounded acceptance, independently of readiness."""
    validate_id(scene_id)
    reader, writer = os.pipe()
    process = None
    try:
        process = subprocess.Popen(
            [
                sys.executable,
                str(REPO / "tools/screensaver/cli.py"),
                "_preview",
                scene_id,
                str(writer),
            ],
            pass_fds=(writer,),
            start_new_session=True,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        os.close(writer)
        writer = None
        if not select.select([reader], [], [], 4)[0]:
            process.terminate()
            process.wait(timeout=4)
            raise ValueError("Preview acceptance timed out")
        result = json.loads(os.read(reader, 8192))
        if not result.get("accepted"):
            process.wait(timeout=4)
            raise ValueError(result.get("error", "Preview unavailable"))
        return result
    finally:
        os.close(reader)
        if writer is not None:
            os.close(writer)

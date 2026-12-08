"""Battery state, corner HUD data, and optional audio-energy telemetry for screensavers."""

import datetime
import shutil
import subprocess
import tempfile
import threading
from pathlib import Path

EMPTY_AUDIO = {
    "active": False,
    "rms": 0.0,
    "bass": 0.0,
    "mid": 0.0,
    "treble": 0.0,
}


def is_on_battery(power_supply_root: Path | None = None) -> bool:
    """Return True when any system battery reports Discharging."""
    root = power_supply_root or Path("/sys/class/power_supply")
    try:
        entries = list(root.iterdir())
    except OSError:
        return False
    for entry in entries:
        try:
            supply_type = (entry / "type").read_text().strip().lower()
            if supply_type != "battery":
                continue
            status = (entry / "status").read_text().strip().lower()
            if status == "discharging":
                return True
        except OSError:
            continue
    return False


def read_media_state(runner=None) -> dict | None:
    """Read active MPRIS title, artist, and playback state via playerctl when present."""
    if runner is None and not shutil.which("playerctl"):
        return None
    cmd = [
        "playerctl",
        "metadata",
        "--format",
        "{{status}}\t{{title}}\t{{artist}}",
    ]
    try:
        result = (
            runner(cmd)
            if runner is not None
            else subprocess.run(
                cmd,
                capture_output=True,
                text=True,
                timeout=0.4,
                check=False,
            )
        )
    except (OSError, subprocess.SubprocessError):
        return None
    if result.returncode != 0:
        return None
    line = (result.stdout or "").strip().splitlines()
    if not line:
        return None
    parts = line[0].split("\t")
    status = parts[0].strip().lower() if len(parts) > 0 else ""
    title = parts[1].strip() if len(parts) > 1 else ""
    artist = parts[2].strip() if len(parts) > 2 else ""
    if not title:
        return None
    return {
        "title": title[:120],
        "artist": artist[:120],
        "playing": status == "playing",
    }


def read_hud_state(mode: str, *, now: datetime.datetime | None = None, runner=None) -> dict:
    """Return clock, date, and optional media metadata for the screensaver HUD."""
    current = now or datetime.datetime.now()
    payload = {
        "clock": current.strftime("%H:%M"),
        "date": current.strftime("%a %d %b").upper(),
        "media": None,
    }
    if mode == "clock+media":
        payload["media"] = read_media_state(runner=runner)
    return payload


def parse_cava_frame(line: str, scale: int = 1000) -> dict | None:
    """Convert a semicolon-separated 8-band cava ASCII line into normalized bands."""
    raw = [part.strip() for part in line.strip().strip(";").split(";") if part.strip()]
    if len(raw) < 3:
        return None
    try:
        values = [max(0.0, min(1.0, int(token) / float(scale))) for token in raw]
    except ValueError:
        return None
    n = len(values)
    third = max(1, n // 3)
    bass = sum(values[:third]) / third
    mid_slice = values[third : min(n, third * 2)] or values
    mid = sum(mid_slice) / len(mid_slice)
    treble_slice = values[min(n - 1, third * 2) :] or values
    treble = sum(treble_slice) / len(treble_slice)
    rms = sum(values) / n
    return {
        "active": rms > 0.02,
        "rms": round(rms, 4),
        "bass": round(bass, 4),
        "mid": round(mid, 4),
        "treble": round(treble, 4),
    }


class AudioEnergyTracker:
    """Background cava reader exposing smoothed audio bands with clean shutdown."""

    def __init__(self, *, enabled: bool = False):
        self.enabled = bool(enabled)
        self._lock = threading.Lock()
        self._state = dict(EMPTY_AUDIO)
        self._stop = threading.Event()
        self._process = None
        self._thread = None
        self._config_file = None

    def snapshot(self) -> dict:
        """Return the latest normalized audio energy snapshot."""
        with self._lock:
            return dict(self._state)

    def start(self) -> None:
        """Start reading 8-band energy from cava when enabled and installed."""
        if not self.enabled or not shutil.which("cava"):
            return
        try:
            config = tempfile.NamedTemporaryFile(
                mode="w", prefix="aranea-cava-", suffix=".ini", delete=False
            )
            config.write(
                "[general]\n"
                "bars = 8\n"
                "framerate = 24\n"
                "[output]\n"
                "method = raw\n"
                "raw_target = /dev/stdout\n"
                "data_format = ascii\n"
                "ascii_max_range = 1000\n"
                "bar_delimiter = 59\n"
                "frame_delimiter = 10\n"
            )
            config.close()
            self._config_file = Path(config.name)
            self._process = subprocess.Popen(
                ["cava", "-p", str(self._config_file)],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                text=True,
                bufsize=1,
            )
        except OSError:
            self.stop()
            return
        self._thread = threading.Thread(target=self._reader, daemon=True)
        self._thread.start()

    def _reader(self) -> None:
        proc = self._process
        if proc is None or proc.stdout is None:
            return
        alpha = 0.35
        try:
            for line in proc.stdout:
                if self._stop.is_set():
                    break
                parsed = parse_cava_frame(line)
                if parsed is None:
                    continue
                with self._lock:
                    for key in ("rms", "bass", "mid", "treble"):
                        prev = self._state[key]
                        self._state[key] = round(prev + alpha * (parsed[key] - prev), 4)
                    self._state["active"] = self._state["rms"] > 0.02
        except OSError:
            pass

    def stop(self) -> None:
        """Terminate cava and remove its temporary configuration file."""
        self._stop.set()
        proc = self._process
        self._process = None
        if proc is not None:
            try:
                proc.terminate()
                proc.wait(timeout=0.5)
            except (OSError, subprocess.TimeoutExpired):
                try:
                    proc.kill()
                except OSError:
                    pass
        if self._thread is not None:
            self._thread.join(timeout=0.5)
            self._thread = None
        if self._config_file is not None:
            try:
                self._config_file.unlink(missing_ok=True)
            except OSError:
                pass
            self._config_file = None
        with self._lock:
            self._state = dict(EMPTY_AUDIO)

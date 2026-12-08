"""Verify screensaver shuffle filtering, battery throttling, corner HUD, and audio telemetry."""

import datetime
import json
import random
import tempfile
import unittest
import urllib.error
import urllib.request
from pathlib import Path
from types import SimpleNamespace

from tools.screensaver.catalog import choose_scene, load_catalog
from tools.screensaver.http_server import SceneServer
from tools.screensaver.preferences import configure_options, read_options, read_preferences
from tools.screensaver.telemetry import (
    AudioEnergyTracker,
    is_on_battery,
    parse_cava_frame,
    read_hud_state,
)

REPO = Path(__file__).resolve().parents[1]


class ScreensaverTelemetryTests(unittest.TestCase):
    def test_shuffle_groups_filter_spider_and_ambient_scenes(self):
        catalog = load_catalog(REPO)
        rng = random.Random(7)
        spider_ids = {"silk-journey", "neon-weaver", "spiderfall"}
        for _ in range(12):
            chosen = choose_scene(
                catalog,
                {
                    "selectedId": "silk-journey",
                    "mode": "shuffle",
                    "shuffleGroup": "spider",
                },
                None,
                rng,
            )
            self.assertIn(chosen.id, spider_ids)
        for _ in range(12):
            chosen = choose_scene(
                catalog,
                {
                    "selectedId": "silk-journey",
                    "mode": "shuffle",
                    "shuffleGroup": "ambient",
                },
                None,
                rng,
            )
            self.assertNotIn(chosen.id, spider_ids)

    def test_configure_options_persists_without_losing_selection(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp)
            saved = configure_options(cfg, "ambient", False, "clock+media", True)
            self.assertEqual(saved["shuffleGroup"], "ambient")
            self.assertFalse(saved["batterySaver"])
            self.assertEqual(saved["hud"], "clock+media")
            self.assertTrue(saved["audioReactive"])
            loaded = read_options(cfg)
            self.assertEqual(loaded["hud"], "clock+media")
            self.assertEqual(read_preferences(cfg)["selectedId"], "silk-journey")

    def test_battery_detection_and_cava_frame_parsing(self):
        with tempfile.TemporaryDirectory() as tmp:
            ps = Path(tmp)
            bat = ps / "BAT0"
            bat.mkdir()
            (bat / "type").write_text("Battery\n")
            (bat / "status").write_text("Charging\n")
            self.assertFalse(is_on_battery(ps))
            (bat / "status").write_text("Discharging\n")
            self.assertTrue(is_on_battery(ps))

        frame = parse_cava_frame("800;600;400;300;200;100;50;50;")
        self.assertIsNotNone(frame)
        self.assertTrue(frame["active"])
        self.assertGreater(frame["bass"], frame["treble"])
        self.assertIsNone(parse_cava_frame("invalid"))

    def test_hud_state_formats_clock_and_optional_media(self):
        now = datetime.datetime(2026, 12, 8, 21, 15)
        clock_only = read_hud_state("clock", now=now)
        self.assertEqual(clock_only["clock"], "21:15")
        self.assertIsNone(clock_only["media"])

        fake_runner = lambda _cmd: SimpleNamespace(
            returncode=0, stdout="Playing\tNeuromancer\tAranea\n"
        )
        with_media = read_hud_state("clock+media", now=now, runner=fake_runner)
        self.assertEqual(
            with_media["media"],
            {"title": "Neuromancer", "artist": "Aranea", "playing": True},
        )

    def test_http_server_exposes_runtime_params_and_authenticated_endpoints(self):
        catalog = load_catalog(REPO)
        scene = next(s for s in catalog if s.id == "silken-flow")
        tracker = AudioEnergyTracker(enabled=False)
        with SceneServer(
            scene,
            "secret-token",
            ["DP-1"],
            runtime_options={
                "batterySaver": True,
                "onBattery": True,
                "hud": "clock",
                "audioReactive": True,
            },
            audio_tracker=tracker,
        ) as server:
            url = server.url("DP-1")
            self.assertIn("fps=18", url)
            self.assertIn("dpr=1", url)
            self.assertIn("hud=clock", url)
            self.assertIn("audio=1", url)

            base = f"http://127.0.0.1:{server._server.server_port}"
            with self.assertRaises(urllib.error.HTTPError) as unauth:
                urllib.request.urlopen(f"{base}/__hud")
            self.assertEqual(unauth.exception.code, 403)

            with urllib.request.urlopen(f"{base}/__hud?session=secret-token") as res:
                hud = json.loads(res.read().decode())
                self.assertIn("clock", hud)
                self.assertIn("date", hud)

            with urllib.request.urlopen(f"{base}/__audio?session=secret-token") as res:
                audio = json.loads(res.read().decode())
                self.assertFalse(audio["active"])
                self.assertEqual(audio["rms"], 0.0)


if __name__ == "__main__":
    unittest.main()

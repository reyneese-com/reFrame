import json, os, shutil, sys, tempfile, unittest
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "companion"))
import reframe_companion as c

SV = '''
reFrameDB = {
	["log"] = {
		{
			["date"] = "2026-11-10 21:15:07",
			["zone"] = "Teldrassil",
			["subzone"] = "Dolanaar",
			["x"] = 56.1,
			["y"] = 52.3,
			["phase"] = "golden hour (evening)",
			["serverTime"] = "18:15",
			["emote"] = "KNEEL",
			["overlay"] = "frame45",
			["char"] = "Reyneese",
			["race"] = "Night Elf",
			["class"] = "Priest",
			["note"] = "Moonwell \\"glow\\" test",
			["photoMode"] = true,
			["t"] = 1794316507,
		}, -- [1]
		{
			["date"] = "2026-11-10 21:20:00",
			["zone"] = "Darkshore",
			["overlay"] = "thirds",
		}, -- [2]
	},
	["restore"] = {
	},
	["overlay"] = "thirds",
	["pendingNote"] = false,
	["countdown"] = 3,
	["panSpeed"] = 0.04,
	["presets"] = {
		nil, -- [1]
		{
			["t"] = 1794316000,
		}, -- [2]
	},
}
'''

class T(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.wow = os.path.join(self.d, "_forever_")
        os.makedirs(os.path.join(self.wow, "WTF", "Account", "123#1", "SavedVariables"))
        os.makedirs(os.path.join(self.wow, "Screenshots"))
        with open(os.path.join(self.wow, "WTF", "Account", "123#1", "SavedVariables", "reFrame.lua"), "w") as f:
            f.write(SV)
        for n in ("WoWScrnShot_111026_211509.jpg", "WoWScrnShot_111026_211959.jpg", "WoWScrnShot_111026_090000.jpg"):
            with open(os.path.join(self.wow, "Screenshots", n), "wb") as f:
                f.write(b"\xff\xd8fakejpeg")
        old = 1_700_000_000
        for n in os.listdir(os.path.join(self.wow, "Screenshots")):
            os.utime(os.path.join(self.wow, "Screenshots", n), (old, old))
        self.out = os.path.join(self.d, "outbox")

    def tearDown(self):
        shutil.rmtree(self.d)

    def test_parse(self):
        data = c.parse_saved_variables(SV)
        db = data["reFrameDB"]
        self.assertEqual(len(db["log"]), 2)
        self.assertEqual(db["log"][0]["note"], 'Moonwell "glow" test')
        self.assertEqual(db["countdown"], 3)
        self.assertFalse(db["pendingNote"])

    def test_pair_and_outbox(self):
        args = c.build_parser().parse_args(["--wow-dir", self.wow, "--out", self.out, "scan"])
        made, shots, entries = c.process(args, quiet=True)
        self.assertEqual((made, shots, entries), (2, 3, 2))
        post = open(os.path.join(self.out, "WoWScrnShot_111026_211509", "post.txt")).read()
        self.assertIn("Reyneese in Dolanaar, Teldrassil during golden hour (evening) (/kneel).", post)
        self.assertIn("#WoWForever #Warcraft", post)
        self.assertIn("#NightElf", post)
        self.assertLessEqual(len(post.strip()), 280)
        meta = json.load(open(os.path.join(self.out, "WoWScrnShot_111026_211509", "meta.json")))
        self.assertEqual(meta["caption"]["status"], "draft - not posted")
        self.assertTrue(os.path.exists(os.path.join(self.out, "captions.md")))
        # idempotent
        made2, _, _ = c.process(args, quiet=True)
        self.assertEqual(made2, 0)

    def test_unmatched_flag(self):
        args = c.build_parser().parse_args(["--wow-dir", self.wow, "--out", self.out, "--include-unmatched", "scan"])
        made, _, _ = c.process(args, quiet=True)
        self.assertEqual(made, 3)

    def test_caption_limit(self):
        cap = c.build_caption({"note": "x" * 400, "zone": "Ashenvale"}, c.dt.datetime(2026, 11, 10))
        self.assertLessEqual(cap["chars"], 280)
        self.assertIn("#WoWForever", cap["text"])

    def test_applescript_quoting(self):
        script = c.clipboard_script('/tmp/a "b"\\c.png')
        self.assertIn('POSIX file "/tmp/a \\"b\\"\\\\c.png"', script)
        self.assertIn("«class PNGf»", script)

    def test_copy_png_and_convert_jpg(self):
        calls = []
        class R:
            returncode = 0; stdout = ""; stderr = ""
        def run(cmd, **kw):
            calls.append(cmd)
            if "--out" in cmd:
                open(cmd[cmd.index("--out") + 1], "wb").close()
            return R()
        self.assertTrue(c.copy_to_clipboard("/x/WoWScrnShot_111026_211507.png", run=run))
        self.assertEqual(calls[-1][0], "osascript")
        self.assertIn('"/x/WoWScrnShot_111026_211507.png"', calls[-1][2])
        calls.clear()
        old = c._sips
        c._sips = lambda: "/usr/bin/sips"
        try:
            dst = os.path.join(self.d, "clip.png")
            orig = c.CLIP_TMP
            c.CLIP_TMP = dst
            self.assertEqual(c.to_png("/x/a.jpg", dst=dst, run=run), dst)
            self.assertEqual(calls[0][:4], ["/usr/bin/sips", "-s", "format", "png"])
        finally:
            c._sips = old
            c.CLIP_TMP = orig

    def test_latest_image_ignores_non_images(self):
        d = os.path.join(self.d, "ss")
        os.makedirs(d)
        for i, n in enumerate(["WoWScrnShot_111026_210000.jpg", "notes.txt", ".DS_Store", "WoWScrnShot_111026_220000.tga"]):
            p = os.path.join(d, n)
            open(p, "w").close()
            os.utime(p, (1000 + i, 1000 + i))
        self.assertTrue(c.latest_image(d).endswith("220000.tga"))
        self.assertIsNone(c.latest_image(os.path.join(self.d, "nope")))

    def test_wait_stable(self):
        p = os.path.join(self.d, "s.jpg")
        open(p, "wb").write(b"x" * 10)
        self.assertTrue(c.wait_stable(p, sleep=lambda _: None))
        self.assertFalse(c.wait_stable(os.path.join(self.d, "missing.jpg"), sleep=lambda _: None))

    def test_launchd_plist(self):
        x = c.launchd_plist(
            "/u/reframe_companion.py",
            "/Applications/World of Warcraft/_forever_",
            "/u/out",
            extra_wow_dirs=["/Applications/World of Warcraft/_retail_"],
        )
        self.assertIn("<string>com.reframe.companion.clipboard</string>", x)
        self.assertIn("<string>--clipboard</string>", x)
        self.assertIn("<string>/Applications/World of Warcraft/_forever_</string>", x)
        self.assertIn("<string>--extra-wow-dir</string>", x)
        self.assertIn("<string>/Applications/World of Warcraft/_retail_</string>", x)
        import xml.dom.minidom
        xml.dom.minidom.parseString(x.encode("utf-8"))

    def test_crop_box(self):
        self.assertEqual(c.crop_box(2560, 1600, 4 / 5), (1600, 1280))
        self.assertEqual(c.crop_box(2560, 1600, 2.39), (1071, 2560))

if __name__ == "__main__":
    unittest.main(verbosity=2)

"""Tests for tools/tts_import.py (brief 017). Run from the repository root:
    py -V:3.13 -m unittest tools/test_tts_import.py
They need neither UnityPy nor the TTS cache: the mesh step is mocked."""
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tts_import as tts  # noqa: E402

TABLE = (48.0, 48.0)


def transform(pos=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    return {"posX": pos[0], "posY": pos[1], "posZ": pos[2], "rotX": rot[0], "rotY": rot[1], "rotZ": rot[2],
            "scaleX": scale[0], "scaleY": scale[1], "scaleZ": scale[2]}


def placed(t, ground=0.0, anchor=(0.0, 0.0, 0.0)):
    return tts.place(tts.tts_local(t), TABLE, ground, anchor)


class TransformTest(unittest.TestCase):
    def assertVec(self, got, want):
        for g, w in zip(got, want):
            self.assertAlmostEqual(g, w, places=3, msg="%s != %s" % (got, want))

    def test_a_position_moves_to_the_table_corner_and_z_flips(self):
        p = placed(transform((1, 7, 3)), ground=5.0)
        self.assertVec(p.at, (25, 2, 21))  # Unity +z (forward) is Godot -z
        self.assertEqual((p.turn, p.tilt, p.scale), (0.0, None, (1.0, 1.0, 1.0)))

    def test_a_turned_scaled_piece_keeps_its_axes(self):
        # TTS turns +90° about y (forward to the right); in Godot that is -90°.
        # The anchor 1" along its own x lands 2" (scaled) along world +z.
        p = placed(transform((10, 0, 0), (0, 90, 0), (2, 1, 0.5)), anchor=(1.0, 0.0, 0.0))
        self.assertEqual(p.turn, -90.0)
        self.assertVec(p.scale, (2, 1, 0.5))
        self.assertVec(p.at, (34, 0, 26))

    def test_a_tilt_over_two_degrees_is_kept_and_a_small_one_straightened(self):
        p = placed(transform(rot=(30, 90, 0)))
        self.assertEqual((p.turn, p.tilt), (-90.0, (-30.0, 0.0)))  # Godot YXZ Euler (-x, -y, z)
        self.assertIsNone(placed(transform(rot=(1, 45, 0.5))).tilt)

    def test_a_child_is_placed_through_its_parent(self):
        parent = {"Name": "BlockSquare", "Transform": transform((10, 0, 0), (0, 90, 0), (2, 2, 2)),
                  "ChildObjects": [{"Name": "Custom_Assetbundle", "Transform": transform((1, 0, 0))}]}
        child = tts.walk([parent])[1]
        p = tts.place(child.world, TABLE, 0.0)
        self.assertVec(p.at, (34, 0, 26))
        self.assertVec(p.scale, (2, 2, 2))
        self.assertEqual(child.path, "BlockSquare 1 > Custom_Assetbundle 1")


class FakeExtractor:
    """A 2" x 1" x 4" box whose mesh sits 1" left of and on its pivot."""

    def extract(self, asset):
        positions = [(x, y, z) for x in (-2.0, 0.0) for y in (0.0, 1.0) for z in (-2.0, 2.0)]
        part = tts.Part(positions, [], [], [[0, 1, 2]], [0])
        return tts.Extracted("box", [part], [tts.Material("m")])


def bundle(url, pos, nickname="", rot=(0, 0, 0)):
    return {"Name": "Custom_Assetbundle", "Nickname": nickname, "Transform": transform(pos, rot),
            "CustomAssetbundle": {"AssetbundleURL": url, "TypeIndex": 0}}


SAVE = {"ObjectStates": [
    bundle("https://example.test/ugc/1/AAAA1111/", (0, 0, 0), "Crate"),
    bundle("https://example.test/ugc/1/AAAA1111/", (10, 0, -10), "", (0, 180, 0)),
    {"Name": "Custom_Model", "Nickname": "", "Transform": transform((-10, 0, 10)),
     "CustomMesh": {"MeshURL": "https://example.test/ugc/2/BBBB2222/", "DiffuseURL": "", "TypeIndex": 0}},
    {"Name": "BlockSquare", "Transform": transform((0, 1, 5), (0, 0, 0), (4, 2, 1)), "ColorDiffuse": {"r": 1, "g": 0, "b": 0, "a": 0}},
    {"Name": "HandTrigger", "Transform": transform((0, 3, 30))},
]}


class ImportTest(unittest.TestCase):
    def test_a_tiny_save_imports_into_the_expected_map(self):
        with tempfile.TemporaryDirectory() as project:
            save = os.path.join(project, "save.json")
            with open(save, "w") as f:
                json.dump(SAVE, f)
            importer = tts.Importer(save, project, "tiny", "Tiny", ground_y=0.0, extractor=FakeExtractor(),
                                    glb_writer=lambda path, extracted, anchor: [])
            data = importer.run()
            self.assertEqual(data["pieces"], [
                {"name": "tts_crate_001", "kit": "tts_crate", "at": [23.0, 0.0, 24.0]},
                {"name": "tts_crate_002", "kit": "tts_crate", "at": [35.0, 0.0, 34.0], "turn": -180},
                {"name": "tts_bbbb2222_001", "kit": "tts_bbbb2222", "at": [13.0, 0.0, 14.0]},
            ])
            self.assertEqual(data["blocks"], [{"name": "Block_001_invisible", "center": [24.0, 19.0], "size": [4.0, 2.0, 1.0]}])
            self.assertEqual(dict(importer.report.skipped), {"hand zone": 1})
            kit_file = os.path.join(project, tts.KIT_ROOT, "tts_crate", "kit.json")
            with open(kit_file) as f:
                kit = json.load(f)
            self.assertEqual(kit["blocks"], [{"name": "AutoBox", "center": [0.0, 0.0], "size": [2.0, 1.0, 4.0], "auto": True}])
            with open(os.path.join(project, tts.MAP_FOLDER, "tiny.json")) as f:
                self.assertEqual(json.load(f), data)

            # A second run reuses the kit piece and leaves its collision alone.
            with open(kit_file, "w") as f:
                f.write('{"refined": true}')
            again = tts.Importer(save, project, "tiny", "Tiny", ground_y=0.0, extractor=None).run()
            self.assertEqual(again["pieces"], data["pieces"])
            with open(kit_file) as f:
                self.assertEqual(f.read(), '{"refined": true}')


if __name__ == "__main__":
    unittest.main()

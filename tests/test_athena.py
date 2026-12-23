"""Offline checks for Athena. All user data lives in temporary directories."""

import io
import json
from pathlib import Path
import runpy
import tempfile
from types import SimpleNamespace
import unittest

SOURCE = Path(__file__).resolve().parents[1] / "Athena.v8.2.py"


class StorageTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name) / "Athena"
        self.app = runpy.run_path(str(SOURCE))
        self.turn = dict(action="put", id="sample_chat_01", rev=0, pos=0,
                         title="Planning", question="When is the demo?",
                         answer="19 June", sent=1710000000000, mode="voice")

    def test_sent_original_and_voice_transcript_survive_restart(self):
        original = "Demo on 19 June · café\n".encode("utf-8")
        item = self.app["upload_asset"](b'{"name":"agenda.txt"}\n' + original)
        self.assertFalse(self.root.exists())
        self.app["run_chat"](dict(self.turn, files=[item["id"]]), self.root)
        self.assertNotIn(item["id"], self.app["PENDING"])

        restarted = runpy.run_path(str(SOURCE))
        result = restarted["run_chat"]({"action": "load"}, self.root)
        user, reply = result["chats"][0]["messages"]
        self.assertEqual(user["mode"], "voice")
        self.assertEqual(user["files"][0]["name"], "agenda.txt")
        self.assertEqual(reply["content"], self.turn["answer"])
        media = restarted["media_api"]
        self.assertEqual(media(dict(action="original", id=item["id"]), self.root), original)
        self.assertIn("19 June", media(dict(action="context", id=item["id"]), self.root)["text"])

    def test_delete_chat_also_removes_its_attachment(self):
        item = self.app["upload_asset"](b'{"name":"archive.zip"}\nPK\x00\x01')
        self.assertEqual(item["summary"], "Storage only")
        chat = self.app["run_chat"]
        saved = chat(dict(self.turn, files=[item["id"]]), self.root)
        chat(dict(action="delete", id=self.turn["id"], rev=saved["rev"]), self.root)
        self.assertEqual(chat({"action": "load"}, self.root)["chats"], [])
        with self.assertRaises(self.app["UserIssue"]):
            self.app["media_api"](dict(action="original", id=item["id"]), self.root)

    def test_missing_attachment_rolls_back_entire_turn(self):
        chat = self.app["run_chat"]
        with self.assertRaises(self.app["UserIssue"]):
            chat(dict(self.turn, files=["expired"]), self.root)
        self.assertEqual(chat({"action": "load"}, self.root)["chats"], [])

    def test_streamed_update_and_stale_writer(self):
        chat = self.app["run_chat"]
        saved = chat(dict(self.turn, answer="19"), self.root)
        chat(dict(self.turn, rev=saved["rev"]), self.root)
        with self.assertRaises(self.app["Conflict"]):
            chat(dict(self.turn, rev=saved["rev"], answer="Stale"), self.root)
        messages = chat({"action": "load"}, self.root)["chats"][0]["messages"]
        self.assertEqual([m["content"] for m in messages], ["When is the demo?", "19 June"])

    def test_paused_memory_stays_editable_but_leaves_the_prompt(self):
        memory = self.app["operate"]
        profile = dict(enabled=True, career="", ambitions="", preferences="Use bullet points.")
        value = memory(dict(action="save", version="", profile=profile), self.root)
        self.assertEqual(memory({"action": "context"}, self.root)["profile"], profile)
        profile["enabled"] = False
        memory(dict(action="save", version=value["version"], profile=profile), self.root)
        self.assertEqual(memory({"action": "read"}, self.root)["profile"], profile)
        self.assertFalse(any(memory({"action": "context"}, self.root)["profile"].values()))
        with self.assertRaises(self.app["Conflict"]):
            memory(dict(action="delete", version=value["version"]), self.root)

    def test_post_requires_launch_key_and_matching_origin(self):
        class Connection:
            def settimeout(self, value):
                pass

            def makefile(self, *args):
                return io.BytesIO(self.request)

            def sendall(self, data):
                self.response.extend(data)

        server = SimpleNamespace(server_port=3284, launch_key="test-key", profile_root=self.root)
        origin = "http://127.0.0.1:3284"
        for key, source, status in [("test-key", origin, 200), ("wrong", origin, 403),
                                    ("test-key", "https://example.invalid", 403)]:
            with self.subTest(key=key, source=source):
                wire = Connection()
                wire.response = bytearray()
                body = json.dumps({"action": "read"}).encode()
                wire.request = (
                    "POST /memory HTTP/1.1\r\nHost: 127.0.0.1:3284\r\n"
                    f"Origin: {source}\r\nX-Athena-Key: {key}\r\n"
                    "Content-Type: application/json\r\n"
                    f"Content-Length: {len(body)}\r\n\r\n"
                ).encode() + body
                self.app["PageHandler"](wire, ("127.0.0.1", 4020), server)
                self.assertEqual(int(wire.response.split()[1]), status)
                self.assertIn(b"Cache-Control: no-store", wire.response)


class StudioTests(unittest.TestCase):
    def setUp(self):
        self.app = runpy.run_path(str(SOURCE))
        self.catalog = dict(port=8000, checkpoints=[], files={
            kind: {folder: name for folder, name, *_ in entries}
            for kind, entries in self.app["MODELS"].items()
        })

    def graph(self, kind, size, seconds=1):
        request = dict(kind=kind, quality="draft", shape="landscape", size=size,
                       seconds=seconds, prompt="An orange sail at sunrise")
        spec, files = self.app["inspect_spec"](request, self.catalog)
        return self.app["make_graph"](spec, files, "fixture")

    def test_video_duration_and_output_size(self):
        graph, sizes = self.graph("video", "720", 3)
        self.assertEqual(sizes["render"], [512, 288])
        self.assertEqual(sizes["output"], [1280, 720])
        self.assertEqual(graph["10"]["inputs"]["length"], 48)
        self.assertEqual(graph["12"]["inputs"]["fps"], 16)
        self.assertEqual(graph["20"]["class_type"], "SaveVideo")

    def test_super_hd_duration_limit(self):
        self.graph("video", "1440", 2)
        with self.assertRaises(self.app["UserIssue"]):
            self.graph("video", "1440", 3)

    def test_image_upscale(self):
        graph, sizes = self.graph("image", "2x")
        self.assertEqual(sizes["output"], [2 * n for n in sizes["render"]])
        self.assertEqual(graph["20"]["class_type"], "SaveImage")


if __name__ == "__main__":
    unittest.main()

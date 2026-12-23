"""Regression cases for v6. The web service is a local stub, with no network calls."""

from http.client import HTTPSConnection
import json
from pathlib import Path
import runpy
import tempfile
import unittest
from unittest.mock import patch

SOURCE = Path(__file__).resolve().parents[1] / 'Athena.v8.2.py'


class WorkspaceTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name) / "Athena"
        self.app = runpy.run_path(str(SOURCE))
        self.cid = "local_thread_01"
        self.turn = dict(action="put", id=self.cid, rev=0, pos=0, title="Forecast",
                         question="What changed?", answer="The cost.", sent=1700000000000)
        self.info = dict(model="example", window=16384, turns=0, earlier=0, other=0, files=1)

    def chat(self, **payload):
        return self.app["run_chat"](payload, self.root)

    def test_project_branch_is_independent_of_original(self):
        self.chat(action="project", name="Budget", brief="Use euros.")
        doc = self.app["upload_asset"](b'{"name":"costs.csv"}\nName,Cost\nOne,10\nTwo,12.5\n')
        self.chat(**self.turn, project="Budget", pinned=True, files=[doc["id"]], info=self.info)
        self.chat(**dict(self.turn, rev=1, pos=1, question="Extra question"))
        fork = self.chat(action="branch", id=self.cid, rev=2, turns=1)
        self.chat(action="delete", id=self.cid, rev=2)
        data = self.chat(action="load")
        self.assertEqual(len(data["chats"]), 1)
        new = data["chats"][0]
        self.assertEqual(new["id"], fork["id"])
        self.assertEqual(new["project"], "Budget")
        self.assertFalse(new["pinned"])
        user, reply = new["messages"]
        self.assertEqual(reply["info"]["window"], 16384)
        asset_id = user["files"][0]["id"]
        self.assertNotEqual(asset_id, doc["id"])
        summary = self.app["media_api"](dict(id=asset_id, action="context"), self.root)
        self.assertIn("sum=22.5", summary["text"])
        self.chat(action="project", name="Budget", previous="Use euros.", remove=True)
        self.assertEqual(self.chat(action="load")["chats"][0]["project"], "")

    def test_bad_revision_does_not_replace_project(self):
        self.chat(action="project", name="Design", brief="Use short headings")
        with self.assertRaises(self.app["Conflict"]):
            self.chat(action="project", name="Design", brief="Overwrite", previous="old")
        self.assertEqual(self.chat(action="load")["projects"][0]["brief"], "Use short headings")

    def test_drafts_do_not_change_messages_and_keep_ten_versions(self):
        self.chat(**self.turn)
        for i in range(12):
            self.chat(action="draft", id=self.cid, rev=1, body="Version "+str(i))
        saved = self.chat(action="drafts", id=self.cid, rev=1)["drafts"]
        self.assertEqual(len(saved), 10)
        self.assertEqual(saved[-1]["body"], "Version 2")
        self.assertEqual(self.chat(action="load")["chats"][0]["messages"][-1]["content"],
                         self.turn["answer"])
        self.chat(action="delete", id=self.cid, rev=1)
        with self.assertRaises(self.app["Conflict"]):
            self.chat(action="drafts", id=self.cid, rev=1)

    def test_search_only_sends_query_and_limits_results_to_web_links(self):
        hits = [{"title": "Source", "url": "https://example.org/item", "content": "A fact."},
                {"url": "javascript:void(0)"}, {"url": "https://user@example.com/"},
                {"url": "https://example.org/item"}, {"url": "file:///tmp/test"}]
        with patch("http.client.HTTPSConnection", spec=HTTPSConnection) as connection:
            client = connection.return_value
            response = client.getresponse.return_value
            response.status = 200
            response.read.return_value = json.dumps({"results": hits}).encode()
            asset = self.app["search_web"]({"query":"astronomy", "key":"test-token"}, self.root)
            self.assertEqual(connection.call_args.args[0], "ollama.com")
            call = client.request.call_args
            self.assertEqual(call.args[:2], ("POST", "/api/web_search"))
            self.assertEqual(json.loads(call.args[2]), {"query":"astronomy", "max_results":6})
            self.assertEqual(len(asset["sources"]), 1)
            self.assertTrue(client.close.called)
        self.chat(**self.turn, files=[asset["id"]])
        saved = self.chat(action="load")
        self.assertNotIn("test-token", json.dumps(saved))
        original = self.app["media_api"](dict(id=asset["id"],action="original"), self.root)
        self.assertIn(b"https://example.org/item", original)
        self.assertNotIn(b"test-token", original)

    def test_signed_in_search_uses_loopback_without_forwarding_credentials(self):
        with patch.dict("os.environ", {"OLLAMA_API_KEY":""}), patch("http.client.HTTPSConnection") as remote, \
                patch.dict(self.app["search_web"].__globals__) as module:
            from unittest.mock import Mock
            connection = module["HTTPConnection"] = Mock()
            response = connection.return_value.getresponse.return_value
            response.status = 200
            response.read.return_value = json.dumps({"results":[{"title":"Test","content":"Text",
                                                                  "url":"https://example.org/a"}]}).encode()
            self.app["search_web"]({"query":"astronomy"}, self.root)
            connection.assert_called_once_with("127.0.0.1",11434,timeout=22)
            call = connection.return_value.request.call_args
            self.assertEqual(call.args[:2], ("POST","/api/experimental/web_search"))
            self.assertEqual(json.loads(call.args[2]), {"query":"astronomy","max_results":6})
            self.assertNotIn("Authorization",call.kwargs["headers"])
            response.read.return_value = b'{"content":"Document","title":"Title"}'
            self.app["search_web"]({"query":"https://example.org","mode":"page"}, self.root)
            self.assertEqual(connection.return_value.request.call_args.args[1], "/api/experimental/web_fetch")
            remote.assert_not_called()

    def test_search_rejects_chat_and_surfaces_sign_in_or_service_errors(self):
        with patch.dict("os.environ", {"OLLAMA_API_KEY":""}), patch("http.client.HTTPSConnection") as remote, \
                patch.dict(self.app["search_web"].__globals__) as module:
            from unittest.mock import Mock
            connection = module["HTTPConnection"] = Mock()
            with self.assertRaises(ValueError):
                self.app["search_web"]({"query":"astronomy", "key":"demo", "chat":"test"}, self.root)
            connection.assert_not_called()
            for status, hint in ((401,'signin'),(404,'relay'),(429,'limit'),(500,'failed')):
                connection.return_value.getresponse.return_value.status = status
                with self.assertRaisesRegex(self.app["UserIssue"],hint):
                    self.app["search_web"]({"query":"astronomy"}, self.root)
            remote.assert_not_called()

    def test_web_page_read_uses_fixed_provider_without_following_page_links(self):
        for url in ("http://example.org/", "https://127.0.0.1/x", "https://example.org/?key=x",
                    "https://intranet.local/", "https://name@example.org"):
            self.assertFalse(self.app["public_page"](url))
        query = "https://example.org/document"
        with patch("http.client.HTTPSConnection", spec=HTTPSConnection) as connection:
            client = connection.return_value
            response = client.getresponse.return_value
            response.status = 200
            response.read.return_value = json.dumps({"title":"Test","content":"A page body.",
                                                     "links":["https://example.org/another"]}).encode()
            result = self.app["search_web"]({"mode":"page", "key":"dummy", "query":query}, self.root)
            self.assertTrue(result["page"])
            self.assertEqual(client.request.call_count, 1)
            call = client.request.call_args
            self.assertEqual(call.args[1], "/api/web_fetch")
            self.assertEqual(json.loads(call.args[2]), {"url":query})
            self.assertIn(b"A page body.", self.app["PENDING"][result["id"]][1])

    def test_model_and_recall_preferences_persist(self):
        prefs = {"theme":"light", "lang":"en-GB", "voice":"", "speed":"1", "engine":"auto",
                 "device":"", "cap":"2048", "model":"test:latest", "tone":"direct", "v4":"yes",
                 "webPolicy":"auto", "autoContinue":"on", "recall":"current", "fileScope":"recent", "windowSize":"16384"}
        self.chat(action="settings", prefs=prefs)
        self.assertEqual(self.chat(action="load")["prefs"], prefs)

    def test_csv_stats_are_bounded_and_do_not_evaluate_formulas(self):
        calc = self.app["csv_overview"]
        summary = calc("ID,Val,Text\na,0.1,=1+1\nb,0.2,no\n", "csv")
        self.assertIn("sum=0.3", summary)
        self.assertNotIn("=1+1", summary)
        self.assertEqual(calc("a,b\n1,2,3", "csv"), "")
        self.assertEqual(calc("a\n" + "1\n"*20001, "csv"), "")


if __name__ == "__main__":
    unittest.main()

"""V7 evidence and file behaviour using synthetic data, never a real API key."""
import io
import json
from pathlib import Path
import runpy
import tempfile
import unittest
from unittest.mock import patch
import zipfile


class EvidenceTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name) / "Athena"
        app = runpy.run_path(str(Path(__file__).resolve().parents[1] / "Athena.v8.2.py"))
        self.app = app["search_web"].__globals__
        self.query = "Founder Associate jobs in Paris"
        self.turn = dict(action="put", id="thread_v7_001", rev=0, pos=0, title="Example",
                         question="Compare them", answer="Sample", sent=1710000000000)
        self.page = ("Founder Associate in Paris\n" + "Join the founding team. " * 7 +
                     "\nApply for this job")

    def test_job_verdicts_require_page_evidence(self):
        cases = [
            (self.page, "application text"),
            (self.page + " This position is closed.", "closed"),
            (self.page.replace("Paris", "Amsterdam"), "location unclear"),
            (self.page.replace("Founder Associate", "Investment Analyst"), "different role"),
            (self.page.replace("Apply for this job", "Company information"), "application unclear"),
            ("Verify you are human", "unreadable"),
            ("", "unreadable")
        ]
        for body, expected in cases:
            with self.subTest(expected=expected):
                state, text = self.app["job_evidence"]({}, self.query, dict(content=body))
                self.assertEqual(state, expected)
                self.assertEqual(bool(text), expected == "application text")

    def test_no_directories_tracking_or_private_urls_pass_as_job_evidence(self):
        check = self.app["posting_url"]
        self.assertEqual(check("https://example.org/careers/109?utm_source=web"),
                         "https://example.org/careers/109")
        for raw in ("https://example.org", "https://example.org/company/careers/",
                    "https://example.org/jobs", "https://jobs.lever.co/firm",
                    "https://example.org/docs?token=secret", "http://example.org/posting",
                    "https://localhost/123", "https://127.0.0.1/post/123"):
            self.assertFalse(check(raw))

    def test_search_checks_six_pages_and_keeps_only_matching_text(self):
        calls = []

        def web(query, page, token, *args):
            calls.append((query, page))
            if page:
                if query.endswith("/4"):
                    raise self.app["UserIssue"]("offline")
                return dict(content=self.page if query.endswith("/1") else "Role is closed.")
            items = ["careers", "1", "1?utm_campaign=job", "2", "3", "4", "5", "6", "7", "8"]
            return dict(results=[dict(title="Example", url="https://example.org/" + item)
                                 for item in items])

        with patch.dict(self.app, online_request=web):
            item = self.app["search_web"](dict(mode="jobs", query=self.query, key="test-key"), self.root)
            text = self.app["PENDING"][item["id"]][1].decode()
        self.assertEqual(sum(p for _, p in calls), 6)
        self.assertTrue(item["jobs"])
        self.assertEqual(item["checked"], 5)
        self.assertEqual([x["state"] for x in item["sources"][:3]],
                         ["directory or unsupported link", "application text", "duplicate"])
        self.assertIn("Apply for this job", text)
        self.assertNotIn("Role is closed", text)
        self.assertNotIn("test-key", json.dumps(item) + text)

    def test_route_info_survives_reload_without_private_credentials(self):
        info = dict(model="local", window=16384, files=2, turns=1, earlier=0, other=0,
                    used=["a.pdf · full extracted text", "b.pdf · keyword + related terms"],
                    web="saved", checked=2, provider="ollama", semanticHistory=True,
                    key="must not persist")
        self.app["run_chat"](dict(self.turn, info=info), self.root)
        saved = self.app["run_chat"](dict(action="load"), self.root)
        record = saved["chats"][0]["messages"][1]["info"]
        self.assertEqual(record["used"], info["used"])
        self.assertTrue(record["semanticHistory"])
        self.assertNotIn("key", record)

    def test_invalid_source_report_rolls_back(self):
        info = dict(model="local", window=10000, files=2, turns=0, earlier=0, other=1,
                    used=["a.pdf"] * 8)
        with self.assertRaises(ValueError):
            self.app["run_chat"](dict(self.turn, info=info), self.root)
        self.assertEqual(self.app["run_chat"](dict(action="load"), self.root)["chats"], [])

    def test_office_and_pdf_errors_are_recoverable(self):
        for data in (b'{"name":"bad.pdf"}\nabc', b'{"name":"bad.docx"}\nabc'):
            with self.assertRaises(self.app["UserIssue"]):
                self.app["upload_asset"](data)
        self.assertEqual(self.app["PENDING"], {})

    def test_office_reads_text_and_rejects_doctype(self):
        def doc(contents):
            stream = io.BytesIO()
            with zipfile.ZipFile(stream, "w") as archive:
                archive.writestr("word/document.xml", contents)
            return self.app["office_text"](stream.getvalue(), "docx")

        xml = '<doc><p><t>Hello Paris</t></p></doc>'
        self.assertIn("Hello Paris", doc(xml))
        with self.assertRaises(self.app["UserIssue"]):
            doc("<!DOCTYPE doc>" + xml)

    def test_pdf_fallback_preserves_page_references(self):
        with patch("sys.platform", "linux"), patch("shutil.which", return_value="/test/pdftotext"), \
                patch("subprocess.run") as run:
            run.return_value.returncode = 0
            run.return_value.stdout = b"Alpha\fBeta\f"
            parsed = self.app["pdf_text"](b"%PDF-test")
            self.assertIn("[Page 2]\nBeta", parsed["text"])
            self.assertEqual(run.call_args.args[0][1:5], ["-f", "1", "-l", "300"])


    def test_follow_up_only_sends_previously_matched_urls_to_ollama(self):
        calls = []

        def web(query, page, token, *args):
            calls.append((query, page))
            if page:
                return dict(content=self.page)
            return dict(results=[
                dict(title="Jobs", url="https://example.org/jobs"),
                dict(title="Founder Associate", url="https://example.org/1042")
            ])

        with patch.dict(self.app, online_request=web):
            item = self.app["search_web"](dict(mode="jobs", query=self.query), self.root)
            self.app["run_chat"](dict(self.turn, files=[item["id"]]), self.root)
            calls.clear()
            data = dict(mode="jobs", query=self.query, check=True, base=item["id"])
            result = self.app["search_web"](data, self.root)
            self.assertTrue(result["recheck"])
            self.assertEqual(calls, [("https://example.org/1042", True)])
            with self.assertRaises(self.app["UserIssue"]):
                self.app["search_web"](dict(data, query="Another topic"), self.root)
            self.assertEqual(len(calls), 1)

    def test_job_service_failure_is_not_an_open_position(self):
        def web(query, page, token, *args):
            if page:
                raise self.app["UserIssue"]("temporarily unavailable")
            return dict(results=[dict(title="Role", url="https://example.org/1042")])

        with patch.dict(self.app, online_request=web):
            item = self.app["search_web"](dict(mode="jobs", query=self.query), self.root)
            self.assertEqual(item["checked"], 0)
            self.assertEqual(item["sources"][0]["state"], "unavailable")


if __name__ == "__main__":
    unittest.main()

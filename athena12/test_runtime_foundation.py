#!/usr/bin/env python3
import importlib.util, io, pathlib, tempfile, unittest, wave
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('athena_runtime',ROOT/'Athena.v13.4.py')
core=importlib.util.module_from_spec(spec);spec.loader.exec_module(core)
def wav(rate=16000,channels=1,n=160):
    out=io.BytesIO()
    with wave.open(out,'wb') as w:
        w.setparams((channels,2,rate,n,'NONE','not compressed'));w.writeframes(b'\0\0'*n*channels)
    return out.getvalue()
class VoiceContract(unittest.TestCase):
    def test_pcm_validation(self):
        self.assertEqual(len(core.tinyasr_pcm(wav())),320)
        for data in (b'not audio',wav(8000),wav(channels=2),wav(n=480001),wav()[:-1]):
            with self.assertRaises(core.UserIssue):core.tinyasr_pcm(data)
    def test_missing_pack_abstains(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertFalse(core.tinyasr_ready(d,'../en'))
            self.assertFalse(core.tinyasr_ready(d,'en'))
            with patch.object(core.subprocess,'run') as worker:
                with self.assertRaises(core.UserIssue):core.tinyasr_request(d,'en',wav())
                worker.assert_not_called()
    def test_local_worker_contract(self):
        with tempfile.TemporaryDirectory() as d:
            folder=pathlib.Path(d)/'TinyASR';folder.mkdir()
            for f in ('en.tzf','silero_vad.onnx','libtinyasr.dylib'):(folder/f).touch()
            with patch.object(core.subprocess,'run') as worker:
                worker.return_value.returncode=0;worker.return_value.stdout=b'{"text":"sample"}'
                data=wav()
                self.assertEqual(core.tinyasr_request(d,'en',data),{'text':'sample'})
                args,kwargs=worker.call_args
                self.assertIn('--tinyasr-worker',args[0]);self.assertEqual(kwargs['input'],data)
                self.assertEqual(kwargs['timeout'],60);self.assertNotIn('shell',kwargs)
                worker.return_value.returncode=1
                with self.assertRaises(core.UserIssue):core.tinyasr_request(d,'en',data)
if __name__=='__main__':unittest.main()

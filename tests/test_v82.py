"""Build 8.2 offline integration checks. No external traffic or actual speech."""
from email.message import Message
from pathlib import Path
import http.client
import json
import runpy
import socket
import tempfile
import threading
import unittest
from unittest.mock import Mock, patch


class Checks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        source=Path(__file__).resolve().parents[1]/'Athena.v8.2.py'
        cls.app=runpy.run_path(str(source))['search_web'].__globals__

    def setUp(self):
        cache=tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        self.root=Path(cache.name)/'Athena'
        self.issue=self.app['UserIssue']
        self.url='https://example.org/article'
        self.payload=dict(query=self.url,mode='direct',confirmed=True)

    def test_explicit_name_must_play_the_role(self):
        subject=self.app['founder_subject']('Who is Miira Shah, founder of Bluefinch?')
        for s in ('Miira Shah founded Bluefinch.', 'Bluefinch was founded by Miira Shah in 2019.',
                  'Miira Shah is the founder of Bluefinch.', 'Miira Shah, co-founder of Bluefinch.'):
            self.assertTrue(self.app['founder_passage'](subject,s),s)
        for s in ('Miira Shah interviewed Jo Reed, founder of Bluefinch, at a conference.',
                  'Bluefinch was founded by Jo Reed according to Miira Shah.',
                  'Miira Shah was not the founder of Bluefinch.','Miira Shah founded Violet. Jo Reed founded Bluefinch.'):
            self.assertFalse(self.app['founder_passage'](subject,s),s)

    def test_bad_attribution_stops_before_answers(self):
        def fake(topic,page,*args):
            data=dict(content='Miira Shah interviewed Jo Reed, founder of Bluefinch, at a conference in London.',title='Interview')
            return data if page else {'results':[dict(data,url=self.url)]}
        with self.assertRaisesRegex(self.issue,'could not verify'):
            self.app['collect_research']('Who is Miira Shah, founder of Bluefinch',True,'','ollama',fake)

    def test_working_language_filters(self):
        q='Find five English-only Chief of Staff jobs in Paris'
        def assess(sentence,query=q):
            body='Chief of Staff in Paris. '+sentence+'. You will work closely with our founders on operations and sales. Apply for this job'
            return self.app['job_evidence']({},query,dict(title='Chief of Staff',content=body))[0]
        for s in ('Fluent French is mandatory. English alone is not sufficient',
                  'English is the working language. German required','Bilingual French and English',
                  'Français courant exigé','Professional fluency in French'):
            self.assertEqual(assess(s),'language mismatch',s)
        for s in ('We work in English. French is a plus','No French required','English is our working language',
                  'French is not required', 'An English-speaking office'):
            self.assertEqual(assess(s),'application text',s)
        self.assertEqual(assess('We value collaboration'),'language unclear')
        self.assertEqual(assess('French required','Chief of Staff jobs in Paris'),'application text')

    def test_direct_reader_requires_review_and_excludes_all_keys(self):
        with patch.object(socket,'getaddrinfo') as lookup:
            for entry in [dict(self.payload,confirmed=False),dict(self.payload,confirmed=1),
                          dict(self.payload,key='fake'),dict(self.payload,provider='ollama')]:
                with self.assertRaises(self.issue):self.app['search_web'](entry,self.root)
            lookup.assert_not_called()

    def test_direct_uses_pinned_address_and_plain_extracted_text(self):
        blob=b'''<title>City news</title><meta name="description" content="A lovely day by the river.">
        <meta name="keywords" content="city, park"><meta property="video:tag" content="sunrise">
        <script>discard_secret()</script><style>css_secret</style><form>form_secret</form>
        <h1>Autumn &amp; winter</h1><p>The city council opened the public park on Sunday.</p>
        <p>The city council opened the public park on Sunday.</p>'''
        conn=Mock()
        res=conn.return_value.getresponse.return_value=Mock()
        res.__enter__=Mock(return_value=res);res.__exit__=Mock(return_value=False)
        res.status=200;res.length=None;res.headers=Message()
        res.headers['Content-Type']='text/html; charset=UTF-8'
        res.getheader.return_value='identity';res.read1.side_effect=[blob[:65],blob[65:],b'']
        address=('93.184.216.34',443)
        found=[(socket.AF_INET,socket.SOCK_STREAM,6,'',address)]
        with patch.dict(self.app,HTTPSConnection=conn),patch.object(socket,'getaddrinfo',return_value=found) as lookup, \
             patch.dict('os.environ',{'OLLAMA_API_KEY':'private-value'}):
            item=self.app['search_web'](self.payload,self.root)
            with patch.object(socket,'socket') as sock:
                conn.return_value._create_connection(('example.org',443))
                sock.return_value.connect.assert_called_once_with(address)
            lookup.assert_called_once()
        self.assertEqual(item['provider'],'direct')
        self.assertEqual(item['sources'][0]['title'],'City news')
        self.assertEqual(conn.call_args.args[0],'example.org')
        self.assertEqual(conn.return_value.request.call_args.args,('GET','/article'))
        self.assertNotIn('private-value',str(conn.mock_calls))
        self.assertNotIn('Cookie',str(conn.mock_calls))
        text=json.loads(self.app['PENDING'][item['id']][2])['text']
        self.assertNotIn('_secret',text)
        self.assertIn('city, park',text)
        self.assertIn('Tags · sunrise',text)
        self.assertIn('Autumn & winter',text)
        self.assertEqual(text.count('public park'),1)

    def test_nonpublic_and_mixed_dns_rejected_before_connection(self):
        def lookup(ip):return (socket.AF_INET,socket.SOCK_STREAM,6,'',(ip,443))
        for ip in ('127.0.0.1','10.1.1.1','169.254.1.2','192.168.10.2','::1','ff02::1','::ffff:127.0.0.1'):
            answers=[lookup('93.184.216.34'),lookup(ip)]
            with patch.object(socket,'getaddrinfo',return_value=answers),patch.dict(self.app,HTTPSConnection=Mock()):
                with self.assertRaises(self.issue):self.app['direct_page'](self.url)
                self.app['HTTPSConnection'].assert_not_called()

    def test_access_denial_redirects_media_and_limits(self):
        address=[(socket.AF_INET,socket.SOCK_STREAM,6,'',('93.184.216.34',443))]
        for status,mime,size in [(302,'text/html',1),(403,'text/html',1),(200,'video/mp4',200),(200,'text/plain',1500001)]:
            conn=Mock();res=conn.return_value.getresponse.return_value=Mock()
            res.__enter__=Mock(return_value=res);res.__exit__=Mock(return_value=False)
            res.status=status;res.length=size;res.headers=Message();res.headers['Content-Type']=mime
            res.getheader.return_value='identity'
            with patch.object(socket,'getaddrinfo',return_value=address),patch.dict(self.app,HTTPSConnection=conn):
                with self.assertRaises(self.issue):self.app['direct_page'](self.url)
                self.assertEqual(conn.return_value.request.call_count,1)
                res.read1.assert_not_called()

    def test_access_test_uses_public_constant_and_stores_nothing(self):
        for result in ({'results':[{'url':'https://example.org'}]}, {'results':[]}):
            transport=Mock(return_value=result)
            with patch.dict(self.app,online_request=transport):
                payload=dict(mode='probe',provider='ollama',key='test-token')
                if result['results']:
                    reply=self.app['search_web'](payload,self.root)
                    self.assertNotIn('test-token',str(reply))
                else:
                    with self.assertRaises(self.issue):self.app['search_web'](payload,self.root)
                transport.assert_called_once_with('python.org',False,'test-token',False,16)
        self.assertFalse(self.root.exists())

    def test_mac_voice_ranking_and_fixed_command(self):
        text=b'Daniel              en_GB # Hello\nSamantha  en_US # Hi\nKate en_GB # Hello\nSerena (Enhanced)  en_GB # Hi\n'
        with patch.object(self.app['sys'],'platform','darwin'),patch('subprocess.run',return_value=Mock(stdout=text)), \
             patch('subprocess.Popen') as popen:
            proc=popen.return_value.__enter__.return_value
            proc.poll.return_value=0;proc.returncode=0
            call=self.app['speak_mac']
            self.assertEqual(call(dict(action='check'),lambda:False)['voice'],'Serena (Enhanced)')
            call(dict(action='speak',rate=1,text='Hello [[rate 999]] again'),lambda:False)
            self.assertEqual(popen.call_args.args[0],['/usr/bin/say','-v','Serena (Enhanced)','-r','167','-f','-'])
            self.assertNotIn('[[',str(proc.stdin.write.call_args))
            self.assertFalse(popen.call_args.kwargs.get('shell',False))
            with self.assertRaises(ValueError):call(dict(action='speak',text='x',rate=5),lambda:False)
            with self.assertRaises(ValueError):call(dict(action='speak',text='x',rate=1,voice='Daniel'),lambda:False)
            self.assertEqual(popen.call_count,1)

    def test_missing_uk_voice_and_early_cancel(self):
        with patch.dict(self.app,british_voice=lambda:''):
            with self.assertRaisesRegex(self.issue,'Serena'):
                self.app['speak_mac'](dict(action='speak',rate=1,text='Hello'),lambda:False)
        with patch.dict(self.app,british_voice=lambda:'Kate'),patch('subprocess.Popen') as popen:
            self.assertTrue(self.app['speak_mac'](dict(action='speak',rate=1,text='Hello'),lambda:True)['cancelled'])
            popen.assert_not_called()

    def test_new_endpoints_require_session_and_origin(self):
        with self.app['LocalServer'](('127.0.0.1',0),self.app['PageHandler']) as server:
            server.launch_key='example-session';server.profile_root=self.root
            worker=threading.Thread(target=server.serve_forever,args=(.01,),daemon=True);worker.start()
            try:
                for url in ('/speech','/web'):
                    for origin,key in (('https://example.org',server.launch_key),('http://127.0.0.1:'+str(server.server_port),'expired')):
                        conn=http.client.HTTPConnection('127.0.0.1',server.server_port,timeout=4)
                        conn.request('POST',url,'{}',{'Content-Type':'application/json','Origin':origin,'X-Athena-Key':key})
                        with conn.getresponse() as res:self.assertEqual(res.status,403);res.read()
                        conn.close()
            finally:server.shutdown();worker.join(3)

    def test_one_missing_video_model_folder_does_not_disable_images(self):
        def stub(port,path,**options):
            if path=='/system_stats':return {'system':{},'devices':[]}
            if path=='/models/checkpoints':return [self.app['MODELS']['image'][0][1]]
            if path=='/models/text_encoders':raise self.issue('unavailable')
            return []
        with patch.dict(self.app,comfy=stub):
            state=self.app['catalogue']()
            self.assertTrue(state['installed']['image']);self.assertFalse(state['installed']['video'])

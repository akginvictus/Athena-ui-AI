import base64, importlib.util, pathlib, tempfile, unittest, ssl, threading, json, http.client
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location('mobile_gateway',pathlib.Path(__file__).with_name('mobile_gateway.py'))
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)

class Fake:
    def transport(self,port,path,payload):
        assert port==11434 and path=='/api/tags'
        return {'models':[{'name':'qwen:local','size':20},{'name':'cloud','size':1,'remote_host':'example'},{'name':'embeddinggemma','size':20}]}
    def complete(self,p,model,msg,**kw):
        assert p=='ollama' and model=='qwen:local'
        return 'Local response'

class Tests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):cls.core=m.load_core(ROOT/'Athena.v13.4.py')
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.g=m.Gateway(self.core,pathlib.Path(self.temp.name), '100.64.1.2',18443,18743,model_gateway=Fake())
        self.token=self.g.pair({'code':self.g.code})['token'];self.p=self.g.principal(self.token)
    def tearDown(self):self.temp.cleanup()
    def test_full_history_and_limit_warning(self):
        previous='Beginning '+('x'*1200)+' END FACT 729'
        history=[{'role':'user','content':'Previous question'},{'role':'assistant','content':previous}]
        def reply(*args,**kwargs):
            self.assertEqual(args[2][-2]['content'],previous)
            kwargs['completion_info']['limited']=True
            return 'Partial paragraph'
        with patch.object(self.g.models,'complete',side_effect=reply):
            result=self.g.chat(self.p,self.token,{'question':'Summarise it','chat':'c'*32,'history':history})
        self.assertTrue(result['incomplete'])
        self.assertIn('Reply limit reached',result['warning'])
    def test_budget_drops_only_whole_older_turns(self):
        history=[{'role':role,'content':str(i)+'é'*7000} for i in range(3) for role in ('user','assistant')]
        # Each pair is ~28KB: reject explicitly instead of dropping the latest answer.
        with patch.object(self.g.models,'complete') as model:
            with self.assertRaisesRegex(ValueError,'Recent turn exceeds'):
                self.g.chat(self.p,self.token,{'question':'Summarise','chat':'c'*32,'history':history})
            model.assert_not_called()
        history=[{'role':role,'content':str(i)+'x'*7000} for i in range(3) for role in ('user','assistant')]
        with patch.object(self.g.models,'complete',return_value='OK') as model:
            result=self.g.chat(self.p,self.token,{'question':'Summarise','chat':'c'*32,'history':history})
            self.assertEqual(model.call_args.args[2][1:-1],history[-2:])
        self.assertIn('Older turns omitted',result['warning'])
    def test_document_1000_pages(self):
        import shutil
        if not shutil.which('pdftotext') or not shutil.which('pdfinfo'):self.skipTest('Poppler not installed')
        # Construct a valid PDF without extra dependencies, target lives on last page.
        count=1000;objects=[b'<< /Type /Catalog /Pages 2 0 R >>']
        objects.append(('<< /Type /Pages /Count '+str(count)+' /Kids ['+' '.join(f'{4+i*2} 0 R' for i in range(count))+'] >>').encode())
        objects.append(b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>')
        for i in range(count):
            objects.append(f'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 3 0 R >> >> /Contents {5+i*2} 0 R >>'.encode())
            stream=b'BT /F1 12 Tf 50 700 Td ('+(b'The secret project code is ORION-729.' if i==999 else b'General notes for this document.')+b') Tj ET'
            objects.append(b'<< /Length '+str(len(stream)).encode()+b' >>\nstream\n'+stream+b'\nendstream')
        data=bytearray(b'%PDF-1.4\n');offsets=[0]
        for i,obj in enumerate(objects,1):
            offsets.append(len(data));data.extend(f'{i} 0 obj\n'.encode()+obj+b'\nendobj\n')
        cross=len(data);data.extend(f'xref\n0 {len(offsets)}\n0000000000 65535 f \n'.encode())
        for offset in offsets[1:]:data.extend(f'{offset:010d} 00000 n \n'.encode())
        data.extend(f'trailer\n<< /Size {len(offsets)} /Root 1 0 R >>\nstartxref\n{cross}\n%%EOF\n'.encode())
        path=pathlib.Path(self.temp.name)/'test.pdf';path.write_bytes(data)
        with patch.object(self.g.models,'complete',return_value='The secret project code is ORION-729 [K1].'):
            result=self.g.attachment(self.p,self.token,{'name':'test.pdf','question':'What is the secret project code?','model':'qwen:local'},path)
        if self.core.K_PDF_PAGES>=1000:
            sections,issues=self.core.k_pdf_sections(path.read_bytes());self.assertEqual(len(sections),1000);self.assertEqual(sections[-1][0],'page 1000');self.assertIn('ORION-729',sections[-1][1])
        self.assertIn('ORION-729',result['answer']);self.assertIn('page 1000',result['sources'][0]['location']);self.assertIn('1000 PDF pages',result['warning'])
    def test_attachment_vision_guard(self):
        path=pathlib.Path(self.temp.name)/'photo';path.write_bytes(b'\xff\xd8\xfftest')
        meta={'name':'photo.jpg','question':'Describe the photo','model':'qwen:local'}
        with patch.object(self.g.models,'transport',side_effect=lambda port,route,payload: Fake().transport(port,route,payload) if route=='/api/tags' else {'capabilities':['completion']}):
            with self.assertRaises(RuntimeError):self.g.attachment(self.p,self.token,meta,path)
        with patch.object(self.g.models,'transport',side_effect=lambda port,route,payload: Fake().transport(port,route,payload) if route=='/api/tags' else {'capabilities':['vision']}),patch.object(self.g.models,'complete',return_value='Visible scene') as infer:
            self.assertEqual(self.g.attachment(self.p,self.token,meta,path)['answer'],'Visible scene')
            self.assertIn('images',infer.call_args.args[2][-1])
    def test_attachment_refuses_path_and_media_disabled(self):
        path=pathlib.Path(self.temp.name)/'test';path.write_text('text')
        with self.assertRaises(ValueError):self.g.attachment(self.p,self.token,{'name':'../test.txt','question':'test','model':'qwen:local'},path)
        with self.assertRaises(PermissionError):self.g.studio(self.p,self.token,{'action':'probe'})
    def test_studio_probe(self):
        self.g.allow_media=True
        with patch.object(self.core,'catalogue',return_value={'port':8188,'installed':{'video':True},'checkpoints':['local.safetensors']}):
            self.assertEqual(self.g.studio(self.p,self.token,{'action':'probe'})['video'],True)
    def test_address(self):
        self.assertEqual(m.private_address('100.100.1.2'),'100.100.1.2')
        for ip in ['0.0.0.0','127.0.0.1','8.8.8.8','192.168.1.2','::']:
            with self.assertRaises(ValueError):m.private_address(ip)
        self.assertEqual(m.private_address('10.0.0.1',True),'10.0.0.1')
    def test_pair_once_and_revocation(self):
        with self.assertRaises(PermissionError):self.g.pair({'code':''})
        self.g.policy.revoke(self.p['name'])
        with self.assertRaises(PermissionError):self.g.principal(self.token)
    def test_model_filter(self):self.assertEqual(self.g.local_models(),['qwen:local'])
    def test_saved_chat_device_isolation(self):
        q={'question':'hello','chat':'a'*32,'model':'qwen:local','mode':'general','save':True}
        self.assertEqual(self.g.chat(self.p,self.token,q)['answer'],'Local response')
        self.assertEqual(len(self.g.history(self.p,'a'*32)),2)
        other={'name':'other','role':'member'};self.assertEqual(self.g.history(other,'a'*32),[])
        self.assertEqual(len(self.g.chats(self.p)),1)
    def test_ephemeral_chat(self):
        self.g.chat(self.p,self.token,{'question':'hello','chat':'b'*32,'save':False})
        self.assertEqual(self.g.chats(self.p),[])
    def test_knowledge_uses_device_token(self):
        with patch.object(self.core,'mcp_search',return_value={'sources':[]}) as search:
            result=self.g.chat(self.p,self.token,{'question':'question','chat':'c'*32,'mode':'knowledge','save':False})
            search.assert_called_once_with(self.token,18743,'question',4)
            self.assertIn('No evidence',result['answer'])
    def test_pairing_code_roundtrip(self):
        details={'url':'https://100.64.1.2:18443','fingerprint':'a'*64,'code':'private-test'}
        code=m.pairing_code(details)
        self.assertTrue(code.startswith('athena-pair:'))
        payload=code[12:]
        self.assertEqual(json.loads(base64.urlsafe_b64decode(payload+'='*(-len(payload)%4))),details)
    def test_short_pair_commitment_approval_and_single_use(self):
        import hashlib,base64
        g=self.g;g.code='fresh';g.fingerprint='a'*64
        nonce='b'*64
        r=g.short_begin({'commit':hashlib.sha256(nonce.encode()).hexdigest()})
        with self.assertRaises(PermissionError):g.short_begin({'commit':'c'*64})
        with self.assertRaises(PermissionError):g.short_reveal({'id':r['id'],'nonce':'d'*64})
        g.short_reveal({'id':r['id'],'nonce':nonce})
        expected=base64.b32encode(hashlib.sha256(('athena-pair-v2:'+g.fingerprint+':'+nonce+':'+r['server']).encode()).digest()).decode()[:5]
        self.assertEqual(g.short_status()['verification'],expected)
        self.assertEqual(g.short_finish({'id':r['id']}),{'waiting':True})
        g.short_decide(True);token=g.short_finish({'id':r['id']})['token'];self.assertTrue(g.principal(token))
        with self.assertRaises(PermissionError):g.short_finish({'id':r['id']})
    def test_keyless_search_fallback_and_no_key(self):
        import json
        calls=[]
        def fetch(url,headers=None):
            calls.append((url,headers))
            if 'duckduckgo' in url:return '<html>Blocked</html>'
            return json.dumps({'query':{'search':[{'title':'Athena','snippet':'Greek mythology'}]}})
        label,rows=self.core.public_search('Athena',fetch=fetch)
        self.assertIn('Wikipedia fallback',label);self.assertEqual(rows[0]['title'],'Athena')
        self.assertEqual(len(calls),2);self.assertTrue(all(h is None for _,h in calls))
    def test_keyless_html(self):
        label,rows=self.core.public_search('x',fetch=lambda url:'<a class="result__a" href="https://example.org">Example</a><a class="result__snippet">Evidence</a>')
        self.assertIn('DuckDuckGo',label);self.assertEqual(rows[0]['content'],'Evidence')
    def test_qr_matrix(self):
        matrix=m.qr_matrix(m.pairing_code({'url':'https://100.64.1.2:18443','fingerprint':'a'*64,'code':'x'*32}))
        self.assertTrue(21<=len(matrix)<=177)
        self.assertTrue(all(len(row)==len(matrix) and set(row)<={0,1} for row in matrix))
        self.assertEqual(matrix[0][:7],[1]*7)
    def test_knowledge_withholds_invalid_synthesis(self):
        src={'id':'K1','file':'Zeus.txt','location':'line 1','text':'Project Zeus has a budget of 950000 euros.'}
        with patch.object(self.core,'mcp_search',return_value={'sources':[src]}):
            r=self.g.chat(self.p,self.token,{'question':'What is the budget?','chat':'c'*32,'mode':'knowledge'})
        self.assertIn('could not establish',r['answer'])
        self.assertNotIn('Local response',r['answer'])
    def test_knowledge_citation_checks(self):
        src={'id':'K1','file':'Zeus.txt','location':'line 1','text':'Project Zeus has a budget of 950000 euros.'}
        with patch.object(self.core,'mcp_search',return_value={'sources':[src]}),patch.object(self.g.models,'complete',return_value='The budget is 950000 euros [K1].'):
            r=self.g.chat(self.p,self.token,{'question':'What is the budget?','chat':'d'*32,'mode':'knowledge'})
        self.assertIn('950000',r['answer'])
        self.assertIn('heuristic checks passed',r['warning'])
    def test_council_explicit_knowledge_scope(self):
        src={'id':'K1','file':'Zeus.txt','location':'line 1','text':'Project Zeus'}
        fake={'answers':[{'model':'qwen:local','text':'Draft'}],'final':'Draft','warning':''}
        with patch.object(self.g,'local_models',return_value=['qwen:local','gemma:local']),patch.object(self.core,'mcp_search',return_value={'sources':[src]}) as search,patch.object(self.core,'local_council',return_value=fake) as council:
            body={'question':'Zeus?','chat':'d'*32,'mode':'compare','models':['qwen:local','gemma:local']}
            self.g.chat(self.p,self.token,body);search.assert_not_called()
            self.g.chat(self.p,self.token,{**body,'council_knowledge':True})
            search.assert_called_once_with(self.token,18743,'Zeus?',4)
            self.assertEqual(council.call_args.kwargs['evidence'],[src])
    def test_tls_host_and_origin(self):
        profile=pathlib.Path(self.temp.name)
        cert,key,fp=m.cert_material(profile,'100.64.1.2')
        self.assertEqual(len(fp),64)
        server=m.Server(('127.0.0.1',0),m.Handler);self.g.host='127.0.0.1';self.g.port=server.server_port;server.gateway=self.g
        ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);ctx.load_cert_chain(cert,key);server.socket=ctx.wrap_socket(server.socket,server_side=True,do_handshake_on_connect=False)
        thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
        client=ssl.create_default_context(cafile=str(cert));client.check_hostname=False
        def ask(headers,route="/v1/models"):
            conn=http.client.HTTPSConnection('127.0.0.1',self.g.port,context=client,timeout=4)
            try:
                conn.request('POST',route,'{}',{'Content-Type':'application/json','Authorization':'Bearer '+self.token,**headers});r=conn.getresponse();r.read();return r.status
            finally:conn.close()
        try:
            self.assertEqual(ask({}),200)
            self.assertEqual(ask({},'/v1/profile'),401)
            self.g.share_memory=True
            self.assertEqual(ask({},'/v1/profile'),200)
            self.assertEqual(ask({'Authorization':'Bearer wrong'},'/v1/profile'),401)
            self.assertEqual(ask({'Origin':'https://example.test'}),403)
            self.assertEqual(ask({'Host':'evil.test'}),403)
            self.assertEqual(ask({'Authorization':'Bearer wrong'}),401)
            # All authenticated gateway routes reject wrong credentials before any work.
            for route in ('models','profile','studio','chat','history','open','delete'):
                with self.subTest(route=route):
                    self.assertEqual(ask({'Authorization':'Bearer wrong'},'/v1/'+route),401)
            self.assertEqual(ask({},'/v1/history'),200)
            self.assertEqual(ask({},'/v1/open'),400)
            self.assertEqual(ask({},'/v1/delete'),400)
            self.assertEqual(ask({},'/v1/chat'),400)
            self.assertEqual(ask({},'/v1/studio'),401)
            self.assertEqual(ask({},'/v1/missing'),404)
            self.assertEqual(ask({},'/v1/attachment'),400)
            import json,hashlib
            self.g.code='fresh';self.g.fingerprint=fp
            def pair(route,data):
                conn=http.client.HTTPSConnection('127.0.0.1',self.g.port,context=client,timeout=4)
                try:
                    conn.request('POST',route,json.dumps(data),{'Content-Type':'application/json'})
                    res=conn.getresponse();body=json.loads(res.read());self.assertEqual(res.status,200);return body
                finally:conn.close()
            nonce='b'*64
            started=pair('/v1/pair-begin',{'commit':hashlib.sha256(nonce.encode()).hexdigest()})
            rid=started['id']
            pair('/v1/pair-reveal',{'id':rid,'nonce':nonce})
            self.assertEqual(pair('/v1/pair-finish',{'id':rid}),{'waiting':True})
            self.g.short_decide(True)
            self.assertTrue(self.g.principal(pair('/v1/pair-finish',{'id':rid})['token']))
        finally:server.shutdown();server.server_close();thread.join()
if __name__=='__main__':unittest.main()


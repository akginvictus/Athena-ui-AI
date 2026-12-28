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
    def setUpClass(cls):cls.core=m.load_core(ROOT/'Athena.v12.py')
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.g=m.Gateway(self.core,pathlib.Path(self.temp.name), '100.64.1.2',18443,18743,model_gateway=Fake())
        self.token=self.g.pair({'code':self.g.code})['token'];self.p=self.g.principal(self.token)
    def tearDown(self):self.temp.cleanup()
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
        def ask(headers):
            conn=http.client.HTTPSConnection('127.0.0.1',self.g.port,context=client,timeout=4)
            try:
                conn.request('POST','/v1/models','{}',{'Content-Type':'application/json','Authorization':'Bearer '+self.token,**headers});r=conn.getresponse();r.read();return r.status
            finally:conn.close()
        try:
            self.assertEqual(ask({}),200)
            self.assertEqual(ask({'Origin':'https://example.test'}),403)
            self.assertEqual(ask({'Host':'evil.test'}),403)
            self.assertEqual(ask({'Authorization':'Bearer wrong'}),401)
        finally:server.shutdown();server.server_close();thread.join()
if __name__=='__main__':unittest.main()


class V12RegressionTests(unittest.TestCase):
    def test_dates_preserve_precision(self):
        self.assertEqual(v12_dates('Mar 2024–February 2025'),['2024-03','2025-02'])
        self.assertEqual(v12_dates('2026'),['2026'])
        self.assertEqual(v12_dates('No date'),[])
        self.assertEqual(list(v11_assertions('Analyst | Acme | Mar 2024 – Feb 2025','x.txt'))[0][3:5],('2024-03','2025-02'))
    def test_authority_not_factual_truth(self):
        group=[{'source':'K1','value':'10','authority':2},{'source':'K2','value':'20','authority':1}]
        self.assertEqual(v12_authority([group])[0]['preferred'],'K1')
        group[1]['authority']=2
        self.assertIsNone(v12_authority([group])[0]['preferred'])
    def test_aliases_are_bounded(self):
        self.assertIn('k8s',v12_terms('Kubernetes'))
        self.assertNotIn('engineer',v12_terms('ICC'))
    def test_research_bound_and_citation_ids(self):
        calls=[]
        def search(q):
            calls.append(q)
            return {'sources':[{'id':'K99','file':'a.txt','location':'1','text':'Kubernetes and Python'}],'rounds':1}
        result=v12_research(search,'Kubernetes;Python;Rust;Go;Java;Ruby','requirements')
        self.assertEqual(len(calls),5)
        self.assertEqual(len(result['sources']),1)
        self.assertEqual(result['sources'][0]['id'],'K1')
        self.assertEqual(result['coverage_plan'][0]['candidate_ids'],['K1'])
        self.assertEqual(result['coverage_plan'][2]['status'],'no evidence retrieved')
    def test_real_scoped_requirements(self):
        with tempfile.TemporaryDirectory() as td:
            p=Path(td);a=p/'a';b=p/'b';a.mkdir();b.mkdir()
            (a/'skills.txt').write_text('Python development and testing.\\n')
            (b/'secret.txt').write_text('Kubernetes production operations.\\n')
            k=AthenaNext(p/'data',embed_factory=TestNoEmbed)
            try:
                allowed=k.connect(str(a));k.connect(str(b));k.scan()
                result=k.v11_owner_search({'query':'/requirements Python;Kubernetes','roots':[allowed],'limit':8})
                self.assertIn('coverage_plan',result)
                self.assertNotIn('secret.txt',json.dumps(result))
                self.assertIn('no evidence retrieved',result['direct_answer'])
            finally:k.close()
    def test_media_partial_catalogue(self):
        from unittest.mock import patch
        def fake(port,path,**kw):
            if path=='/system_stats':return {'devices':[],'system':{}}
            if path=='/models/checkpoints':return ['v1-5-pruned-emaonly.safetensors']
            raise UserIssue('missing')
        with patch(__name__+'.comfy',fake):
            info=catalogue()
            self.assertTrue(info['installed']['image'])
            self.assertFalse(info['installed']['video'])
            self.assertIn('text_encoders',info['diagnostics'])
    def test_media_legacy_loader_fallback(self):
        from unittest.mock import patch
        def fake(port,path,**kw):
            if path=='/system_stats':return {'devices':[],'system':{}}
            if path=='/object_info/CheckpointLoaderSimple':return {'CheckpointLoaderSimple':{'input':{'required':{'ckpt_name':[['v1-5-pruned-emaonly.safetensors']]}}}}
            raise UserIssue('missing')
        with patch(__name__+'.comfy',fake):
            self.assertTrue(catalogue()['installed']['image'])
    def test_schedule_opt_in_restart_disable(self):
        with tempfile.TemporaryDirectory() as td:
            k=AthenaNext(Path(td)/'data',embed_factory=TestNoEmbed)
            try:
                self.assertFalse(v12_schedule_tick(k))
                v12_schedule_config(k.profile,5)
                now=time.time()+1
                self.assertTrue(v12_schedule_tick(k,now))
                self.assertFalse(v12_schedule_tick(k,now+1))
                self.assertIn('documents_by_status',v12_schedule_config(k.profile)['report'])
                v12_schedule_config(k.profile,0)
                self.assertFalse(v12_schedule_tick(k,now+600))
            finally:k.close()
    def test_benchmark_contract(self):
        class Fake:
            answers=iter(['611','32, Rome, hot','[200,404,500]','Unknown','No','Unknown','{"cached":true}'])
            def complete(self,*a,**kw):return next(self.answers)
        r=v12_benchmark('test',Fake())
        self.assertEqual(r['passed'],7)
    def test_mcp_research_readonly(self):
        calls=[]
        def search(q,n):calls.append(q);return {'sources':[]}
        r=mcp_dispatch({'jsonrpc':'2.0','id':1,'method':'tools/call','params':{'name':'athena_research','arguments':{'question':'One;Two'}}},search)
        self.assertFalse(r['result']['isError']);self.assertEqual(calls,['One','Two'])
    def test_ui_contract(self):
        self.assertIn('id="athenaStartup"',HTML)
        self.assertIn('href="#ouroboros"',HTML)
        self.assertIn('v12Copy(block.join',HTML)
        self.assertIn('prefers-reduced-motion',HTML)
        self.assertIn('Finish or cancel the media render before chatting.',HTML)
    def test_ui_javascript(self):
        if not shutil.which('node'):self.skipTest('Node unavailable')
        with tempfile.TemporaryDirectory() as td:
            path=Path(td)/'ui.js';path.write_bytes(SCRIPT)
            result=subprocess.run(['node','--check',str(path)],capture_output=True,text=True)
            self.assertEqual(result.returncode,0,result.stderr)
    def test_asof_unknown_is_not_current(self):
        facts=[{'from':'2024-03','to':'2025-02','source':'K1'},{'from':'2026','to':'','source':'K2'}]
        self.assertEqual(v12_asof(facts,'2024-07'),([facts[0]],1))
        self.assertEqual(v12_asof(facts,'2026'),([],1))
    def test_expanded_council_evidence(self):
        class Fake:
            def __init__(self):self.calls=[]
            def complete(self,p,m,msg,**kw):self.calls.append(msg);return 'draft '+m
        p={'action':'council','mode':'consensus','models':['m'+str(i) for i in range(8)],'question':'Compare','recent':[],'attachments':[{'name':'a.txt','text':'Alpha fact'}]}
        g=Fake();result=local_council(p,g,evidence=[{'id':'K1','file':'b.txt','location':'1','text':'Beta fact'}])
        self.assertEqual(len(result['answers']),8)
        self.assertEqual(len(g.calls),9)
        self.assertIn('Alpha fact',g.calls[0][-1]['content'])
        self.assertIn('Beta fact',g.calls[0][-1]['content'])
        self.assertIn('m7',g.calls[-1][-1]['content'])
        self.assertEqual(result['sources'][0]['id'],'K1')
        with self.assertRaises(UserIssue):local_council({**p,'models':p['models']+['extra']},g)

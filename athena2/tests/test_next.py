class NextTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.base=Path(self.temp.name);self.profile=self.base/'profile';self.folder=self.base/'Company';self.folder.mkdir()
        self.k=AthenaNext(self.profile,embed_factory=TestNoEmbed)
    def tearDown(self):
        self.k.close();self.temp.cleanup()
    def write(self,name,data):
        p=self.folder/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(data);return p
    def test_file_only(self):
        p=self.write('allow.txt','warranty Germany 36 months');self.write('private.txt','warranty confidential')
        key=self.k.connect(str(p));self.k.scan()
        r=self.k.query('warranty',[key]);self.assertEqual(len(r['sources']),1);self.assertNotIn('confidential',str(r))
    def test_nested_single_physical_index(self):
        self.write('finance/report.txt','budget 200');self.write('sales/report.txt','budget 300')
        parent=self.k.connect(str(self.folder));child=self.k.connect(str(self.folder/'finance'));self.k.scan()
        result=self.k.query('budget',[child]);self.assertIn('200',str(result));self.assertNotIn('300',str(result))
        with self.k.db() as db:self.assertEqual(db.execute('SELECT COUNT(*) FROM roots').fetchone()[0],1);self.assertEqual(db.execute('SELECT COUNT(*) FROM documents').fetchone()[0],2)
    def test_child_then_parent(self):
        self.write('sub/a.txt','budget 200');child=self.k.connect(str(self.folder/'sub'));self.k.scan()
        parent=self.k.connect(str(self.folder));self.k.scan()
        with self.k.db() as db:self.assertEqual(db.execute('SELECT COUNT(*) FROM roots').fetchone()[0],1);self.assertEqual(db.execute('SELECT COUNT(*) FROM documents').fetchone()[0],1)
        self.assertTrue(self.k.query('budget',[child])['sources']);self.assertTrue(self.k.query('budget',[parent])['sources'])
    def test_disconnecting_parent_preserves_child(self):
        self.write('sub/a.txt','budget 200');self.write('b.txt','budget 900')
        parent=self.k.connect(str(self.folder));child=self.k.connect(str(self.folder/'sub'));self.k.scan();self.k.forget(parent)
        r=self.k.query('budget');self.assertIn('200',str(r));self.assertNotIn('900',str(r))
    def test_disconnect_child_parent_remains(self):
        self.write('sub/a.txt','budget 200');parent=self.k.connect(str(self.folder));child=self.k.connect(str(self.folder/'sub'));self.k.scan();self.k.forget(child)
        self.assertTrue(self.k.query('budget',[parent])['sources']);self.assertFalse(self.k.query('budget',[child])['sources'])
    def test_path_alias_profile_and_deny(self):
        self.k.close()
        alias=self.base/'alias';alias.symlink_to(self.base,target_is_directory=True)
        self.k=AthenaNext(alias/'profile',embed_factory=TestNoEmbed)
        p=self.write('private/secret.txt','warranty confidential');self.write('public.txt','warranty public')
        c=self.k.connect(str(self.folder));self.k.scan()
        t=self.k.policy.create('aliasuser');self.k.policy.grant('aliasuser',c)
        self.k.policy.deny('aliasuser',str(alias/'Company'/'private'))
        r=self.k.team_search(t,{'query':'warranty'});self.assertIn('public',str(r));self.assertNotIn('confidential',str(r))
        snap=self.k.connect(str(p),'snapshot');self.k.scan();self.assertTrue(self.k.query('warranty',[snap])['sources'])
    def test_snapshot_is_immutable(self):
        p=self.write('a.txt','warranty 36 months');c=self.k.connect(str(p),'snapshot');p.write_text('warranty 12 months');self.k.scan()
        result=self.k.query('warranty',[c]);self.assertIn('36 months',str(result));self.assertNotIn('12 months',str(result));self.assertEqual(result['sources'][0]['connection'],'snapshot')
        self.k.forget(c);self.assertTrue(p.exists());self.assertFalse(self.k.query('warranty')['sources'])
    def test_queue_survives_restart(self):
        p=self.write('a.txt','sales 80');job=self.k.queue.enqueue('connect',str(p));self.k.close()
        self.k=AthenaNext(self.profile,embed_factory=TestNoEmbed);self.k.drain_jobs();self.k.scan()
        self.assertTrue(self.k.query('sales')['sources']);self.assertEqual(self.k.queue.status()[0]['state'],'done')
    def test_queue_recovery(self):
        p=self.write('a.txt','sales 80');self.k.queue.enqueue('connect',str(p));self.assertEqual(self.k.queue.claim()['state'],'queued')
        self.k.queue.recover();self.k.drain_jobs();self.assertEqual(self.k.queue.status()[0]['state'],'done')
    def test_queue_error_visible(self):
        self.k.queue.enqueue('connect',str(self.base/'missing'));self.k.drain_jobs();self.assertEqual(self.k.queue.status()[0]['state'],'failed')
    def test_pause_resume(self):
        self.write('a.txt','warranty');c=self.k.connect(str(self.folder));self.k.scan()
        self.k.dispatch({'action':'pause','id':c,'enabled':False});self.assertFalse(self.k.query('warranty')['sources'])
        self.k.dispatch({'action':'pause','id':c,'enabled':True});self.k.scan();self.assertTrue(self.k.query('warranty')['sources'])
    def test_team_defaults_deny(self):
        self.write('a.txt','warranty France');c=self.k.connect(str(self.folder));self.k.scan();t=self.k.policy.create('employee')
        self.assertFalse(self.k.team_search(t,{'query':'warranty'})['sources']);self.assertIsNone(self.k.team_search('invalid',{'query':'warranty'}))
        self.k.policy.grant('employee',c);self.assertTrue(self.k.team_search(t,{'query':'warranty'})['sources'])
    def test_team_grant_and_deny(self):
        secret=self.write('management/secret.txt','warranty confidential 900');self.write('sales/public.txt','warranty 30')
        c=self.k.connect(str(self.folder));self.k.scan();t=self.k.policy.create('employee');self.k.policy.grant('employee',c)
        self.k.policy.deny('employee',str(secret.parent));r=self.k.team_search(t,{'query':'warranty'})
        self.assertIn('30',str(r));self.assertNotIn('confidential',str(r));self.k.policy.revoke('employee',c)
        self.assertFalse(self.k.team_search(t,{'query':'warranty'})['sources'])
    def test_snapshot_deny(self):
        p=self.write('secret.txt','warranty confidential');c=self.k.connect(str(p),'snapshot');self.k.scan();t=self.k.policy.create('employee')
        self.k.policy.grant('employee',c);self.k.policy.deny('employee',str(p));self.assertFalse(self.k.team_search(t,{'query':'warranty'})['sources'])
    def test_disabled_team_token(self):
        t=self.k.policy.create('employee');self.k.policy.revoke('employee');self.assertIsNone(self.k.team_search(t,{'query':'warranty'}))
    def test_audit_no_content(self):
        t=self.k.policy.create('employee');self.k.team_search(t,{'query':'secret executive salary'})
        with self.k.policy.db() as db:self.assertNotIn('salary',str([tuple(x) for x in db.execute('SELECT * FROM audit')]))
    def test_model_gateway_local_compatible(self):
        def fake(port,route,payload):
            self.assertEqual(port,8080)
            if route=='/v1/models':return {'data':[{'id':'local'}]}
            self.assertEqual(route,'/v1/chat/completions');return {'choices':[{'message':{'content':'local response'}}]}
        self.assertEqual(ModelGateway(fake).complete('llamacpp','local',[{'role':'user','content':'test'}]),'local response')
    def test_model_gateway_refuses_cloud(self):
        with self.assertRaises(UserIssue):ModelGateway(lambda *a:None).complete('cloud','remote',[{'role':'user','content':'secret'}])
        with self.assertRaises(UserIssue):ModelGateway(lambda *a:None).complete('ollama','foo-cloud',[{'role':'user','content':'secret'}])
    def test_ollama_local_verification(self):
        def fake(port,route,payload):
            if route=='/api/tags':return {'models':[{'name':'fake','size':12,'remote_host':'remote'}]}
            self.fail('unexpected request')
        with self.assertRaises(UserIssue):ModelGateway(fake).complete('ollama','fake',[{'role':'user','content':'secret'}])
    def test_no_vector_candidate_limit(self):
        self.k.embed_factory=TestEmbed;self.write('a.txt','vehicle automobile parking bay');c=self.k.connect(str(self.folder));self.k.scan()
        r=self.k.query('car',[c]);self.assertEqual(r['mode'],'hybrid');self.assertIn('vehicle',r['sources'][0]['text'])
    def test_stale_source(self):
        p=self.write('a.txt','warranty 12 months');c=self.k.connect(str(self.folder));self.k.scan();p.write_text('warranty 36 months')
        self.assertFalse(self.k.query('warranty',[c])['sources']);self.k.scan();self.assertIn('36 months',str(self.k.query('warranty',[c])))
    def test_numeric_verification(self):
        sources=[{'id':'K1','text':'Germany warranty lasts 36 months.'}]
        self.assertTrue(next_verify_answer('Germany warranty lasts 36 months [K1].',sources)['ok'])
        self.assertFalse(next_verify_answer('Germany warranty lasts 72 months [K1].',sources)['ok'])
        self.assertFalse(next_verify_answer('Germany warranty lasts 36 months [K2].',sources)['ok'])
    def test_native_plist(self):
        p=plistlib.loads(plistlib.dumps(native_service_plist()));self.assertEqual(len(p['NSServices']),3)
        self.assertIn('public.file-url',p['NSServices'][0]['NSSendTypes'])
    def test_worker_profile_lock(self):
        with self.assertRaises(UserIssue):AthenaNext(self.profile)
    def test_legacy_migration(self):
        self.k.close()
        old_profile=self.base/'old';legacy=LiveKnowledge(old_profile,embed_factory=TestNoEmbed)
        self.write('a.txt','budget 400');c=legacy.connect(str(self.folder));legacy.scan();legacy.close()
        self.k=AthenaNext(old_profile,embed_factory=TestNoEmbed);self.k.scan()
        self.assertTrue(self.k.query('budget',[c])['sources'])
    def test_team_http(self):
        self.write('a.txt','warranty 36');c=self.k.connect(str(self.folder));self.k.scan();token=self.k.policy.create('member');self.k.policy.grant('member',c)
        with LocalServer(('127.0.0.1',0),PageHandler) as server:
            server.knowledge=self.k;server.profile_root=self.profile;server.launch_key='owner-test-key'
            t=threading.Thread(target=server.serve_forever,daemon=True);t.start()
            def call(key):
                client=HTTPConnection('127.0.0.1',server.server_port,timeout=5)
                try:
                    client.request('POST','/team/search',json.dumps({'query':'warranty'}),{'Authorization':'Bearer '+key,'Content-Type':'application/json'})
                    res=client.getresponse();return res.status,json.loads(res.read())
                finally:client.close()
            try:self.assertEqual(call('bad')[0],401);status,result=call(token);self.assertEqual(status,200);self.assertTrue(result['sources'])
            finally:server.shutdown();t.join(2)
    def test_dedicated_smart_folder_job(self):
        folder=self.base/'drop';folder.mkdir();q=KnowledgeQueue(self.profile);q.enqueue('connect',str(folder));self.k.drain_jobs()
        (folder/'new.txt').write_text('Germany warranty 12 months');self.k.scan()
        self.assertTrue(self.k.query('warranty')['sources'])

    def test_remote_mirror_read_only_and_team_exclusion(self):
        class FakeMirror:
            def sync(self,spec,dest):
                self.spec=spec;(dest/'contract.txt').write_text('warranty France 60 months')
        self.k.remote_adapter=FakeMirror()
        k=self.k.connect_remote('sharepoint:Contracts');self.k.sync_remotes(force=True);self.k.scan()
        self.assertIn('60 months',str(self.k.query('warranty',[k])))
        t=self.k.policy.create('employee');self.k.policy.grant('employee',k)
        self.assertFalse(self.k.team_search(t,{'query':'warranty'})['sources'])
    def test_remote_failure_excludes_cached_copy(self):
        class FakeMirror:
            def sync(self,spec,dest):(dest/'contract.txt').write_text('warranty 60 months')
        class FailMirror:
            def sync(self,spec,dest):raise UserIssue('Remote down')
        self.k.remote_adapter=FakeMirror();k=self.k.connect_remote('drive:Contracts');self.k.sync_remotes(force=True);self.k.scan()
        self.assertTrue(self.k.query('warranty',[k])['sources'])
        self.k.remote_adapter=FailMirror();self.k.sync_remotes(force=True);self.k.scan();self.assertFalse(self.k.query('warranty',[k])['sources'])
    def test_remote_rejects_unconfigured_backend_syntax(self):
        with self.assertRaises(UserIssue):RemoteMirror.validate(':http:example')
        with self.assertRaises(UserIssue):RemoteMirror.validate('remote:../private')

    def test_admin_role_boundary(self):
        self.write('policy.txt','warranty');c=self.k.connect(str(self.folder));self.k.scan()
        member=self.k.policy.create('employee')
        admin=self.k.policy.create('manager','admin')
        self.assertIsNone(self.k.team_admin(member,{'action':'grant','user':'employee','collection':c}))
        self.assertTrue(self.k.team_admin(admin,{'action':'grant','user':'employee','collection':c})['ok'])
        self.assertTrue(self.k.team_search(member,{'query':'warranty'})['sources'])
        self.assertTrue(self.k.team_admin(admin,{'action':'revoke','user':'employee','collection':c})['ok'])
        self.assertFalse(self.k.team_search(member,{'query':'warranty'})['sources'])
    def test_answer_gateway_verified_citation(self):
        self.write('policy.txt','Germany warranty lasts 36 months.');c=self.k.connect(str(self.folder));self.k.scan()
        original=ModelGateway.complete
        try:
            ModelGateway.complete=lambda *args,**kw:'Germany warranty lasts 36 months [K1].'
            r=self.k.answer({'query':'Germany warranty','roots':[c],'model':'fake'});self.assertTrue(r['verification']['ok'])
            ModelGateway.complete=lambda *args,**kw:'Germany warranty lasts 72 months [K1].'
            r=self.k.answer({'query':'Germany warranty','roots':[c],'model':'fake'});self.assertFalse(r['verification']['ok'])
        finally:ModelGateway.complete=original

def run_all_tests():
    suite=unittest.TestSuite([unittest.defaultTestLoader.loadTestsFromTestCase(KnowledgeTests),unittest.defaultTestLoader.loadTestsFromTestCase(NextTests)])
    return 0 if unittest.TextTestRunner(verbosity=2).run(suite).wasSuccessful() else 1

# Native helper is embedded at build time as NATIVE_SWIFT.
def native_service_plist():
    services=[]
    for title,message in [('Add to Athena Knowledge','addToAthena'),('Snapshot in Athena Knowledge','snapshotInAthena'),('Disconnect from Athena Knowledge','removeFromAthena')]:
        services.append({'NSMenuItem':{'default':title},'NSMessage':message,'NSPortName':'AthenaKnowledgeConnect','NSSendTypes':['public.file-url','NSFilenamesPboardType'],'NSTimeout':15000,'NSRequiredContext':{'NSApplicationIdentifier':'com.apple.finder'}})
    return {'CFBundleDevelopmentRegion':'en','CFBundleExecutable':'AthenaKnowledgeConnect','CFBundleIdentifier':'com.akgadvisory.athena.knowledgeconnect','CFBundleName':'AthenaKnowledgeConnect','CFBundleDisplayName':'Athena Knowledge Connect','CFBundlePackageType':'APPL','CFBundleVersion':'1','CFBundleShortVersionString':'2.0','LSUIElement':True,'NSServices':services}

def install_finder_actions(profile):
    if sys.platform!='darwin':raise UserIssue('Finder Services must be built and installed on macOS.')
    profile=Path(profile).expanduser().resolve()
    app=Path.home()/'Applications'/'Athena Knowledge Connect.app'
    app.parent.mkdir(parents=True,exist_ok=True)
    if app.exists():
        p=app/'Contents'/'Info.plist'
        if not p.is_file() or plistlib.loads(p.read_bytes()).get('CFBundleIdentifier')!='com.akgadvisory.athena.knowledgeconnect':
            raise UserIssue('Existing application does not belong to Athena. Rename it before installing.')
    with tempfile.TemporaryDirectory(dir=app.parent) as temp:
        bundle=Path(temp)/app.name;contents=bundle/'Contents'
        binary=contents/'MacOS'/'AthenaKnowledgeConnect';res=contents/'Resources'
        binary.parent.mkdir(parents=True);res.mkdir()
        (contents/'Info.plist').write_bytes(plistlib.dumps(native_service_plist()))
        (res/'AthenaConfig.plist').write_bytes(plistlib.dumps({'Python':sys.executable,'Profile':str(profile)}))
        shutil.copyfile(Path(__file__).resolve(),res/'Athena.v10.py')
        swift=Path(temp)/'KnowledgeConnect.swift';swift.write_text(NATIVE_SWIFT)
        subprocess.run(['/usr/bin/xcrun','swiftc','-O',str(swift),'-framework','AppKit','-o',str(binary)],check=True,timeout=180)
        subprocess.run(['/usr/bin/codesign','--force','--sign','-',str(bundle)],check=True,timeout=30)
        previous=Path(temp)/'previous.app'
        if app.exists():app.rename(previous)
        try:bundle.rename(app)
        except Exception:
            if previous.exists():previous.rename(app)
            raise
    register='/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister'
    if Path(register).exists():subprocess.run([register,'-f',str(app)],check=False,timeout=15)
    subprocess.run(['/usr/bin/open','-g',str(app)],check=False)
    return str(app)

def next_cli(args):
    profile=args.data_dir.expanduser().resolve()
    for flag,action in [('connect_path','connect'),('snapshot_path','snapshot'),('disconnect_path','disconnect')]:
        paths=getattr(args,flag,None)
        if paths:
            queue=KnowledgeQueue(profile)
            for path in paths:print(json.dumps({'job':queue.enqueue(action,str(Path(path).expanduser().absolute())),'state':'queued','path':path}))
            return True
    if args.connect_remote:
        print(json.dumps({'job':KnowledgeQueue(profile).enqueue('mirror',args.connect_remote),'state':'queued'}));return True
    if args.install_finder_actions:
        print(install_finder_actions(profile));print('Finder: right-click > Services. Enable Athena items in System Settings if needed. Start Athena for this profile to process queued requests.');return True
    if args.smart_folder:
        folder=Path(args.smart_folder).expanduser().absolute();folder.mkdir(mode=0o700,parents=True,exist_ok=True)
        print(json.dumps({'job':KnowledgeQueue(profile).enqueue('connect',str(folder)),'folder':str(folder)}));return True
    if args.team_create:
        policy=TeamPolicy(profile)
        print('Copy this token now; it is not recoverable:',policy.create(args.team_create,args.team_role));return True
    if args.team_grant:
        name,collection=args.team_grant
        dbpath=profile/'knowledge-v2.sqlite3'
        if not dbpath.is_file():raise UserIssue('Start Athena first.')
        with closing(sqlite3.connect(dbpath.as_uri()+'?mode=ro',uri=True)) as db:
            if not db.execute('SELECT 1 FROM collections WHERE id=?',(collection,)).fetchone():raise UserIssue('Unknown collection.')
        TeamPolicy(profile).grant(name,collection);print('Collection granted.');return True
    if args.team_revoke:
        principal,*scopes=args.team_revoke
        if len(scopes)>1:raise UserIssue('Pass a user and optional collection.')
        TeamPolicy(profile).revoke(principal,scopes[0] if scopes else None);print('Access revoked.');return True
    if args.team_deny:
        TeamPolicy(profile).deny(*args.team_deny);print('Document or folder denied.');return True
    if args.scan_once or args.knowledge_status:
        engine=AthenaNext(profile)
        try:
            if args.scan_once:engine.drain_jobs();engine.sync_remotes(force=True);engine.scan()
            print(json.dumps(engine.status(),indent=2,ensure_ascii=False))
        finally:engine.close()
        return True
    return False

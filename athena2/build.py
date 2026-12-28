#!/usr/bin/env python3
"""Build standalone Athena.v10.py from the supplied v9 baseline and new source."""
from pathlib import Path
import sys
base=Path(sys.argv[1]) if len(sys.argv)>1 else (Path(__file__).resolve().parent/'baseline'/'Athena.v9.py' if (Path(__file__).resolve().parent/'baseline'/'Athena.v9.py').exists() else Path('Athena.v9.py'))
dest=Path(sys.argv[2] if len(sys.argv)>2 else 'Athena.v10.py')
here=Path(__file__).resolve().parent
s=base.read_text()
def repl(a,b):
 global s
 assert a in s,a[:150]
 s=s.replace(a,b,1)
repl('Athena 2.0 / v9','Athena 2.0 / v10')
s=s.replace('Athena 2.0 (v9)','Athena 2.0 (v10)').replace('Athena.v9.py --','Athena.v10.py --')
# Configurable memory limits, not unbounded. Preserve documented default for v9 tests.
repl('K_MAX_BYTES = 30 * MIB','K_MAX_BYTES = max(1,min(250,int(os.getenv("ATHENA_FILE_LIMIT_MB","30")))) * MIB')
repl('K_MAX_TEXT = 2_000_000','K_MAX_TEXT = max(100000,min(10000000,int(os.getenv("ATHENA_TEXT_LIMIT","2000000"))))\nK_PDF_PAGES = max(1,min(3000,int(os.getenv("ATHENA_PDF_PAGES","300"))))\nK_OCR_PAGES = max(0,min(250,int(os.getenv("ATHENA_OCR_PAGES","15"))))')
repl('K_MAX_CHUNKS = 3000','K_MAX_CHUNKS = max(100,min(15000,int(os.getenv("ATHENA_CHUNK_LIMIT","3000"))))')
repl("raise UserIssue('File exceeds the 30 MB limit or is not a regular file.')","raise UserIssue('File exceeds the configured size limit or is not a regular file.')")
repl("[exe,'-layout','-f','1','-l','301',str(path),'-']","[exe,'-layout','-f','1','-l',str(K_PDF_PAGES+1),str(path),'-']")
repl("if len(pages)>300:issues.append('Only first 300 pages indexed.')","if len(pages)>K_PDF_PAGES:issues.append('Configured PDF page limit reached.')")
repl("enumerate(pages[:300],1)","enumerate(pages[:K_PDF_PAGES],1)")
repl("ocr_count<15 and","ocr_count<K_OCR_PAGES and")
# Add core + native components before handler/main.
core=(here/'connectors.py').read_text()+'\n'+(here/'core.py').read_text()+'\nNATIVE_SWIFT = '+repr((here/'native/KnowledgeConnect.swift').read_text())+'\n'+(here/'native_tools.py').read_text()
repl('class PageHandler(BaseHTTPRequestHandler):',core+'\n\nclass PageHandler(BaseHTTPRequestHandler):')
repl('    def do_POST(self):\n', '''    def team_post(self):
        if self.headers.get('Host')!='127.0.0.1:%s'%self.server.server_port or self.headers.get('Origin') not in (None,'http://127.0.0.1:%s'%self.server.server_port):
            return self.json_reply(403,{'error':'Local request required.'})
        auth=self.headers.get('Authorization','')
        if not auth.startswith('Bearer '):return self.json_reply(401,{'error':'Bearer token required.'})
        if not isinstance(self.server.knowledge,AthenaNext):return self.json_reply(404,{'error':'Team gateway not enabled.'})
        if self.headers.get_content_type()!='application/json' or 'Transfer-Encoding' in self.headers or len(self.headers.get_all('Content-Length',[]))!=1:return self.json_reply(400,{'error':'Invalid request.'})
        try:
            n=int(self.headers['Content-Length'])
            if not 0<n<=MAX_BYTES:raise ValueError()
            data=json.loads(self.rfile.read(n))
            if not isinstance(data,dict):raise ValueError()
            record=(self.server.knowledge.team_admin(auth[7:],data) if self.path=='/team/admin' else self.server.knowledge.team_search(auth[7:],data))
            if record is None:return self.json_reply(401,{'error':'Invalid token.'})
            return self.json_reply(200,record)
        except (ValueError,TypeError,KeyError,UserIssue):return self.json_reply(400,{'error':'Invalid search request.'})
        except (OSError,sqlite3.Error):return self.json_reply(503,{'error':'Knowledge service unavailable.'})
    def do_POST(self):
        if self.path in ('/team/search','/team/admin'):return self.team_post()
''')
repl("parser.add_argument('--no-browser'",'''parser.add_argument('--connect-path',nargs='+',help='Queue live source connections.')
    parser.add_argument('--connect-remote',help='Queue a read-only mirror using an existing rclone remote configuration.')
    parser.add_argument('--snapshot-path',nargs='+',help='Queue immutable snapshot copies.')
    parser.add_argument('--disconnect-path',nargs='+',help='Queue source disconnections.')
    parser.add_argument('--smart-folder',help='Create and connect a managed drop folder.')
    parser.add_argument('--install-finder-actions',action='store_true',help='Build and install macOS Finder Services.')
    parser.add_argument('--scan-once',action='store_true',help='Drain jobs, scan and print status; stop other Athena instance first.')
    parser.add_argument('--knowledge-status',action='store_true',help='Offline index status; stop other Athena instance first.')
    parser.add_argument('--team-create',help='Create local team API principal; prints token once.')
    parser.add_argument('--team-role',choices=['member','admin'],default='member')
    parser.add_argument('--team-grant',nargs=2,metavar=('USER','COLLECTION'))
    parser.add_argument('--team-revoke',nargs='+',metavar='USER_OR_COLLECTION')
    parser.add_argument('--team-deny',nargs=2,metavar=('USER','PATH'))
    parser.add_argument('--no-browser\'''' )
repl('sys.exit(run_knowledge_tests())','sys.exit(run_all_tests())\n    try:\n        if next_cli(args):return\n    except (UserIssue,StoreError,OSError,ValueError,sqlite3.Error,subprocess.SubprocessError) as e:\n        parser.exit(1, "Athena: "+(str(e) or type(e).__name__)+"\\n")')
repl('server.knowledge = LiveKnowledge(server.profile_root)','server.knowledge = AthenaNext(server.profile_root)')
# Optional actual UI functionality, source registry controls; source management uses owner loopback.
repl('Connect an authorised folder once. Athena automatically discovers and updates supported documents while running. Original files stay in place.','Connect files or folders, use Finder Services, or create a snapshot. Live originals stay in place; snapshots retain private copies.')
repl('Folder path on this Mac','File or folder path on this Mac')
repl('>Connect folder</button>','>Connect source</button><button id="knowledgeSnapshot">Snapshot</button>')
repl('<div id="knowledgeResults"></div>', '<div id="knowledgeResults"></div><details><summary>Ask with a local model gateway</summary><select id="knowledgeProvider"><option value="ollama">Ollama</option><option value="llamacpp">llama.cpp</option><option value="vllm">vLLM</option></select><input id="knowledgeModelName" placeholder="Installed model ID"><input id="knowledgePort" type="number" placeholder="Optional port"><button id="knowledgeAsk">Ask with knowledge</button><div id="knowledgeAnswer"></div></details>')
repl('<div id="knowledgeFolders"></div>','<div id="knowledgeFolders"></div><details><summary>Background jobs</summary><div id="knowledgeJobs"></div></details>')
repl('Search scope (select one or more folders)','Search scope (select one or more collections)')
repl('30 MB per file, up to 300 PDF pages. OCR uses optional local Poppler and Tesseract. Install a supported local Ollama embedding model for hybrid search.','Limits are configurable using environment settings. Optional Watchdog, Poppler, Tesseract and a local embedding model enhance the engine.')
repl("if(!s.roots.length)$('knowledgeUse').checked=false;","if(!s.roots.length)$('knowledgeUse').checked=false;else if(!previous.length)$('knowledgeUse').checked=true;")
repl("const del=make('button','','Disconnect and remove index');","const del=make('button','','Disconnect');")
repl("row.append(title,caption,del,rebuild);box.append(row)","""const toggle=make('button','',r.enabled?'Pause':'Resume');toggle.style.marginLeft='12px';toggle.onclick=()=>knowledgeAction({action:'pause',id:r.id,enabled:!r.enabled});
   caption.textContent+=' · '+r.kind+' · '+r.mode+' · ID '+r.id;
   row.append(title,caption,del,rebuild,toggle);box.append(row)""")
repl("const fails=$('knowledgeFailures');fails.replaceChildren();","""const jobs=$('knowledgeJobs');jobs.replaceChildren();
  for(const j of s.jobs||[])jobs.append(make('p','',j.action+' · '+j.path+' · '+j.state+' '+j.detail));
  const fails=$('knowledgeFailures');fails.replaceChildren();""")
repl("$('knowledgeConnect').onclick=()=>knowledgeAction({action:'connect',path:$('knowledgePath').value});","""$('knowledgeConnect').onclick=()=>knowledgeAction({action:'queue',job:'connect',path:$('knowledgePath').value});
 $('knowledgeSnapshot').onclick=()=>{if(confirm('Store an independent private copy of this source?'))knowledgeAction({action:'queue',job:'snapshot',path:$('knowledgePath').value})};""")
repl("if(payload.action==='connect'){$('knowledgePath').value='';$('knowledgeUse').checked=true;updateControls();dataMode()}","if(payload.action==='connect'||payload.action==='queue'){$('knowledgePath').value='';$('knowledgeUse').checked=true;updateControls();dataMode()}")
repl("knowledgeText('knowledgeState',(s.scanning?'Scanning… · ':'')+s.chunks+' passages · '+s.embedded+' with stored vectors');","knowledgeText('knowledgeState',(s.scanning?'Scanning… · ':'')+s.chunks+' passages · '+s.embedded+' with stored vectors · '+(s.watcher||'local'));")
repl(" $('knowledgePreview').onclick=async()=>{",""" $('knowledgeAsk').onclick=async()=>{
  const question=$('knowledgeQuery').value.trim(),model=$('knowledgeModelName').value.trim(),provider=$('knowledgeProvider').value;
  if(!question||!model){knowledgeText('knowledgeAnswer','Enter a question and installed local model ID.');return}
  try{
   knowledgeText('knowledgeAnswer','Searching and generating locally…');
   const p={action:'answer',query:question,roots:knowledgeSelection(),provider,model,agent:true};
   if($('knowledgePort').value)p.port=Number($('knowledgePort').value);
   const result=await localData('/knowledge',p);
   knowledgeText('knowledgeAnswer',result.answer+'\\n'+result.sources.map(s=>s.id+' · '+s.file+' · '+s.location).join('\\n'));
  }catch(e){knowledgeText('knowledgeAnswer',e.message)}
 };
 $('knowledgePreview').onclick=async()=>{""")
repl("roots:knowledgeSelection(),limit:6},false,job.controller.signal)","roots:knowledgeSelection(),limit:8,agent:true},false,job.controller.signal)")
repl("if(!citations.length||invalid){",r"""const unsupportedNumber=[...text.matchAll(/(^|[^\w\[])\d+(?:[.,]\d+)?%?(?![\w\]])/g)].some(m=>{
  const n=m[0].trim().replace(/^[^\d]/,'');return n&&!citations.some(c=>c.text.includes(n))
 });
 if(!citations.length||invalid||unsupportedNumber){""".replace('\x08','\\b'))
# Check citation numerical matches only as a guard, not claim entailment.
repl("Citation IDs checked; factual entailment not verified.","Citation IDs and numeric support checked heuristically; factual entailment not verified.")
repl("review:'Knowledge: '+result.mode+' retrieval.","review:'Knowledge: '+result.mode+' / '+(result.rounds||0)+' retrieval rounds.")
# The original positional info storage restricts used files to 6; keep metadata compatible.
repl("job.message.info.used=evidence.map(s=>(s.file+' · '+s.location).slice(0,350));","job.message.info.used=evidence.slice(0,6).map(s=>(s.file+' · '+s.location).slice(0,350));")
repl("if __name__ == '__main__':",(here/'tests/test_next.py').read_text()+'\n\nif __name__ == "__main__":')
dest.write_text(s)

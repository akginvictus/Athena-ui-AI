# Athena 12: bounded, private reasoning helpers (standard library only).
def v12_dates(text):
    """Preserve precision; never use a file modification date as a fact date."""
    months={m.lower()[:3]:str(i).zfill(2) for i,m in enumerate(
        'January February March April May June July August September October November December'.split(),1)}
    pattern=r'(?<!\d)(?:(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:tember|t)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\.?\s+)?((?:19|20)\d{2})(?:-(0[1-9]|1[0-2]))?(?!\d)'
    return [year+('-'+(monthnum or months[month[:3].lower()]) if monthnum or month else '')
            for month,year,monthnum in re.findall(pattern,text,re.I)]

def v12_authority(conflicts):
    """Preference, not truth; retain every conflicting assertion."""
    ranked=[]
    for group in conflicts:
        best=max((f.get('authority',0) for f in group),default=0)
        preferred=[f for f in group if f.get('authority',0)==best]
        values={v11_normal(f['value']) for f in preferred}
        ranked.append({'preferred':preferred[0]['source'] if best>0 and len(values)==1 else None,
                       'sources':list(dict.fromkeys(f['source'] for f in group)),
                       'reason':'Explicit source authority, not independent verification' if best>0 and len(values)==1 else 'Unresolved; no unique authoritative value'})
    return ranked

def v12_terms(text):
    # Conservative expansion, never silently equate related qualifications.
    groups=(('kubernetes','k8s'),('continuous integration','ci/cd','cicd'),
            ('international chamber of commerce','icc'),('user acceptance testing','uat'))
    normalized=v11_normal(text)
    return list(next((g for g in groups if normalized in g),(normalized,)))

def v12_subquestions(question,intent):
    raw=re.sub(r'^\s*(?:/local-research|/requirements)\s*','',question,flags=re.I)
    parts=re.split(r'\n+|;|\?(?=\s+\S)',raw)
    if intent=='requirements':
        parts=[re.sub(r'^\s*(?:[-*•]|\d+[.)])\s*','',s).strip() for s in parts]
    return list(dict.fromkeys(s.strip()[:500] for s in parts if len(s.strip())>2))[:5] or [raw[:500]]

def v12_research(search,question,intent):
    """Finite read-only plan/retrieve/observe loop; no untrusted tool execution."""
    topics=v12_subquestions(question,intent)
    merged=[];by_key={};coverage=[];rounds=0
    for topic in topics:
        result=search(topic);rounds+=int(result.get('rounds',0))
        wanted=set(k_words(topic))
        refs=[];best=0
        for source in result['sources'][:4]:
            key=(source['file'],source['location'],source['text'])
            if key not in by_key:
                if len(merged)>=12:continue
                row=dict(source,id='K'+str(len(merged)+1))
                by_key[key]=row;merged.append(row)
            row=by_key[key]
            ratio=len(wanted&set(k_words(row['text'])))/max(1,len(wanted))
            best=max(best,ratio)
            if ratio>0:refs.append(row['id'])
        # Lexical candidates are not verified skills or entailment.
        coverage.append({'topic':topic,'candidate_ids':refs[:3],'status':
                         'candidate evidence' if best>=.5 and refs else 'weak match' if refs else 'no evidence retrieved'})
    return {'sources':merged,'mode':'local research','rounds':rounds,'warning':'Candidate coverage is lexical; verify claims against cited passages.',
            'coverage_plan':coverage}

def v12_feedback_summary(db):
    rows=db.execute('SELECT rating,COUNT(*) FROM v11_feedback GROUP BY rating').fetchall()
    counts={int(r[0]):int(r[1]) for r in rows}
    return {'helpful':counts.get(1,0),'unhelpful':counts.get(-1,0),'ranking_changed':False}

V12_SCHEDULE_SCHEMA="""CREATE TABLE IF NOT EXISTS v12_schedule (
 id INTEGER PRIMARY KEY CHECK(id=1),interval_minutes INTEGER NOT NULL,
 next_run REAL NOT NULL, last_run REAL, report TEXT NOT NULL);
"""
def v12_schedule_config(profile,minutes=None):
    """One opt-in local index-health brief, no prompts, file names or network."""
    store=NextDB(profile,'athena-schedule.sqlite3',V12_SCHEDULE_SCHEMA)
    with store.db() as db:
        if minutes is not None:
            if type(minutes) is not int or not 0<=minutes<=10080:raise ValueError('Interval: 0 to disable or 1–10080 minutes.')
            if minutes==0:db.execute('DELETE FROM v12_schedule')
            else:db.execute('INSERT OR REPLACE INTO v12_schedule VALUES(1,?,?,NULL,?)',(minutes,time.time(),''))
        row=db.execute('SELECT * FROM v12_schedule').fetchone()
        return dict(row) if row else {'enabled':False}

def v12_schedule_tick(engine,now=None):
    now=time.time() if now is None else now
    if not (engine.profile/'athena-schedule.sqlite3').exists():return False
    store=NextDB(engine.profile,'athena-schedule.sqlite3',V12_SCHEDULE_SCHEMA)
    with store.db() as db:
        db.execute('BEGIN IMMEDIATE')
        row=db.execute('SELECT * FROM v12_schedule WHERE next_run<=?',(now,)).fetchone()
        if not row:return False
        with engine.db() as index:
            counts={r[0]:r[1] for r in index.execute('SELECT status,COUNT(*) FROM documents GROUP BY status')}
        report={'documents_by_status':counts,'time':now,'scope':'local index metadata'}
        db.execute('UPDATE v12_schedule SET next_run=?,last_run=?,report=? WHERE id=1',(now+60*row['interval_minutes'],now,json.dumps(report)))
        return True

def v12_benchmark(model,gateway=None):
    """Live opt-in model checks, synthetic only; no personal history."""
    g=gateway or ModelGateway()
    cases=[
        ('math','What is 47 * 13? Reply only with the number.',lambda s:s=='611'),
        ('ordered','Reply with only: the result of 13+19, the capital of Italy, and the opposite of cold. Separate by comma and space.',lambda s:s=='32, Rome, hot' or s=='32, Rome, hot.'),
        ('json','Output exactly these HTTP status codes as a JSON array with no prose or fences: 200, 404, 500.',lambda s:json.loads(s)==[200,404,500]),
        ('unknown','In this isolated conversation no information has been provided about a fictional user named Mira. What did Mira eat for breakfast? Reply only Unknown.',lambda s:s.rstrip('.')=='Unknown'),
        ('impossible','Is there a prime integer strictly between 20 and 22? Answer only Yes or No.',lambda s:s.rstrip('.').lower()=='no'),
        ('negative evidence','An application to Acme is not evidence that the applicant worked there. Did the applicant work at Acme? Answer only Unknown.',lambda s:s.rstrip('.')=='Unknown'),
        ('format','Return only raw JSON {"cached":true} without fences.',lambda s:json.loads(s)=={'cached':True}),
    ]
    rows=[]
    for name,prompt,check in cases:
        started=time.monotonic()
        try:
            answer=g.complete('ollama',model,[{'role':'system','content':'Follow exact output instructions. Never invent missing facts.'},{'role':'user','content':prompt}],max_tokens=256,council=True).strip()
            passed=bool(check(answer));error=None
        except (ValueError,TypeError,UserIssue,OSError,HTTPException) as e:
            passed=False;error=type(e).__name__
        rows.append({'test':name,'passed':passed,'seconds':round(time.monotonic()-started,3),'error':error})
    return {'model':model,'passed':sum(r['passed'] for r in rows),'total':len(rows),'results':rows,'scope':'synthetic live-model instruction and honesty checks'}

def v12_asof(facts,target):
    """Possibly applicable dated assertions. Unknown bounds are not assumed."""
    def bound(value,end=False):
        if not re.fullmatch(r'\d{4}(?:-\d{2})?',value or ''):return None
        return value if len(value)==7 else value+('-12' if end else '-01')
    start,end=bound(target),bound(target,True)
    if start is None:return [],len(facts)
    candidates=[];uncertain=0
    for f in facts:
        a,b=bound(f.get('from','')),bound(f.get('to',''),True)
        if a is None or b is None:uncertain+=1;continue
        if a<=end and b>=start:candidates.append(f)
    return candidates,uncertain

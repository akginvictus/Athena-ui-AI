#!/usr/bin/env python3
"""Small, deterministic synthetic retrieval benchmark. Not a competitor or live LLM benchmark."""
import importlib.util
import tempfile
import time
import json
from pathlib import Path

p=Path(__file__).resolve().parents[1]/'Athena.v10.py'
spec=importlib.util.spec_from_file_location('athena',p)
a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
corpus={
 'warranty.txt':'The Germany enterprise warranty covers 36 months.',
 'finance.txt':'Quarterly operating revenue for France was EUR 420000.',
 'holiday.txt':'The annual leave allowance is 25 working days.',
 'security.txt':'The encryption key rotation policy is every 90 days.',
 'customer.txt':'The Singapore customer renewal deadline is 15 March.',
 'inventory.txt':'The Rotterdam warehouse inventory contains 420 units.',
 'support.txt':'The service desk priority one response objective is 30 minutes.',
 'engineering.txt':'The production deployment approval requires two reviewers.',
}
queries=[('Germany enterprise warranty','warranty.txt'),('France operating revenue','finance.txt'),('annual leave allowance','holiday.txt'),('encryption key rotation','security.txt'),('Singapore renewal deadline','customer.txt'),('Rotterdam warehouse inventory','inventory.txt'),('service desk priority one','support.txt'),('production deployment approval','engineering.txt')]
with tempfile.TemporaryDirectory() as d:
 root=Path(d);docs=root/'docs';docs.mkdir()
 for name,value in corpus.items():(docs/name).write_text(value)
 with_model=a.AthenaNext(root/'profile',embed_factory=a.TestNoEmbed)
 try:
  key=with_model.connect(str(docs));t=time.perf_counter();with_model.scan();index_ms=(time.perf_counter()-t)*1000
  hits=0;top1=0;latencies=[]
  for q,expected in queries:
   t=time.perf_counter();r=with_model.query(q,[key]);latencies.append((time.perf_counter()-t)*1000)
   files=[Path(s['file']).name for s in r['sources']]
   hits+=expected in files[:8];top1+=bool(files and files[0]==expected)
  negative=not with_model.query('unicornzxy',[key])['sources']
  print(json.dumps({'dataset':'8 synthetic single-document questions; keyword retrieval only','hit_at_8':hits/len(queries),'top1':top1/len(queries),'mean_query_ms':round(sum(latencies)/len(latencies),2),'index_ms':round(index_ms,2),'no_match_abstention':negative,'limitations':'Not representative of production or a competitor/model benchmark.'},indent=2))
 finally:with_model.close()

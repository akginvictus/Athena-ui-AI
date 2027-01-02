"""Offline evaluator for measured, redacted Fold7 latency data; never collects private chats."""
import argparse
import json
import math
import statistics
import unittest
from pathlib import Path

PROMPT = 'Explain TCP in 2 sentences.'
METRICS = ('load_ms', 'prefill_ms', 'ttft_ms', 'total_ms', 'decode_tps', 'input_tokens', 'output_tokens', 'pss_mb', 'thermal_status')


def evaluate(data):
    if data.get('prompt') != PROMPT or data.get('max_tokens') != 64 or data.get('temperature') != 0:
        raise ValueError('Use the controlled 64-token prompt and temperature 0')
    if not all(isinstance(data.get(k), str) and data[k] for k in ('device', 'build', 'model_sha256', 'quantization')):
        raise ValueError('Missing device, build or model identity')
    if len(data['model_sha256']) != 64 or any(c not in '0123456789abcdef' for c in data['model_sha256']):
        raise ValueError('Invalid model checksum')
    groups = {}
    for row in data['samples']:
        key = (row['route'], row['condition'])
        if key[0] not in ('direct', 'embedded', 'ollama') or key[1] not in ('cold_fresh', 'warm_fresh', 'warm_long'):
            raise ValueError('Invalid route/condition')
        if any(isinstance(row.get(k), bool) or not isinstance(row.get(k), (int, float)) or not math.isfinite(row[k]) or row[k]<0 for k in METRICS):
            raise ValueError('Missing or invalid measured metric')
        if row['output_tokens']<=0 or row['decode_tps']<=0 or row['total_ms']<row['ttft_ms']:
            raise ValueError('Invalid timing or empty response')
        groups.setdefault(key, []).append(row)
    required = {(r,c) for r in ('direct','embedded') for c in ('cold_fresh','warm_fresh','warm_long')}
    if any(len(groups.get(k, []))<30 for k in required):
        raise ValueError('At least 30 measurements per direct/embedded condition required')
    def percentile(values, p):
        return sorted(values)[math.ceil(len(values)*p)-1]
    result={}
    for (route,condition),rows in sorted(groups.items()):
        result[f'{route}/{condition}']={'count':len(rows),**{m:{'median':statistics.median([r[m] for r in rows]),'p95':percentile([r[m] for r in rows],.95),'worst':min(r[m] for r in rows) if m=='decode_tps' else max(r[m] for r in rows)} for m in METRICS}}
    warm=groups['embedded','warm_fresh']
    short=[r for r in warm if 50<=r['output_tokens']<=64]
    passed=(all(r['input_tokens']<=128 for r in warm) and percentile([r['ttft_ms'] for r in warm],.95)<=1500 and percentile([r['decode_tps'] for r in warm],.05)>=22 and len(short)>=30 and percentile([r['total_ms'] for r in short],.95)<=5000)
    return {'scope':'submitted physical trace metrics only; trace authenticity and usability require owner verification','warm_embedded_gate':passed,'groups':result}

class Contract(unittest.TestCase):
    def fixture(self):
        return dict(prompt=PROMPT,max_tokens=64,temperature=0,device='test',build='test',model_sha256='a'*64,quantization='test',samples=[dict(route=r,condition=c,load_ms=10,prefill_ms=100,ttft_ms=500,total_ms=3000,decode_tps=25,input_tokens=100,output_tokens=50,pss_mb=500,thermal_status=0) for r in ('direct','embedded') for c in ('cold_fresh','warm_fresh','warm_long') for _ in range(30)])
    def test_gate(self):
        data=self.fixture();self.assertTrue(evaluate(data)['warm_embedded_gate'])
        for row in data['samples']:
            if row['route']=='embedded' and row['condition']=='warm_fresh':row['decode_tps']=15
        self.assertFalse(evaluate(data)['warm_embedded_gate'])
    def test_incomplete(self):
        data=self.fixture();data['samples'].pop()
        with self.assertRaises(ValueError):evaluate(data)
        data=self.fixture();del data['samples'][0]['pss_mb']
        with self.assertRaises(ValueError):evaluate(data)

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('trace',nargs='?',type=Path);parser.add_argument('--self-test',action='store_true');args=parser.parse_args()
    if args.self_test:raise SystemExit(0 if unittest.TextTestRunner().run(unittest.defaultTestLoader.loadTestsFromTestCase(Contract)).wasSuccessful() else 1)
    if not args.trace:parser.error('Provide measured trace JSON, kept on your device')
    try:report=evaluate(json.loads(args.trace.read_text()))
    except (ValueError,TypeError,KeyError,OSError) as exc:parser.error(str(exc))
    print(json.dumps(report,indent=2));raise SystemExit(0 if report['warm_embedded_gate'] else 1)

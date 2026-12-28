"""50 synthetic retrieval checks. No personal data, model, or network."""
import collections, json, pathlib, tempfile
from mobile_gateway import load_core, ROOT

def main():
    core=load_core(ROOT/('Athena.v12.1.py' if (ROOT/'Athena.v12.1.py').is_file() else 'Athena.v12.py'))
    projects=['Orion','Zeus','Mercury','Venus','Neptune','Saturn','Apollo','Atlas','Helios','Gaia']
    scores=collections.defaultdict(lambda:[0,0])
    with tempfile.TemporaryDirectory() as d:
        base=pathlib.Path(d);docs=base/'docs';docs.mkdir()
        engine=core.AthenaNext(base/'profile',embed_factory=core.TestNoEmbed)
        try:
            checks=[]
            for i,name in enumerate(projects):
                facts=[
                    ('budget',f'Project {name} has a budget of {700000+i} euros.'),
                    ('code',f'Project {name} delivery code is {name.upper()}-{100+i}.'),
                    ('timeline',f'Project {name} launches on {10+i} March 2027.'),
                    ('owner',f'Project {name} lead is Person {name}.'),
                    ('requirement',f'Project {name} requires approval form {name}-A.')]
                (docs/f'{name}.txt').write_text('\n'.join(line for _,line in facts))
                for kind,line in facts:
                    prompt={'budget':f'How much is the budget of Project {name}?','code':f'What is the delivery code for Project {name}?','timeline':f'When does Project {name} launch?','owner':f'Who leads Project {name}?','requirement':f'Which approval form is required for Project {name}?'}[kind]
                    checks.append((kind,prompt,line))
            collection=engine.connect(str(docs));engine.scan()
            for kind,prompt,line in checks:
                sources=engine.query(prompt,[collection],10)['sources']
                scores[kind][0]+=int(any(line in x['text'] for x in sources));scores[kind][1]+=1
        finally:engine.close()
    n=sum(v[1] for v in scores.values());hits=sum(v[0] for v in scores.values())
    print(json.dumps({'scope':'synthetic keyword retrieval only, not answer faithfulness','questions':n,'hits':hits,'by_category':dict(scores)},indent=2))
    return int(any(h/t<.9 for h,t in scores.values()))
if __name__=='__main__':raise SystemExit(main())

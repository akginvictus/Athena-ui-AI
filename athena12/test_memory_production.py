"""Check saved-profile capacity, real prompt selection, and preservation of legacy data."""
import pathlib, runpy, subprocess, tempfile, unittest

SOURCE = pathlib.Path(__file__).resolve().parents[1] / 'Athena.v12.7.py'
core = runpy.run_path(str(SOURCE), run_name='athena_candidate')
source = SOURCE.read_text()

class MemoryProduction(unittest.TestCase):
    def test_long_profile_roundtrip_and_existing_version(self):
        profile = {'career': 'é' * 8000, 'ambitions': 'z' * 8000, 'preferences': 'No quotas.', 'enabled': True}
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            saved = core['operate']({'action':'save','version':'','profile':profile}, root)
            self.assertEqual(core['operate']({'action':'context'}, root)['profile'],profile)
            self.assertNotEqual(saved['version'],'')
            with self.assertRaises(core['Conflict']):
                core['operate']({'action':'save','version':'','profile':profile},root)
    def test_oversize_rejected_not_silently_truncated(self):
        with self.assertRaises(ValueError):
            core['validate']({'career':'x'*8001,'ambitions':'','preferences':'','enabled':True})
    def test_existing_short_profile_compatible(self):
        profile={'career':'Founder','ambitions':'Chief of Staff','preferences':'No quota','enabled':True}
        self.assertEqual(core['validate'](profile),profile)
    def test_real_browser_budgeted_profile(self):
        def extract(start,end):
            a=source.index(start);return source[a:source.index(end,a)]
        parts = [extract('const concepts=[','// Vectors are session-only'),extract('function cost(text)','// Use a compact extract'),extract('function addProfile(base','async function currentProfile')]
        code="const assert=require('node:assert/strict');\n"+'\n'.join(parts)+'''
const profile={enabled:true,career:'unrelated '.repeat(350)+' Project Orion budget EUR 23,750 and purple elephant. '+ 'other '.repeat(350),ambitions:'unused '.repeat(1000),preferences:'No quota carrying roles.'};
const before=JSON.stringify(profile),job={};
const prompt=addProfile('policy',profile,'What is Project Orion budget?',job);
assert(prompt.includes('23,750'));assert(prompt.includes('No quota'));assert(job.profileShortened);
assert(prompt.length<3500);assert.equal(JSON.stringify(profile),before);
assert(!addProfile('policy',{...profile,enabled:false},'Orion').includes('23,750'));
'''
        result=subprocess.run(['node','-'],input=code,text=True,capture_output=True,timeout=10)
        self.assertEqual(result.returncode,0,result.stderr)
if __name__=='__main__':unittest.main()

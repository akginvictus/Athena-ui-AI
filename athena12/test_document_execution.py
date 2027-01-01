"""Synthetic fixtures only. Owner Golden Dataset is unchanged."""
import hashlib, importlib.util, io, json, pathlib, tempfile, unittest, shutil, subprocess, os
from contextlib import closing
from PIL import Image,ImageDraw,ImageChops
from reportlab.pdfgen import canvas
from pypdf import PdfReader
ROOT=pathlib.Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('athena_document_execution',ROOT/os.environ.get('ATHENA_TEST_FILE','Athena.v13.3.py'))
a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
class ReceiptTests(unittest.TestCase):
    def setUp(self):
        p=io.BytesIO();c=canvas.Canvas(p,pagesize=(612,792));c.drawString(40,700,'Synthetic form')
        c.acroForm.textfield(name='reference',value='preserve',x=40,y=620,width=150,height=30);c.showPage();c.drawString(40,700,'Unchanged second page');c.save()
        self.pdf=p.getvalue();i=io.BytesIO();im=Image.new('RGB',(100,40),'white');ImageDraw.Draw(im).line((5,30,95,5),fill='black',width=3);im.save(i,'PNG');self.image=i.getvalue()
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=pathlib.Path(self.tmp.name)/'profile'
        self.payload=dict(action='document_sign',cid='testchat1',pos=0,pdf='a'*32,image='b'*32,page=1,rect=[30,580,120,48])
        with closing(a.open_history(self.root)) as db,db:
            db.execute("INSERT INTO chats VALUES('testchat1','Synthetic',1,1)")
            db.execute("INSERT INTO turns VALUES('testchat1',0,'/sign 1 30 580 120 48','','','text',1)")
            for id,name,data in [('a'*32,'test.pdf',self.pdf),('b'*32,'signature.png',self.image)]:
                db.execute('INSERT INTO assets VALUES(?,?,?,?,?,?)',(id,'testchat1',0,json.dumps({'name':name}),data,'{}'))
    def test_real_receipt_download_and_reopen(self):
        r=a.media_api(self.payload,self.root)
        data=a.media_api({'action':'document_output','id':r['id'],'cid':'testchat1'},self.root)
        self.assertEqual(r['sha256'],hashlib.sha256(data).hexdigest())
        self.assertEqual(r['source_sha256'],hashlib.sha256(self.pdf).hexdigest())
        self.assertEqual(PdfReader(io.BytesIO(data)).get_fields()['reference']['/V'],'preserve')
        self.assertEqual(r,a.media_api(self.payload,self.root))
        self.assertEqual(a.history_api({'action':'load'},self.root)['chats'][0]['messages'][1]['artifact'],r)
        with closing(a.open_history(self.root)) as db:
            self.assertEqual(db.execute('SELECT data FROM assets WHERE id=?',('a'*32,)).fetchone()[0],self.pdf)
        with self.assertRaises(a.UserIssue):a.media_api({'action':'document_output','id':r['id'],'cid':'wrongchat'},self.root)
        if shutil.which('pdftoppm'):
            paths=[]
            for name,b in [('before',self.pdf),('after',data)]:
                path=self.root/(name+'.pdf');path.write_bytes(b);dest=self.root/name
                subprocess.run(['pdftoppm','-f','1','-l','1','-r','72','-png','-singlefile',str(path),str(dest)],check=True,capture_output=True)
                paths.append(str(dest)+'.png')
            box=ImageChops.difference(Image.open(paths[0]).convert('RGB'),Image.open(paths[1]).convert('RGB')).getbbox()
            self.assertIsNotNone(box);self.assertGreaterEqual(box[0],30);self.assertGreaterEqual(box[1],580);self.assertLessEqual(box[2],150);self.assertLessEqual(box[3],628)
    def test_bad_placement_and_corrupt_input(self):
        for pdf,image,page,rect in [(self.pdf,self.image,3,[30,580,120,48]),(self.pdf,self.image,1,[600,780,50,50]),(b'not a PDF',self.image,1,[30,580,120,48]),(self.pdf,b'bad image',1,[30,580,120,48])]:
            with self.assertRaises(a.UserIssue):a.sign_document_copy(pdf,image,page,rect)
    def test_unconfirmed_or_cross_chat_inputs_fail_without_receipt(self):
        for patch in [{'cid':'wrongchat'},{'rect':[5,5,50,50]},{'image':'c'*32}]:
            with self.assertRaises(a.UserIssue):a.document_output({**self.payload,**patch},self.root)
        with closing(a.open_history(self.root)) as db:self.assertEqual(db.execute('SELECT COUNT(*) FROM document_outputs').fetchone()[0],0)
    def test_chat_deletion_cascades_and_missing_file_fails(self):
        r=a.document_output(self.payload,self.root)
        a.history_api({'action':'delete','id':'testchat1','rev':1},self.root)
        with self.assertRaises(a.UserIssue):a.media_api({'action':'document_output','id':r['id'],'cid':'testchat1'},self.root)
if __name__=='__main__':unittest.main()

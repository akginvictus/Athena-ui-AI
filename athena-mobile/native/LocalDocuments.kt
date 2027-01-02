package com.akgadvisory.athena_mobile

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.pdf.PdfRenderer
import android.os.Build
import android.os.ParcelFileDescriptor
import android.util.Xml
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import org.xmlpull.v1.XmlPullParser
import java.io.File
import java.util.zip.ZipFile
import kotlin.math.max
import kotlin.math.min

/** Local, bounded parsing. No external URI or network fetching. */
object LocalDocuments {
    private const val MAX_CHARS=250000
    private const val MAX_XML=8*1024*1024
    fun bitmap(file:File):Bitmap {
        require(file.length() in 1..64L*1024*1024)
        val opts=BitmapFactory.Options().apply {inJustDecodeBounds=true}
        BitmapFactory.decodeFile(file.path,opts)
        require(opts.outWidth>0&&opts.outHeight>0){"Invalid image"}
        var sample=1
        while(max(opts.outWidth,opts.outHeight)/sample>1600)sample*=2
        return BitmapFactory.decodeFile(file.path,BitmapFactory.Options().apply{inSampleSize=sample}) ?: error("Invalid image")
    }
    private fun ocr(bitmap:Bitmap):String {
        val recognizer=TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        return try{
            com.google.android.gms.tasks.Tasks.await(recognizer.process(InputImage.fromBitmap(bitmap,0)),45,java.util.concurrent.TimeUnit.SECONDS).text
        }finally{recognizer.close()}
    }
    private fun xml(zip:ZipFile,name:String,handle:(XmlPullParser)->Unit){
        val entry=zip.getEntry(name)?:return
        require(entry.size in 0..MAX_XML.toLong()){"Office XML too large"}
        // Bound actual inflated bytes independently of ZIP metadata.
        val bytes=zip.getInputStream(entry).use{input->
            val out=java.io.ByteArrayOutputStream();val buffer=ByteArray(8192)
            while(true){val n=input.read(buffer);if(n<0)break;require(out.size()+n<=MAX_XML);out.write(buffer,0,n)}
            out.toByteArray()
        }
        val parser=Xml.newPullParser()
        parser.setFeature(XmlPullParser.FEATURE_PROCESS_DOCDECL,false)
        parser.setInput(bytes.inputStream(),null)
        while(parser.eventType!=XmlPullParser.END_DOCUMENT){
            require(parser.eventType!=XmlPullParser.DOCDECL){"External declarations prohibited"}
            handle(parser);parser.next()
        }
    }
    fun extract(file:File,name:String):Map<String,Any> {
        require(file.isFile&&file.length() in 1..64L*1024*1024){"Invalid or oversized attachment"}
        val out=mutableListOf<Map<String,String>>();var count=0;var truncated=false
        fun add(location:String,text:String){
            if(text.isBlank())return
            val remaining=MAX_CHARS-count
            if(remaining<=0){truncated=true;return}
            val value=text.take(remaining)
            if(value.length!=text.length)truncated=true
            out.add(mapOf("location" to location,"text" to value));count+=value.length
        }
        val ext=name.substringAfterLast('.').lowercase(java.util.Locale.ROOT)
        when(ext){
            "txt","md","csv","tsv"->{
                require(file.length()<=2*1024*1024){"Text input exceeds 2 MiB"}
                file.useLines{lines->lines.chunked(30).forEachIndexed{i,rows->add("lines ${i*30+1}–${i*30+rows.size}",rows.joinToString("\n"))}}
            }
            "jpg","jpeg","png","webp"->{val b=bitmap(file);try{add("image OCR",ocr(b))}finally{b.recycle()}}
            "pdf"->{
                ParcelFileDescriptor.open(file,ParcelFileDescriptor.MODE_READ_ONLY).use{fd->
                    PdfRenderer(fd).use{pdf->
                        require(pdf.pageCount<=1000){"PDF exceeds 1,000 pages"}
                        var scanned=0
                        for(i in 0 until pdf.pageCount){
                            if(count>=MAX_CHARS){truncated=true;break}
                            pdf.openPage(i).use{page->
                                var text=if(Build.VERSION.SDK_INT>=35)page.textContents.joinToString("\n"){it.text}else ""
                                if(text.isBlank()){
                                    if(scanned>=100){truncated=true;return@use}
                                    scanned++
                                    val scale=min(2.0,1600.0/max(page.width,page.height))
                                    val b=Bitmap.createBitmap(max(1,(page.width*scale).toInt()),max(1,(page.height*scale).toInt()),Bitmap.Config.ARGB_8888)
                                    try{b.eraseColor(android.graphics.Color.WHITE);page.render(b,null,null,PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY);text=ocr(b)}finally{b.recycle()}
                                }
                                add("page ${i+1}",text)
                            }
                        }
                    }
                }
            }
            "docx"->ZipFile(file).use{zip->
                var paragraph=0;var capture=false;val buf=StringBuilder()
                xml(zip,"word/document.xml"){p->
                    if(p.eventType==XmlPullParser.START_TAG&&p.name=="t")capture=true
                    if(p.eventType==XmlPullParser.TEXT&&capture)buf.append(p.text)
                    if(p.eventType==XmlPullParser.END_TAG&&p.name=="t")capture=false
                    if(p.eventType==XmlPullParser.END_TAG&&p.name=="p"){add("paragraph ${++paragraph}",buf.toString());buf.clear()}
                }
            }
            "xlsx"->ZipFile(file).use{zip->
                val shared=mutableListOf<String>();var capture=false;val value=StringBuilder()
                xml(zip,"xl/sharedStrings.xml"){p->
                    if(p.eventType==XmlPullParser.START_TAG&&p.name=="t")capture=true
                    if(p.eventType==XmlPullParser.TEXT&&capture)value.append(p.text)
                    if(p.eventType==XmlPullParser.END_TAG&&p.name=="t")capture=false
                    if(p.eventType==XmlPullParser.END_TAG&&p.name=="si"){shared.add(value.toString());value.clear()}
                }
                val entries=zip.entries().asSequence().filter{Regex("xl/worksheets/sheet[0-9]+\\.xml").matches(it.name)}.take(100).toList()
                for(entry in entries){
                    var row="";var cell="";var type="";var reading=false;var rowNumber=0;val cells=mutableListOf<String>()
                    xml(zip,entry.name){p->
                        when(p.eventType){
                            XmlPullParser.START_TAG->when(p.name){
                                "row"->{row=p.getAttributeValue(null,"r")?: (++rowNumber).toString();cells.clear()}
                                "c"->{cell=p.getAttributeValue(null,"r")?:"";type=p.getAttributeValue(null,"t")?:"";value.clear()}
                                "v","t"->reading=true
                            }
                            XmlPullParser.TEXT->if(reading)value.append(p.text)
                            XmlPullParser.END_TAG->when(p.name){
                                "v","t"->reading=false
                                "c"->{val raw=value.toString();val decoded=if(type=="s")shared.getOrNull(raw.toIntOrNull()?:-1)?:raw else raw;cells.add("$cell=$decoded")}
                                "row"->add("${entry.name.substringAfterLast('/')} row $row",cells.joinToString(" | "))
                            }
                        }
                    }
                }
            }
            else->error("Unsupported local document format")
        }
        require(out.isNotEmpty()){"No readable text in this document"}
        return mapOf("name" to name,"sections" to out,"truncated" to truncated,"method" to if(ext in listOf("jpg","jpeg","png","webp"))"OCR only" else "Local text extraction; PDF uses OCR when necessary")
    }
}

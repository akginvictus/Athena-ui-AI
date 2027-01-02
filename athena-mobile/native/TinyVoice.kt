package com.akgadvisory.athena_mobile

import android.content.Context
import android.media.AudioRecord
import android.media.AudioFormat
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import org.json.JSONArray
import kotlin.math.sqrt

/** Optional offline ASR. Audio remains in memory, never reaches Android's cloud recognizer. */
object TinyVoice {
    private val worker=Executors.newSingleThreadExecutor()
    private val main=Handler(Looper.getMainLooper())
    private val busy=AtomicBoolean(false)
    private val epoch=AtomicLong()
    private external fun availableNative():Boolean
    private external fun resetNative()
    private external fun cancelNative()
    private external fun transcribe(model:String,vad:String,lang:String,audio:ShortArray):ByteArray?
    val available:Boolean=try{System.loadLibrary("athena_native");availableNative()}catch(_:LinkageError){false}
    private fun root(context:Context)=File(context.noBackupFilesDir,"tinyasr").apply{mkdirs()}
    private fun prefs(context:Context)=context.getSharedPreferences("athena_voice",Context.MODE_PRIVATE)
    private fun language(context:Context)=prefs(context).getString("language","en")?:"en"
    fun enabled(context:Context)=available&&prefs(context).getBoolean("enabled",false)
    fun status(context:Context)=mapOf("available" to available,"enabled" to enabled(context),"language" to language(context),
        "ready" to (File(root(context),language(context)+".tzf").isFile&&File(root(context),"silero_vad.onnx").isFile))
    fun configure(context:Context,args:Map<*,*>,result:MethodChannel.Result){
        if(!available||!busy.compareAndSet(false,true)){result.error("TINYASR","TinyASR unavailable or busy.",null);return}
        worker.execute{
            try{
                val lang=args["language"] as? String?:language(context)
                require(lang in setOf("en","hi","fr"))
                for((key,name,cap) in listOf(Triple("model",lang+".tzf",160L*1024*1024),Triple("vad","silero_vad.onnx",8L*1024*1024))){
                    val path=args[key] as? String?:continue
                    val source=File(path);require(source.isFile&&source.length() in 1L..cap)
                    val temp=File.createTempFile("voice-",".part",root(context))
                    try{source.inputStream().use{input->temp.outputStream().use{out->input.copyTo(out)}};require(temp.length()<=cap);require(temp.renameTo(File(root(context),name)))}
                    finally{temp.delete()}
                }
                val enable=args["enabled"]==true
                if(enable)require(File(root(context),lang+".tzf").isFile&&File(root(context),"silero_vad.onnx").isFile)
                require(prefs(context).edit().putString("language",lang).putBoolean("enabled",enable).commit())
                main.post{result.success(status(context))}
            }catch(_:Exception){main.post{result.error("TINYASR","Select an uncompressed TinyASR .tzf model and Silero VAD .onnx file.",null)}}
            finally{busy.set(false)}
        }
    }
    @Suppress("MissingPermission")
    fun listen(context:Context,result:MethodChannel.Result){
        if(!enabled(context)||!busy.compareAndSet(false,true)){result.error("TINYASR","TinyASR unavailable or busy.",null);return}
        if(status(context)["ready"]!=true){busy.set(false);result.error("TINYASR","Offline model pack missing. Open Settings → Offline speech engine and install the language model and VAD, or select built-in offline voice.",null);return}
        val ticket=epoch.incrementAndGet();resetNative()
        worker.execute{
            var mic:AudioRecord?=null
            try{
                val min=AudioRecord.getMinBufferSize(16000,AudioFormat.CHANNEL_IN_MONO,AudioFormat.ENCODING_PCM_16BIT)
                require(min>0)
                mic=AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION,16000,AudioFormat.CHANNEL_IN_MONO,AudioFormat.ENCODING_PCM_16BIT,maxOf(min,6400))
                require(mic.state==AudioRecord.STATE_INITIALIZED)
                val audio=ShortArray(480000);val chunk=ShortArray(320);var count=0;var lastSound=0;var spoke=false
                if(ticket==epoch.get())mic.startRecording()
                while(ticket==epoch.get()&&count+chunk.size<=audio.size){
                    val n=mic.read(chunk,0,chunk.size);require(n>0)
                    chunk.copyInto(audio,count,0,n);count+=n
                    val rms=sqrt((0 until n).sumOf{chunk[it].toDouble()*chunk[it]}/n)
                    if(rms>400){spoke=true;lastSound=count}
                    if(spoke&&count-lastSound>19200||!spoke&&count>160000)break
                }
                mic.release();mic=null
                val text=if(ticket!=epoch.get()||!spoke)null else {
                    val lang=language(context)
                    val raw=transcribe(File(root(context),lang+".tzf").absolutePath,File(root(context),"silero_vad.onnx").absolutePath,lang,audio.copyOf(count))
                    if(ticket==epoch.get()){
                        require(raw!=null)
                        raw.toString(Charsets.UTF_8).lineSequence().filter{it.isNotBlank()}.flatMap{line->
                            val rows=JSONArray(line);(0 until rows.length()).asSequence().map{rows.getJSONObject(it).getString("text")}
                        }.joinToString(" ").trim()
                    }else null
                }
                main.post{result.success(if(ticket==epoch.get())text else null)}
            }catch(_:Exception){main.post{if(ticket==epoch.get())result.error("TINYASR","Offline transcription failed. Re-select the matching language and VAD files in Settings → Offline speech engine, or try built-in offline voice.",null)else result.success(null)}}
            finally{mic?.release();busy.set(false)}
        }
    }
    fun cancel(){epoch.incrementAndGet();if(available)cancelNative()}
}

package com.akgadvisory.athena_mobile

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/** Single owned local CPU worker. App-private models, no shell/server/cloud. */
object NativeRuntime {
    private val worker=Executors.newSingleThreadScheduledExecutor()
    private val main=Handler(Looper.getMainLooper())
    private val busy=AtomicBoolean(false)
    private var idle:java.util.concurrent.ScheduledFuture<*>?=null
    private var stream:((ByteArray)->Unit)?=null
    val available:Boolean=try{System.loadLibrary("athena_native");true}catch(_:LinkageError){false}
    external fun reset()
    external fun cancelNative()
    external fun unload()
    private external fun clearNativeCache()
    fun clearCache(){if(available)worker.execute{clearNativeCache()}}
    external fun generate(path:String,roles:Array<ByteArray>,contents:Array<ByteArray>,limit:Int,threads:Int,keep:Boolean,scope:String):LongArray
    @Suppress("unused") fun emit(bytes:ByteArray){stream?.invoke(bytes)}
    private fun root(context:Context)=File(context.noBackupFilesDir,"models").apply{mkdirs()}
    fun catalog(context:Context):List<Map<String,Any>> = if(!available) emptyList() else
        root(context).listFiles()?.filter{it.isFile&&it.name.endsWith(".gguf")&&it.length()>4}?.sortedBy{it.length()}?.map{mapOf("id" to it.name,"size" to it.length())}?:emptyList()
    fun importModel(context:Context,uri:Uri,result:MethodChannel.Result){
        if(!available||!busy.compareAndSet(false,true)){result.error("NATIVE","Native runtime unavailable or busy.",null);return}
        worker.execute{
            var temp:File?=null
            try{
                val dir=root(context)
                val display=context.contentResolver.query(uri,arrayOf(OpenableColumns.DISPLAY_NAME,OpenableColumns.SIZE),null,null,null)?.use{
                    require(it.moveToFirst());val size=if(it.isNull(1)) -1L else it.getLong(1)
                    require(size<=5L*1024*1024*1024 && (size<0||size+128L*1024*1024<dir.usableSpace));it.getString(0)
                }?:error("Missing file metadata")
                require(display.endsWith(".gguf",true))
                val id=java.util.UUID.randomUUID().toString().take(8)+"-"+display.substringBeforeLast('.').replace(Regex("[^A-Za-z0-9._-]"),"_").take(100)+".gguf"
                temp=File.createTempFile("import-", ".part",dir)
                var size=0L
                val source=context.contentResolver.openInputStream(uri)?:error("Cannot read model")
                source.use{input->temp!!.outputStream().use{output->
                    val magic=ByteArray(4);var read=0
                    while(read<4){val n=input.read(magic,read,4-read);require(n>0);read+=n}
                    require(magic.contentEquals(byteArrayOf(71,71,85,70)))
                    output.write(magic);size=4
                    val buffer=ByteArray(1024*1024)
                    while(true){val n=input.read(buffer);if(n<0)break;if(n==0)continue;size+=n;require(size<=5L*1024*1024*1024);output.write(buffer,0,n)}
                }}
                require(size>1024)
                val destination=File(dir,id);require(temp!!.renameTo(destination))
                main.post{result.success(id)}
            }catch(_:Exception){main.post{result.error("NATIVE_IMPORT","Select a readable GGUF under 5 GiB with enough free storage.",null)}}
            finally{temp?.delete();busy.set(false)}
        }
    }
    fun answer(context:Context,args:Map<*,*>,channel:MethodChannel,result:MethodChannel.Result){
        if(!available||!busy.compareAndSet(false,true)){result.error("NATIVE","Native runtime unavailable or busy.",null);return}
        val id=args["id"] as? String
        val rows=args["messages"] as? List<*>
        val request=args["request"] as? String
        val file=File(root(context),id?:"invalid")
        if(id==null||!id.matches(Regex("[A-Za-z0-9._-]{1,140}\\.gguf"))||!file.isFile||rows==null||rows.size !in 1..128||request==null){
            busy.set(false);result.error("NATIVE","Model or context unavailable.",null);return
        }
        idle?.cancel(false);reset()
        worker.execute{
            try{
                val roles=rows.map{((it as Map<*,*>)["role"] as String).also{r->require(r in setOf("system","user","assistant"))}.toByteArray()}.toTypedArray()
                val contents=rows.map{((it as Map<*,*>)["content"] as String).toByteArray()}.toTypedArray()
                require(contents.sumOf{it.size}<=12000)
                val am=context.getSystemService(android.app.ActivityManager::class.java)
                val memory=android.app.ActivityManager.MemoryInfo().also{am.getMemoryInfo(it)}
                // Conservative guard: avoid loading a model larger than available RAM headroom.
                require(!memory.lowMemory&&file.length()<memory.totalMem/2)
                val power=context.getSystemService(android.os.PowerManager::class.java)
                val thermalBefore=if(android.os.Build.VERSION.SDK_INT>=29)power.currentThermalStatus else null
                if(thermalBefore!=null&&thermalBefore>=android.os.PowerManager.THERMAL_STATUS_SEVERE){
                    main.post{result.error("NATIVE_THERMAL","Phone is too hot for local model generation. Let it cool first.",null)}
                    return@execute
                }
                val pssBefore=android.os.Debug.getPss()
                stream={bytes->main.post{channel.invokeMethod("delta",mapOf("request" to request,"bytes" to bytes))}}
                val stats=generate(file.absolutePath,roles,contents,(args["limit"] as? Int?:256).coerceIn(1,512),minOf(4,Runtime.getRuntime().availableProcessors()),args["keep"]==true,(args["scope"] as? String)?.takeIf{it.length in 1..128}?:"")
                val report=mutableMapOf<String,Long>("load_duration" to stats[0],"prompt_eval_duration" to stats[1],"eval_duration" to stats[2],"prompt_eval_count" to stats[3],"eval_count" to stats[4],"first_token_ns" to stats[5],"total_duration" to stats[6],"cached_prompt_tokens" to stats[7],"requested_offload_layers" to stats[8],"appPssBeforeKiB" to pssBefore,"appPssAfterKiB" to android.os.Debug.getPss())
                if(android.os.Build.VERSION.SDK_INT>=29&&thermalBefore!=null){
                    report["thermalBefore"]=thermalBefore.toLong()
                    report["thermalAfter"]=power.currentThermalStatus.toLong()
                }
                main.post{result.success(report)}
            }catch(_:Exception){main.post{result.error("NATIVE","Native inference failed or cancelled. Try a smaller instruct GGUF; your request is preserved.",null)}}
            finally{stream=null;idle=worker.schedule({unload()},5,TimeUnit.MINUTES);busy.set(false)}
        }
    }
    fun cancel(){if(available)cancelNative()}
    fun releaseWhenIdle(){if(available&&!busy.get()){idle?.cancel(false);worker.execute{if(!busy.get())unload()}}}
}

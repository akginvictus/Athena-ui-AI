package com.akgadvisory.athena_mobile

import android.Manifest
import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.speech.SpeechRecognizer
import android.speech.RecognizerIntent
import android.speech.RecognitionListener
import android.os.Bundle
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.TextToSpeech
import java.util.Locale
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.google.mlkit.genai.prompt.Generation
import com.google.mlkit.genai.prompt.GenerateContentRequest
import com.google.mlkit.genai.prompt.ImagePart
import com.google.mlkit.genai.prompt.TextPart
import com.google.mlkit.genai.common.FeatureStatus
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.collect
import org.json.JSONArray
import org.json.JSONObject
import java.security.KeyStore
import java.util.Calendar
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

object Vault {
    private const val ALIAS = "athena_mobile_v1"
    @Synchronized private fun key(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
            generateKey()
        }
    }
    fun get(c: Context, name: String): String? {
        val raw = c.getSharedPreferences("athena_vault", Context.MODE_PRIVATE).getString(name, null) ?: return null
        val data = Base64.decode(raw, Base64.NO_WRAP)
        require(data.size > 12)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, data.copyOfRange(0,12)))
        cipher.updateAAD(name.toByteArray(Charsets.UTF_8))
        return String(cipher.doFinal(data.copyOfRange(12,data.size)), Charsets.UTF_8)
    }
    fun put(c: Context, name: String, text: String?) {
        val editor = c.getSharedPreferences("athena_vault", Context.MODE_PRIVATE).edit()
        if (text == null) editor.remove(name) else {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE,key())
            cipher.updateAAD(name.toByteArray(Charsets.UTF_8))
            editor.putString(name,Base64.encodeToString(cipher.iv+cipher.doFinal(text.toByteArray(Charsets.UTF_8)),Base64.NO_WRAP))
        }
        check(editor.commit())
    }
}
object Tasks {
    const val CHANNEL="athena_reminders"
    private const val STORE="tasks"
    @Synchronized fun list(c:Context): JSONArray = JSONArray(Vault.get(c,STORE) ?: "[]")
    private fun pending(c:Context,id:String): PendingIntent {
        val intent=Intent(c,ReminderReceiver::class.java).apply { action="com.akgadvisory.athena.REMIND";data=Uri.parse("athena://reminder/$id");putExtra("id",id) }
        return PendingIntent.getBroadcast(c,0,intent,PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }
    fun exactAllowed(c:Context):Boolean = Build.VERSION.SDK_INT<31 || c.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()
    fun notificationsAllowed(c:Context):Boolean = c.getSystemService(NotificationManager::class.java).areNotificationsEnabled() && (Build.VERSION.SDK_INT<33 || c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)==PackageManager.PERMISSION_GRANTED)
    private fun arm(c:Context,t:JSONObject):Boolean {
        val mgr=c.getSystemService(AlarmManager::class.java); val p=pending(c,t.getString("id"))
        val time=t.getLong("time").coerceAtLeast(System.currentTimeMillis()+250)
        if(exactAllowed(c)) {
            try { mgr.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time,p); return true } catch(_:SecurityException) {}
        }
        mgr.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time,p);return false
    }
    @Synchronized fun schedule(c:Context,id:String,title:String,time:Long,daily:Boolean):String {
        require(id.matches(Regex("[a-f0-9]{32}")) && title.trim().isNotEmpty() && title.length<=200 && time>System.currentTimeMillis())
        val old=list(c);require(old.length()<100)
        val task=JSONObject().put("id",id).put("title",title).put("time",time).put("daily",daily).put("exact",false)
        val next=JSONArray();for(i in 0 until old.length()){val t=old.getJSONObject(i);if(t.getString("id")!=id)next.put(t)}
        next.put(task);Vault.put(c,STORE,next.toString())
        val exact=try { arm(c,task) } catch(e:Exception) { delete(c,id);throw e }
        task.put("exact",exact);Vault.put(c,STORE,next.toString())
        return if(!notificationsAllowed(c)) "Saved. Enable notifications to receive reminders." else if(exact) "Reminder scheduled" else "Reminder saved (approximate). Enable exact alarms for precise timing."
    }
    @Synchronized fun delete(c:Context,id:String) {
        val old=list(c);val next=JSONArray()
        for(i in 0 until old.length()){val t=old.getJSONObject(i);if(t.getString("id")!=id)next.put(t)}
        Vault.put(c,STORE,next.toString());c.getSystemService(AlarmManager::class.java).cancel(pending(c,id))
    }
    @Synchronized fun reschedule(c:Context) {
        val old=list(c)
        for(i in 0 until old.length()){val t=old.getJSONObject(i);t.put("exact",arm(c,t))}
        Vault.put(c,STORE,old.toString())
    }
    @Synchronized fun fire(c:Context,id:String) {
        val old=list(c);val next=JSONArray();var found:JSONObject?=null
        for(i in 0 until old.length()){val t=old.getJSONObject(i);if(t.getString("id")==id)found=t else next.put(t)}
        val task=found ?: return
        if(task.getLong("time")>System.currentTimeMillis()+1000) {arm(c,task);return}
        if(task.getBoolean("daily")){
            val cal=Calendar.getInstance().apply{timeInMillis=task.getLong("time")}
            do{cal.add(Calendar.DAY_OF_YEAR,1)}while(cal.timeInMillis<=System.currentTimeMillis())
            task.put("time",cal.timeInMillis);task.put("exact",arm(c,task));next.put(task)
        }
        Vault.put(c,STORE,next.toString())
        val mgr=c.getSystemService(NotificationManager::class.java)
        mgr.createNotificationChannel(NotificationChannel(CHANNEL,"Athena reminders",NotificationManager.IMPORTANCE_HIGH))
        if(!notificationsAllowed(c))return
        val launch=PendingIntent.getActivity(c,0,Intent(c,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val public=Notification.Builder(c,CHANNEL).setSmallIcon(android.R.drawable.ic_dialog_info).setContentTitle("Athena reminder").build()
        val notice=Notification.Builder(c,CHANNEL).setSmallIcon(android.R.drawable.ic_dialog_info).setContentTitle("Athena reminder").setContentText(task.getString("title")).setVisibility(Notification.VISIBILITY_PRIVATE).setPublicVersion(public).setContentIntent(launch).setAutoCancel(true).build()
        mgr.notify(id,0,notice)
    }
}
class ReminderReceiver: BroadcastReceiver() {
    override fun onReceive(c:Context,intent:Intent) {
        try {
            when(intent.action){
                "com.akgadvisory.athena.REMIND" -> intent.getStringExtra("id")?.let{ Tasks.fire(c,it) }
                Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED, "android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED" -> Tasks.reschedule(c)
            }
        } catch (_:Exception) { /* unavailable credential storage: app refreshes alarms on launch */ }
    }
}
class MainActivity: FlutterActivity() {
    private var modelPicker:MethodChannel.Result?=null
    private var memoryPicker:MethodChannel.Result?=null
    private var memoryFolder=false
    private fun pickMemory(folder:Boolean,result:MethodChannel.Result){
        if(memoryPicker!=null){result.error("MEMORY","Another source is being selected.",null);return}
        memoryPicker=result;memoryFolder=folder
        try{
            val intent=if(folder) Intent(Intent.ACTION_OPEN_DOCUMENT_TREE) else Intent(Intent.ACTION_OPEN_DOCUMENT).apply{addCategory(Intent.CATEGORY_OPENABLE);type="*/*"}
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            startActivityForResult(intent,7011)
        }catch(e:Exception){memoryPicker=null;result.error("MEMORY","Could not open Android file picker.",null)}
    }
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
        super.onActivityResult(requestCode,resultCode,data)
        if(requestCode==7012){
            val result=modelPicker?:return;modelPicker=null
            val uri=data?.data
            if(resultCode!=RESULT_OK||uri==null)result.success(null)
            else NativeRuntime.importModel(applicationContext,uri,result)
            return
        }
        if(requestCode!=7011)return
        val result=memoryPicker?:return
        memoryPicker=null
        val uri=data?.data
        if(resultCode!=RESULT_OK||uri==null){result.success(null);return}
        val folder=memoryFolder
        nanoScope.launch {
            try{result.success(withContext(Dispatchers.IO){readMemory(uri,folder)})}
            catch(e:Exception){result.error("MEMORY","Source could not be imported. Existing memory was not changed.",null)}
        }
    }
    private fun readMemory(uri:Uri,folder:Boolean):Map<String,Any>{
        val nameCol=android.provider.DocumentsContract.Document.COLUMN_DISPLAY_NAME
        val mimeCol=android.provider.DocumentsContract.Document.COLUMN_MIME_TYPE
        val idCol=android.provider.DocumentsContract.Document.COLUMN_DOCUMENT_ID
        val tree=if(folder)android.provider.DocumentsContract.getTreeDocumentId(uri) else null
        val root=if(tree!=null)android.provider.DocumentsContract.buildDocumentUriUsingTree(uri,tree) else uri
        fun label(u:Uri):String=contentResolver.query(u,arrayOf(nameCol),null,null,null)?.use{if(it.moveToFirst())it.getString(0) else null}?.take(160)?:"Selected source"
        val name=label(root)
        val docs=mutableListOf<Map<String,Any>>()
        var chars=0;var totalBytes=0L;var skipped=0;var visited=0;var limited=false
        val supported=setOf("pdf","docx","xlsx","txt","md","csv","tsv","jpg","jpeg","png","webp")
        fun add(u:Uri,filename:String,relative:String){
            if(filename.substringAfterLast('.').lowercase(Locale.ROOT) !in supported){skipped++;return}
            if(docs.size>=24||chars>=360000||totalBytes>=128L*1024*1024){limited=true;return}
            val temp=java.io.File.createTempFile("memory-", ".tmp",cacheDir)
            try{
                contentResolver.openInputStream(u)?.use{input->temp.outputStream().use{output->
                    val buf=ByteArray(65536);var count=0L
                    while(true){val n=input.read(buf);if(n<0)break;count+=n;totalBytes+=n;require(count<=64L*1024*1024&&totalBytes<=128L*1024*1024);output.write(buf,0,n)}
                }}?:error("Unreadable file")
                val extracted=LocalDocuments.extract(temp,filename)
                val sections=mutableListOf<Map<String,String>>()
                for(row in extracted["sections"] as List<*>){
                    val item=row as Map<*,*>;val text=item["text"] as String
                    val remaining=360000-chars
                    if(remaining<=0){limited=true;break}
                    val kept=text.take(remaining);if(kept.length!=text.length)limited=true
                    sections.add(mapOf("location" to (item["location"] as String).take(160),"text" to kept));chars+=kept.length
                }
                if(sections.isNotEmpty())docs.add(mapOf("name" to relative.take(240),"sections" to sections,"truncated" to (extracted["truncated"]==true||limited)))
            }catch(e:Exception){skipped++}
            finally{temp.delete()}
        }
        fun walk(id:String,prefix:String,depth:Int){
            if(depth>12){limited=true;return}
            val children=android.provider.DocumentsContract.buildChildDocumentsUriUsingTree(uri,id)
            contentResolver.query(children,arrayOf(idCol,nameCol,mimeCol),null,null,null)?.use{c->
                while(c.moveToNext()){
                    if(++visited>1000||docs.size>=24||chars>=360000||totalBytes>=128L*1024*1024){limited=true;break}
                    val child=c.getString(0);val file=c.getString(1)?:continue
                    if(file.startsWith("."))continue
                    val path=if(prefix.isEmpty())file else "$prefix/$file"
                    if(c.getString(2)==android.provider.DocumentsContract.Document.MIME_TYPE_DIR)walk(child,path,depth+1)
                    else add(android.provider.DocumentsContract.buildDocumentUriUsingTree(uri,child),file,path)
                }
            }?:error("Could not read folder")
        }
        if(folder)walk(tree!!,"",0) else add(root,name,name)
        require(docs.isNotEmpty()){"No supported readable files"}
        val id=java.security.MessageDigest.getInstance("SHA-256").digest(uri.toString().toByteArray()).joinToString(""){"%02x".format(it.toInt() and 255)}
        return mapOf("id" to id,"name" to name,"kind" to if(folder)"folder" else "file","documents" to docs,"skipped" to skipped,"limited" to limited,"updated" to System.currentTimeMillis())
    }

    private var speech:SpeechRecognizer?=null
    private var speechResult:MethodChannel.Result?=null
    private var tts:TextToSpeech?=null
    private var ttsReady=false
    private fun dictation(result:MethodChannel.Result){
        if(checkSelfPermission(Manifest.permission.RECORD_AUDIO)!=PackageManager.PERMISSION_GRANTED){requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO),201);result.error("VOICE","Grant microphone permission and tap again.",null);return}
        if(TinyVoice.enabled(this)){TinyVoice.listen(applicationContext,result);return}
        if(Build.VERSION.SDK_INT<31||!SpeechRecognizer.isOnDeviceRecognitionAvailable(this)){result.error("VOICE","Offline speech recognition unavailable.",null);return}
        if(speechResult!=null){result.error("VOICE","Already listening.",null);return}
        speechResult=result
        speech=SpeechRecognizer.createOnDeviceSpeechRecognizer(this).apply{
            setRecognitionListener(object:RecognitionListener{
                override fun onReadyForSpeech(p:Bundle?){}
                override fun onBeginningOfSpeech(){}
                override fun onRmsChanged(r:Float){}
                override fun onBufferReceived(b:ByteArray?){}
                override fun onEndOfSpeech(){}
                override fun onError(e:Int){if(speechResult!==result)return;speechResult?.error("VOICE","Offline speech recognition failed ($e).",null);speechResult=null;speech?.destroy();speech=null}
                override fun onResults(b:Bundle?){if(speechResult!==result)return;speechResult?.success(b?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull());speechResult=null;speech?.destroy();speech=null}
                override fun onPartialResults(b:Bundle?){}
                override fun onEvent(t:Int,b:Bundle?){}
            })
            startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM).putExtra(RecognizerIntent.EXTRA_LANGUAGE,"en-GB").putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE,true))
        }
    }
    private var voiceEpoch=0
    private var pendingSpeech: String?=null
    private var playbackError: String?=null
    private val voicePrefs by lazy { getSharedPreferences("athena_offline_voice", MODE_PRIVATE) }
    private fun offlineVoices(engine:TextToSpeech)=engine.voices.orEmpty().filter{
        it.locale.language=="en" && it.locale.country=="GB" && !it.isNetworkConnectionRequired && !it.features.orEmpty().contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED)
    }.sortedWith(compareByDescending<android.speech.tts.Voice>{it.name.contains("female",true)}.thenBy{it.name})
    private fun withVoice(result:MethodChannel.Result, action:(TextToSpeech)->Unit){
        if(ttsReady && tts!=null){action(tts!!);return}
        if(tts!=null){result.error("VOICE","Voice engine is starting. Retry shortly.",null);return}
        tts=TextToSpeech(this){status->
            android.os.Handler(mainLooper).post {
                val engine=tts
                if(status!=TextToSpeech.SUCCESS||engine==null){engine?.shutdown();tts=null;result.error("VOICE","Offline speech engine unavailable.",null);return@post}
                ttsReady=true
                engine.setOnUtteranceProgressListener(object:UtteranceProgressListener(){
                    override fun onStart(id:String?){}
                    override fun onDone(id:String?){finish(id,null)}
                    override fun onError(id:String?){finish(id,"Speech playback failed.")}
                    override fun onStop(id:String?,interrupted:Boolean){finish(id,null)}
                    private fun finish(id:String?,error:String?){runOnUiThread{if(id!=null&&pendingSpeech==id){pendingSpeech=null;playbackError=error}}}
                })
                action(engine)
            }
        }
    }
    private fun say(text:String,result:MethodChannel.Result){
        val epoch=++voiceEpoch
        withVoice(result){engine->
            if(epoch!=voiceEpoch){result.success(null);return@withVoice}
            val voices=offlineVoices(engine)
            val selected=voicePrefs.getString("voice",null)
            val voice=if(selected==null)voices.firstOrNull() else voices.find{it.name==selected}
            if(voice==null){result.error("VOICE","Select an installed offline English (UK) voice in Settings.",null);return@withVoice}
            if(engine.setVoice(voice)!=TextToSpeech.SUCCESS){result.error("VOICE","Offline British English voice could not be selected.",null);return@withVoice}
            engine.setSpeechRate(.92f)
            val id="athena-$epoch";pendingSpeech=id;playbackError=null
            if(engine.speak(text.take(3800),TextToSpeech.QUEUE_FLUSH,null,id)!=TextToSpeech.SUCCESS){pendingSpeech=null;result.error("VOICE","Speech playback failed.",null)}else result.success(voice.name)
        }
    }
    private val nanoScope=CoroutineScope(SupervisorJob()+Dispatchers.Main.immediate)
    private val nanoClient=lazy { Generation.getClient() }
    private var nanoJob: Job?=null
    private fun nanoStatusValue(status:Int):String=when(status){
        FeatureStatus.AVAILABLE -> "available"
        FeatureStatus.DOWNLOADABLE -> "downloadable"
        FeatureStatus.DOWNLOADING -> "downloading"
        else -> "unavailable"
    }
    private fun nanoAction(action:String,prompt:String?,result:MethodChannel.Result,imagePath:String?=null){
        if(nanoJob?.isActive==true){result.error("NANO_BUSY","Gemini Nano is busy.",null);return}
        nanoJob=nanoScope.launch{
            try{
                val client=nanoClient.value
                val value=withTimeout(if(action=="nanoDownload")600000L else 180000L){
                    when(action){
                        "nanoStatus" -> nanoStatusValue(client.checkStatus())
                        "nanoDownload" -> {
                            if(client.checkStatus()==FeatureStatus.DOWNLOADABLE)client.download().collect{}
                            nanoStatusValue(client.checkStatus())
                        }
                        "nanoAnswer","nanoVision" -> {
                            val text=prompt ?: error("No prompt")
                            require(text.isNotBlank()&&text.length<=6000)
                            if(client.checkStatus()!=FeatureStatus.AVAILABLE)error("Gemini Nano model is not available.")
                            val answer=if(action=="nanoVision"){
                                val bitmap=withContext(Dispatchers.IO){LocalDocuments.bitmap(java.io.File(imagePath?:error("No image")))}
                                try{client.generateContent(GenerateContentRequest.builder(ImagePart(bitmap),TextPart(text)).build()).candidates.firstOrNull()?.text}finally{bitmap.recycle()}
                            }else client.generateContent(text).candidates.firstOrNull()?.text
                            if(answer.isNullOrBlank())error("Gemini Nano returned no answer.")
                            answer
                        }
                        else -> error("Unsupported action.")
                    }
                }
                result.success(value)
            }catch(e:CancellationException){result.error("NANO_STOPPED","Gemini Nano request stopped.",null)}
            catch(_:Exception){result.error("NANO_UNAVAILABLE","Gemini Nano unavailable; check device, AICore and model download.",null)}
        }
    }
    override fun onStop(){
        NativeRuntime.clearCache();TinyVoice.cancel();voiceEpoch++;pendingSpeech=null;playbackError=null;tts?.stop()
        val pending=speechResult;speechResult=null
        speech?.cancel();speech?.destroy();speech=null;pending?.success(null)
        super.onStop()
    }
    override fun onTrimMemory(level:Int){super.onTrimMemory(level);if(level>=20)NativeRuntime.releaseWhenIdle()}
    override fun onDestroy(){voiceEpoch++;pendingSpeech=null;TinyVoice.cancel();NativeRuntime.cancel();NativeRuntime.releaseWhenIdle();speechResult?.error("VOICE","Stopped",null);speechResult=null;speech?.destroy();tts?.shutdown();nanoScope.cancel();if(nanoClient.isInitialized())nanoClient.value.close();super.onDestroy()}

    override fun onResume(){super.onResume();try{Tasks.reschedule(this)}catch(_:Exception){}}
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val inference=MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"athena/inference")
        inference.setMethodCallHandler { call,result ->
            when(call.method){
                "catalog" -> result.success(NativeRuntime.catalog(this))
                "available" -> result.success(NativeRuntime.available)
                "modelPage" -> try{startActivity(Intent(Intent.ACTION_VIEW,Uri.parse("https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/tree/main")));result.success(null)}
                    catch(_:Exception){result.error("NATIVE","No browser available.",null)}
                "import" -> {
                    if(modelPicker!=null||!NativeRuntime.available){result.error("NATIVE","Model picker unavailable.",null)}
                    else try{modelPicker=result;startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply{addCategory(Intent.CATEGORY_OPENABLE);type="*/*";addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)},7012)}
                    catch(_:Exception){modelPicker=null;result.error("NATIVE","Could not open file picker.",null)}
                }
                "answer" -> NativeRuntime.answer(applicationContext,call.arguments as Map<*,*>,inference,result)
                "cancel" -> {NativeRuntime.cancel();result.success(null)}
                "clearCache" -> {NativeRuntime.clearCache();result.success(null)}
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"athena/local").setMethodCallHandler { call,result ->
            try{
                when(call.method){
                    "nanoStatus","nanoDownload","nanoAnswer" -> nanoAction(call.method,call.arguments as? String,result)
                    "nanoVision" -> nanoAction(call.method,call.argument<String>("prompt"),result,call.argument<String>("path"))
                    "pickMemory" -> pickMemory(call.arguments==true,result)
                    "extractDocument" -> {
                        val path=call.argument<String>("path")!!;val name=call.argument<String>("name")!!
                        nanoScope.launch {
                            try{val data=withContext(Dispatchers.IO){LocalDocuments.extract(java.io.File(path),name)};result.success(data)}
                            catch(e:Exception){result.error("DOCUMENT","Local extraction failed: "+(e.message?: "unsupported or corrupted file").take(200),null)}
                        }
                    }
                    "nanoCancel" -> {nanoJob?.cancel();result.success(null)}
                    "pairReady" -> result.success(getSystemService(KeyguardManager::class.java).isDeviceSecure)
                    "encryptWorkspace" -> {
                        val raw=call.argument<String>("workspace")!!;val password=call.argument<String>("password")!!
                        nanoScope.launch {try{result.success(withContext(Dispatchers.IO){WorkspaceBackup.encrypt(raw,password)})}catch(_:Exception){result.error("BACKUP","Could not encrypt backup",null)}}
                    }
                    "decryptWorkspace" -> {
                        val path=call.argument<String>("path")!!;val password=call.argument<String>("password")!!
                        nanoScope.launch {try{result.success(withContext(Dispatchers.IO){WorkspaceBackup.decrypt(java.io.File(path),password)})}catch(_:Exception){result.error("BACKUP","Wrong password, damaged archive or unsupported backup",null)}}
                    }
                    "loadWorkspace" -> result.success(Vault.get(this,"workspace"))
                    "storeWorkspace" -> { val data=call.arguments as String;require(data.length<=1500000);Vault.put(this,"workspace",data);result.success(null) }
                    "tinyVoiceStatus" -> result.success(TinyVoice.status(applicationContext))
                    "tinyVoiceConfigure" -> TinyVoice.configure(applicationContext,call.arguments as Map<*,*>,result)
                    "listen" -> dictation(result)
                    "speak" -> say(call.arguments as String,result)
                    "voicePlaying" -> {val error=playbackError;if(error!=null){playbackError=null;result.error("VOICE",error,null)}else result.success(pendingSpeech!=null)}
                    "offlineVoices" -> withVoice(result){engine->result.success(offlineVoices(engine).map{it.name})}
                    "selectOfflineVoice" -> withVoice(result){engine->val name=call.arguments as String;if(offlineVoices(engine).none{it.name==name})result.error("VOICE","Voice no longer installed.",null)else{voicePrefs.edit().putString("voice",name).apply();result.success(null)}}
                    "stopVoice" -> {TinyVoice.cancel();voiceEpoch++;pendingSpeech=null;playbackError=null;tts?.stop();val pending=speechResult;speechResult=null;speech?.cancel();speech?.destroy();speech=null;pending?.success(null);result.success(null)}
                    "loadWebKey" -> result.success(Vault.get(this,"webKey"))
                    "storeWebKey" -> { val k=call.arguments as String;require(k.length<=256 && !k.contains('\n') && !k.contains('\r'));Vault.put(this,"webKey",if(k.isEmpty()) null else k);result.success(null) }
                    "loadPair" -> result.success(Vault.get(this,"pair"))
                    "storePair" -> {
                        if(!getSystemService(KeyguardManager::class.java).isDeviceSecure) error("Set a device PIN or password before pairing.")
                        Vault.put(this,"pair",call.arguments as String);result.success(null)
                    }
                    "clearPair" -> {Vault.put(this,"pair",null);result.success(null)}
                    "tasks" -> result.success(Tasks.list(this).toString())
                    "copy" -> {getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("Athena",call.arguments as String));result.success(null)}
                    "schedule" -> result.success(Tasks.schedule(this,call.argument<String>("id")!!,call.argument<String>("title")!!,call.argument<Number>("time")!!.toLong(),call.argument<Boolean>("daily")!!))
                    "deleteTask" -> {Tasks.delete(this,call.arguments as String);result.success(null)}
                    "notificationSettings" -> {
                        if(Build.VERSION.SDK_INT>=33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED) requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS),200)
                        else if(Build.VERSION.SDK_INT>=31&&!Tasks.exactAllowed(this))startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,Uri.parse("package:$packageName")))
                        else startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE,packageName))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }catch(e:Exception){result.error("ATHENA_LOCAL",e.message?:"Local action failed",null)}
        }
    }
}


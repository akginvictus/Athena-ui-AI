import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'gateway.dart';
import 'reminder_parser.dart';
import 'phone_model.dart';
import 'studio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

void main() => runApp(const AthenaApp());
class AthenaApp extends StatelessWidget {
  const AthenaApp({super.key});
  ThemeData theme(Brightness b) => ThemeData(useMaterial3: true, brightness: b,
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff5264b5), brightness: b),
    scaffoldBackgroundColor: b == Brightness.dark ? const Color(0xff121619) : const Color(0xfff8f9fc),
    inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(20))));
  @override Widget build(BuildContext context) => MaterialApp(debugShowCheckedModeBanner: false, title: 'Athena',
    theme: theme(Brightness.light), darkTheme: theme(Brightness.dark), home: const AthenaStartup());
}
/// The canonical logo is also used for the launcher and native launch screen.
class AthenaStartup extends StatefulWidget {
  const AthenaStartup({super.key});
  @override State<AthenaStartup> createState()=>_AthenaStartupState();
}
class _AthenaStartupState extends State<AthenaStartup>{
  bool ready=false;
  @override Widget build(BuildContext context){
    if(ready)return const Workspace();
    if(MediaQuery.disableAnimationsOf(context))return const Workspace();
    return Scaffold(body:Center(child:TweenAnimationBuilder<double>(
      tween:Tween(begin:0.0,end:1.0),duration:const Duration(milliseconds:800),curve:Curves.easeOutCubic,
      onEnd:(){if(mounted)setState(()=>ready=true);},
      builder:(context,value,child)=>Opacity(opacity:value.clamp(0,1).toDouble(),child:Transform.scale(scale:.82+.18*value,child:child)),
      child:SvgPicture.asset('assets/ouroboros.svg',width:112,height:112),
    )));
  }
}
class AthenaActivity extends StatefulWidget {
  const AthenaActivity({super.key});
  @override State<AthenaActivity> createState()=>_AthenaActivityState();
}
class _AthenaActivityState extends State<AthenaActivity> with SingleTickerProviderStateMixin{
  late final AnimationController anim;
  @override void initState(){super.initState();anim=AnimationController(vsync:this,duration:const Duration(milliseconds:2400));}
  @override void didChangeDependencies(){super.didChangeDependencies();if(MediaQuery.disableAnimationsOf(context)){anim.stop();anim.value=0;}else{anim.repeat();}}
  @override void dispose(){anim.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>RotationTransition(turns:anim,child:SvgPicture.asset('assets/ouroboros.svg',width:30,height:30));
}
class Workspace extends StatefulWidget {
  const Workspace({super.key});
  @override State<Workspace> createState() => _WorkspaceState();
}
class _WorkspaceState extends State<Workspace> {
  final input = TextEditingController(), pair = TextEditingController();
  final scroll = ScrollController();
  Gateway? gateway; bool busy = false, connecting = false, online = false, save = false, phoneFallback = false;
  int page = 0;
  int generation = 0;
  PhoneModel? phoneRequest;
  List<LocalModel> phoneModels=[];
  LocalModel? phoneChoice;
  bool phoneConfirmed=false, phoneChecking=false;
  String partial='';
  XFile? attachment;
  bool checkingNano=false;
  String nanoState='unchecked';
  Future<void> checkNano()async{
    if(checkingNano||paused||!mounted)return;
    setState(()=>checkingNano=true);
    try{
      var state=await native.invokeMethod<String>('nanoStatus')??'unavailable';
      if(!mounted)return;
      if(state=='downloadable'){
        final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Download Gemini Nano?'),content:const Text('One-time Google model download. Your chat stays on this device.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Not now')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Download'))]));
        if(ok==true)state=await native.invokeMethod<String>('nanoDownload')??'unavailable';
      }
      if(!mounted)return;
      setState(()=>nanoState=state);
      if(state=='available'){setState(()=>mode='nano');toast('Gemini Nano ready on this phone');}
      else{toast('Gemini Nano unavailable or downloading. Check AICore on a supported physical phone.');}
    }catch(_){if(mounted)toast('Gemini Nano unavailable on this device.');}
    finally{if(mounted)setState(()=>checkingNano=false);}
  }
  Future<void> openStudio(String kind)async{
    if(busy||paused)return;
    if(gateway==null){await connectionSheet();return;}
    await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>StudioScreen(gateway:gateway!,kind:kind)));
  }
  Future<void> addAttachment()async{
    if(busy||paused)return;
    if(gateway==null){toast('Connect your Mac to analyse files privately.');await connectionSheet();return;}
    if(mode!='general'||save){toast('Choose unsaved General chat before attaching a file.');return;}
    final action=await showModalBottomSheet<String>(context:context,showDragHandle:true,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
      const Padding(padding:EdgeInsets.all(12),child:Text('Analyse on your paired Mac')),
      ListTile(leading:const Icon(Icons.insert_drive_file_outlined),title:const Text('Choose document'),subtitle:const Text('PDF up to 1,000 pages · max 64 MiB'),onTap:()=>Navigator.pop(ctx,'file')),
      ListTile(leading:const Icon(Icons.camera_alt_outlined),title:const Text('Take photo'),onTap:()=>Navigator.pop(ctx,'camera')),
      ListTile(leading:const Icon(Icons.image_outlined),title:const Text('Choose photo'),onTap:()=>Navigator.pop(ctx,'photo')),
    ])));
    if(action==null||!mounted)return;
    try{
      XFile? file;
      if(action=='file'){
        final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['pdf','docx','xlsx','pptx','txt','md','csv','tsv','png','jpg','jpeg'],withData:false);
        if(result!=null&&result.files.single.path!=null){final f=result.files.single;file=XFile(f.path!,name:f.name);}
      }else{file=await ImagePicker().pickImage(source:action=='camera'?ImageSource.camera:ImageSource.gallery,maxWidth:1600,maxHeight:1600,imageQuality:85);}
      if(file==null||!mounted)return;
      if(await file.length()>64*1024*1024){toast('File exceeds 64 MiB.');return;}
      if(!mounted)return;
      setState(()=>attachment=file);
    }catch(_){toast('Could not open the selected file.');}
  }
  int lastPaint=0;
  static const setupCommand='pkg update && pkg install -y ollama\nexport OLLAMA_HOST=127.0.0.1:11434 OLLAMA_NO_CLOUD=1 OLLAMA_NUM_PARALLEL=1 OLLAMA_MAX_LOADED_MODELS=1\nollama serve > ~/athena-ollama.log 2>&1 &\nsleep 4\nollama pull qwen2.5:3b';
  bool paused = false, councilKnowledge=false;
  String get modeLabel => {'general':'General chat','phone':'On this phone','nano':'Gemini Nano · on device','knowledge':'Knowledge','research':'Private research','compare':'Council · Compare','consensus':'Council · Synthesis'}[mode] ?? mode;
  String mode = 'general', model = '', session = chatId(), status = 'Not paired', deviceId = '';
  List<String> models = [], selected = [];
  List<Map<String,dynamic>> messages = [], tasks = [], chats = [];
  @override void initState() {super.initState(); load();}
  @override void dispose() {phoneRequest?.cancel();gateway?.cancel();input.dispose(); pair.dispose();scroll.dispose();super.dispose();}
  Future<void> load() async {
    try {
      final value = await native.invokeMethod<String>('loadPair');
      if (value != null && value.isNotEmpty) {gateway = Gateway.parse(value); await reconnect();}
    } catch (_) {if(mounted)setState(()=>status='Pair your Mac to connect');}
    await loadTasks();
    if(gateway==null&&!paused)await detectPhone(auto:true);
  }
  Future<void> loadTasks() async {
    try {final raw = await native.invokeMethod<String>('tasks'); if(mounted)setState(()=>tasks = (jsonDecode(raw ?? '[]') as List).map((e)=>Map<String,dynamic>.from(e)).toList());}
    catch (_) {if(mounted)setState(()=>tasks=[]);}
  }
  Future<void> reconnect() async {
    if(gateway==null||paused)return;
    final current=gateway;
    if(mounted)setState(()=>connecting=true);
    try {
      final data=await current!.call('models',{});
      if(!mounted||paused||gateway!=current)return;
      setState(() {models=List<String>.from(data['models']); if(!models.contains(model))model=models.isEmpty?'':models.first; online=true;status='Mac connected';deviceId=data['device'] as String? ?? '';});
    } catch (_) {if(mounted&&!paused&&gateway==current)setState((){online=false;status='Mac unavailable — reminders still work';});}
    finally {if(mounted)setState(()=>connecting=false);}
  }
  void toast(String text){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  Future<void> connect() async {
    if(connecting)return;
    setState(()=>connecting=true);
    try {final g=await Gateway.pair(pair.text.trim()); if(!mounted)return;setState((){gateway=g;pair.clear();paused=false;page=0;});await reconnect();}
    catch(e){toast('Pairing did not complete. Check the Mac connection, pairing expiry and device screen lock.');}finally{if(mounted)setState(()=>connecting=false);}
  }
  // Keep failed or cancelled turns out of both inference histories.
  List<Map<String,String>> contextFor(bool local,int limit) {
    final result=<Map<String,String>>[];
    for(var i=1;i<messages.length;i++){
      final a=messages[i],q=messages[i-1];
      if(a['role']=='assistant'&&q['role']=='user'&&a['local']==local&&q['local']==local){
        result.add({'role':'user','content':q['content'] as String});
        result.add({'role':'assistant','content':a['content'] as String});
      }
    }
    return result.skip(result.length>limit?result.length-limit:0).toList();
  }
  Future<void> send() async {
    final file=attachment;final q=input.text.trim();if(q.isEmpty||busy)return;
    final draft=file==null?parseReminder(q,DateTime.now()):null;
    if(draft!=null){await taskDialog(draft:draft);return;}
    if(file==null&&RegExp(r'^remind me\b',caseSensitive:false).hasMatch(q)){await taskDialog();return;}
    if(paused){toast('Athena is paused. Resume to continue.');return;}
    if(file!=null&&gateway==null){await connectionSheet();return;}
    if(file!=null&&(mode!='general'||save)){toast('Select unsaved General chat on Mac to analyse the attachment.');return;}
    if(gateway==null&&mode!='phone'&&mode!='nano'&&!(phoneFallback&&mode=='general')){await connectionSheet();return;}
    if(file==null&&(mode=='compare'||mode=='consensus')&&selected.length<2){await modeSheet();return;}
    final h=contextFor(false,6), phoneHistory=contextFor(true,4);
    final ticket=++generation;
    final turn=<String,dynamic>{'role':'user','content':q};
    setState((){busy=true;partial='';messages.add(turn);input.clear();});bottom();
    try {
      Map<String,dynamic> data;bool onPhone=false;
      if(file!=null){
        data=await gateway!.call('attachment',{'name':file.name,'question':q,'model':model},attachment:File(file.path));
      }else if(mode=='nano'){
        onPhone=true;
        final answer=await native.invokeMethod<String>('nanoAnswer',q);
        if(answer==null||answer.isEmpty)throw StateError('Gemini Nano unavailable.');
        data={'answer':answer,'warning':'Gemini Nano · on device · current question only'};
      }else if(mode=='phone'||(gateway==null&&phoneFallback&&mode=='general')){
        onPhone=true;data={'answer':await askPhone(q,phoneHistory,ticket),'warning':'On this phone · not saved on Mac'};
      }else{
        try{data=await gateway!.call('chat',{'question':q,'chat':session,'model':model,'mode':mode,'models':selected,'save':save,'history':h,if(councilKnowledge&&(mode=='compare'||mode=='consensus'))'council_knowledge':true});}
        catch(e){
          if(ticket!=generation||!phoneFallback||mode!='general'||save||(e is! SocketException&&e is! TimeoutException))rethrow;
          onPhone=true;data={'answer':await askPhone(q,phoneHistory,ticket),'warning':'Mac unavailable · on this phone · not saved on Mac'};
        }
      }
      if(!mounted||ticket!=generation)return;
      setState((){if(file!=null){attachment=null;turn['content']=q+'\n\nAttachment: '+file.name;}online=!onPhone;status=onPhone?'On this phone':'Mac connected';turn['local']=onPhone;messages.add({'role':'assistant','content':data['answer'],'sources':data['sources'],'warning':data['warning'],'local':onPhone});});
    }catch(e){if(mounted&&ticket==generation)setState((){messages.remove(turn);input.text=q;online=false;if(mode=='phone')phoneConfirmed=false;});if(ticket==generation&&mounted){toast(file!=null&&e is StateError?e.message.toString():mode=='nano'?'Gemini Nano unavailable. Check phone intelligence.':mode=='phone'?'Local model unavailable. Your message is kept. Tap Phone intelligence to check setup.':'Could not complete the request. Your message is kept. Check the connection and try again.');}}
    finally {if(mounted&&ticket==generation){setState((){busy=false;partial='';});phoneRequest=null;bottom();}}
  }
  void stopWaiting(){
    generation++;native.invokeMethod('nanoCancel').catchError((_)=>null);gateway?.cancel();phoneRequest?.cancel();phoneRequest=null;
    setState((){if(busy&&messages.isNotEmpty&&messages.last['role']=='user'){input.text=messages.removeLast()['content'] as String;}busy=false;partial='';});
  }
  void pause(){
    stopWaiting();setState((){paused=true;online=false;phoneConfirmed=false;status='Paused';});
  }
  Future<void> connectionSheet() async {
    await showModalBottomSheet<void>(context:context,showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(24,0,24,24),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text('Choose your intelligence',style:Theme.of(ctx).textTheme.headlineSmall),
      const SizedBox(height:8),const Text('Your questions stay with the device you choose.'),
      const SizedBox(height:18),
      FilledButton.icon(onPressed:(){Navigator.pop(ctx);pairingSheet();},icon:const Icon(Icons.laptop_mac),label:const Text('Connect my Mac')),
      OutlinedButton.icon(onPressed:()async{Navigator.pop(ctx);if(!mounted)return;setState(()=>mode='phone');await checkPhone();},icon:const Icon(Icons.smartphone),label:const Text('Use this phone')),
      OutlinedButton.icon(onPressed:(){Navigator.pop(ctx);checkNano();},icon:const Icon(Icons.memory),label:const Text('Use Gemini Nano')),
      TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Not now')),
    ]))));
  }
  Future<bool> detectPhone({bool auto=false}) async{
    if(phoneChecking||paused)return false;
    setState(()=>phoneChecking=true);
    try{
      final found=await PhoneModel().discover();
      if(!mounted||paused)return false;
      setState((){
        phoneModels=found;
        final previous=phoneChoice?.key;
        if(previous==null&&found.isNotEmpty){phoneChoice=found.first;}
        else if(!found.any((m)=>m.key==previous)){phoneChoice=null;phoneConfirmed=false;}
        if(found.isEmpty)phoneConfirmed=false;
        if(auto&&found.isNotEmpty&&gateway==null&&mode=='general')mode='phone';
      });
      return found.isNotEmpty;
    }finally{if(mounted)setState(()=>phoneChecking=false);}
  }
  Future<void> checkPhone() async{
    if(paused)return;
    await detectPhone();
    if(!mounted)return;
    await showModalBottomSheet<void>(context:context,showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(24,0,24,24),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text('Phone intelligence',style:Theme.of(ctx).textTheme.headlineSmall),
      const SizedBox(height:8),
      if(phoneModels.isEmpty)...[
        const Text('One-time setup: install Termux from its official GitHub or F-Droid, then paste these commands into Termux. The model download needs internet once. Chat runs locally afterwards.'),
        const SizedBox(height:12),SelectableText(setupCommand,style:const TextStyle(fontFamily:'monospace',fontSize:12)),
        FilledButton.icon(onPressed:()async{await Clipboard.setData(const ClipboardData(text:setupCommand));toast('Setup commands copied');},icon:const Icon(Icons.copy),label:const Text('Copy setup commands')),
        OutlinedButton(onPressed:(){Navigator.pop(ctx);checkPhone();},child:const Text('I have installed the model · Check again')),
        const Text('Also supports a trusted llama.cpp server on port 8080. No automatic download or cloud fallback.'),
      ]else...[
        const Text('Installed models detected. Select the model you want to use.'),
        for(final m in phoneModels)ListTile(leading:Icon(m.key==phoneChoice?.key?Icons.check_circle:Icons.memory),title:Text(m.id),subtitle:Text(m.provider.name),onTap:(){setState((){phoneChoice=m;mode='phone';phoneConfirmed=false;});Navigator.pop(ctx);}),
        FilledButton(onPressed:phoneChoice==null?null:(){Navigator.pop(ctx);if(!mounted)return;setState(()=>mode='phone');},child:const Text('Use selected model')),
      ],
      TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
    ]))));
  }
  Future<String> askPhone(String q,List<Map<String,String>> history,int ticket)async{
    phoneRequest=PhoneModel();
    final engine=phoneRequest!;
    // Discovery only; no prompt goes out until an installed model has been chosen.
    final found=await engine.discover();
    if(ticket!=generation||!mounted)throw StateError('Cancelled');
    final previous=phoneChoice?.key;
    if(found.isEmpty){setState((){phoneModels=[];phoneConfirmed=false;});throw StateError('No local model');}
    final choice=previous==null?found.first:found.firstWhere((m)=>m.key==previous,orElse:()=>throw StateError('Selected model no longer available'));
    setState((){phoneModels=found;phoneChoice=choice;});
    final buffer=StringBuffer();
    final answer=await engine.answer(q,history,selected:choice,catalog:found,onDelta:(delta){
      buffer.write(delta);
      final now=DateTime.now().millisecondsSinceEpoch;
      if(ticket==generation&&mounted&&now-lastPaint>85){lastPaint=now;setState(()=>partial=buffer.toString());bottom();}
    });
    if(mounted&&ticket==generation)setState(()=>phoneConfirmed=true);
    return answer;
  }
  Future<void> pairingSheet() async{
    pair.clear();
    await showModalBottomSheet<void>(context:context,isScrollControlled:true,showDragHandle:true,builder:(ctx)=>SafeArea(child:Padding(padding:EdgeInsets.fromLTRB(24,0,24,24+MediaQuery.viewInsetsOf(ctx).bottom),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text('Connect your Mac',style:Theme.of(ctx).textTheme.headlineSmall),
      const SizedBox(height:8),const Text('Open Athena pairing on your Mac. Scan its QR code or paste the private connection code here. Use only a code from your own Mac.'),
      const SizedBox(height:16),FilledButton.icon(onPressed:()async{Navigator.pop(ctx);final code=await Navigator.of(context).push<String>(MaterialPageRoute(builder:(_)=>const PairScanner()));if(code!=null&&mounted){pair.text=code;await confirmPair();}},icon:const Icon(Icons.qr_code_scanner),label:const Text('Scan QR code')),
      OutlinedButton.icon(onPressed:()async{final data=await Clipboard.getData(Clipboard.kTextPlain);if(!ctx.mounted)return;pair.text=data?.text??'';Navigator.pop(ctx);await confirmPair();},icon:const Icon(Icons.content_paste),label:const Text('Paste connection code')),
      ExpansionTile(title:const Text('Enter code manually'),children:[TextField(controller:pair,maxLines:2,obscureText:false,decoration:const InputDecoration(hintText:'Connection code')),TextButton(onPressed:(){Navigator.pop(ctx);confirmPair();},child:const Text('Continue'))]),
    ]))));
  }
  Future<void> confirmPair() async{
    if(!mounted)return;
    try{
      final info=Gateway.parse(pair.text.trim());
      final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Trust this Mac?'),content:Text('Compare this private connection fingerprint with the one shown on your Mac.\n\n${info.fingerprint}'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Connect'))]));
      if(ok==true&&mounted)await connect();
    }catch(_){toast('This connection code is invalid. Copy a fresh code from your Mac.');}
  }
  Future<void> modeSheet() async{
    await showModalBottomSheet<void>(context:context,showDragHandle:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,local)=>SafeArea(child:ListView(shrinkWrap:true,padding:const EdgeInsets.fromLTRB(16,0,16,16),children:[
      Text('Intelligence',style:Theme.of(ctx).textTheme.headlineSmall),
      for(final entry in {'general':'General chat','phone':'On this phone','nano':'Gemini Nano · on device','knowledge':'Knowledge','research':'Private research','compare':'Council · Compare','consensus':'Council · Synthesis'}.entries)
        ListTile(title:Text(entry.value),trailing:mode==entry.key?const Icon(Icons.check):null,onTap:(){setState(()=>mode=entry.key);local((){});if(mode!='compare'&&mode!='consensus'){Navigator.pop(ctx);if(mode=='phone'&&phoneChoice==null)checkPhone();if(mode=='nano')checkNano();}}),
      if(mode=='compare'||mode=='consensus')SwitchListTile(title:const Text('Use authorised knowledge'),value:councilKnowledge,onChanged:(v){setState(()=>councilKnowledge=v);local((){});}),
      if(mode=='compare'||mode=='consensus')...models.map((m)=>CheckboxListTile(title:Text(m),value:selected.contains(m),onChanged:(v){setState((){if(v==true&&selected.length<8){selected.add(m);}else{selected.remove(m);}});local((){});})),
      if(mode=='compare'||mode=='consensus') FilledButton(onPressed:selected.length>=2?()=>Navigator.pop(ctx):null,child:const Text('Use selected models'))
    ]))));
  }
  void bottom(){WidgetsBinding.instance.addPostFrameCallback((_) {if(scroll.hasClients)scroll.animateTo(scroll.position.maxScrollExtent,duration:const Duration(milliseconds:200),curve:Curves.easeOut);});}
  void newChat(){if(!busy)setState((){session=chatId();messages=[];attachment=null;});}
  Future<void> history() async {
    if(gateway==null||paused)return;try{final result=await gateway!.call('history',{});if(!mounted)return;setState(()=>chats=(result['chats'] as List).map((e)=>Map<String,dynamic>.from(e)).toList());}catch(e){toast('$e');}
  }
  Future<void> openChat(String id) async {if(busy||gateway==null||paused)return;try{final data=await gateway!.call('open',{'chat':id});if(mounted)setState((){session=id;save=true;mode='general';messages=(data['messages'] as List).map((e)=>Map<String,dynamic>.from(e)..['local']=false).toList();page=0;});}catch(e){toast('$e');}}
  Future<void> taskDialog({ReminderDraft? draft}) async {
    final controller=TextEditingController(text:draft?.title??'');DateTime when=draft?.when??DateTime.now().add(const Duration(hours:1));bool daily=draft?.daily??false;
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setLocal)=>AlertDialog(
      title:const Text('New reminder'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:controller,maxLength:200,decoration:const InputDecoration(labelText:'Remind me to…')),
        ListTile(contentPadding:EdgeInsets.zero,title:Text(MaterialLocalizations.of(ctx).formatFullDate(when)),subtitle:Text(TimeOfDay.fromDateTime(when).format(ctx)),trailing:const Icon(Icons.calendar_today_outlined),onTap:()async{
          final d=await showDatePicker(context:ctx,initialDate:when,firstDate:DateTime.now().subtract(const Duration(days:1)),lastDate:DateTime.now().add(const Duration(days:3650)));if(d==null||!ctx.mounted)return;
          final t=await showTimePicker(context:ctx,initialTime:TimeOfDay.fromDateTime(when));if(t!=null)setLocal(()=>when=DateTime(d.year,d.month,d.day,t.hour,t.minute));
        }),
        SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Repeat daily'),value:daily,onChanged:(v)=>setLocal(()=>daily=v)),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()async{
        final title=controller.text.trim();if(title.isEmpty||when.isBefore(DateTime.now())){toast('Enter a reminder and future time.');return;}
        try {final result=await native.invokeMethod<String>('schedule',{'id':chatId(),'title':title,'time':when.millisecondsSinceEpoch,'daily':daily});if(ctx.mounted)Navigator.pop(ctx);if(draft!=null)input.clear();await loadTasks();toast(result??'Reminder saved');}catch(e){toast('Could not schedule: $e');}
      },child:const Text('Schedule'))])));
    controller.dispose();
  }
  Widget logo([double n=32])=>SvgPicture.asset('assets/ouroboros.svg',width:n,height:n);
  Widget pageTitle(String title,String subtitle)=>Padding(padding:const EdgeInsets.fromLTRB(22,24,22,12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w700)),const SizedBox(height:6),Text(subtitle,style:Theme.of(context).textTheme.bodyMedium)]));
  Widget chatView()=>Column(children:[
    Padding(padding:const EdgeInsets.symmetric(horizontal:18,vertical:8),child:Row(children:[logo(),const SizedBox(width:9),const Expanded(child:Text('Athena',style:TextStyle(fontSize:21,fontWeight:FontWeight.w700))),PopupMenuButton<String>(tooltip:'Create',onSelected:openStudio,itemBuilder:(_)=>const [PopupMenuItem(value:'image',child:Text('Create image')),PopupMenuItem(value:'video',child:Text('Create video'))]),IconButton(tooltip:'New chat',onPressed:busy?null:newChat,icon:const Icon(Icons.edit_square)),IconButton(tooltip:'Model and mode',onPressed:busy?null:modeSheet,icon:const Icon(Icons.tune))])),
    Expanded(child:messages.isEmpty&&!busy?Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[logo(84),const SizedBox(height:24),Text('What can I do for you?',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w600)),const SizedBox(height:12),Text(mode=='nano'?'Gemini Nano · on device':mode=='phone'?(phoneChoice==null||phoneModels.isEmpty?'Set up a local model to start chatting':phoneConfirmed?'Local intelligence ready':'${phoneChoice!.id} detected'):gateway==null?'Your private workspace. Choose where Athena runs.':status,textAlign:TextAlign.center),if(mode=='phone'&&(phoneChoice==null||phoneModels.isEmpty))Padding(padding:const EdgeInsets.only(top:12),child:FilledButton(onPressed:phoneChecking?null:checkPhone,child:const Text('Set up phone AI'))),if(gateway==null&&mode!='phone'&&mode!='nano')Padding(padding:const EdgeInsets.only(top:14),child:FilledButton(onPressed:connectionSheet,child:const Text('Get started'))),const SizedBox(height:20),Wrap(spacing:8,runSpacing:8,alignment:WrapAlignment.center,children:[ActionChip(label:const Text('Daily priorities'),onPressed:()=>input.text='Help me plan my priorities today.'),ActionChip(label:const Text('New reminder'),onPressed:taskDialog),ActionChip(label:const Text('Ask my knowledge'),onPressed:(){setState(()=>mode='knowledge');input.text='';})])]))):ListView.builder(controller:scroll,padding:const EdgeInsets.fromLTRB(18,12,18,16),itemCount:messages.length+(busy?1:0),itemBuilder:(ctx,i){
      if(i==messages.length)return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Row(children:[AthenaActivity(),SizedBox(width:12),Flexible(child:Text('Athena is working…'))]),if(partial.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:10),child:MarkdownBody(data:partial,selectable:true))]);
      final m=messages[i],user=m['role']=='user';final colors=Theme.of(context).colorScheme;
      return Align(alignment:user?Alignment.centerRight:Alignment.centerLeft,child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:720),child:Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Column(crossAxisAlignment:user?CrossAxisAlignment.end:CrossAxisAlignment.start,children:[
        if(!user)Row(mainAxisSize:MainAxisSize.min,children:[logo(23),const SizedBox(width:8),Text(m['role']=='error'?'Connection':'Athena',style:const TextStyle(fontWeight:FontWeight.w600))]),
        const SizedBox(height:6),Container(padding:user?const EdgeInsets.symmetric(horizontal:15,vertical:12):EdgeInsets.zero,decoration:BoxDecoration(color:user?colors.secondaryContainer:Colors.transparent,borderRadius:BorderRadius.circular(18)),child:user?SelectableText(m['content'] as String):MarkdownBody(data:m['content'] as String,selectable:true,onTapLink:(_,__,___){})),
        if((m['sources'] as List?)?.isNotEmpty==true)ExpansionTile(title:const Text('Retrieved sources'),children:(m['sources'] as List).map((s)=>ListTile(dense:true,title:Text('${s['id']} · ${s['file']}',overflow:TextOverflow.ellipsis),subtitle:Text(s['location']??''))).toList()),
        if((m['warning'] as String? ?? '').isNotEmpty)Text(m['warning'],style:Theme.of(context).textTheme.bodySmall),
        if(!user)IconButton(tooltip:'Copy answer',icon:const Icon(Icons.copy_outlined,size:18),onPressed:()async{await Clipboard.setData(ClipboardData(text:m['content'] as String));toast('Copied');})
      ]))));
    })),
    Padding(padding:const EdgeInsets.fromLTRB(16,4,16,12),child:Column(children:[Row(children:[Flexible(child:TextButton.icon(onPressed:busy?null:modeSheet,icon:const Icon(Icons.expand_more,size:17),label:Text(modeLabel,overflow:TextOverflow.ellipsis))),const Spacer(),Flexible(child:Text(paused?'Paused':mode=='nano'?'On device':mode=='phone'?(phoneConfirmed?'Phone · ready':phoneChoice!=null&&phoneModels.isNotEmpty?'Model detected':'Setup required'):online?'Private · Mac':'Not connected',overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.labelSmall))]),if(attachment!=null)Align(alignment:Alignment.centerLeft,child:InputChip(label:ConstrainedBox(constraints:const BoxConstraints(maxWidth:220),child:Text(attachment!.name,overflow:TextOverflow.ellipsis)),onDeleted:busy?null:()=>setState(()=>attachment=null))),
    const SizedBox(height:8),Row(crossAxisAlignment:CrossAxisAlignment.end,children:[IconButton(tooltip:'Attach document or photo',onPressed:busy?null:addAttachment,icon:const Icon(Icons.add_circle_outline)),Expanded(child:TextField(controller:input,enabled:!busy,maxLines:5,minLines:1,textInputAction:TextInputAction.newline,decoration:const InputDecoration(hintText:'Message Athena',contentPadding:EdgeInsets.symmetric(horizontal:17,vertical:13)))),const SizedBox(width:9),IconButton.filled(onPressed:busy?stopWaiting:send,tooltip:busy?'Stop waiting':'Send',icon:Icon(busy?Icons.stop_rounded:Icons.arrow_upward))])]))
  ]);
  Widget reminders()=>ListView(padding:const EdgeInsets.only(bottom:24),children:[pageTitle('Life','Your day at a glance.'), Padding(padding:const EdgeInsets.symmetric(horizontal:22,vertical:8),child:Text(tasks.isEmpty?'No upcoming reminders.': '${tasks.length} scheduled reminders',style:Theme.of(context).textTheme.titleMedium)),Padding(padding:const EdgeInsets.symmetric(horizontal:22),child:FilledButton.icon(onPressed:taskDialog,icon:const Icon(Icons.add),label:const Text('New reminder'))),Padding(padding:const EdgeInsets.all(18),child:OutlinedButton(onPressed:()async{await native.invokeMethod('notificationSettings');await loadTasks();},child:const Text('Notification and alarm permissions'))),if(tasks.isEmpty)const Padding(padding:EdgeInsets.all(22),child:Text('No reminders yet.')),for(final t in tasks)ListTile(leading:Icon(t['daily']==true?Icons.repeat:Icons.notifications_none),title:Text(t['title']),subtitle:Text('${DateTime.fromMillisecondsSinceEpoch(t['time']).toLocal()} · ${t['exact']==true?'Exact requested':'Approximate'}'),trailing:IconButton(tooltip:'Delete reminder',icon:const Icon(Icons.delete_outline),onPressed:()async{final ok=await confirmDelete('Delete this reminder?');if(ok){await native.invokeMethod('deleteTask',t['id']);await loadTasks();}}))]);
  Future<bool> confirmDelete(String title) async => await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(title),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]))??false;
  Widget work()=>ListView(padding:const EdgeInsets.all(18),children:[
    pageTitle('Work','Choose a task to get started.'),
    for(final item in [('Knowledge',Icons.folder_open,'knowledge','Ask your authorised documents'),('Private research',Icons.travel_explore,'research','Investigate your local knowledge'),('Council',Icons.groups_outlined,'compare','Compare installed local models')])
      Card(clipBehavior:Clip.antiAlias,child:ListTile(leading:Icon(item.$2),title:Text(item.$1),subtitle:Text(item.$4),trailing:const Icon(Icons.chevron_right),onTap:busy?null:(){setState((){mode=item.$3;page=0;});if(mode=='compare')modeSheet();})),
    const SizedBox(height:20),Row(children:[const Expanded(child:Text('Saved chats',style:TextStyle(fontSize:19,fontWeight:FontWeight.w600))),IconButton(tooltip:'Refresh chats',onPressed:gateway==null||paused?null:history,icon:const Icon(Icons.refresh))]),
    if(gateway==null)const Text('Connect your Mac to access chats saved by this device.'),
    if(gateway!=null&&chats.isEmpty)const Text('No loaded conversations. Tap refresh.'),
    for(final c in chats)ListTile(leading:const Icon(Icons.chat_bubble_outline),title:Text(c['title']??'',maxLines:1,overflow:TextOverflow.ellipsis),onTap:paused?null:()=>openChat(c['chat']),trailing:IconButton(tooltip:'Delete saved chat',onPressed:busy||paused?null:()async{if(await confirmDelete('Delete this saved chat?')){try{await gateway!.call('delete',{'chat':c['chat']});if(session==c['chat'])newChat();await history();}catch(_){toast('Could not delete the conversation.');}}},icon:const Icon(Icons.delete_outline))),
  ]);
  Widget settings()=>ListView(padding:const EdgeInsets.fromLTRB(18,12,18,24),children:[
    pageTitle('Settings',''),
    Card(child:ListTile(leading:Icon(online?Icons.check_circle_outline:Icons.laptop_mac),title:Text(paused?'Athena paused':online?'Mac connected':'Connect your Mac'),subtitle:Text(online?'Private connection':'Pair once to use your Mac intelligence'),trailing:const Icon(Icons.chevron_right),onTap:busy?null:()async{if(gateway==null){await pairingSheet();}else{setState(()=>paused=false);await reconnect();}})),
    const SizedBox(height:12),Text('Intelligence',style:Theme.of(context).textTheme.titleMedium),
    ListTile(title:const Text('Mode'),subtitle:Text(modeLabel),trailing:const Icon(Icons.chevron_right),onTap:busy?null:modeSheet),
    if(models.isNotEmpty)ListTile(title:const Text('Mac model'),subtitle:DropdownButton<String>(isExpanded:true,value:models.contains(model)?model:null,items:models.map((m)=>DropdownMenuItem(value:m,child:Text(m,overflow:TextOverflow.ellipsis))).toList(),onChanged:busy?null:(v)=>setState(()=>model=v??''))),
    ListTile(title:const Text('Phone AI'),subtitle:Text(phoneChoice==null?'Set up or detect your local model':'${phoneChoice!.label} · ${phoneConfirmed?'Verified reply':'Detected'}'),trailing:const Icon(Icons.chevron_right),onTap:busy||paused?null:checkPhone),
    ListTile(title:const Text('Gemini Nano'),subtitle:Text(nanoState),trailing:const Icon(Icons.chevron_right),onTap:busy||paused||checkingNano?null:checkNano),
    SwitchListTile(value:save,onChanged:busy?null:(v)async{if(messages.isNotEmpty){final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Start a new chat?'),content:const Text('The current unsaved conversation will not be carried over.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Continue'))]));if(ok!=true||!mounted)return;}setState((){save=v;session=chatId();messages=[];});},title:const Text('Save chats on Mac'),subtitle:const Text('New chats only · off by default')),
    SwitchListTile(value:phoneFallback,onChanged:busy?null:(v)=>setState(()=>phoneFallback=v),title:const Text('Offline fallback'),subtitle:const Text('Only unsaved general chats; requires local phone model')),
    const Divider(),Text('Privacy',style:Theme.of(context).textTheme.titleMedium),
    ListTile(leading:const Icon(Icons.pause_circle_outline),title:Text(paused?'Resume Athena':'Pause connections'),subtitle:const Text('Stops local requests; Mac work already started may finish.'),onTap:()async{if(paused){setState(()=>paused=false);await reconnect();}else{pause();}}),
    ListTile(leading:const Icon(Icons.copy_outlined),title:const Text('Copy current conversation'),onTap:()async{await Clipboard.setData(ClipboardData(text:messages.map((m)=>'${m['role']}: ${m['content']}').join('\n\n')));toast('Conversation copied');}),
    if(gateway!=null)ExpansionTile(title:const Text('Advanced connection settings'),children:[
      SelectableText(deviceId),TextButton(onPressed:busy?null:()async{if(!await confirmDelete('Forget this device locally?'))return;await native.invokeMethod('clearPair');gateway?.cancel();if(mounted)setState((){gateway=null;online=false;paused=false;models=[];selected=[];messages=[];chats=[];session=chatId();deviceId='';status='Not paired';});},child:const Text('Forget local pairing')),
      const Padding(padding:EdgeInsets.all(12),child:Text('To revoke the device on your Mac, use the gateway revocation command. Forgetting locally does not revoke a remote token.'))
    ]),
  ]);
  @override Widget build(BuildContext context){
    final views=<Widget>[chatView(),work(),reminders(),settings()];
    return Scaffold(body:SafeArea(child:LayoutBuilder(builder:(context,constraints){
      final wide=constraints.maxWidth>=600;
      if(wide)return Row(children:[
        NavigationRail(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),labelType:NavigationRailLabelType.all,leading:Padding(padding:const EdgeInsets.only(top:10,bottom:15),child:logo(38)),destinations:const [NavigationRailDestination(icon:Icon(Icons.chat_bubble_outline),label:Text('Ask')),NavigationRailDestination(icon:Icon(Icons.work_outline),label:Text('Work')),NavigationRailDestination(icon:Icon(Icons.event_note_outlined),label:Text('Life')),NavigationRailDestination(icon:Icon(Icons.settings_outlined),label:Text('Settings'))]),
        const VerticalDivider(width:1),Expanded(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:840),child:views[page])))
      ]);
      return Column(children:[Expanded(child:views[page]),NavigationBar(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),destinations:const [NavigationDestination(icon:Icon(Icons.chat_bubble_outline),label:'Ask'),NavigationDestination(icon:Icon(Icons.work_outline),label:'Work'),NavigationDestination(icon:Icon(Icons.event_note_outlined),label:'Life'),NavigationDestination(icon:Icon(Icons.settings_outlined),label:'Settings')])]);
    })));
  }
}


class PairScanner extends StatefulWidget {
  const PairScanner({super.key});
  @override State<PairScanner> createState()=>_PairScannerState();
}
class _PairScannerState extends State<PairScanner>{
  bool accepted=false;
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Scan your Mac')),body:MobileScanner(onDetect:(capture){
    if(accepted)return;
    for(final barcode in capture.barcodes){
      final value=barcode.rawValue;
      if(value==null)continue;
      try{Gateway.parse(value);accepted=true;Navigator.pop(context,value);return;}catch(_){}
    }
  }));
}

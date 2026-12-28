import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'gateway.dart';
import 'reminder_parser.dart';
import 'phone_model.dart';

void main() => runApp(const AthenaApp());
class AthenaApp extends StatelessWidget {
  const AthenaApp({super.key});
  ThemeData theme(Brightness b) => ThemeData(useMaterial3: true, brightness: b,
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff278d96), brightness: b),
    scaffoldBackgroundColor: b == Brightness.dark ? const Color(0xff121619) : const Color(0xfffafaf8),
    inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(20))));
  @override Widget build(BuildContext context) => MaterialApp(debugShowCheckedModeBanner: false, title: 'Athena',
    theme: theme(Brightness.light), darkTheme: theme(Brightness.dark), home: const Workspace());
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
  String mode = 'general', model = '', session = chatId(), status = 'Not paired', deviceId = '';
  List<String> models = [], selected = [];
  List<Map<String,dynamic>> messages = [], tasks = [], chats = [];
  @override void initState() {super.initState(); load();}
  @override void dispose() {input.dispose(); pair.dispose();scroll.dispose();super.dispose();}
  Future<void> load() async {
    try {
      final value = await native.invokeMethod<String>('loadPair');
      if (value != null && value.isNotEmpty) {gateway = Gateway.parse(value); await reconnect();}
    } catch (_) {if(mounted)setState(()=>status='Pair your Mac to connect');}
    await loadTasks();
  }
  Future<void> loadTasks() async {
    try {final raw = await native.invokeMethod<String>('tasks'); if(mounted)setState(()=>tasks = (jsonDecode(raw ?? '[]') as List).map((e)=>Map<String,dynamic>.from(e)).toList());}
    catch (_) {if(mounted)setState(()=>status='Local task storage unavailable');}
  }
  Future<void> reconnect() async {
    if(gateway==null)return;
    if(mounted)setState(()=>connecting=true);
    try {
      final data=await gateway!.call('models',{});
      if(!mounted)return;
      setState(() {models=List<String>.from(data['models']); if(!models.contains(model))model=models.isEmpty?'':models.first; online=true;status='Mac connected';deviceId=data['device'] as String? ?? '';});
    } catch (_) {if(mounted)setState((){online=false;status='Mac unavailable — reminders still work';});}
    finally {if(mounted)setState(()=>connecting=false);}
  }
  void toast(String text){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  Future<void> connect() async {
    setState(()=>connecting=true);
    try {final g=await Gateway.pair(pair.text.trim()); if(!mounted)return;setState((){gateway=g;pair.clear();});await reconnect();}
    catch(e){toast('Pairing failed: $e');}finally{if(mounted)setState(()=>connecting=false);}
  }
  Future<void> send() async {
    final q=input.text.trim();if(q.isEmpty||busy)return;
    final draft=parseReminder(q,DateTime.now());
    if(draft!=null){await taskDialog(draft:draft);return;}
    if(RegExp(r'^remind me\b',caseSensitive:false).hasMatch(q)){await taskDialog();return;}
    if(gateway==null&&mode!='phone'&&!(phoneFallback&&mode=='general')){setState(()=>page=2);toast('Pair your Mac or select On this phone.');return;}
    if((mode=='compare'||mode=='consensus')&&selected.length<2){toast('Choose at least two local models in Settings.');return;}
    final prior=messages.where((m)=>m['role']=='user'||m['role']=='assistant').toList();
    final h=prior.where((e)=>e['local']!=true).toList().reversed.take(6).toList().reversed.map<Map<String,String>>((e)=>{'role':e['role'] as String,'content':e['content'] as String}).toList();
    final phoneHistory=prior.where((e)=>e['local']==true).toList().reversed.take(4).toList().reversed.map<Map<String,String>>((e)=>{'role':e['role'] as String,'content':e['content'] as String}).toList();
    setState((){busy=true;messages.add({'role':'user','content':q}); input.clear();});bottom();
    try {
      Map<String,dynamic> data;bool onPhone=false;
      if(mode=='phone'||(gateway==null&&phoneFallback&&mode=='general')){
        onPhone=true;data={'answer':await PhoneModel().answer(q,phoneHistory),'warning':'On-device runtime · not saved on Mac'};
      }else{
        try{data=await gateway!.call('chat',{'question':q,'chat':session,'model':model,'mode':mode,'models':selected,'save':save,'history':h});}
        catch(e){
          if(!phoneFallback||mode!='general'||save||(e is! SocketException&&e is! TimeoutException))rethrow;
          onPhone=true;data={'answer':await PhoneModel().answer(q,phoneHistory),'warning':'Mac unavailable · on-device runtime · not saved on Mac'};
        }
      }
      if(!mounted)return;
      setState((){online=!onPhone;status=onPhone?'On this phone':'Mac connected';messages.last['local']=onPhone;messages.add({'role':'assistant','content':data['answer'],'sources':data['sources'],'warning':data['warning'],'local':onPhone});});
    }catch(e){if(mounted)setState((){messages.add({'role':'error','content':'Could not complete the request. $e'});});}
    finally {if(mounted){setState(()=>busy=false);bottom();}}
  }
  void bottom(){WidgetsBinding.instance.addPostFrameCallback((_) {if(scroll.hasClients)scroll.animateTo(scroll.position.maxScrollExtent,duration:const Duration(milliseconds:200),curve:Curves.easeOut);});}
  void newChat(){if(!busy)setState((){session=chatId();messages=[];});}
  Future<void> history() async {
    if(gateway==null)return;try{final result=await gateway!.call('history',{});if(!mounted)return;setState(()=>chats=(result['chats'] as List).map((e)=>Map<String,dynamic>.from(e)).toList());}catch(e){toast('$e');}
  }
  Future<void> openChat(String id) async {if(busy||gateway==null)return;try{final data=await gateway!.call('open',{'chat':id});if(mounted)setState((){session=id;save=true;messages=(data['messages'] as List).map((e)=>Map<String,dynamic>.from(e)).toList();page=0;});}catch(e){toast('$e');}}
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
    Padding(padding:const EdgeInsets.symmetric(horizontal:18,vertical:8),child:Row(children:[logo(),const SizedBox(width:9),const Expanded(child:Text('Athena',style:TextStyle(fontSize:21,fontWeight:FontWeight.w700))),IconButton(tooltip:'New chat',onPressed:busy?null:newChat,icon:const Icon(Icons.edit_square)),IconButton(tooltip:'Model and mode',onPressed:()=>setState(()=>page=2),icon:const Icon(Icons.tune))])),
    Expanded(child:messages.isEmpty&&!busy?Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[logo(84),const SizedBox(height:24),Text('What can I do for you?',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w600)),const SizedBox(height:12),Text(gateway==null?'Pair your Mac to begin.':status,textAlign:TextAlign.center),const SizedBox(height:20),Wrap(spacing:8,runSpacing:8,alignment:WrapAlignment.center,children:[ActionChip(label:const Text('Daily priorities'),onPressed:()=>input.text='Help me plan my priorities today.'),ActionChip(label:const Text('New reminder'),onPressed:taskDialog),ActionChip(label:const Text('Ask my knowledge'),onPressed:()=>setState(()=>mode='knowledge'))])]))):ListView.builder(controller:scroll,padding:const EdgeInsets.fromLTRB(18,12,18,16),itemCount:messages.length+(busy?1:0),itemBuilder:(ctx,i){
      if(i==messages.length)return Row(children:[logo(28),const SizedBox(width:12),const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)),const SizedBox(width:10),const Flexible(child:Text('Athena is working…'))]);
      final m=messages[i],user=m['role']=='user';final colors=Theme.of(context).colorScheme;
      return Align(alignment:user?Alignment.centerRight:Alignment.centerLeft,child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:720),child:Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Column(crossAxisAlignment:user?CrossAxisAlignment.end:CrossAxisAlignment.start,children:[
        if(!user)Row(mainAxisSize:MainAxisSize.min,children:[logo(23),const SizedBox(width:8),Text(m['role']=='error'?'Connection':'Athena',style:const TextStyle(fontWeight:FontWeight.w600))]),
        const SizedBox(height:6),Container(padding:user?const EdgeInsets.symmetric(horizontal:15,vertical:12):EdgeInsets.zero,decoration:BoxDecoration(color:user?colors.secondaryContainer:Colors.transparent,borderRadius:BorderRadius.circular(18)),child:user?SelectableText(m['content'] as String):MarkdownBody(data:m['content'] as String,selectable:true,onTapLink:(_,__,___){})),
        if((m['sources'] as List?)?.isNotEmpty==true)ExpansionTile(title:const Text('Retrieved sources'),children:(m['sources'] as List).map((s)=>ListTile(dense:true,title:Text('${s['id']} · ${s['file']}',overflow:TextOverflow.ellipsis),subtitle:Text(s['location']??''))).toList()),
        if((m['warning'] as String? ?? '').isNotEmpty)Text(m['warning'],style:Theme.of(context).textTheme.bodySmall),
        if(!user)IconButton(tooltip:'Copy answer',icon:const Icon(Icons.copy_outlined,size:18),onPressed:()async{await native.invokeMethod('copy',m['content']);toast('Copied');})
      ]))));
    })),
    Padding(padding:const EdgeInsets.fromLTRB(16,4,16,12),child:Column(children:[Row(children:[Icon(online?Icons.lock_outline:Icons.cloud_off_outlined,size:14,color:online?Colors.teal:null),const SizedBox(width:6),Expanded(child:Text('${online?'Private connection':mode=='phone'?'On this phone':'Offline'} · ${mode[0].toUpperCase()+mode.substring(1)}',style:Theme.of(context).textTheme.labelSmall,overflow:TextOverflow.ellipsis))]),const SizedBox(height:8),Row(crossAxisAlignment:CrossAxisAlignment.end,children:[Expanded(child:TextField(controller:input,enabled:!busy,maxLines:5,minLines:1,textInputAction:TextInputAction.newline,decoration:const InputDecoration(hintText:'Message Athena',contentPadding:EdgeInsets.symmetric(horizontal:17,vertical:13)))),const SizedBox(width:9),IconButton.filled(onPressed:busy?null:send,tooltip:'Send',icon:const Icon(Icons.arrow_upward))])]))
  ]);
  Widget reminders()=>ListView(padding:const EdgeInsets.only(bottom:24),children:[pageTitle('Reminders','Available even when your Mac is off.'),Padding(padding:const EdgeInsets.symmetric(horizontal:22),child:FilledButton.icon(onPressed:taskDialog,icon:const Icon(Icons.add),label:const Text('New reminder'))),Padding(padding:const EdgeInsets.all(18),child:OutlinedButton(onPressed:()async{await native.invokeMethod('notificationSettings');await loadTasks();},child:const Text('Notification and alarm permissions'))),if(tasks.isEmpty)const Padding(padding:EdgeInsets.all(22),child:Text('No reminders yet.')),for(final t in tasks)ListTile(leading:Icon(t['daily']==true?Icons.repeat:Icons.notifications_none),title:Text(t['title']),subtitle:Text('${DateTime.fromMillisecondsSinceEpoch(t['time']).toLocal()} · ${t['exact']==true?'Exact requested':'Approximate'}'),trailing:IconButton(tooltip:'Delete reminder',icon:const Icon(Icons.delete_outline),onPressed:()async{await native.invokeMethod('deleteTask',t['id']);await loadTasks();}))]);
  Widget settings()=>ListView(padding:const EdgeInsets.fromLTRB(22,12,22,24),children:[pageTitle('Connection','Your Mac remains the intelligence engine.'),Text(status),if(deviceId.isNotEmpty)SelectableText(deviceId,style:Theme.of(context).textTheme.labelSmall),const SizedBox(height:12),if(gateway==null)...[TextField(controller:pair,maxLines:3,decoration:const InputDecoration(labelText:'Private pairing JSON')),const SizedBox(height:10),FilledButton(onPressed:connecting?null:connect,child:Text(connecting?'Pairing…':'Pair with Mac'))]else...[OutlinedButton(onPressed:connecting?null:reconnect,child:const Text('Check connection')),TextButton(onPressed:busy?null:()async{await native.invokeMethod('clearPair');if(mounted)setState((){gateway=null;online=false;models=[];selected=[];messages=[];chats=[];session=chatId();deviceId='';status='Not paired';});},child:const Text('Forget this device locally'))],const Divider(),Text('Intelligence',style:Theme.of(context).textTheme.titleLarge),
    DropdownButton<String>(isExpanded:true,value:models.contains(model)?model:null,hint:const Text('Select local model'),items:models.map((m)=>DropdownMenuItem(value:m,child:Text(m,overflow:TextOverflow.ellipsis))).toList(),onChanged:busy?null:(v)=>setState(()=>model=v??'')),
    DropdownButton<String>(isExpanded:true,value:mode,items:const [DropdownMenuItem(value:'general',child:Text('General')),DropdownMenuItem(value:'phone',child:Text('On this phone')),DropdownMenuItem(value:'knowledge',child:Text('Knowledge')),DropdownMenuItem(value:'research',child:Text('Private research')),DropdownMenuItem(value:'compare',child:Text('Council · Compare')),DropdownMenuItem(value:'consensus',child:Text('Council · Synthesis'))],onChanged:busy?null:(v)=>setState(()=>mode=v??'general')),
    if(mode=='compare'||mode=='consensus')...models.map((m)=>CheckboxListTile(contentPadding:EdgeInsets.zero,title:Text(m),value:selected.contains(m),onChanged:busy?null:(v)=>setState((){if(v==true&&selected.length<8){selected.add(m);}else{selected.remove(m);}}))),
    SwitchListTile(contentPadding:EdgeInsets.zero,value:phoneFallback,onChanged:busy?null:(v)=>setState(()=>phoneFallback=v),title:const Text('Phone AI fallback'),subtitle:const Text('General unsaved chats only. Requires trusted offline llama-server at 127.0.0.1:8080. No automatic downloads.')),OutlinedButton(onPressed:busy?null:()async{try{final name=await PhoneModel().model();toast('Local runtime: $name');}catch(e){toast('Phone model unavailable: $e');}},child:const Text('Test phone runtime')),
    SwitchListTile(contentPadding:EdgeInsets.zero,value:save,onChanged:busy?null:(v)=>setState((){save=v;session=chatId();messages=[];}),title:const Text('Save conversations on Mac'),subtitle:const Text('Off by default. No persistent chat cache on phone.')),
    if(gateway!=null)TextButton(onPressed:history,child:const Text('Load saved Mac conversations')),
    for(final c in chats)ListTile(title:Text(c['title']??'',maxLines:1,overflow:TextOverflow.ellipsis),onTap:()=>openChat(c['chat'])),
    const Divider(),const Text('Private by design. No cloud model API, telemetry, external links or unauthorised actions. Audio and images are not supported in this pilot.'),
  ]);
  @override Widget build(BuildContext context){
    final views=<Widget>[chatView(),reminders(),settings()];
    return Scaffold(body:SafeArea(child:LayoutBuilder(builder:(context,constraints){
      final wide=constraints.maxWidth>=600;
      if(wide)return Row(children:[
        NavigationRail(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),labelType:NavigationRailLabelType.all,leading:Padding(padding:const EdgeInsets.only(top:10,bottom:15),child:logo(38)),destinations:const [NavigationRailDestination(icon:Icon(Icons.chat_bubble_outline),label:Text('Chat')),NavigationRailDestination(icon:Icon(Icons.event_note_outlined),label:Text('Reminders')),NavigationRailDestination(icon:Icon(Icons.settings_outlined),label:Text('Settings'))]),
        const VerticalDivider(width:1),Expanded(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:840),child:views[page])))
      ]);
      return Column(children:[Expanded(child:views[page]),NavigationBar(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),destinations:const [NavigationDestination(icon:Icon(Icons.chat_bubble_outline),label:'Chat'),NavigationDestination(icon:Icon(Icons.event_note_outlined),label:'Reminders'),NavigationDestination(icon:Icon(Icons.settings_outlined),label:'Settings')])]);
    })));
  }
}

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import 'gateway.dart';

class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key,required this.gateway,required this.kind});
  final Gateway gateway;
  final String kind;
  @override State<StudioScreen> createState()=>_StudioScreenState();
}
class _StudioScreenState extends State<StudioScreen>{
  final prompt=TextEditingController();
  Map<String,dynamic> availability={};
  List<Map<String,dynamic>> jobs=[];
  String shape='square',message='Checking Mac…';
  int seconds=1;
  bool working=false;
  bool get video=>widget.kind=='video';
  @override void initState(){super.initState();refresh();}
  @override void dispose(){prompt.dispose();super.dispose();}
  Future<void> refresh()async{
    if(working)return;
    setState(()=>working=true);
    try{
      final info=await widget.gateway.call('studio',{'action':'probe'});
      final data=await widget.gateway.call('studio',{'action':'list'});
      if(!mounted)return;
      setState((){availability=info;jobs=(data['jobs'] as List).map((e)=>Map<String,dynamic>.from(e)).where((e)=>e['kind']==widget.kind).toList();message=info['connected']!=true?'Open ComfyUI on your Mac.':info[widget.kind]==true?'Ready on Mac':'Install the required local ${widget.kind} model in ComfyUI.';});
    }catch(_){if(mounted)setState(()=>message='Studio is unavailable. Restart the Mac gateway with --allow-media and open ComfyUI.');}
    finally{if(mounted)setState(()=>working=false);}
  }
  Future<void> generate()async{
    final q=prompt.text.trim();
    if(q.isEmpty||working||availability[widget.kind]!=true)return;
    setState(()=>working=true);
    try{
      final job=await widget.gateway.call('studio',{'action':'start','kind':widget.kind,'prompt':q,'shape':shape,'seconds':seconds});
      if(!mounted)return;
      setState((){jobs.insert(0,job);message='Render started on your Mac. Check status to retrieve it.';prompt.clear();});
    }catch(e){if(mounted)setState(()=>message='Could not start render. Check Mac queue and installed models.');}
    finally{if(mounted)setState(()=>working=false);}
  }
  Future<void> status(Map<String,dynamic> job)async{
    if(working)return;
    setState(()=>working=true);
    try{
      final updated=await widget.gateway.call('studio',{'action':'status','id':job['id']});
      if(!mounted)return;
      setState((){jobs=jobs.map((j)=>j['id']==job['id']?updated:j).toList();message=updated['message']??updated['phase']??updated['state']??'Updated';});
    }catch(_){if(mounted)setState(()=>message='Status unavailable. Check your Mac.');}
    finally{if(mounted)setState(()=>working=false);}
  }
  Future<void> preview(Map<String,dynamic> job)async{
    if(working)return;
    setState(()=>working=true);
    Directory? temp;
    try{
      final data=await widget.gateway.call('studio',{'action':'file','id':job['id']},limit:18*1024*1024);
      final bytes=base64Decode(data['data'] as String);
      if(bytes.length>12*1024*1024||data['kind']!=widget.kind)throw const FormatException('Invalid preview');
      if(!mounted)return;
      if(video){
        final cache=await getTemporaryDirectory();
        temp=await cache.createTemp('athena-preview-');
        final file=await File('${temp.path}/preview.mp4').writeAsBytes(bytes);
        if(mounted)await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>LocalVideo(file:file)));
      }else{
        await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>Scaffold(appBar:AppBar(title:const Text('Image')),body:Center(child:InteractiveViewer(child:Image.memory(bytes))))));
      }
    }catch(_){if(mounted)setState(()=>message='Preview unavailable or exceeds the phone preview limit. Check your Mac output.');}
    finally{try{await temp?.delete(recursive:true);}catch(_){}if(mounted)setState(()=>working=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(video?'Create video':'Create image'),actions:[IconButton(onPressed:working?null:refresh,icon:const Icon(Icons.refresh),tooltip:'Refresh studio')]),body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:720),child:ListView(padding:const EdgeInsets.all(20),children:[
    Center(child:SvgPicture.asset('assets/ouroboros.svg',width:58,height:58)),
    const SizedBox(height:12),Text(message,textAlign:TextAlign.center),const SizedBox(height:18),
    TextField(controller:prompt,maxLines:4,maxLength:1200,decoration:InputDecoration(hintText:video?'Describe the video you imagine':'Describe the image you imagine')),
    SegmentedButton<String>(segments:const [ButtonSegment(value:'square',label:Text('Square')),ButtonSegment(value:'portrait',label:Text('Portrait')),ButtonSegment(value:'landscape',label:Text('Wide'))],selected:{shape},onSelectionChanged:working?null:(v)=>setState(()=>shape=v.first)),
    if(video)ListTile(title:const Text('Duration'),trailing:DropdownButton<int>(value:seconds,items:const [DropdownMenuItem(value:1,child:Text('1 second')),DropdownMenuItem(value:2,child:Text('2 seconds'))],onChanged:working?null:(v)=>setState(()=>seconds=v??1))),
    const SizedBox(height:12),FilledButton.icon(onPressed:working||availability[widget.kind]!=true?null:generate,icon:const Icon(Icons.auto_awesome),label:Text(video?'Generate video':'Generate image')),
    if(working)const Padding(padding:EdgeInsets.all(12),child:LinearProgressIndicator()),
    const SizedBox(height:12),const Text('Local Mac rendering · Draft resolution · No cloud generator'),
    for(final job in jobs)ListTile(title:Text(job['prompt']??'',maxLines:2,overflow:TextOverflow.ellipsis),subtitle:Text(job['state']??'Unknown'),trailing:TextButton(onPressed:working?null:job['state']=='ready'?()=>preview(job):()=>status(job),child:Text(job['state']=='ready'?'Open':'Check status'))),
  ])))));
}
class LocalVideo extends StatefulWidget{
  const LocalVideo({super.key,required this.file});
  final File file;
  @override State<LocalVideo> createState()=>_LocalVideoState();
}
class _LocalVideoState extends State<LocalVideo>{
  late final VideoPlayerController controller;
  bool ready=false,failed=false;
  @override void initState(){super.initState();controller=VideoPlayerController.file(widget.file);controller.initialize().then((_) {if(mounted)setState(()=>ready=true);}).catchError((_){if(mounted)setState(()=>failed=true);});}
  @override void dispose(){controller.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Video')),body:Center(child:failed?const Text('Video could not be opened'):!ready?const CircularProgressIndicator():Column(mainAxisSize:MainAxisSize.min,children:[AspectRatio(aspectRatio:controller.value.aspectRatio,child:VideoPlayer(controller)),IconButton(tooltip:'Play or pause',onPressed:(){setState((){if(controller.value.isPlaying){controller.pause();}else{controller.play();}});},icon:Icon(controller.value.isPlaying?Icons.pause:Icons.play_arrow))])));
}

import 'package:flutter/material.dart';

/// Separate presentation module. It cannot retrieve or transmit private content.
class ContextDetails extends StatelessWidget {
  const ContextDetails({super.key,required this.manifest});
  final Map manifest;
  List<String> entries(String key)=>(manifest[key] is List?(manifest[key] as List).whereType<String>().take(24).toList():[]);
  @override Widget build(BuildContext context){
    final included=entries('included'),excluded=entries('excluded');
    final dropped=manifest['omitted_turns'];
    return ExpansionTile(title:const Text('Context details'),children:[
      ListTile(dense:true,title:Text('${included.length} saved records used'),subtitle:const Text('Personal context stays on this phone.')),
      if(dropped is int&&dropped>0)ListTile(dense:true,title:Text('$dropped earlier turns were not included'),subtitle:const Text('The original conversation is still saved.')),
      for(final id in included)ListTile(dense:true,title:Text(id,overflow:TextOverflow.ellipsis),subtitle:const Text('Included record')),
      for(final id in excluded)ListTile(dense:true,title:Text(id,overflow:TextOverflow.ellipsis),subtitle:const Text('Not included in full')),
      ListTile(dense:true,title:const Text('Input budget'),subtitle:Text('${manifest['estimated_bytes']} / ${manifest['byte_budget']} bytes (estimated input size, not model tokens)')),
    ]);
  }
}

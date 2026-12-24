import com.jpexs.decompiler.flash.SWF; import com.jpexs.decompiler.flash.tags.*; import com.jpexs.decompiler.flash.types.*; import java.io.*; import java.util.*;
public class PlaceDump {
 public static void main(String[]a)throws Exception{
  SWF swf; try(FileInputStream fis=new FileInputStream(a[0])){swf=new SWF(fis,false);}
  Set<String> want=new HashSet<String>(Arrays.asList(a[1].split(",")));
  Map<Integer,String> sym=new HashMap<Integer,String>();
  for(Tag t: swf.getTags()){ if(t instanceof SymbolClassTag){ SymbolClassTag s=(SymbolClassTag)t; java.util.Map<Integer,String> m=s.getTagToNameMap(); for(java.util.Map.Entry<Integer,String> e: m.entrySet()) sym.put(e.getKey(), e.getValue()); } }
  RECT r=swf.getRect(); System.out.println("stage rect twips xmin="+r.Xmin+" xmax="+r.Xmax+" ymin="+r.Ymin+" ymax="+r.Ymax+" px w="+((r.Xmax-r.Xmin)/20.0)+" h="+((r.Ymax-r.Ymin)/20.0));
  for(Tag t: swf.getTags()){
   if(t instanceof DefineSpriteTag){ DefineSpriteTag d=(DefineSpriteTag)t; String cls=sym.getOrDefault(d.spriteId,"");
    int frame=1;
    for(Tag st: d.getTags()){
     if(st instanceof ShowFrameTag){ frame++; continue; }
     String nm=null; int ch=-1; int tx=0,ty=0; boolean has=false;
     if(st instanceof PlaceObject2Tag){ PlaceObject2Tag p=(PlaceObject2Tag)st; nm=p.name; ch=p.characterId; if(p.matrix!=null){tx=p.matrix.translateX; ty=p.matrix.translateY; has=true;} }
     else if(st instanceof PlaceObject3Tag){ PlaceObject3Tag p=(PlaceObject3Tag)st; nm=p.name; ch=p.characterId; if(p.matrix!=null){tx=p.matrix.translateX; ty=p.matrix.translateY; has=true;} }
     else continue;
     if(nm!=null && want.contains(nm)){
       String binfo="";
       try{ com.jpexs.decompiler.flash.tags.base.CharacterTag ct=swf.getCharacter(ch); if(ct instanceof com.jpexs.decompiler.flash.tags.base.BoundedTag){ RECT br=((com.jpexs.decompiler.flash.tags.base.BoundedTag)ct).getRect(); double cx=(br.Xmin+br.Xmax)/40.0; double cy=(br.Ymin+br.Ymax)/40.0; binfo=" bounds_px x="+(br.Xmin/20.0)+".."+(br.Xmax/20.0)+" y="+(br.Ymin/20.0)+".."+(br.Ymax/20.0)+" center_local="+cx+","+cy; } else binfo=" bounds=n/a("+(ct==null?"null":ct.getClass().getSimpleName())+")"; }catch(Exception ex){ binfo=" boundsErr="+ex.getMessage(); }
       System.out.println("sprite="+d.spriteId+" class="+cls+" frame="+frame+" name="+nm+" char="+ch+" charClass="+sym.getOrDefault(ch,"")+" tx_px="+(tx/20.0)+" ty_px="+(ty/20.0)+" hasMatrix="+has+binfo);
     }
    }
   }
  }
 }
}

package
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import flash.events.Event;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol6493")]
   public dynamic class Particle extends MovieClip
   {
      
      public var vx:Number;
      
      public var vy:Number;
      
      public var vr:Number;
      
      public function Particle()
      {
         super();
         addFrameScript(0,this.frame1);
      }
      
      public function onFrame(param1:Event) : void
      {
         this.vx *= 0.995;
         this.vy *= 0.998;
         this.vr *= 0.995;
         this.vy += 0.07;
         x += this.vx;
         y += this.vy;
         rotation += this.vr;
         if(y >= 600)
         {
            this.onRemoved(null);
         }
      }
      
      public function onRemoved(param1:Event) : void
      {
         removeEventListener(Event.ENTER_FRAME,this.onFrame);
         removeEventListener(Event.REMOVED_FROM_STAGE,this.onRemoved);
         if(parent)
         {
            parent.removeChild(this);
         }
      }
      
      internal function frame1() : *
      {
         addEventListener(Event.ENTER_FRAME,this.onFrame);
         addEventListener(Event.REMOVED_FROM_STAGE,this.onRemoved);
         this.vx = (MainMenu.tasRandom("particles") - 0.5) * 8.5;
         this.vy = (MainMenu.tasRandom("particles") - 0.25) * 4;
         this.vr = (MainMenu.tasRandom("particles") - 0.5) * 6;
         gotoAndStop(Math.ceil(MainMenu.tasRandom("particles") * totalFrames));
      }
   }
}


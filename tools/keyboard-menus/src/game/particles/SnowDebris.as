package src.game.particles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import src.game.GameCamera;
   import src.game.PhysicsEngine;
   import src.game.gameobjects.FallingObject;
   import src.game.gameobjects.IFallingObject;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol2160")]
   public class SnowDebris extends MovieClip
   {
      
      public var gameObject:IFallingObject;
      
      public function SnowDebris(param1:Number = 1)
      {
         super();
         scaleX = scaleY = param1;
         rotation = MainMenu.tasRandom("particles") * 360;
         gotoAndStop(Math.ceil(MainMenu.tasRandom("particles") * totalFrames));
         GameCamera.instance.addChildToMovingLayer(this,0);
         this.gameObject = FallingObject.getNewFallingObject(this);
         this.gameObject.setPhysicsEngine(PhysicsEngine.instance);
      }
   }
}


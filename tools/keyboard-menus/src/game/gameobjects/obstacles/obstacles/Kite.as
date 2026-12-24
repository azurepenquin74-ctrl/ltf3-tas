package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import src.Main;
   
   public class Kite extends PaperPlane
   {
      
      public function Kite(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new KiteVisual();
            param2 = getShapeCoords("kite",param1.scaleX);
         }
         super(param1,param2);
         _rotationCounterMax = 200 + MainMenu.tasRandom("obstacleAI") * 200;
         _rotationCounter = _rotationCounterMax;
         setMass(0.6);
         _life = 25;
         _impulsePower = 5;
         _drag = 0.98;
         _rotationCorrectionIncreasePerTick = 0;
      }
      
      override public function tick(param1:Number) : void
      {
         super.tick(param1);
         _body.angularVel *= Math.pow(0.9,Main.frames(param1));
      }
   }
}


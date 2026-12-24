package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import lbg.utils.NumberUtils;
   import src.game.gameobjects.obstacles.Obstacle;
   
   public class FastComet extends Obstacle
   {
      
      public function FastComet(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new FastCometVisual();
            param1.scaleX = param1.scaleY = NumberUtils.randomRange(1,3);
            param2 = getShapeCoords("fastComet",param1.scaleX);
         }
         super(param1,param2);
         _rotationCorrectionIncreasePerTick = 0.001;
         _targetRotation = -30 + MainMenu.tasRandom("obstacleAI") * 60;
         _impulsePower = 16 + MainMenu.tasRandom("obstacleAI") * 4;
         setMass(700 * Math.abs(_movieClip.scaleX));
         _life = 750;
      }
      
      override protected function rectifyRotation(param1:Number) : void
      {
         _body.angularVel *= 1 - _rotationCorrection;
      }
   }
}


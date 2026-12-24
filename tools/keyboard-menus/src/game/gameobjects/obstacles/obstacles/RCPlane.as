package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import src.game.gameobjects.obstacles.Obstacle;
   
   public class RCPlane extends Obstacle
   {
      
      public function RCPlane(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new RCPlaneVisual();
            var _temp_1:* = param1;
            param1.scaleY = 0.3;
            _temp_1.scaleX = 0.3;
            param2 = getShapeCoords("rcPlane",param1.scaleX);
         }
         super(param1,param2);
         setMass(3);
         _life = 40;
         _impulsePower = 12;
         _targetRotation = -20 + MainMenu.tasRandom("obstacleAI") * 40;
      }
   }
}


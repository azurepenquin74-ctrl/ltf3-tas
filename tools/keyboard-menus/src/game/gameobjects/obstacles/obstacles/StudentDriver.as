package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import flash.geom.Rectangle;
   import src.game.gameobjects.obstacles.Obstacle;
   
   public class StudentDriver extends Obstacle
   {
      
      public function StudentDriver(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new StudentDriverVisual();
            var _temp_1:* = param1;
            param1.scaleY = 1.4;
            _temp_1.scaleX = 1.4;
            param2 = getShapeCoords("studentDriver",param1.scaleX);
         }
         super(param1,param2);
         keepWhole = new <Rectangle>[new Rectangle(-32,5,62,50)];
         setMass(12);
         _life = 120;
         _impulsePower = 11;
         _targetRotation = -15 + MainMenu.tasRandom("obstacleAI") * 30;
      }
   }
}


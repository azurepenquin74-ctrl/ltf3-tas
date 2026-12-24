package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import flash.geom.Rectangle;
   
   public class StudentDriver2 extends StudentDriver
   {
      
      public function StudentDriver2(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new StudentDriver2Visual();
            var _temp_1:* = param1;
            param1.scaleY = 1.2;
            _temp_1.scaleX = 1.2;
            param2 = getShapeCoords("studentDriver2",param1.scaleX);
         }
         super(param1,param2);
         keepWhole = new <Rectangle>[new Rectangle(-42,12,62,48)];
         _targetRotation = -30 + MainMenu.tasRandom("obstacleAI") * 25;
         if(_movieClip.scaleX < 0)
         {
            _targetRotation *= -1;
         }
         _life = 150;
      }
   }
}


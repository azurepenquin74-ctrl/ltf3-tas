package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import src.game.gameobjects.obstacles.Obstacle;
   
   public class Zeppelin extends Obstacle
   {
      
      public function Zeppelin(param1:MovieClip = null, param2:Array = null)
      {
         var _loc3_:MovieClip = null;
         if(param1 == null)
         {
            param1 = new ZeppelinVisual();
            var _temp_1:* = param1;
            param1.scaleY = 1.8;
            _temp_1.scaleX = 1.8;
            param2 = getShapeCoords("zeppelin",param1.scaleX);
            if(MainMenu.tasRandom("obstacleAI") >= 0.75)
            {
               param1.gotoAndStop(2);
            }
            else
            {
               param1.gotoAndStop(1);
            }
         }
         super(param1,param2);
         _life = 1500;
         setMass(155);
         _impulsePower = 3;
         if(_movieClip.scaleX < 0)
         {
            if(param1.currentFrame >= 2)
            {
               _movieClip.scaleX = Math.abs(_movieClip.scaleX);
            }
            else
            {
               _loc3_ = _movieClip.txt as MovieClip;
               if(_loc3_)
               {
                  _loc3_.scaleX = -1;
               }
            }
         }
      }
   }
}


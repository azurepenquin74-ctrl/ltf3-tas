package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import flash.geom.Rectangle;
   import src.game.gameobjects.obstacles.Obstacle;
   
   public class HotAirBalloon extends Obstacle
   {
      
      public function HotAirBalloon(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new HotAirBalloonVisual();
            var _temp_1:* = param1;
            param1.scaleY = 1.2;
            _temp_1.scaleX = 1.2;
            param2 = getShapeCoords("hotAirBalloon",param1.scaleX);
         }
         super(param1,param2);
         keepWhole = new <Rectangle>[new Rectangle(-48,70,96,105)];
         setMass(35);
         _life = 300;
         _impulsePower = MainMenu.tasRandom("obstacleAI") * 2;
      }
   }
}


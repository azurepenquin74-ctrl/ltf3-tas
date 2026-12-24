package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import lbg.utils.NumberUtils;
   import lbg.utils.Trig;
   import src.game.gameobjects.obstacles.Obstacle;
   import src.system.Global;
   
   public class Mothership extends Obstacle
   {
      
      public function Mothership(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new MothershipVisual();
            param1.scaleX = param1.scaleY = NumberUtils.randomRange(1.4,1.8);
            param2 = getShapeCoords("mothership",param1.scaleX);
         }
         super(param1,param2);
         setMass(1100 * Math.abs(_movieClip.scaleX));
         _life = 5000;
         _impulsePower = 0.8 + MainMenu.tasRandom("obstacleAI") * 0.9;
         _rotationCorrectionIncreasePerTick = 0.0001;
         _drag = 0.995;
         var _loc3_:Number = Trig.toDegrees(_body.rotation);
         if(_movieClip.scaleX < 0)
         {
            _loc3_ -= 180;
         }
         var _loc4_:Number = _impulsePower * Global.powerPerMassUnit * _body.mass * 51;
         applyForce(Trig.vectorX(_loc4_,_loc3_),Trig.vectorY(_loc4_,_loc3_));
      }
   }
}


package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import src.Main;
   import src.game.particles.AbstractParticle;
   import src.game.particles.Particles;
   
   public class JetpackBaby extends Drone
   {
      
      protected var _smokeTime:Number = 0;
      
      protected var _smokeDuration:Number = 3;
      
      public function JetpackBaby(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new JetpackBabyVisual();
            param2 = getShapeCoords("jetpackBaby",param1.scaleX);
         }
         super(param1,param2);
         canShatter = false;
         setMass(10);
         _life = 250;
         _impulsePower = 12;
         _targetRotation = -30 + MainMenu.tasRandom("obstacleAI") * 60;
         _swingAmount = 25 + MainMenu.tasRandom("obstacleAI") * 30;
         _swingCounterMax = 30 + MainMenu.tasRandom("obstacleAI") * 60;
         _minAngle = _targetRotation - _swingAmount;
         _maxAngle = _targetRotation + _swingAmount;
      }
      
      override public function tick(param1:Number) : void
      {
         var _loc2_:Number = NaN;
         var _loc3_:AbstractParticle = null;
         super.tick(param1);
         if(this._smokeTime >= this._smokeDuration)
         {
            this._smokeTime = 0;
            _loc2_ = _movieClip.scaleX > 0 ? 180 + _movieClip.rotation : _movieClip.rotation;
            _loc3_ = Particles.builder.smokeGrey(0,0,0.6,0.7,4 + MainMenu.tasRandom("obstacleAI") * 2,_loc2_,_movieClip);
            _loc3_.particleLife = 1;
         }
         else
         {
            this._smokeTime += Main.frames(param1);
         }
      }
   }
}


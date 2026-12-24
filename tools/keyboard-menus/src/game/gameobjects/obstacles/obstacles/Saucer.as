package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import lbg.utils.NumberUtils;
   import lbg.utils.Trig;
   import src.game.gameobjects.obstacles.Obstacle;
   import src.system.Global;
   
   public class Saucer extends Obstacle
   {
      
      protected var _waveTime:Number = 0;
      
      protected var _waveDuration:Number = 30 + MainMenu.tasRandom("obstacleAI") * 30;
      
      protected var _wavePowerMult:Number = 0.8 + MainMenu.tasRandom("obstacleAI") * 0.2;
      
      protected var _waveFunction:Function;
      
      public function Saucer(param1:MovieClip = null, param2:Array = null)
      {
         this._waveFunction = this.waveUp;
         if(param1 == null)
         {
            param1 = new SpaceSaucerVisual();
            param1.scaleX = param1.scaleY = NumberUtils.randomRange(0.9,2);
            param2 = getShapeCoords("ufo",param1.scaleX);
         }
         super(param1,param2);
         setMass(40 * Math.abs(_movieClip.scaleX));
         _life = 500;
         _impulsePower = 11 + MainMenu.tasRandom("obstacleAI") * 6;
         _rotationCorrectionIncreasePerTick = 0.001;
      }
      
      override public function tick(param1:Number) : void
      {
         super.tick(param1);
         this._waveFunction(param1);
      }
      
      protected function waveUp(param1:Number) : void
      {
         this._waveTime += param1;
         this._waveTime = Math.min(this._waveTime,this._waveDuration);
         this.applyWaveMovement(param1);
         if(this._waveTime >= this._waveDuration)
         {
            this._waveFunction = this.waveDown;
         }
      }
      
      protected function waveDown(param1:Number) : void
      {
         this._waveTime -= param1;
         this._waveTime = Math.max(this._waveTime,0);
         this.applyWaveMovement(param1);
         if(this._waveTime <= 0)
         {
            this._waveFunction = this.waveUp;
         }
      }
      
      protected function applyWaveMovement(param1:Number) : void
      {
         var _loc3_:Number = NaN;
         var _loc2_:Number = Trig.toDegrees(_body.rotation);
         if(this._waveFunction == this.waveUp)
         {
            _loc2_ += 90;
            _loc3_ = NumberUtils.interpolate2(0,1,0,this._waveDuration,this._waveTime,1);
         }
         else
         {
            _loc2_ -= 90;
            _loc3_ = NumberUtils.interpolate2(0,1,this._waveDuration,0,this._waveTime,1);
         }
         if(_movieClip.scaleX < 0)
         {
            _loc2_ -= 180;
         }
         var _loc4_:Number = _impulsePower * Global.powerPerMassUnit * _body.mass * this._wavePowerMult * _loc3_;
         var _loc5_:Number = Trig.vectorX(_loc4_,_loc2_);
         var _loc6_:Number = Trig.vectorY(_loc4_,_loc2_);
         applyForce(_loc5_,_loc6_);
      }
   }
}


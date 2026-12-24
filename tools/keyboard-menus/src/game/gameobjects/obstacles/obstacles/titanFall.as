package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import flash.events.Event;
   import flash.geom.Point;
   import lbg.utils.Trig;
   import src.Main;
   import src.effects.LineTrail;
   import src.game.GameCamera;
   import src.game.gameobjects.obstacles.Obstacle;
   import src.game.particles.AbstractParticle;
   import src.game.particles.Particles;
   import src.system.Global;
   
   public class titanFall extends Obstacle
   {
      
      protected var _targetBehind:MovieClip;
      
      protected var _trail:LineTrail;
      
      protected var _smokeTime:Number = 0;
      
      protected var _smokeDuration:Number = 3;
      
      public function titanFall(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new TitanFallVisual();
            var _temp_1:* = param1;
            param1.scaleY = 1.4;
            _temp_1.scaleX = 1.4;
            param2 = getShapeCoords("titanFall",param1.scaleX);
         }
         super(param1,param2);
         setMass(900);
         _life = 1500;
         _impulsePower = 40;
         this._targetBehind = _movieClip.tBehind as MovieClip;
         _movieClip.addEventListener(Event.ADDED_TO_STAGE,this.added);
      }
      
      override protected function applyFlipChance(param1:MovieClip, param2:Array) : void
      {
      }
      
      private function added(param1:Event) : void
      {
         _movieClip.removeEventListener(Event.ADDED_TO_STAGE,this.added);
         this._trail = LineTrail.newLineTrail();
         this._trail.color = 16737792;
         this._trail.baseAlpha = 1;
         this._trail.fadeInPower = 0.5;
         this._trail.fadeFromLength = 1;
         this._trail.maxSegments = 40;
         this._trail.lineWidth = 65;
         GameCamera.instance.addChildToMovingLayerRelativeTo(this._trail.visual,_movieClip,-1);
      }
      
      override public function tick(param1:Number) : void
      {
         var _loc2_:Point = null;
         var _loc3_:int = 0;
         var _loc4_:Number = NaN;
         var _loc5_:AbstractParticle = null;
         super.tick(param1);
         if(this._targetBehind)
         {
            _loc2_ = GameCamera.getPositionOnCamera(this._targetBehind);
            _loc3_ = this._trail.passTime(param1);
            if(_loc3_ > 0)
            {
               this._trail.addSegment(_loc2_.x,_loc2_.y);
               this._trail.fadeLine(0.02 * _loc3_);
            }
            this._trail.update();
            if(this._smokeTime >= this._smokeDuration)
            {
               this._smokeTime = 0;
               _loc4_ = _movieClip.rotation + 90;
               _loc5_ = Particles.builder.smokeBlack(-30 + MainMenu.tasRandom("obstacleAI") * 60,0,2,3,5 + MainMenu.tasRandom("obstacleAI") * 8,_loc4_ - 30 + MainMenu.tasRandom("obstacleAI") * 60,this._targetBehind);
               _loc5_.particleLife = 10;
               _loc5_.particleFadeLife = 100;
               _loc5_.drag = 0.03;
            }
            else
            {
               this._smokeTime += Main.frames(param1);
            }
         }
      }
      
      override protected function applyObstacleForce(param1:Number) : void
      {
         var _loc2_:Number = Trig.toDegrees(_body.rotation);
         var _loc3_:Number = _impulsePower * Global.powerPerMassUnit * _body.mass;
         _loc2_ += 90;
         var _loc4_:Number = Trig.vectorX(_loc3_,_loc2_);
         var _loc5_:Number = Trig.vectorY(_loc3_,_loc2_);
         applyForce(_loc4_,_loc5_);
      }
   }
}


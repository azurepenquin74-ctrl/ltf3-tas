package src.game.gameobjects.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import flash.geom.Rectangle;
   import flash.utils.getTimer;
   import lbg.compositetick.FixedSteps;
   import lbg.compositetick.ICompositeLeaf;
   import lbg.debug.Log;
   import lbg.utils.Easing;
   import lbg.utils.NumberUtils;
   import lbg.utils.Trig;
   import nape.callbacks.*;
   import nape.dynamics.CollisionArbiter;
   import nape.dynamics.Contact;
   import nape.dynamics.InteractionFilter;
   import nape.geom.Vec3;
   import nape.phys.Material;
   import nape.shape.*;
   import org.osflash.signals.Signal;
   import src.Main;
   import src.game.GameCamera;
   import src.game.GameMediator;
   import src.game.PhysicsEngine;
   import src.game.StatHooks;
   import src.game.gameobjects.GameObject;
   import src.game.gameobjects.ShapesData;
   import src.game.gameobjects.player.Player;
   import src.game.particles.Particles;
   import src.system.Global;
   import src.system.ProfileState;
   
   public class Obstacle extends GameObject implements ICompositeLeaf
   {
      
      protected var _steps:FixedSteps = new FixedSteps();
      
      public var signalDeath:Signal = new Signal(Obstacle);
      
      protected const MINIMUM_TIME_IMPACT_DUST:Number = 150;
      
      protected const ROTATION_CORRECTION_AT_COLLISION:Number = 0.001;
      
      protected var _rotationCorrectionIncreasePerTick:Number = 0.0005;
      
      protected var _targetRotation:Number = 0;
      
      protected var _drag:Number = 0.95;
      
      private var __impulsePower:Number = 5;
      
      protected var _rotationCorrection:Number = 1;
      
      protected var _collisionDuration:Number = 0;
      
      protected var _collisionOnListener:InteractionListener;
      
      protected var _player:Player;
      
      private var __life:Number = 20;
      
      protected var _impactDustTimer:Number = 0;
      
      protected var _baseMass:Number = 1;
      
      public var smashed:Boolean = false;
      
      public var tasFrozen:Boolean = false;
      public var tasHitLogged:Boolean = false;
      
      public var canShatter:Boolean = true;
      
      public var keepWhole:Vector.<Rectangle>;
      
      public function Obstacle(param1:MovieClip = null, param2:Array = null)
      {
         var _loc3_:Number = NaN;
         var _loc4_:Number = NaN;
         var _loc5_:int = 0;
         var _loc6_:Number = NaN;
         var _loc7_:ShapeList = null;
         if(ProfileState.instance.cheatDodos)
         {
            _loc3_ = 9999;
            _loc4_ = -9999;
            _loc5_ = 0;
            while(_loc5_ < param2.length)
            {
               _loc3_ = Math.min(_loc3_,param2[_loc5_][0]);
               _loc4_ = Math.max(_loc4_,param2[_loc5_][0]);
               _loc5_++;
            }
            _loc6_ = (_loc4_ - _loc3_) / 100;
            _loc6_ = NumberUtils.constrain(_loc6_,0.7,15);
            param2 = ShapesData.getCoordsListOf("dodoObstacle",_loc6_);
            if(param1)
            {
               while(param1.numChildren >= 1)
               {
                  param1.removeChildAt(0);
               }
            }
            if(Boolean(param1) && Boolean(param1.parent))
            {
               param1.parent.removeChild(param1);
            }
            param1 = new CheatDodoVisual();
            param1.scaleX = param1.scaleY = _loc6_ * 1.05;
            this.applyFlipChance(param1,param2);
            if(param2 == null)
            {
               Log.log("Obstacle - shapeCoords is null.");
               _loc7_ = getDefaultRectShapeList(param1,0.9);
            }
            else
            {
               _loc7_ = ShapesData.createShapeListFrom2DArray(param2);
            }
         }
         else
         {
            if(param1 == null)
            {
               Log.log("Obstacle - passed visual is null.");
               param1 = new DebugObstacleVisual();
            }
            this.applyFlipChance(param1,param2);
            if(param2 == null)
            {
               _loc7_ = getDefaultRectShapeList(param1,0.9);
            }
            else
            {
               _loc7_ = ShapesData.createShapeListFrom2DArray(param2);
            }
         }
         super(_loc7_,param1,null);
         _body.gravMass = 0;
         _body.setShapeMaterials(new Material(1,0.1,0.5,1,0.0001));
      }
      
      protected function setMass(param1:Number) : void
      {
         this._baseMass = param1;
         this.refreshMass();
      }
      
      public function refreshMass() : void
      {
         _body.mass = this._baseMass * StatHooks.obstacleMassMult.value;
         if(_body.mass == 0)
         {
            _body.mass = 0.0001;
         }
      }
      
      public function setPlayer(param1:Player) : void
      {
         this._player = param1;
      }
      
      protected function getShapeCoords(param1:String, param2:Number = 1) : Array
      {
         param2 *= ProfileState.instance.obstacleSizeMult;
         return ShapesData.getCoordsListOf(param1,param2);
      }
      
      protected function applyFlipChance(param1:MovieClip, param2:Array) : void
      {
         if(MainMenu.tasRandom("obstacleFlip") <= 0.5)
         {
            param1.scaleX *= -1;
            ShapesData.flipHorizontal(param2);
         }
      }
      
      override public function setPhysicsEngine(param1:PhysicsEngine) : void
      {
         super.setPhysicsEngine(param1);
         _body.cbTypes.add(Global.CB_TYPE_OBSTACLE);
         _body.setShapeFilters(new InteractionFilter(Global.COLLISION_GROUP_OBSTACLE,Global.COLLISION_MASK_OBSTACLE));
         _body.userData.__ltf3Obstacle = this;
      }
      
      override public function tick(param1:Number) : void
      {
         super.tick(param1);
         if(this.tasFrozen)
         {
            return;
         }
         var _loc2_:* = this._steps.take(Main.frames(param1));
         while(_loc2_ > 0 && _body != null)
         {
            if(this._rotationCorrection < 1)
            {
               this._rotationCorrection += this._rotationCorrectionIncreasePerTick;
            }
            this.rectifyRotation(this._rotationCorrection);
            this.applyObstacleForce(Global.FRAME_DELTA);
            applyDrag(this._drag);
            this._collisionDuration -= 0.1;
            if(this._collisionDuration < 0)
            {
               this._collisionDuration = 0;
            }
            _body.angularVel *= 0.98;
            _loc2_--;
         }
      }
      
      protected function applyObstacleForce(param1:Number) : void
      {
         var _loc2_:Number = Trig.toDegrees(_body.rotation);
         if(_movieClip.scaleX < 0)
         {
            _loc2_ -= 180;
         }
         var _loc3_:Number = this._impulsePower * Global.powerPerMassUnit * _body.mass;
         var _loc4_:Number = Trig.vectorX(_loc3_,_loc2_);
         var _loc5_:Number = Trig.vectorY(_loc3_,_loc2_);
         applyForce(_loc4_,_loc5_);
      }
      
      protected function rectifyRotation(param1:Number) : void
      {
         _body.angularVel *= 1 - param1 * 0.2;
         _body.rotation = NumberUtils.interpolate(_body.rotation,Trig.toRadians(this._targetRotation),param1,1,true);
      }
      
      public function handlePlayerCollisionOngoing(param1:InteractionCallback) : void
      {
         this.onPlayerCollisionOngoing(param1);
      }
      
      protected function onPlayerCollisionOngoing(param1:InteractionCallback) : void
      {
         var _loc2_:CollisionArbiter = null;
         var _loc3_:Vec3 = null;
         var _loc4_:Number = NaN;
         var _loc5_:Number = NaN;
         var _loc6_:Number = NaN;
         var _loc7_:Contact = null;
         if(!this.tasHitLogged)
         {
            this.tasHitLogged = true;
            MainMenu.tasObsHitNotify(this);
         }
         if(this._player == null)
         {
            Log.log("Obstacle onPlayerCollisionOngoing() ERROR - No player reference set");
            return;
         }
         if(param1.arbiters.length <= 0)
         {
            return;
         }
         _loc2_ = param1.arbiters.at(0).collisionArbiter;
         if(_body == _loc2_.body1 || _body == _loc2_.body2)
         {
            _loc3_ = param1.arbiters.at(0).collisionArbiter.normalImpulse();
            _loc4_ = Trig.angleTo(_loc3_.x,_loc3_.y,0,0);
            _loc5_ = (Math.abs(_loc3_.x) + Math.abs(_loc3_.y)) / 2;
            _loc6_ = _loc5_ / (param1.int1.castBody.mass + param1.int2.castBody.mass);
            _loc7_ = _loc2_.collisionArbiter.contacts.at(0);
            if(getTimer() - this._impactDustTimer >= this.MINIMUM_TIME_IMPACT_DUST)
            {
               Particles.builder.impactSmoke(_loc7_.position.x - GameCamera.originX,_loc7_.position.y - GameCamera.originY,0.8,1.2,this._player.speed,this._player.speedAngle,null,_loc6_);
               this._impactDustTimer = getTimer();
            }
            this._collisionDuration += 1;
            GameMediator.obstacleHit.dispatch(this);
            this.damageObstacle(_loc4_,_loc6_,this._collisionDuration);
         }
      }
      
      public function damageObstacle(param1:Number, param2:Number, param3:Number) : void
      {
         var _loc7_:Number = NaN;
         var _loc8_:Number = NaN;
         var _loc4_:Number = NumberUtils.interpolate2(1,2.5,getBody().mass,getBody().mass * 3,this._player.getBody().mass,0.8,true);
         var _loc5_:Number = NumberUtils.interpolate2(5,200,1,300,this._player.getBody().mass,0.8);
         var _loc6_:Number = this._player.speed;
         if(_loc6_ <= 20)
         {
            _loc7_ = Easing.easeOutQuad(_loc6_,0,0.6,20);
         }
         else
         {
            _loc7_ = NumberUtils.interpolate2(0.6,5,20,200,_loc6_,0.8);
         }
         if(param2 == 0)
         {
            _loc8_ = _loc7_;
         }
         else if(param2 <= 50)
         {
            _loc8_ = Easing.easeOutQuad(param2,0.25,0.75,50);
         }
         else
         {
            _loc8_ = NumberUtils.interpolate2(1,2,50,1000,param2,0.5);
         }
         var _loc9_:Number = NumberUtils.interpolate2(0,1000,0,60,param3,4);
         var _loc10_:Number = _loc5_ * _loc8_ + _loc5_ * _loc7_ + _loc9_;
         _loc10_ *= _loc4_;
         this._life -= _loc10_;
         if(this._life <= 0)
         {
            if(this.smashed && this.canShatter && !ProfileState.instance.cheatDodos && ShatteredObstacle.hasRoom)
            {
               new ShatteredObstacle(_movieClip,this._player,this.keepWhole);
            }
            else
            {
               new DeadObstacle(_movieClip,this._player,(_loc8_ + _loc7_ * 3) * _loc4_);
            }
            _movieClip = null;
            this.destroy();
         }
      }
      
      public function knockAway() : void
      {
         new DeadObstacle(_movieClip,this._player,1);
         _movieClip = null;
         this.destroy();
      }
      
      public function killObstacleFromShield(param1:Number) : Number
      {
         var _loc2_:Number = NaN;
         var _loc3_:Number = NaN;
         var _loc4_:Number = NaN;
         if(this._life > 0)
         {
            _loc2_ = NumberUtils.interpolate2(1,20,10,1500,this._life,1.2);
            if(param1 >= _loc2_)
            {
               _loc3_ = _loc2_;
               this._life = 0;
               return _loc3_;
            }
            _loc4_ = param1 / _loc2_;
            this._life -= this._life * _loc4_;
            return param1;
         }
         return 0;
      }
      
      override public function setPosition(param1:Number = 0, param2:Number = 0) : void
      {
         super.setPosition(param1,param2);
      }
      
      protected function get _impulsePower() : Number
      {
         return this.__impulsePower * StatHooks.obstacleSpeedMult.value;
      }
      
      protected function set _impulsePower(param1:Number) : void
      {
         this.__impulsePower = param1;
      }
      
      protected function get _life() : Number
      {
         return this.__life;
      }
      
      protected function set _life(param1:Number) : void
      {
         this.__life = param1;
      }
      
      override public function destroy() : void
      {
         this._player = null;
         if(_body)
         {
            delete _body.userData.__ltf3Obstacle;
         }
         if(Boolean(_body) && Boolean(_body.space) && Boolean(this._collisionOnListener))
         {
            _body.space.listeners.remove(this._collisionOnListener);
         }
         this._collisionOnListener = null;
         if(this.signalDeath)
         {
            this.signalDeath.dispatch(this);
            this.signalDeath.removeAll();
         }
         this.signalDeath = null;
         super.destroy();
      }
   }
}


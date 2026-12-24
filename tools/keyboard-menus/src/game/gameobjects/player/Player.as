package src.game.gameobjects.player
{
   import flash.display.MovieClip;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.utils.getTimer;
   import lbg.compositetick.FixedSteps;
   import lbg.debug.Log;
   import lbg.utils.*;
   import nape.callbacks.InteractionCallback;
   import nape.dynamics.InteractionFilter;
   import nape.geom.Vec2;
   import nape.shape.*;
   import src.Main;
   import src.Penguin;
   import src.compound.CompoundNumber;
   import src.compound.TimedMod;
   import src.game.DragWind;
   import src.game.GameCamera;
   import src.game.GameEngine;
   import src.game.GameMediator;
   import src.game.StatHooks;
   import src.game.gameobjects.GameObject;
   import src.game.gameobjects.player.boost.BoostController;
   import src.game.gameobjects.player.rudder.SimpleRudder;
   import src.game.gameobjects.player.stage.IStage;
   import src.game.gameobjects.player.stage.StageController;
   import src.system.*;
   
   public class Player extends GameObject implements IPlayerGear
   {
      
      public static const ANCHOR_TOP:String = "top";
      
      public static const ANCHOR_CENTER:String = "center";
      
      public static const ANCHOR_BOTTOM:String = "bottom";
      
      public var penguin:Penguin;
      
      public var tTop:MovieClip;
      
      public var tCenter:MovieClip;
      
      public var tBottom:MovieClip;
      
      public var tLeft1:MovieClip;
      
      public var tLeft2:MovieClip;
      
      public var tLeft3:MovieClip;
      
      public var tLeft4:MovieClip;
      
      public var tOffTop:MovieClip;
      
      public var tOffCenter:MovieClip;
      
      public var tOffBottom:MovieClip;
      
      public var tLeftVector:Vector.<MovieClip> = new Vector.<MovieClip>();
      
      protected var _dayEndSteps:FixedSteps = new FixedSteps();
      
      public var dayEndTicks:Number = 0;
      
      public var dayEndTicksTotal:Number = 0;
      
      public var dayEndTicksV:Number = 0;
      
      public var groundHitTickCount:Number = 0;
      
      public var groundHitTimer:Number = 0;
      
      public var groundHitTimeTolerance:Number = 400;
      
      public var groundTicksOutOfStages:Number = 0;
      
      public var enableTicking:Boolean = false;
      
      public var playerBaseSpriteSize:Number;
      
      protected var _item:GameStateItem;
      
      protected var _gearList:Vector.<IPlayerGear> = new Vector.<IPlayerGear>();
      
      protected var _lastPos:Point = new Point();
      
      protected var _lastSpeed:Number = 0;
      
      protected var _lastSpeedX:Number = 0;
      
      protected var _lastSpeedY:Number = 0;
      
      protected var _windTorqueFromMass:Number = 1;
      
      protected var _windPushFromMass:Number = 1;
      
      protected var _obstacleCollisionRotationDrag:CompoundNumber = new CompoundNumber(1);
      
      protected var _dragWind:DragWind;
      
      protected var _rotationLastTick:Number = 0;
      
      protected var _tickTorque:Number = 0;
      
      protected var _tickSpinDrag:Number = 1;
      
      protected var _tickPreSpinDrag:Number = 1;
      
      public function Player(param1:ShapeList, param2:MovieClip, param3:GameState)
      {
         super(param1,param2);
         _body.cbTypes.add(Global.CB_TYPE_PLAYER);
         _body.setShapeFilters(new InteractionFilter(Global.COLLISION_GROUP_PLAYER,Global.COLLISION_MASK_PLAYER));
         this._item = param3.body;
         this.updateBodyMass();
         this.applyColorCustmotixation();
         var _loc4_:Rectangle = _movieClip.getRect(_movieClip.parent);
         this.playerBaseSpriteSize = Math.max(_loc4_.width,_loc4_.height);
         this._dragWind = new DragWind(this);
         _movieClip.addChild(this._dragWind);
         GameMediator.addStageAtRuntime.add(this.addStageAtRuntime);
         GameMediator.playerImpactObstacle.add(this.onObstacleCollision);
         GameMediator.playerHitsGround.add(this.onGroundCollision);
         StatHooks.weightMult.signalChange.add(this.updateBodyMass);
         StatHooks.invisWeightMult.signalChange.add(this.updateBodyMass);
      }
      
      protected function applyColorCustmotixation() : void
      {
         var _loc1_:Number = -180 + 360 * ProfileState.instance.customizationData.shipHue;
         var _loc2_:Number = -100 + 200 * ProfileState.instance.customizationData.shipBrightness;
         var _loc3_:Number = -100 + 200 * ProfileState.instance.customizationData.shipSaturation;
         var _loc4_:Number = -100 + 200 * ProfileState.instance.customizationData.shipContrast;
         DisplayObjectUtil.setColorMatrix(getMovieClip(),_loc1_,_loc3_,_loc2_,_loc4_);
      }
      
      protected function addStageAtRuntime(param1:GameStateItem) : void
      {
         var _loc2_:IPlayerGear = null;
         var _loc3_:IStage = null;
         for each(_loc2_ in this._gearList)
         {
            if(_loc2_ is StageController)
            {
               _loc3_ = new param1.statGameClass(this,param1);
               (_loc2_ as StageController).addStage(_loc3_);
               GameMediator.createdStageAtRuntime.dispatch(_loc3_);
               break;
            }
         }
      }
      
      protected function onObstacleCollision(param1:InteractionCallback) : void
      {
         this._obstacleCollisionRotationDrag.addMod(new TimedMod(0,0.9,10,Main.unsafeTickSignal));
      }
      
      protected function onGroundCollision(param1:InteractionCallback) : void
      {
         this.groundHitTimer = getTimer();
      }
      
      override public function tick(param1:Number) : void
      {
         var _loc8_:IPlayerGear = null;
         var _loc9_:Number = NaN;
         var _loc10_:Number = NaN;
         var _loc11_:Number = NaN;
         var _loc12_:* = 0;
         var _loc13_:Number = NaN;
         var _loc14_:Number = NaN;
         var _loc15_:Number = NaN;
         var _loc16_:Number = NaN;
         this._lastPos.x = _movieClip.x + GameCamera.originX;
         this._lastPos.y = _movieClip.y + GameCamera.originY;
         super.tick(param1);
         this.refreshSpeedValue(param1);
         if(this.enableTicking)
         {
            for each(_loc8_ in this._gearList)
            {
               _loc8_.tick(param1);
            }
            _loc9_ = _movieClip.x + GameCamera.originX;
            _loc10_ = _movieClip.y + GameCamera.originY;
            GameMediator.updatePlayerMove.dispatch(_loc9_ - this._lastPos.x,_loc10_ - this._lastPos.y);
            GameMediator.updatePlayerSpeed.dispatch(this.speed,this.getSpeedAngle());
            GameMediator.updatePlayerPosition.dispatch(_loc9_,_loc10_);
            _loc11_ = Main.frames(param1);
            _loc12_ = this._dayEndSteps.take(_loc11_);
            if(_loc12_ > 0)
            {
               _loc13_ = (this._lastPos.y - _loc10_) / _loc11_;
               _loc14_ = (_loc9_ - this._lastPos.x) / _loc11_;
               while(_loc12_ > 0)
               {
                  this.countDayEndTick(_loc13_,_loc14_);
                  _loc12_--;
               }
            }
         }
         var _loc2_:Number = Math.abs(_body.velocity.x) + Math.abs(_body.velocity.y);
         var _loc3_:Number = NumberUtils.interpolate2(1,0.5,18000,150000,_loc2_,0.5);
         var _loc4_:Number = NumberUtils.interpolate2(0,0.25,18000,150000,_loc2_,0.5);
         var _loc5_:Number = Main.frames(param1);
         var _loc6_:Number = this._tickSpinDrag * this._obstacleCollisionRotationDrag.value * _loc3_;
         var _loc7_:Number = Math.max(0,this._tickPreSpinDrag * _loc6_);
         if(_loc5_ == 1)
         {
            _body.angularVel = _body.angularVel * _loc7_ + this._tickTorque * _loc6_;
         }
         else if(_loc5_ > 0)
         {
            _loc15_ = Math.pow(_loc7_,_loc5_);
            _loc16_ = Math.abs(1 - _loc7_) < 1e-9 ? _loc6_ : _loc6_ * (1 - _loc15_) / ((1 - _loc7_) * _loc5_);
            _body.angularVel = _body.angularVel * _loc15_ + this._tickTorque * _loc16_;
         }
         this._tickTorque = 0;
         this._tickSpinDrag = 1;
         this._tickPreSpinDrag = 1;
         _body.rotation = NumberUtils.interpolate(_body.rotation,this._rotationLastTick,_loc4_);
         this._rotationLastTick = _body.rotation;
         this.preventPassingThroughGround();
      }
      
      protected function preventPassingThroughGround() : void
      {
         if(getPositionY() >= GameEngine.instance.ground.groundLevel + 100)
         {
            setPosition(NaN,GameEngine.instance.ground.groundLevel - 100);
            this.killMomentum();
         }
      }
      
      public function addGearItem(param1:IPlayerGear) : void
      {
         if(this._gearList.indexOf(param1) >= 0)
         {
            return;
         }
         this._gearList.push(param1);
         this.updateBodyMass();
      }
      
      public function updateBodyMass(param1:CompoundNumber = null) : void
      {
         var _loc5_:IPlayerGear = null;
         var _loc6_:Number = NaN;
         var _loc2_:Number = 1;
         var _loc3_:Number = 1;
         if(StatHooks.weightMult)
         {
            _loc2_ = StatHooks.weightMult.value;
         }
         if(StatHooks.invisWeightMult)
         {
            _loc3_ = StatHooks.invisWeightMult.value;
         }
         var _loc4_:Number = this.getBodyMass();
         for each(_loc5_ in this._gearList)
         {
            if(_loc5_ is IGearWithMass)
            {
               _loc4_ += (_loc5_ as IGearWithMass).weight;
            }
         }
         _loc4_ *= _loc2_;
         _loc4_ = Math.max(1,_loc4_);
         _loc6_ = _loc4_;
         _loc4_ *= _loc3_;
         _loc4_ = Math.max(1,_loc4_);
         _body.mass = _loc4_;
         if(_body.gravMass != 0)
         {
            _body.gravMass = _loc4_;
         }
         this._windTorqueFromMass = NumberUtils.interpolate2(1.25,0.15,3,140,_loc4_,0.3);
         this._windPushFromMass = NumberUtils.interpolate2(1.25,0.15,3,140,_loc4_,0.3);
         GameMediator.playerWeightChange.dispatch(_loc6_);
      }
      
      protected function getBodyMass() : Number
      {
         return this._item.statWeight;
      }
      
      public function dragTorque(param1:Number) : void
      {
         _body.angularVel *= param1;
      }
      
      public function addAngularTorque(param1:Number) : void
      {
         this._tickTorque += param1;
      }
      
      public function addSpinDrag(param1:Number) : void
      {
         this._tickSpinDrag *= param1;
      }
      
      public function addPreSpinDrag(param1:Number) : void
      {
         this._tickPreSpinDrag *= param1;
         this._tickTorque *= param1;
      }
      
      override public function applyDrag(param1:Number) : void
      {
         var _loc2_:Number = 1 - (1 - param1) * StatHooks.dragMult.value;
         super.applyDrag(_loc2_);
      }
      
      public function applyDragOver(param1:Number, param2:Number) : void
      {
         var _loc3_:Number = 1 - (1 - param1) * StatHooks.dragMult.value;
         super.applyDrag(param2 == 1 ? _loc3_ : Math.pow(Math.max(0,_loc3_),param2));
      }
      
      public function applyThrust(param1:Number, param2:Number = 0, param3:Vec2 = null) : void
      {
         applyRelativeAngleForce(param1 * Global.powerPerMassUnit * _body.mass,param2,param3);
      }
      
      public function killMomentum() : void
      {
         _body.velocity.x = 0;
         _body.velocity.y = 0;
      }
      
      public function get speed() : Number
      {
         return this._lastSpeed;
      }
      
      public function get speedX() : Number
      {
         return this._lastSpeedX;
      }
      
      public function get speedY() : Number
      {
         return this._lastSpeedY;
      }
      
      public function get topSpeed() : Number
      {
         return Math.round((this._item.statTopSpeed + StatHooks.topSpeedFlat.value) * StatHooks.topSpeedMult.value);
      }
      
      public function get speedAngle() : Number
      {
         return this.getSpeedAngle();
      }
      
      protected function refreshSpeedValue(param1:Number) : void
      {
         if(!this.enableTicking)
         {
            this._lastSpeed = this._lastSpeedX = this._lastSpeedY = 0;
            return;
         }
         this._lastSpeed = NumberUtils.distanceBetween(this._lastPos.x,this._lastPos.y,_movieClip.x + GameCamera.originX,_movieClip.y + GameCamera.originY) / param1;
         this._lastSpeedX = (_movieClip.x + GameCamera.originX - this._lastPos.x) / param1;
         this._lastSpeedY = (this._lastPos.y - (_movieClip.y + GameCamera.originY)) / param1;
      }
      
      protected function getSpeedAngle() : Number
      {
         return Trig.angleTo(this._lastPos.x,this._lastPos.y,_movieClip.x + GameCamera.originX,_movieClip.y + GameCamera.originY);
      }
      
      public function setPositionFromAnchor(param1:Number, param2:Number, param3:String = "center") : void
      {
         var _loc5_:Number = NaN;
         var _loc6_:Number = NaN;
         var _loc4_:MovieClip = this.anchorFromString(param3);
         if(_loc4_ != null)
         {
            _loc5_ = Trig.vectorX(_loc4_.x,_movieClip.rotation);
            _loc5_ += Trig.vectorX(_loc4_.y,_movieClip.rotation + 90);
            _loc6_ = Trig.vectorY(_loc4_.y,_movieClip.rotation + 90);
            _loc6_ += Trig.vectorY(_loc4_.x,_movieClip.rotation);
         }
         else
         {
            _loc5_ = 0;
            _loc6_ = 0;
            Log.log("ERROR: No anchor could be found on player for name:",ANCHOR_CENTER);
         }
         setPosition(param1 - _loc5_,param2 - _loc6_);
      }
      
      public function get item() : GameStateItem
      {
         return this._item;
      }
      
      // TAS read-only accessor (added by TAS patch): lets the DAY pilot/boost
      // driver inspect the gear list (boost fuel state) without writing it.
      public function tasGearList() : *
      {
         return this._gearList;
      }
      
      protected function anchorFromString(param1:String) : MovieClip
      {
         switch(param1)
         {
            case ANCHOR_TOP:
               return this.tTop;
            case ANCHOR_CENTER:
               return this.tCenter;
            case ANCHOR_BOTTOM:
               return this.tBottom;
            default:
               throw new Error("Invalid anchor string");
         }
      }
      
      protected function countDayEndTick(param1:Number, param2:Number) : Number
      {
         var _loc5_:Boolean = false;
         var _loc7_:Number = NaN;
         var _loc8_:Number = NaN;
         var _loc3_:Number = Global.FRAME_DELTA;
         if(this.isTouchingGround)
         {
            this.groundHitTickCount += _loc3_;
         }
         else
         {
            this.groundHitTickCount = Math.max(this.groundHitTickCount - _loc3_ * 0.015,0);
         }
         var _loc4_:Boolean = (this.isOutOfStages() || this.stageIsStoppedByPlayer) && !this.isUsingBoost();
         if(_loc4_ && this.isTouchingGround)
         {
            this.groundTicksOutOfStages += _loc3_;
         }
         if(ProfileState.instance.currentGameState.gameMode == "Classic Mode")
         {
            _loc5_ = param2 >= 2;
            if(this.groundTicksOutOfStages >= 300)
            {
               _loc5_ = false;
            }
         }
         else
         {
            _loc5_ = param1 >= 1;
         }
         var _loc6_:Boolean = true;
         if(this.isTouchingGround)
         {
            _loc6_ = false;
         }
         if(_loc4_ && (_loc5_ == false || this.speed <= 1.5))
         {
            _loc6_ = false;
         }
         GameMediator.dayIsEnding.dispatch(_loc6_ == false);
         if(ProfileState.instance.optionEndDayAuto)
         {
            if(_loc4_ && (_loc5_ == false || this.speed <= 1.5))
            {
               this.dayEndTicksV = Math.min(1,this.dayEndTicksV + 0.01 * _loc3_);
               if(this.isTouchingGround)
               {
                  _loc7_ = NumberUtils.interpolate2(0,0.15,100,1000,this.groundHitTickCount,1.1);
                  this.dayEndTicksV = Math.min(1,this.dayEndTicksV + _loc7_);
               }
            }
            else if(this.isTouchingGround)
            {
               _loc7_ = NumberUtils.interpolate2(0,0.15,100,1000,this.groundHitTickCount,1.1);
               this.dayEndTicksV = Math.min(1,this.dayEndTicksV + _loc7_);
            }
            else
            {
               _loc8_ = NumberUtils.interpolate2(1,0.05,0,1500,this.dayEndTicksTotal,0.8);
               if(this.dayEndTicksV > 0)
               {
                  this.dayEndTicksV *= NumberUtils.interpolate2(0.5,0.999,1,0,_loc8_);
               }
               this.dayEndTicksV = Math.max(-1,this.dayEndTicksV - 0.02 * _loc8_);
            }
         }
         else if(this.isTouchingGround)
         {
            _loc7_ = NumberUtils.interpolate2(0,0.15,0,600,this.groundHitTickCount,0.6);
            this.dayEndTicksV = Math.min(2,_loc7_ * 4);
         }
         else
         {
            _loc8_ = NumberUtils.interpolate2(1,0.05,0,1500,this.dayEndTicksTotal,0.8);
            if(this.dayEndTicksV > 0)
            {
               this.dayEndTicksV *= NumberUtils.interpolate2(0.5,0.999,1,0,_loc8_);
            }
            this.dayEndTicksV = Math.max(-1,this.dayEndTicksV - 0.02 * _loc8_);
         }
         this.dayEndTicks = Math.max(0,this.dayEndTicks + _loc3_ * this.dayEndTicksV);
         if(_loc3_ * this.dayEndTicksV > 0)
         {
            this.dayEndTicksTotal += _loc3_ * this.dayEndTicksV;
         }
         return this.dayEndTicksV;
      }
      
      public function get isTouchingGround() : Boolean
      {
         return getTimer() - this.groundHitTimer <= this.groundHitTimeTolerance;
      }
      
      public function isOutOfStages() : Boolean
      {
         var _loc1_:StageController = null;
         var _loc2_:IPlayerGear = null;
         for each(_loc2_ in this._gearList)
         {
            if(_loc2_ is StageController)
            {
               _loc1_ = _loc2_ as StageController;
               break;
            }
         }
         if(_loc1_ == null)
         {
            return true;
         }
         if(_loc1_.outOfStages)
         {
            return true;
         }
         return false;
      }
      
      protected function isUsingBoost() : Boolean
      {
         var _loc1_:BoostController = null;
         var _loc2_:IPlayerGear = null;
         for each(_loc2_ in this._gearList)
         {
            if(_loc2_ is BoostController)
            {
               _loc1_ = _loc2_ as BoostController;
               break;
            }
         }
         if(_loc1_ == null)
         {
            return false;
         }
         if(_loc1_.isPreventingDayEnd)
         {
            return true;
         }
         return false;
      }
      
      protected function get stageIsStoppedByPlayer() : Boolean
      {
         var _loc1_:StageController = null;
         var _loc2_:IPlayerGear = null;
         for each(_loc2_ in this._gearList)
         {
            if(_loc2_ is StageController)
            {
               _loc1_ = _loc2_ as StageController;
               break;
            }
         }
         if(_loc1_ == null)
         {
            return false;
         }
         return _loc1_.isStoppedByPlayer;
      }
      
      public function get rudder() : SimpleRudder
      {
         var _loc1_:IPlayerGear = null;
         for each(_loc1_ in this._gearList)
         {
            if(_loc1_ is SimpleRudder)
            {
               return _loc1_ as SimpleRudder;
            }
         }
         return null;
      }
      
      override public function destroy() : void
      {
         var _loc1_:IPlayerGear = null;
         GameMediator.playerHitsGround.remove(this.onGroundCollision);
         StatHooks.invisWeightMult.signalChange.remove(this.updateBodyMass);
         StatHooks.weightMult.signalChange.remove(this.updateBodyMass);
         GameMediator.addStageAtRuntime.remove(this.addStageAtRuntime);
         GameMediator.playerImpactObstacle.remove(this.onObstacleCollision);
         this.tTop = null;
         this.tCenter = null;
         this.tBottom = null;
         this.tLeft1 = null;
         this.tLeft2 = null;
         this.tLeft3 = null;
         this.tLeft4 = null;
         this.tOffTop = null;
         this.tOffCenter = null;
         this.tOffBottom = null;
         if(this.tLeftVector)
         {
            this.tLeftVector.length = 0;
         }
         this.tLeftVector = null;
         this._item = null;
         if(this.penguin)
         {
            this.penguin.destroy();
         }
         this.penguin = null;
         if(this._gearList)
         {
            for each(_loc1_ in this._gearList)
            {
               _loc1_.destroy();
            }
            this._gearList.length = 0;
         }
         this._gearList = null;
         this._lastPos = null;
         if(this._obstacleCollisionRotationDrag)
         {
            this._obstacleCollisionRotationDrag.destroy();
         }
         this._obstacleCollisionRotationDrag = null;
         if(this._dragWind)
         {
            this._dragWind.destroy();
         }
         this._dragWind = null;
         if(_movieClip.stage)
         {
            DisplayObjectUtil.removeAllChildFrom(_movieClip,true);
         }
         super.destroy();
      }
   }
}


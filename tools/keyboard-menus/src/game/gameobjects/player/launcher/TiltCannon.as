package src.game.gameobjects.player.launcher
{
   import flash.display.MovieClip;
   import flash.geom.Point;
   import lbg.utils.DisplayObjectUtil;
   import lbg.utils.Easing;
   import lbg.utils.NumberUtils;
   import lbg.utils.Trig;
   import sound.CannonLight;
   import sound.FuseBurning;
   import src.audio.Audio;
   import src.audio.ISound;
   import src.game.DeltaMovieClipWrapper;
   import src.game.GameCamera;
   import src.game.GameEngine;
   import src.game.GameToolTip;
   import src.game.gameobjects.player.Player;
   import src.game.particles.Particles;
   import src.gui.MainMenu;
   import src.system.GameStateItem;
   import src.system.Input;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol4202")]
   public class TiltCannon extends AbstractLauncher
   {
      
      protected static const CLASSIC_AIM:Number = 15;
      
      public var cannon:MovieClip;
      
      protected var _wrapper:DeltaMovieClipWrapper;
      
      protected var _cannonWrapper:DeltaMovieClipWrapper;
      
      protected var _minRotation:Number = -120;
      
      protected var _maxRotation:Number = 120;
      
      protected var _torqueTime:Number = 0;
      
      protected var _torqueDuration:Number = 20;
      
      protected var _torque:Number = 0.35;
      
      protected var _friction:Number = 0.94;
      
      protected var _accel:Number = 0.3;
      
      protected var _vr:Number = 0;
      
      protected var _noise:Number = 1;
      
      protected var _lockRotation:Boolean = false;
      
      protected var _balance:Number = NaN;
      
      protected var _wickLoop:ISound;
      
      public function TiltCannon(param1:Player, param2:GameStateItem, param3:GameEngine)
      {
         super(param1,param2,param3);
         this.cannon.gotoAndStop(1);
         gotoAndStop(1);
         this._wrapper = new DeltaMovieClipWrapper(this,1);
         this._wrapper.stop();
         this._cannonWrapper = new DeltaMovieClipWrapper(this.cannon,"idleStart");
         this._cannonWrapper.stop();
         _player.getMovieClip().visible = false;
         GameToolTip.show("tiltCannon");
         this._wickLoop = Audio.playFadingSoundLoop(FuseBurning,this,1000);
      }
      
      override protected function stepTick(param1:Number) : void
      {
         var _loc2_:Number = NaN;
         if(isNaN(this._balance))
         {
            if(ProfileState.instance.currentGameState.gameMode == "Classic Mode" && rotation != 0)
            {
               this.cannon.rotation = CLASSIC_AIM - rotation;
            }
            this._balance = this.cannon.rotation;
         }
         MainMenu.tasDriveLauncherAngle(this.cannon,this.cannon.rotation,this._vr,this._torqueTime,this._balance,this._torque,this._friction,this._accel,this._torqueDuration,this._minRotation,this._maxRotation);
         if(!this._lockRotation)
         {
            _loc2_ = 0;
            if(Input.metaLeft.isDown)
            {
               this._torqueTime = Math.min(this._torqueTime + 1,this._torqueDuration);
               _loc2_ = Easing.easeLinear(this._torqueTime,0,-this._torque,this._torqueDuration);
            }
            else if(Input.metaRight.isDown)
            {
               this._torqueTime = Math.min(this._torqueTime + 1,this._torqueDuration);
               _loc2_ = Easing.easeLinear(this._torqueTime,0,this._torque,this._torqueDuration);
            }
            else
            {
               _loc2_ = 0;
               this._torqueTime = 0;
            }
            this._vr += _loc2_;
            if(this.cannon.rotation == this._balance)
            {
               this._vr += NumberUtils.randomBoth(this._noise);
            }
            this._vr += NumberUtils.constrain((this.cannon.rotation - this._balance) / 90,-1,1) * this._accel;
            this._vr *= this._friction;
            this.cannon.rotation += this._vr;
            if(this.cannon.rotation >= this._balance + this._maxRotation)
            {
               this.cannon.rotation = this._balance + this._maxRotation;
               this._vr = 0;
            }
            else if(this.cannon.rotation <= this._balance + this._minRotation)
            {
               this.cannon.rotation = this._balance + this._minRotation;
               this._vr = 0;
            }
         }
         if(this._wrapper.currentState == "on")
         {
            this._wrapper.tick(param1);
            this.movePlayer();
         }
         else if(this._wrapper.currentState == "active")
         {
            if(this._cannonWrapper.currentState == "idle")
            {
               this._cannonWrapper.setToOn();
               this.movePlayer();
            }
            else if(this._cannonWrapper.currentState == "on")
            {
               this._cannonWrapper.tick(param1);
               this.movePlayer();
            }
            else if(this._cannonWrapper.currentState == "active")
            {
               this.playSoundEffect();
               GameToolTip.hide();
               this._lockRotation = true;
               this._cannonWrapper.setToSpecial();
               finalizeTakeoff();
               this.applyPower();
            }
            else if(this._cannonWrapper.currentLabel == "specialStart")
            {
               this._cannonWrapper.tick(param1);
            }
            else if(this._cannonWrapper.currentLabel == "specialEnd")
            {
               finalizeLauncher();
            }
         }
      }
      
      override protected function playSoundEffect() : void
      {
         if(this._wickLoop)
         {
            this._wickLoop.fadeOut(150);
         }
         Audio.playSound(CannonLight);
      }
      
      protected function movePlayer() : void
      {
         var _loc1_:Point = DisplayObjectUtil.localToLocal2(this.cannon.tTop,this.cannon,GameCamera.instance.getMovingLayer(0));
         _player.setPositionFromAnchor(_loc1_.x + GameCamera.originX,_loc1_.y + GameCamera.originY);
         _player.rotation = Trig.toRadians(DisplayObjectUtil.globalRotationOf(this.cannon));
      }
      
      protected function applyPower() : void
      {
         var _loc1_:Number = launcherBasePower;
         var _loc2_:Number = powerAtCurrentWeight;
         this.movePlayer();
         _player.getMovieClip().visible = true;
         var _loc3_:Number = DisplayObjectUtil.globalRotationOf(this.cannon);
         var _loc4_:* = 0;
         while(_loc4_ <= 8)
         {
            Particles.builder.smokeWhite(_player.getPositionX(),_player.getPositionY(),0.8,1.2,2 + Math.random() * 6,_loc3_ - 90 + NumberUtils.randomBoth(90));
            _loc4_++;
         }
         _loc4_ = 0;
         while(_loc4_ <= 6)
         {
            Particles.builder.smokeWhite(_player.getPositionX(),_player.getPositionY(),0.8,1.2,10 + Math.random() * 8,_loc3_ - 90 + NumberUtils.randomBoth(15));
            _loc4_++;
         }
         applyLauncherThrust(_loc1_ * _loc2_);
      }
      
      override public function destroy() : void
      {
         if(this._wickLoop)
         {
            this._wickLoop.destroy();
         }
         this._wickLoop = null;
         if(this._wrapper)
         {
            this._wrapper.destroy();
         }
         this._wrapper = null;
         if(this._cannonWrapper)
         {
            this._cannonWrapper.destroy();
         }
         this._cannonWrapper = null;
         super.destroy();
      }
   }
}


package src.game.particles
{
   import src.gui.MainMenu;
   import flash.display.DisplayObjectContainer;
   import flash.geom.Point;
   import lbg.debug.Log;
   import lbg.utils.DisplayObjectUtil;
   import lbg.utils.NumberUtils;
   import lbg.utils.Trig;
   import src.Main;
   import src.audio.Sfx;
   import src.compound.TimedModInOut;
   import src.game.GameCamera;
   import src.game.StatHooks;
   import src.system.ProfileState;
   
   internal class ParticleBuilder
   {
      
      protected static var _timeWarp:TimedModInOut;
      
      public function ParticleBuilder()
      {
         super();
      }
      
      public function addParticle(param1:AbstractParticle, param2:Number, param3:Number, param4:Number = 0.8, param5:Number = 1.2, param6:int = -1, param7:DisplayObjectContainer = null) : void
      {
         var _loc8_:Point = null;
         if(param1 == null)
         {
            Log.log("addParticle error - particle is null");
            return;
         }
         GameCamera.instance.addChildToMovingLayer(param1,param6);
         param1.scaleX = param1.scaleY = NumberUtils.interpolate(param4,param5,MainMenu.tasRandom("particles"));
         _loc8_ = new Point(param2,param3);
         if(param7)
         {
            _loc8_ = DisplayObjectUtil.localToLocal(_loc8_,param7,GameCamera.instance.getMovingLayer(param6));
         }
         param1.x = _loc8_.x;
         param1.y = _loc8_.y;
      }
      
      public function addAngleForcedParticle(param1:AbstractParticle, param2:Number = 0, param3:Number = 0, param4:Number = 0.8, param5:Number = 1.2, param6:Number = 0, param7:Number = 0, param8:Number = -1, param9:DisplayObjectContainer = null) : void
      {
         if(param6 != 0)
         {
            param1.vx += Trig.vectorX(param6,param7);
            param1.vy += Trig.vectorY(param6,param7);
         }
         this.addParticle(param1,param2,param3,param4,param5,param8,param9);
      }
      
      public function smokeWhite(param1:Number = 0, param2:Number = 0, param3:Number = 0.8, param4:Number = 1.2, param5:Number = 0, param6:Number = 0, param7:DisplayObjectContainer = null) : AbstractParticle
      {
         var _loc8_:AbstractParticle = new SmokeWhite();
         _loc8_.rotation = MainMenu.tasRandom("particles") * 360;
         this.addAngleForcedParticle(_loc8_,param1,param2,param3,param4,param5,param6,-1,param7);
         return _loc8_;
      }
      
      public function smokeBlack(param1:Number = 0, param2:Number = 0, param3:Number = 0.8, param4:Number = 1.2, param5:Number = 0, param6:Number = 0, param7:DisplayObjectContainer = null) : AbstractParticle
      {
         var _loc8_:AbstractParticle = null;
         _loc8_ = new SmokeBlack();
         _loc8_.rotation = MainMenu.tasRandom("particles") * 360;
         this.addAngleForcedParticle(_loc8_,param1,param2,param3,param4,param5,param6,-1,param7);
         return _loc8_;
      }
      
      public function smokeGrey(param1:Number = 0, param2:Number = 0, param3:Number = 0.8, param4:Number = 1.2, param5:Number = 0, param6:Number = 0, param7:DisplayObjectContainer = null) : AbstractParticle
      {
         var _loc8_:AbstractParticle = new SmokeGrey();
         _loc8_.rotation = MainMenu.tasRandom("particles") * 360;
         this.addAngleForcedParticle(_loc8_,param1,param2,param3,param4,param5,param6,-1,param7);
         return _loc8_;
      }
      
      public function smokeBalloon(param1:Number = 0, param2:Number = 0, param3:Number = 0.8, param4:Number = 1.2, param5:Number = 0, param6:Number = 0, param7:DisplayObjectContainer = null) : AbstractParticle
      {
         var _loc8_:AbstractParticle = new SmokeWhite(8,30);
         _loc8_.rotation = MainMenu.tasRandom("particles") * 360;
         _loc8_.vScale = 0.03;
         _loc8_.baseAlpha = 0.3;
         this.addAngleForcedParticle(_loc8_,param1,param2,param3,param4,param5,param6,-1,param7);
         return _loc8_;
      }
      
      public function blackSpot(param1:Number = 0, param2:Number = 0, param3:Number = 1, param4:Number = 1, param5:Number = 50, param6:Number = 50, param7:DisplayObjectContainer = null) : AbstractParticle
      {
         var _loc8_:AbstractParticle = new BlackSpot();
         _loc8_.particleLife = param5;
         _loc8_.particleFadeLife = param6;
         this.addAngleForcedParticle(_loc8_,param1,param2,param3,param4,0,0,-1,param7);
         return _loc8_;
      }
      
      public function smokeWhiteQuick(param1:Number = 0, param2:Number = 0, param3:Number = 0.8, param4:Number = 1.2, param5:Number = 0, param6:Number = 0, param7:DisplayObjectContainer = null) : AbstractParticle
      {
         var _loc8_:AbstractParticle = null;
         _loc8_ = new SmokeWhite(8,33);
         _loc8_.vScale = 0.08;
         _loc8_.rotation = MainMenu.tasRandom("particles") * 360;
         this.addAngleForcedParticle(_loc8_,param1,param2,param3,param4,param5,param6,-1,param7);
         return _loc8_;
      }
      
      public function impactSmoke(param1:Number = 0, param2:Number = 0, param3:Number = 0.8, param4:Number = 1.2, param5:Number = 0, param6:Number = 0, param7:DisplayObjectContainer = null, param8:Number = 0) : AbstractParticle
      {
         var _loc9_:Number = NaN;
         var _loc10_:Number = NaN;
         var _loc11_:Number = NaN;
         var _loc12_:Number = NaN;
         var _loc13_:TimedModInOut = null;
         var _loc14_:AbstractParticle = null;
         if(ProfileState.instance.cheatMichaelBay)
         {
            _loc9_ = MainMenu.tasRandom("particles");
            if(_loc9_ <= 0.333)
            {
               _loc14_ = new CheatExplosion();
            }
            else if(_loc9_ <= 0.666)
            {
               _loc14_ = new CheatExplosion2();
            }
            else
            {
               _loc14_ = new CheatExplosion3();
            }
            if(_loc9_ <= 0.18)
            {
               Sfx.playExplosion1();
            }
            else if(_loc9_ <= 0.36)
            {
               Sfx.playExplosion2();
            }
            else if(_loc9_ <= 0.54)
            {
               Sfx.playExplosion3();
            }
            else if(_loc9_ <= 0.72)
            {
               Sfx.playExplosion4();
            }
            else if(_loc9_ <= 0.9)
            {
               Sfx.playExplosion5();
            }
            else
            {
               Sfx.playExplosion6();
            }
            _loc10_ = NumberUtils.interpolate2(0.2,3,1,50,param8,0.9);
            _loc11_ = NumberUtils.interpolate2(0.9,0.7,0.2,3,_loc10_,0.8);
            _loc12_ = NumberUtils.interpolate2(20,40,0.2,3,_loc10_,0.8);
            _loc13_ = new TimedModInOut(0,0,1,_loc11_,_loc12_,0.25,Main.gameEngineTickSignal);
            _loc13_.fadePower = 0.5;
            _loc13_.fadePowerAfterMid = 2;
            if(Boolean(_timeWarp) && _timeWarp.life > 0)
            {
               _timeWarp.destroy();
            }
            _timeWarp = _loc13_;
            StatHooks.deltaTimeMult.addMod(_loc13_);
            _loc14_.vScale = 0.045 * _loc10_;
            _loc14_.rotation = MainMenu.tasRandom("particles") * 360;
            _loc14_.drag = 0.02;
            this.addAngleForcedParticle(_loc14_,param1,param2,param3 * _loc10_,param4 * _loc10_,param5 * 0.98,param6,3,param7);
            return _loc14_;
         }
         _loc14_ = new SmokeGrey(8,33);
         _loc14_.vScale = 0.015;
         _loc14_.rotation = MainMenu.tasRandom("particles") * 360;
         this.addAngleForcedParticle(_loc14_,param1,param2,param3,param4,param5,param6,3,param7);
         return _loc14_;
      }
      
      public function jetPackSmoke(param1:Number = 0, param2:Number = 0, param3:Number = 0.8, param4:Number = 1.2, param5:Number = 0, param6:Number = 0, param7:DisplayObjectContainer = null) : AbstractParticle
      {
         var _loc8_:AbstractParticle = new SmokeGrey(8,33);
         _loc8_.vScale = 0.06;
         _loc8_.rotation = MainMenu.tasRandom("particles") * 360;
         this.addAngleForcedParticle(_loc8_,param1,param2,param3,param4,param5,param6,-1,param7);
         return _loc8_;
      }
      
      public function explosiveSmoke(param1:Number = 0, param2:Number = 0, param3:Number = 0.8, param4:Number = 1.2, param5:Number = 0, param6:Number = 0, param7:DisplayObjectContainer = null) : AbstractParticle
      {
         var _loc8_:AbstractParticle = new ExplosiveSmoke(8,33);
         _loc8_.vScale = 0.5;
         _loc8_.rotation = MainMenu.tasRandom("particles") * 360;
         this.addAngleForcedParticle(_loc8_,param1,param2,param3,param4,param5,param6,-1,param7);
         return _loc8_;
      }
      
      public function screenFlash(param1:Number = 1, param2:Number = 0, param3:Number = 20) : AbstractParticle
      {
         var _loc4_:AbstractParticle = new ScreenFlash();
         _loc4_.baseAlpha = param1;
         _loc4_.particleLife = param2;
         _loc4_.particleFadeLife = param3;
         GameCamera.instance.addChildToFixedLayer(_loc4_,3);
         return _loc4_;
      }
      
      public function snowDebris(param1:Number = 0, param2:Number = 0, param3:Number = 1, param4:Number = 0, param5:Number = 0, param6:DisplayObjectContainer = null) : SnowDebris
      {
         var _loc7_:SnowDebris = new SnowDebris(param3);
         var _loc8_:Point = new Point(param1,param2);
         if(param6)
         {
            _loc8_ = DisplayObjectUtil.localToLocal(_loc8_,param6,GameCamera.instance.getMovingLayer(0));
         }
         _loc7_.gameObject.setPosition(_loc8_.x + GameCamera.originX,_loc8_.y + GameCamera.originY);
         _loc7_.gameObject.applyAngleForce(param4,param5);
         return _loc7_;
      }
   }
}


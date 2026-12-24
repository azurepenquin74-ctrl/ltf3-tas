package src.game.gameobjects.player.stage
{
   import flash.display.MovieClip;
   import lbg.utils.NumberUtils;
   import src.Main;
   import src.audio.Audio;
   import src.audio.ISound;
   import src.game.gameobjects.player.Player;
   import src.game.particles.AbstractParticle;
   import src.game.particles.Particles;
   import src.gui.MainMenu;
   import src.system.GameStateItem;
   import src.system.Input;
   
   public class TheDIY extends SimpleStage
   {
      
      // TAS full-power option: the stock pickNewPhase() type roll is
      // rejection-sampled from ordinary uniform values until it lands in the
      // stock good-phase band (power 0.95..1.05, duration 100..220 game
      // frames). Accepted phases keep the stock good-phase power/duration
      // distribution; every consumed draw is a normal in-range value. Stats
      // track phases, accepted draws, rejected draws, power range and the
      // natural probability product of all good rolls (fpLogProb/fpProb).
      public static var tasFullPower:Boolean = false;
      public static var tasFullPowerPhases:int = 0;
      public static var tasFullPowerGood:int = 0;
      public static var tasFullPowerWeak:int = 0;
      public static var tasFullPowerBad:int = 0;
      public static var tasFullPowerDraws:int = 0;
      public static var tasFullPowerRejected:int = 0;
      public static var tasFullPowerFallbacks:int = 0;
      public static var tasFullPowerLogProb:Number = 0;
      public static var tasFullPowerMinPower:Number = 0;
      public static var tasFullPowerMaxPower:Number = 0;
      public static var tasFullPowerLastPower:Number = 0;
      public static var tasFullPowerLastDuration:Number = 0;
      
      public var fire:MovieClip;
      
      protected var _baseFireScaleX:Number;
      
      protected var _baseFireScaleY:Number;
      
      protected const GOOD_DURATION:Number = 200;
      
      protected const WEAK_DURATION:Number = 80;
      
      protected const BAD_DURATION:Number = 40;
      
      protected const GOOD_MIN_POWER:Number = 0.95;
      
      protected const GOOD_MAX_POWER:Number = 1.05;
      
      protected const WEAK_MIN_POWER:Number = 0.25;
      
      protected const WEAK_MAX_POWER:Number = 0.6;
      
      protected var _smokeTime:Number = 0;
      
      protected var _phaseTime:Number = 0;
      
      protected var _goodPhases:Number = 0;
      
      protected var _weakPhases:Number = 0;
      
      protected var _badPhases:Number = 0;
      
      protected var _currentPhase:Number = 0;
      
      protected var _badPhaseDirection:Number = 0;
      
      protected var _sound2:ISound;
      
      public function TheDIY(param1:Player, param2:GameStateItem)
      {
         super(param1,param2);
      }
      
      override public function startStage() : void
      {
         super.startStage();
         this.fire = _visual.fire;
         this._baseFireScaleX = this.fire.scaleX;
         this._baseFireScaleY = this.fire.scaleY;
      }
      
      override public function tick(param1:Number) : void
      {
         if(fuel <= 0)
         {
            this.tickFire(0);
            this.stopSound();
            doDeath();
            return;
         }
         if(this._phaseTime <= 0)
         {
            this.pickNewPhase();
         }
         this._phaseTime -= param1;
         if(this._currentPhase >= this.GOOD_MIN_POWER)
         {
            super.tick(param1 * this._currentPhase);
            if(fuel > 0 && Input.metaDown.isDown == false)
            {
               this.spawnGoodSmoke();
               this.tickFire(1);
            }
            else
            {
               this.tickFire(0);
            }
         }
         else if(this._currentPhase >= 0)
         {
            this.playWeakSound();
            super.tick(param1 * this._currentPhase);
            if(fuel > 0 && Input.metaDown.isDown == false)
            {
               this.spawnWeakSmoke();
               this.tickFire(0.5);
            }
            else
            {
               this.tickFire(0);
            }
         }
         else
         {
            this.tickBadPhase(param1);
            this.playSteamSound();
            this.spawnBadSmoke();
            this.tickFire(0);
         }
      }
      
      protected function tickFire(param1:Number = 1) : void
      {
         if(param1 > 0)
         {
            this.fire.visible = true;
            this.fire.scaleX = this._baseFireScaleX + NumberUtils.randomRange(-0.06,0.06);
            this.fire.scaleY = (this._baseFireScaleY + NumberUtils.randomRange(-0.1,0.3)) * param1;
         }
         else
         {
            this.fire.visible = false;
         }
      }
      
      protected function playSteamSound(param1:Number = 30) : void
      {
         if(_item == null)
         {
            return;
         }
         if(isNaN(param1))
         {
            param1 = 30;
         }
         if(this._sound2 == null && _item.statSound3 != null)
         {
            this._sound2 = Audio.playFadingSoundLoop(_item.statSound3,this,param1);
            this._sound2.volume = _item.statSound3Volume;
         }
      }
      
      protected function playWeakSound(param1:Number = 150) : void
      {
         if(_item == null)
         {
            return;
         }
         if(isNaN(param1))
         {
            param1 = 150;
         }
         if(this._sound2 == null && _item.statSound2 != null)
         {
            this._sound2 = Audio.playFadingSoundLoop(_item.statSound2,this,param1);
            this._sound2.volume = _item.statSound2Volume;
         }
      }
      
      override protected function stopSound(param1:Number = 300) : void
      {
         if(this._sound2)
         {
            if(isNaN(param1))
            {
               param1 = 300;
            }
            this._sound2.fadeOut(param1);
            this._sound2 = null;
         }
         super.stopSound(param1);
      }
      
      protected function stopSound2(param1:Number = 300) : void
      {
         if(this._sound2)
         {
            if(isNaN(param1))
            {
               param1 = 300;
            }
            this._sound2.fadeOut(param1);
            this._sound2 = null;
         }
      }
      
      protected function tickBadPhase(param1:Number) : void
      {
         applyPower(param1 * this._currentPhase,this._badPhaseDirection);
      }
      
      protected function spawnGoodSmoke() : void
      {
         var _loc1_:AbstractParticle = null;
         if(this._smokeTime <= 0)
         {
            this._smokeTime = 3;
            _loc1_ = Particles.builder.smokeGrey(NumberUtils.randomRange(-5,5),45,0.6,0.9,14 + Math.random() * 10,_player.getMovieClip().rotation + 90 + NumberUtils.randomBoth(16),_visual);
            _loc1_.particleLife = 5;
            _loc1_.vScale = 0.14;
         }
         else
         {
            this._smokeTime -= Main.frames(Main.instance.lastDelta);
         }
      }
      
      protected function spawnWeakSmoke() : void
      {
         var _loc1_:AbstractParticle = null;
         if(this._smokeTime <= 0)
         {
            this._smokeTime = 6;
            _loc1_ = Particles.builder.smokeBlack(NumberUtils.randomRange(-5,5),45,0.5,0.8,3 + Math.random() * 10,_player.getMovieClip().rotation + 90 + NumberUtils.randomBoth(16),_visual);
            _loc1_.particleLife = 5;
            _loc1_.vScale = 0.14;
         }
         else
         {
            this._smokeTime -= Main.frames(Main.instance.lastDelta);
         }
      }
      
      protected function spawnBadSmoke() : void
      {
         var _loc1_:AbstractParticle = null;
         if(this._smokeTime <= 0)
         {
            this._smokeTime = 1;
            _loc1_ = Particles.builder.smokeWhiteQuick(NumberUtils.randomRange(-5,5),45,0.7,0.9,24 + Math.random() * 20,_player.getMovieClip().rotation + 90 + NumberUtils.randomBoth(32) - this._badPhaseDirection,_visual);
            _loc1_.particleLife = 60;
            _loc1_.vScale = 0.04;
            _loc1_.drag = 0.06;
         }
         else
         {
            this._smokeTime -= Main.frames(Main.instance.lastDelta);
         }
      }
      
      public static function tasSetFullPower(param1:Boolean, param2:Boolean = false) : String
      {
         tasFullPower = param1;
         if(param1 || param2)
         {
            tasFullPowerPhases = 0;
            tasFullPowerGood = 0;
            tasFullPowerWeak = 0;
            tasFullPowerBad = 0;
            tasFullPowerDraws = 0;
            tasFullPowerRejected = 0;
            tasFullPowerFallbacks = 0;
            tasFullPowerLogProb = 0;
            tasFullPowerMinPower = 0;
            tasFullPowerMaxPower = 0;
            tasFullPowerLastPower = 0;
            tasFullPowerLastDuration = 0;
         }
         return "ok|" + tasFullPowerStateString();
      }
      
      public static function tasFullPowerStateString() : String
      {
         var prob:Number = tasFullPowerLogProb < -700 ? 0 : Math.exp(tasFullPowerLogProb);
         return "fullPower=" + (tasFullPower ? "1" : "0") + "|fpPhases=" + tasFullPowerPhases + "|fpGood=" + tasFullPowerGood + "|fpWeak=" + tasFullPowerWeak + "|fpBad=" + tasFullPowerBad + "|fpDraws=" + tasFullPowerDraws + "|fpRejected=" + tasFullPowerRejected + "|fpFallbacks=" + tasFullPowerFallbacks + "|fpLogProb=" + String(Math.round(tasFullPowerLogProb * 1000000) / 1000000) + "|fpProb=" + String(prob) + "|fpPowerMin=" + String(Math.round(tasFullPowerMinPower * 10000) / 10000) + "|fpPowerMax=" + String(Math.round(tasFullPowerMaxPower * 10000) / 10000) + "|fpLastPower=" + String(Math.round(tasFullPowerLastPower * 10000) / 10000) + "|fpLastDuration=" + String(Math.round(tasFullPowerLastDuration * 1000) / 1000);
      }
      
      protected function pickNewPhase() : void
      {
         var _loc1_:Number = this._currentPhase;
         var _loc2_:Number = this._goodPhases + this._weakPhases + this._badPhases;
         var _loc3_:Number = NumberUtils.interpolate2(1,0.3,0,_loc2_ / 3,this._goodPhases);
         var _loc4_:Number = NumberUtils.interpolate2(1,0.3,0,_loc2_ / 3,this._weakPhases);
         var _loc5_:Number = NumberUtils.interpolate2(1,0.3,0,_loc2_ / 3,this._badPhases);
         var _loc7_:Number = _loc3_ + _loc4_ + _loc5_;
         var _loc6_:Number = 0;
         if(tasFullPower)
         {
            if(_loc3_ > 0)
            {
               tasFullPowerLogProb += Math.log(_loc3_ / _loc7_);
            }
            else
            {
               tasFullPowerLogProb += -700;
            }
            tasFullPowerPhases++;
            var fpTries:int = 0;
            var fpOk:Boolean = false;
            while(fpTries < 64)
            {
               _loc6_ = MainMenu.tasRandom("diy") * _loc7_;
               tasFullPowerDraws++;
               if(_loc6_ <= _loc3_)
               {
                  fpOk = true;
                  break;
               }
               tasFullPowerRejected++;
               fpTries++;
            }
            if(!fpOk)
            {
               _loc6_ = _loc3_ * 0.5;
               tasFullPowerFallbacks++;
            }
         }
         else
         {
            _loc6_ = MainMenu.tasRandom("diy") * _loc7_;
         }
         if(_loc6_ <= _loc3_)
         {
            this._currentPhase = NumberUtils.randomRange(this.GOOD_MIN_POWER,this.GOOD_MAX_POWER);
            this._goodPhases += 1;
            this._phaseTime = this.GOOD_DURATION * NumberUtils.randomRange(0.5,1.1);
            if(tasFullPower)
            {
               tasFullPowerGood++;
               if(tasFullPowerGood == 1 || this._currentPhase < tasFullPowerMinPower) { tasFullPowerMinPower = this._currentPhase; }
               if(tasFullPowerGood == 1 || this._currentPhase > tasFullPowerMaxPower) { tasFullPowerMaxPower = this._currentPhase; }
               tasFullPowerLastPower = this._currentPhase;
               tasFullPowerLastDuration = this._phaseTime;
            }
         }
         else if(_loc6_ <= _loc3_ + _loc4_)
         {
            this._currentPhase = NumberUtils.randomRange(this.WEAK_MIN_POWER,this.WEAK_MAX_POWER);
            this._weakPhases += 1;
            this._phaseTime = this.WEAK_DURATION * NumberUtils.randomRange(0.3,1);
            if(tasFullPower) { tasFullPowerWeak++; }
         }
         else
         {
            this._currentPhase = NumberUtils.randomRange(-0.8,-1);
            this._badPhases += 1;
            this._phaseTime = this.BAD_DURATION * NumberUtils.randomRange(0.2,1);
            this._badPhaseDirection = NumberUtils.randomRange(-180,180);
            if(tasFullPower) { tasFullPowerBad++; }
         }
         if(this._currentPhase >= this.GOOD_MIN_POWER)
         {
            this.stopSound2();
         }
         else if(this._currentPhase >= 0)
         {
            if(_loc1_ < 0)
            {
               this.stopSound2();
            }
         }
         else if(_loc1_ >= 0)
         {
            this.stopSound2();
         }
      }
   }
}


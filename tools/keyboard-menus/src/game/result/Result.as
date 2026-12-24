package src.game.result
{
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.MouseEvent;
   import lbg.debug.Log;
   import src.Main;
   import src.audio.Audio;
   import src.audio.Music;
   import src.compound.CompoundNumber;
   import src.compound.Mod;
   import src.game.StatHooks;
   import src.game.StatsOfTheDay;
   import src.gui.MainMenu;
   import src.gui.Transition;
   import src.shop.ShopTooltip;
   import src.system.GameState;
   import src.system.GameStateItem;
   import src.system.Global;
   import src.system.Input;
   import src.system.Metrics;
   import src.system.ProfileState;
   
   public class Result extends Sprite
   {
      
      public var dim:ResultScreenDim;
      
      public var resultScreen:ResultScreen;
      
      protected var _balanceScore:Number = 0;
      
      protected var _rewardsApplied:Boolean = false;
      
      protected var _stats:StatsOfTheDay;
      
      protected var _fidelityCardBp:Number = 0;
      
      public function Result(param1:StatsOfTheDay, param2:Boolean = false)
      {
         var _loc12_:Number = NaN;
         var _loc19_:Number = NaN;
         var _loc20_:Number = NaN;
         var _loc21_:Node = null;
         var _loc22_:Number = NaN;
         var _loc23_:Number = NaN;
         var _loc24_:Node = null;
         var _loc25_:Number = NaN;
         var _loc26_:Number = NaN;
         var _loc27_:Number = NaN;
         var _loc28_:Number = NaN;
         var _loc29_:Number = NaN;
         var _loc30_:Number = NaN;
         var _loc31_:Node = null;
         super();
         if(!param2)
         {
            Audio.fadeAllAudio();
            Music.playResultsMusic();
         }
         this.dim = new ResultScreenDim();
         addChild(this.dim);
         this.resultScreen = new ResultScreen();
         addChild(this.resultScreen);
         param1.stopCurrentDayStats();
         this._stats = param1;
         var _loc11_:GameState = ProfileState.instance.currentGameState;
         var _loc13_:Number = Global.originalBalance ? Math.max(Math.abs(param1.maxDistanceLeft),param1.maxDistanceRight) : param1.maxDistanceRight;
         if(ProfileState.instance.currentGameState.gameMode == "Classic Mode")
         {
            _loc11_.previousDaysScores.push(_loc13_);
            _loc12_ = Global.rewardForDistance(_loc13_);
         }
         else
         {
            _loc11_.previousDaysScores.push(param1.maxAltitude);
            _loc12_ = Global.rewardForAltitude(param1.maxAltitude);
         }
         var _loc14_:Number = Global.rewardForDuration(param1.newFlightTime,_loc12_);
         var _loc15_:Number = Global.rewardForSpeed(param1.maxSpeed,_loc12_,_loc14_);
         _loc11_.bestAltitude = Math.max(_loc11_.bestAltitude,param1.maxAltitude);
         _loc11_.bestDuration = Math.max(_loc11_.bestDuration,param1.newFlightTime);
         _loc11_.bestSpeed = Math.max(_loc11_.bestSpeed,param1.maxSpeed);
         _loc11_.classicTopDistance.value = Math.max(_loc11_.classicTopDistance.value,_loc13_);
         if(ProfileState.instance.currentGameState.gameMode == "Classic Mode")
         {
            this.resultScreen.addNode("Distance",_loc12_,_loc13_ / _loc11_.classicTopDistance.value,-12);
         }
         else
         {
            this.resultScreen.addNode("Altitude reached",_loc12_,param1.maxAltitude / _loc11_.bestAltitude,-12);
         }
         this.resultScreen.addNode("Air time",_loc14_,param1.newFlightTime / _loc11_.bestDuration,35);
         this.resultScreen.addNode("Max speed",_loc15_,param1.maxSpeed / _loc11_.bestSpeed,100);
         var _loc16_:Number = 0;
         if(Global.power4OnNextFlight)
         {
            _loc19_ = ProfileState.instance.bonusBuffsOn ? ProfileState.instance.bonusItems.bonusPowerSmashifier.statPower : 1;
            _loc20_ = Global.SMASHIFIER_MAX_BONUS * (1 - Math.pow(Global.SMASHIFIER_FALLOFF,param1.obstaclesHit));
            _loc16_ = Math.round((_loc12_ + _loc14_ + _loc15_) * _loc20_ * _loc19_);
            if(_loc16_ > 0)
            {
               _loc21_ = this.resultScreen.addNode("Obstacles smashed",_loc16_,Math.min(0.99,_loc20_ / Global.SMASHIFIER_MAX_BONUS),150);
               if(_loc16_ > _loc11_.bestSmashCash)
               {
                  _loc21_.markRecord();
               }
               _loc11_.bestSmashCash = Math.max(_loc11_.bestSmashCash,_loc16_);
            }
         }
         if(StatHooks.moneyMult.value != 1 || StatHooks.moneyFlat.value != 0)
         {
            _loc22_ = StatHooks.moneyFlat.value;
            _loc23_ = _loc12_ + _loc14_ + _loc15_ + _loc16_;
            _loc22_ += Math.round(_loc23_ * StatHooks.moneyMult.value - _loc23_);
            Log.log("Result -> Special:",_loc22_);
            if(_loc22_ != 0)
            {
               _loc11_.bestBonusMoney = Math.max(_loc11_.bestBonusMoney,_loc22_);
               _loc24_ = this.resultScreen.addNode("Bonus earnings",_loc22_,_loc22_ / _loc11_.bestBonusMoney,-70);
               _loc24_.setTextColor(4473924);
               this.resultScreen.addBreakdown(this.bonusBreakdown(_loc23_,this.resultScreen.getTotalCash() - _loc24_.cash,_loc24_.cash));
            }
         }
         if(ProfileState.instance.bonusBuffsOn && ProfileState.instance.bonusItems.bonusInterest.level >= 1)
         {
            _loc25_ = ProfileState.instance.currentGameState.cash.value;
            if(MainMenu.tasInterestOverrideEnabled)
            {
               // TAS brute-force fixed interest base cash: compute the stock
               // interest formula from a fixed base instead of current cash.
               _loc25_ = MainMenu.tasInterestBaseCash;
            }
            _loc26_ = ProfileState.instance.bonusItems.bonusInterest.statPower;
            _loc27_ = ProfileState.instance.bonusItems.bonusInterest.statFuel;
            _loc28_ = Math.round(Math.max(0,Math.min(_loc27_,_loc25_ * _loc26_)));
            Log.log("Result -> Interest:","cash:",_loc25_,"interest:",_loc26_,"cap:",_loc27_,"earnings:",_loc28_);
            if(_loc28_ != 0)
            {
               _loc11_.bestInterestEarnings = Math.max(_loc11_.bestInterestEarnings,_loc28_);
               _loc24_ = this.resultScreen.addNode("Daily interest",_loc28_,_loc28_ / _loc11_.bestInterestEarnings,-105);
               _loc24_.setTextColor(5592405);
            }
         }
         var _loc17_:Number = 0;
         switch(param1.currentPayload)
         {
            case "payload1":
               _loc17_ = 0;
               break;
            case "payload2":
               _loc17_ = 0.15;
               break;
            case "payload3":
               _loc17_ = 0.5;
               break;
            case "payload4":
               _loc17_ = 1;
         }
         if(_loc17_ != 0)
         {
            _loc29_ = (_loc12_ + _loc14_ + _loc15_) * _loc17_;
            _loc11_.bestPayloadBonus = Math.max(_loc11_.bestPayloadBonus,_loc29_);
            Log.log("Result -> Payload bonus:",_loc29_);
            if(_loc29_ != 0)
            {
               _loc24_ = this.resultScreen.addNode("Payload Bonus",_loc29_,_loc29_ / _loc11_.bestPayloadBonus,-120);
               _loc24_.setTextColor(6710886);
            }
         }
         var _loc18_:GameStateItem = ProfileState.instance.bonusItems.bonusBpPerDay;
         if(_loc18_.level >= 1)
         {
            this._fidelityCardBp = Global.originalBalance ? _loc18_.statPower : Global.fidelityCardBp(_loc18_.statPower,param1.newFlightTime);
            _loc30_ = this._fidelityCardBp;
            if(ProfileState.instance.rewardsData.bonusPointMultEnabled)
            {
               _loc30_ *= ProfileState.instance.rewardsData.bonusPointMult;
            }
            _loc31_ = this.resultScreen.addNode("Fidelity Card",0,this._fidelityCardBp / _loc18_.statPower,70);
            _loc31_.showBonusPoints(_loc30_);
         }
         if(_loc11_.gameMode != "Sandbox")
         {
            param1.updateProfileStats();
         }
         ProfileState.instance.currentGameState.day.value += 1;
         Input.instance.basicCommands.anyKey.signalCommandDown.add(this.onKeyDown);
         addEventListener(Event.ADDED_TO_STAGE,this.added);
      }
      
      protected function bonusBreakdown(param1:Number, param2:Number, param3:Number) : Array
      {
         var _loc7_:Mod = null;
         var _loc8_:Array = null;
         var _loc9_:Number = NaN;
         var _loc10_:Object = null;
         var _loc11_:Object = null;
         var _loc4_:Array = [];
         var _loc5_:CompoundNumber = StatHooks.moneyMult;
         var _loc6_:Number = param1;
         if(_loc5_.base != 1)
         {
            _loc4_.push({
               "label":"Sandbox money " + this.multiplierText(_loc5_.base),
               "cash":Math.round(_loc6_ * (_loc5_.base - 1))
            });
            _loc6_ *= _loc5_.base;
         }
         for each(_loc7_ in _loc5_.mods)
         {
            if(_loc7_.mul != 1)
            {
               _loc4_.push({
                  "label":(_loc7_.label || "Other") + " " + this.multiplierText(_loc7_.mul),
                  "cash":Math.round(_loc6_ * (_loc7_.mul - 1))
               });
               _loc6_ *= _loc7_.mul;
            }
         }
         _loc8_ = _loc4_.concat();
         for each(_loc7_ in _loc5_.mods)
         {
            if(_loc7_.add != 0)
            {
               _loc8_.push({
                  "label":(_loc7_.label || "Other") + " +" + Number((_loc7_.add * 100).toFixed(1)) + "%",
                  "cash":Math.round(param2 * _loc7_.add)
               });
            }
         }
         for each(_loc7_ in StatHooks.moneyFlat.mods)
         {
            if(_loc7_.add != 0)
            {
               _loc8_.push({
                  "label":_loc7_.label || "Other",
                  "cash":Math.round(_loc7_.add)
               });
            }
         }
         _loc9_ = 0;
         for each(_loc10_ in _loc8_)
         {
            _loc9_ += _loc10_.cash;
         }
         _loc11_ = null;
         for each(_loc10_ in ((_loc4_.length > 0) ? _loc4_ : _loc8_))
         {
            if(_loc11_ == null || Math.abs(_loc10_.cash) > Math.abs(_loc11_.cash))
            {
               _loc11_ = _loc10_;
            }
         }
         if(_loc11_)
         {
            _loc11_.cash += param3 - _loc9_;
         }
         return _loc8_;
      }
      
      protected function multiplierText(param1:Number) : String
      {
         return Number(param1.toFixed(3)) + "x";
      }
      
      private function added(param1:Event) : void
      {
         removeEventListener(Event.ADDED_TO_STAGE,this.added);
         stage.addEventListener(MouseEvent.MOUSE_DOWN,this.onMouseDown);
      }
      
      private function onMouseDown(param1:MouseEvent) : void
      {
         this.onKeyDown();
      }
      
      private function onKeyDown() : void
      {
         if(Main.instance.gamePaused)
         {
            return;
         }
         if(this.resultScreen.animationCompleted)
         {
            this.applyDailyRewards();
            ShopTooltip.hideAll();
            Input.instance.basicCommands.anyKey.signalCommandDown.remove(this.onKeyDown);
            if(stage)
            {
               stage.removeEventListener(MouseEvent.MOUSE_DOWN,this.onMouseDown);
            }
            Transition.transitionTo(this.destroy,Main.gameToShop);
         }
         else
         {
            this.resultScreen.forceShowUp();
            this.dim.gotoAndStop("end");
         }
      }
      
      public function applyDailyRewards() : void
      {
         if(this._rewardsApplied != true)
         {
            this._rewardsApplied = true;
            Log.log("Flight ends: altitude",Math.round(this._stats.maxAltitude),"distance",Math.round(Math.max(Math.abs(this._stats.maxDistanceLeft),this._stats.maxDistanceRight)),"top speed",Math.round(this._stats.maxSpeed),"time",(this._stats.newFlightTime / 1000).toFixed(1) + "s","obstacles",this._stats.obstaclesHit,"payload",this._stats.currentPayload || "none","cash",this.resultScreen.getTotalCash());
            ProfileState.instance.currentGameState.cash.value += this.resultScreen.getTotalCash();
            if(ProfileState.instance.currentGameState.gameMode == "Sandbox")
            {
               ProfileState.instance.stats.totalSandboxDays += 1;
               Log.log("Sandbox mode progress:",ProfileState.instance.stats.totalSandboxDays);
            }
            else
            {
               ProfileState.instance.stats.totalCash += this.resultScreen.getTotalCash();
            }
            ProfileState.instance.stats.totalDays += 1;
            ProfileState.earnBonusPoints(this._fidelityCardBp);
            Metrics.flight(this._stats,this.resultScreen.getTotalCash());
         }
      }
      
      public function destroy() : void
      {
         if(this.resultScreen)
         {
            this.resultScreen.destroy();
         }
         this.resultScreen = null;
         if(this.dim)
         {
            this.dim.destroy();
         }
         this.dim = null;
         Input.instance.basicCommands.anyKey.signalCommandDown.remove(this.onKeyDown);
         if(stage)
         {
            stage.removeEventListener(MouseEvent.MOUSE_DOWN,this.onMouseDown);
         }
         while(numChildren >= 1)
         {
            removeChildAt(0);
         }
         if(parent)
         {
            parent.removeChild(this);
         }
      }
   }
}


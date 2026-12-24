package src.game.gameobjects.player.launcher
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import lbg.debug.Log;
   import lbg.utils.ArrayUtils;
   import org.osflash.signals.Signal;
   import src.Main;
   import src.UiScaler;
   import src.game.DeltaMovieClipWrapper;
   import src.game.GameCamera;
   import src.system.GameStateItem;
   import src.system.Input;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol4300")]
   public class RussianRouletteBarrel extends MovieClip
   {
      
      public var cylinder:MovieClip;
      
      public var fireSignal:Signal = new Signal(Number);
      
      public var spinSignal:Signal = new Signal();
      
      protected var _wrapper:DeltaMovieClipWrapper;
      
      protected var _targets:Vector.<MovieClip> = new Vector.<MovieClip>();
      
      protected var _bullets:Array = new Array();
      
      protected var _offset:int;
      
      protected var _keysChecked:Boolean = false;
      
      public function RussianRouletteBarrel(param1:GameStateItem)
      {
         var _loc2_:int = 0;
         var _loc3_:MovieClip = null;
         super();
         scaleY = 1.4;
         scaleX = 1.4;
         x = 570;
         y = 230;
         GameCamera.instance.addChildToFixedLayer(this,3);
         this._wrapper = new DeltaMovieClipWrapper(this);
         this._wrapper.useDeltaTime = false;
         this._targets.push(this.cylinder.target1);
         this._targets.push(this.cylinder.target2);
         this._targets.push(this.cylinder.target3);
         this._targets.push(this.cylinder.target4);
         this._targets.push(this.cylinder.target5);
         this._targets.push(this.cylinder.target6);
         _loc2_ = 0;
         while(_loc2_ < param1.statStageSlots)
         {
            _loc3_ = new RussianRouletteBullet();
            _loc3_.gotoAndStop("great");
            this._bullets.push(_loc3_);
            _loc2_++;
         }
         _loc2_ = 0;
         while(_loc2_ < param1.statSpecial)
         {
            _loc3_ = new RussianRouletteBullet();
            _loc3_.gotoAndStop("bad");
            this._bullets.push(_loc3_);
            _loc2_++;
         }
         _loc2_ = 0;
         while(_loc2_ < 6 - param1.statStageSlots - param1.statSpecial)
         {
            _loc3_ = new RussianRouletteBullet();
            _loc3_.gotoAndStop("good");
            this._bullets.push(_loc3_);
            _loc2_++;
         }
         var _tasSh:Array = this._bullets.slice();
                  var _tasShN:Number = _tasSh.length;
                  var _tasShi:int = 0;
                  while(_tasShi < _tasShN)
                  {
                     var _tasShTmp:* = _tasSh[_tasShi];
                     var _tasShj:int = Math.floor(MainMenu.tasRandom("roulette") * (_tasShN - 0.001));
                     _tasSh[_tasShi] = _tasSh[_tasShj];
                     _tasSh[_tasShj] = _tasShTmp;
                     _tasShi++;
                  }
                  this._bullets = _tasSh;
         _loc2_ = 0;
         while(_loc2_ < 6)
         {
            this.cylinder.addChild(this._bullets[_loc2_] as MovieClip);
            this._bullets[_loc2_].x = this._targets[_loc2_].x;
            this._bullets[_loc2_].y = this._targets[_loc2_].y;
            _loc2_++;
         }
         Input.instance.basicCommands.anyKeyOrMouse.signalCommandDown.add(this.spin);
         UiScaler.addAbsolute(this);
      }
      
      public static function pickedShot() : String
      {
         if(ProfileState.instance.currentGameState.gameMode != "Sandbox")
         {
            return null;
         }
         if(Input.isCommandActiveOrTrigger(Input.metaBoost))
         {
            return "great";
         }
         if(Input.isCommandActiveOrTrigger(Input.metaLeft) || Input.isCommandActiveOrTrigger(Input.metaRight))
         {
            return "good";
         }
         if(Input.isCommandActiveOrTrigger(Input.metaDown))
         {
            return "bad";
         }
         return null;
      }
      
      private function spin() : void
      {
         var _loc1_:int = 0;
         var _loc2_:int = 0;
         if(Input.shouldIgnoreLaunchInput())
         {
            return;
         }
         Input.instance.basicCommands.anyKeyOrMouse.signalCommandDown.remove(this.spin);
         this.spinSignal.dispatch();
         this._wrapper.setToSpecial();
         this._offset = int(MainMenu.tasRandom("roulette") * 5.999);
         _loc1_ = 0;
         while(_loc1_ < 6)
         {
            _loc2_ = _loc1_ + this._offset >= 6 ? int(_loc1_ + this._offset - 6) : int(_loc1_ + this._offset);
            this._bullets[_loc2_].x = this._targets[_loc1_].x;
            this._bullets[_loc2_].y = this._targets[_loc1_].y;
            _loc1_++;
         }
         var _loc3_:String = pickedShot();
         if(_loc3_)
         {
            this.strike(_loc3_);
         }
         this._keysChecked = true;
         Main.unsafeTickSignal.add(this.tick);
      }
      
      public function destroy() : void
      {
         Main.unsafeTickSignal.remove(this.tick);
         Input.instance.basicCommands.anyKeyOrMouse.signalCommandDown.remove(this.spin);
         if(this._wrapper)
         {
            this._wrapper.destroy();
         }
         this._wrapper = null;
         this.fireSignal.removeAll();
         this.spinSignal.removeAll();
         if(parent)
         {
            parent.removeChild(this);
         }
      }
      
      protected function strike(param1:String) : void
      {
         var _loc2_:int = 0;
         var _loc3_:int = 0;
         _loc2_ = 0;
         while(_loc2_ < 6 && this._bullets[_loc2_].currentLabel != param1)
         {
            _loc2_++;
         }
         if(_loc2_ < 6)
         {
            this._offset = _loc2_;
            _loc2_ = 0;
            while(_loc2_ < 6)
            {
               _loc3_ = _loc2_ + this._offset >= 6 ? int(_loc2_ + this._offset - 6) : int(_loc2_ + this._offset);
               this._bullets[_loc3_].x = this._targets[_loc2_].x;
               this._bullets[_loc3_].y = this._targets[_loc2_].y;
               _loc2_++;
            }
         }
         else
         {
            this._bullets[this._offset].gotoAndStop(param1);
         }
      }
      
      private function tick(param1:Number) : void
      {
         var _loc2_:String = null;
         if(!this._keysChecked)
         {
            this._keysChecked = true;
            _loc2_ = pickedShot();
            if(_loc2_)
            {
               this.strike(_loc2_);
            }
         }
         if(this._wrapper.currentLabel == "specialEnd")
         {
            this._wrapper.setToDeath();
            switch(this._bullets[this._offset].currentLabel)
            {
               case "great":
                  this.fireSignal.dispatch(2);
                  break;
               case "good":
                  this.fireSignal.dispatch(1);
                  break;
               case "bad":
                  this.fireSignal.dispatch(0);
                  break;
               default:
                  Log.log("RussianRouletteBarrel tick() error - Incorrect bullet currentLabel");
                  this.fireSignal.dispatch(0);
            }
         }
      }
   }
}


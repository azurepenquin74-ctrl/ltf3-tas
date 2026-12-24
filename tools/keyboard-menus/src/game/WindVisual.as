package src.game
{
   import src.gui.MainMenu;
   import flash.display.Sprite;
   import lbg.components.NumberBuffer;
   import lbg.compositetick.FixedSteps;
   import lbg.utils.NumberUtils;
   import org.osflash.signals.Signal;
   import src.Main;
   import src.UiScaler;
   import src.system.Global;
   import src.system.ProfileState;
   
   public class WindVisual extends Sprite
   {
      
      protected const SNOW_STOP_START_ALT:Number = 0.6;
      
      protected const SNOW_STOP_END_ALT:Number = 0.9;
      
      protected var _spawnDuration:Number = 7;
      
      protected var _spawnTime:Number = 0;
      
      protected var _snowMultFromAltitude:Number = 1;
      
      protected var _dayOver:Boolean = false;
      
      protected var _snowflakeSignal:Signal = new Signal(Number,Number);
      
      protected var _bufferedWind:NumberBuffer = new NumberBuffer(30,0);
      
      protected var _steps:FixedSteps = new FixedSteps();
      
      public function WindVisual()
      {
         super();
         Main.unsafeTickSignal.add(this.tick);
         GameMediator.updatePlayerAltitude.add(this.updateAltitude);
         GameMediator.finishDay.addOnce(this.onFinishDay);
      }
      
      protected function onFinishDay() : void
      {
         this._dayOver = true;
      }
      
      protected function updateAltitude(param1:Number) : void
      {
         this._snowMultFromAltitude = NumberUtils.interpolate2(1,0,Global.spaceAltitude * this.SNOW_STOP_START_ALT,Global.spaceAltitude * this.SNOW_STOP_END_ALT,param1);
      }
      
      public function tick(param1:Number) : void
      {
         if(ProfileState.instance.optionSmoke == "Off")
         {
            return;
         }
         var _loc2_:Number = WindEngine.wind;
         var _loc3_:* = this._dayOver ? 0 : this._steps.take(Main.frames(param1));
         while(_loc3_ > 0)
         {
            this._bufferedWind.add(_loc2_);
            this._spawnTime += Math.abs(this._bufferedWind.value) * this._snowMultFromAltitude;
            if(this._spawnTime >= this._spawnDuration)
            {
               this.createSnowFlake(this._bufferedWind.value);
               this._spawnTime = 0;
            }
            _loc3_--;
         }
         this._snowflakeSignal.dispatch(param1,this._bufferedWind.value);
      }
      
      protected function createSnowFlake(param1:Number) : void
      {
         var _loc2_:WindVisualSnow = null;
         _loc2_ = new WindVisualSnow(this._snowflakeSignal,this);
         if(param1 >= 0)
         {
            _loc2_.x = -10;
            _loc2_.y = MainMenu.tasRandom("windVisual") * 640 - 100;
         }
         else
         {
            _loc2_.x = UiScaler.maxWidthAtCurrentRatio + 10;
            _loc2_.y = MainMenu.tasRandom("windVisual") * 640 - 100;
         }
      }
      
      public function destroy() : void
      {
         GameMediator.updatePlayerAltitude.remove(this.updateAltitude);
         GameMediator.finishDay.remove(this.onFinishDay);
         Main.unsafeTickSignal.remove(this.tick);
         if(this._snowflakeSignal)
         {
            this._snowflakeSignal.removeAll();
         }
         this._snowflakeSignal = null;
         if(this._bufferedWind)
         {
            this._bufferedWind.destroy();
         }
         this._bufferedWind = null;
         while(numChildren >= 1)
         {
            removeChildAt(numChildren - 1);
         }
         if(parent)
         {
            parent.removeChild(this);
         }
      }
   }
}


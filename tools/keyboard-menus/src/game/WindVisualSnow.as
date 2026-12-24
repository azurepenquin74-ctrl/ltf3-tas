package src.game
{
   import src.gui.MainMenu;
   import flash.display.DisplayObjectContainer;
   import flash.display.MovieClip;
   import lbg.utils.NumberUtils;
   import org.osflash.signals.Signal;
   import src.Main;
   import src.UiScaler;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol3633")]
   public class WindVisualSnow extends MovieClip
   {
      
      protected static const WIND_SPEED_MULT:Number = 4;
      
      protected static const OFFSCREEN_MARGIN:Number = 60;
      
      protected var _tickSignal:Signal;
      
      protected var _speed:Number;
      
      protected var _bufferedWind:Number = 0;
      
      protected var _bufferSpeed:Number = 0.15;
      
      protected var _fade:Number = 1;
      
      public function WindVisualSnow(param1:Signal, param2:DisplayObjectContainer)
      {
         super();
         var _loc3_:Number = MainMenu.tasRandom("windVisual");
         if(_loc3_ <= 0.3)
         {
            gotoAndStop(1);
            scaleX = scaleY = MainMenu.tasRandRange("windVisual", 0.6,1.2);
            this._speed = scaleX * 1.2;
         }
         else if(_loc3_ <= 0.5)
         {
            gotoAndStop(2);
            scaleX = scaleY = MainMenu.tasRandRange("windVisual", 0.6,1);
            this._speed = scaleX * 2.5;
         }
         else
         {
            gotoAndStop(3);
            scaleX = scaleY = MainMenu.tasRandRange("windVisual", 0.6,1);
            this._speed = scaleX * 0.9;
         }
         this._tickSignal = param1;
         this._tickSignal.add(this.tick);
         param2.addChild(this);
      }
      
      protected function tick(param1:Number, param2:Number) : void
      {
         var _loc3_:Number = NaN;
         _loc3_ = Main.frames(param1);
         var _loc4_:Number = Math.abs(this._bufferedWind) >= Math.abs(param2) ? this._bufferSpeed * 0.1 : this._bufferSpeed;
         this._bufferedWind -= (this._bufferedWind - param2) * NumberUtils.easeShare(_loc4_,_loc3_);
         y += this._speed * param1 + _loc3_;
         x += this._bufferedWind * this._speed * param1 * WIND_SPEED_MULT;
         if(y > UiScaler.UNSCALED_STAGE_HEIGHT + OFFSCREEN_MARGIN || x < -OFFSCREEN_MARGIN || x > UiScaler.maxWidthAtCurrentRatio + OFFSCREEN_MARGIN)
         {
            this.destroy();
            return;
         }
         if(Math.abs(this._bufferedWind) <= 0.1)
         {
            this._fade -= 4 / 256 * _loc3_;
            alpha = this._fade;
            if(this._fade <= 0)
            {
               this.destroy();
            }
         }
      }
      
      public function destroy() : void
      {
         if(this._tickSignal)
         {
            this._tickSignal.remove(this.tick);
         }
         this._tickSignal = null;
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


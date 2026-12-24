package src.game.gameobjects.player.launcher
{
   import flash.display.MovieClip;
   import lbg.utils.NumberUtils;
   import sound.SlingshotWhoosh;
   import src.Main;
   import src.audio.Audio;
   import src.game.DeltaMovieClipWrapper;
   import src.game.GameCamera;
   import src.game.GameEngine;
   import src.game.GameMediator;
   import src.game.GameToolTip;
   import src.game.gameobjects.player.Player;
   import src.system.GameStateItem;
   import src.system.Input;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol4255")]
   public class Slingshot extends AbstractLauncher
   {
      
      public var band:MovieClip;
      
      protected var _wrapper:DeltaMovieClipWrapper;
      
      protected var _tickFunction:Function;
      
      protected var _pullNorm:Number = 0;
      
      protected var _pendingRelease:Boolean = false;
      
      protected var _pausedDuringPull:Boolean = false;
      
      protected const BEST_PULL_VALUE:Number = 0.75;
      
      protected const WORST_PULL_MULT:Number = 0.2;
      
      // TAS read-only diagnostics (exposed in TAS_day state): record how many
      // pull ticks actually ran, the final pullNorm, the item's statSpecial
      // step, and the power multiplier computed in keyUp. These are copies of
      // stock values only; gameplay code/paths are unchanged.
      public static var tasLastPullTicks:int = 0;
      public static var tasLastPullNorm:Number = NaN;
      public static var tasLastPullStep:Number = NaN;
      public static var tasLastPowerMult:Number = NaN;
      public static var tasPulling:Boolean = false;
      public static var tasCurrentPullTicks:int = 0;
      // DAY single-click Slingshot hold limit in actual pull ticks. 0 = off
      // (normal gameplay / non-planner). MainMenu sets this before the DAY
      // click so tickPull releases at the exact held game frame even when a
      // fast-forward GUI tick executes two fixed launcher steps in one tick.
      public static var tasHoldLimit:int = 0;
      
      protected var _tasPullTicks:int = 0;
      
      public function Slingshot(param1:Player, param2:GameStateItem, param3:GameEngine)
      {
         super(param1,param2,param3);
         tasLastPullTicks = 0;
         tasLastPullNorm = NaN;
         tasLastPullStep = isNaN(this._item.statSpecial) ? NaN : this._item.statSpecial;
         tasLastPowerMult = NaN;
         tasPulling = false;
         tasCurrentPullTicks = 0;
         tasHoldLimit = 0;
         this._tasPullTicks = 0;
         this._wrapper = new DeltaMovieClipWrapper(this);
         this._tickFunction = this.tickChangeDepth;
         Input.instance.basicCommands.anyKeyOrMouse.signalCommandDown.add(this.keyDown);
         GameToolTip.show("slingshot");
      }
      
      protected function keyDown() : void
      {
         if(ignoreLaunchInput)
         {
            return;
         }
         if(this._tickFunction == this.tickChangeDepth && Boolean(parent))
         {
            this.tickChangeDepth(0);
         }
         Input.instance.basicCommands.anyKeyOrMouse.signalCommandDown.remove(this.keyDown);
         Input.instance.basicCommands.anyKeyOrMouse.signalCommandUp.add(this.keyUp);
         GameMediator.gamePaused.add(this.onGamePaused);
         this._tasPullTicks = 0;
         tasCurrentPullTicks = 0;
         tasPulling = true;
         this._tickFunction = this.tickPull;
      }
      
      protected function onGamePaused() : void
      {
         this._pausedDuringPull = true;
      }
      
      protected function keyUp() : void
      {
         var _loc1_:Number = NaN;
         if(Main.instance.gamePaused)
         {
            this._pendingRelease = true;
            return;
         }
         this._pendingRelease = false;
         this._pausedDuringPull = false;
         GameMediator.gamePaused.remove(this.onGamePaused);
         Input.instance.basicCommands.anyKeyOrMouse.signalCommandUp.remove(this.keyUp);
         this._tickFunction = null;
         this._wrapper.setToDeath();
         if(this._pullNorm <= this.BEST_PULL_VALUE)
         {
            _loc1_ = NumberUtils.interpolate2(this.WORST_PULL_MULT,1,0,this.BEST_PULL_VALUE,this._pullNorm,0.75);
         }
         else
         {
            _loc1_ = NumberUtils.interpolate2(1,this.WORST_PULL_MULT,this.BEST_PULL_VALUE,1,this._pullNorm,1.25);
         }
         GameToolTip.hide();
         movePlayerOnTarget(this.band);
         Audio.playSound(SlingshotWhoosh).volume = NumberUtils.interpolate2(0.3,1,0,1,this._pullNorm);
         tasPulling = false;
         tasCurrentPullTicks = this._tasPullTicks;
         tasLastPullTicks = this._tasPullTicks;
         tasLastPullNorm = this._pullNorm;
         tasLastPullStep = this._item == null ? NaN : Number(this._item.statSpecial);
         tasLastPowerMult = _loc1_;
         this.applyPower(_loc1_);
         finalizeTakeoff();
      }
      
      override protected function stepTick(param1:Number) : void
      {
         if(Boolean(this._tickFunction))
         {
            this._tickFunction(param1);
         }
      }
      
      protected function tickChangeDepth(param1:Number) : void
      {
         parent.removeChild(this);
         GameCamera.instance.addChildToMovingLayer(this,0);
         this._tickFunction = this.tickWait;
      }
      
      protected function tickWait(param1:Number) : void
      {
         movePlayerOnTarget(this.band);
      }
      
      protected function tickPull(param1:Number) : void
      {
         if(this._pendingRelease || this._pausedDuringPull && !Input.instance.basicCommands.anyKeyOrMouse.isDown)
         {
            this.keyUp();
            return;
         }
         this._pausedDuringPull = false;
         this._tasPullTicks++;
         tasCurrentPullTicks = this._tasPullTicks;
         this._pullNorm += _item.statSpecial;
         this._pullNorm = Math.min(1,this._pullNorm);
         this._wrapper.interpolateLabel("specialStart",this._pullNorm);
         movePlayerOnTarget(this.band);
         if(tasHoldLimit > 0 && this._tasPullTicks >= tasHoldLimit)
         {
            this.keyUp();
            return;
         }
         if(this._pullNorm >= 1)
         {
            this.keyUp();
         }
      }
      
      protected function applyPower(param1:Number) : void
      {
         var _loc2_:Number = launcherBasePower;
         var _loc3_:Number = _item.getPowerAtWeightMult(_player.getBody().mass);
         applyLauncherThrust(_loc2_ * _loc3_ * param1);
      }
      
      override public function destroy() : void
      {
         tasPulling = false;
         GameMediator.gamePaused.remove(this.onGamePaused);
         Input.instance.basicCommands.anyKeyOrMouse.signalCommandDown.remove(this.keyDown);
         Input.instance.basicCommands.anyKeyOrMouse.signalCommandUp.remove(this.keyUp);
         if(this._wrapper)
         {
            this._wrapper.destroy();
         }
         this._wrapper = null;
         super.destroy();
      }
   }
}


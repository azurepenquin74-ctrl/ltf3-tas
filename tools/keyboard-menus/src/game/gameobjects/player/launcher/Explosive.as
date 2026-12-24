package src.game.gameobjects.player.launcher
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import sound.Explode2;
   import src.audio.Audio;
   import src.game.DeltaMovieClipWrapper;
   import src.game.GameEngine;
   import src.game.gameobjects.player.Player;
   import src.system.GameStateItem;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol4559")]
   public class Explosive extends AbstractLauncher
   {
      
      public var target:MovieClip;
      
      protected var _anim:MovieClip;
      
      protected var _animWrapper:DeltaMovieClipWrapper;
      
      protected var _explosiveWrapper:DeltaMovieClipWrapper;
      
      protected var _tickFunction:Function;
      
      public function Explosive(param1:Player, param2:GameStateItem, param3:GameEngine)
      {
         super(param1,param2,param3);
         this.startRandomAnimation();
         this._explosiveWrapper = new DeltaMovieClipWrapper(this);
         this._explosiveWrapper.stop();
         this._tickFunction = this.tickAnim;
      }
      
      private function startRandomAnimation() : void
      {
         var _loc1_:Number = MainMenu.tasRandom("cutscene");
         if(ProfileState.instance.currentGameState.gameMode == "Classic Mode")
         {
            _loc1_ = 0;
         }
         if(_loc1_ <= 0.8)
         {
            this._anim = new ExplosiveTrigger1();
         }
         else if(_loc1_ <= 0.9)
         {
            this._anim = new ExplosiveTrigger2();
         }
         else if(_loc1_ <= 1)
         {
            this._anim = new ExplosiveTrigger3();
         }
         else
         {
            this._anim = new ExplosiveTrigger1();
         }
         this._animWrapper = new DeltaMovieClipWrapper(this._anim);
         addChild(this._anim);
      }
      
      override protected function stepTick(param1:Number) : void
      {
         this._tickFunction(param1);
         if(!_takeoffFinalized)
         {
            movePlayerOnTarget(this.target);
         }
      }
      
      protected function tickAnim(param1:Number) : void
      {
         if(this._animWrapper.currentLabel == "deathEnd")
         {
            this._tickFunction = this.tickExplode;
            this._explosiveWrapper.setToSpecial();
            this._explosiveWrapper.play();
         }
      }
      
      protected function tickExplode(param1:Number) : void
      {
         if(this._explosiveWrapper.currentLabel == "specialEnd")
         {
            this.explode();
            Audio.playSound(Explode2);
            this.launchPlayer();
            finalizeTakeoff();
         }
      }
      
      protected function explode() : void
      {
         this._explosiveWrapper.setToDeath();
      }
      
      protected function launchPlayer() : void
      {
         var _loc1_:Number = launcherBasePower;
         var _loc2_:Number = _item.getPowerAtWeightMult(_player.getBody().mass);
         applyLauncherThrust(_loc1_ * _loc2_);
      }
      
      override public function destroy() : void
      {
         if(this._animWrapper)
         {
            this._animWrapper.destroy();
         }
         this._animWrapper = null;
         if(this._explosiveWrapper)
         {
            this._explosiveWrapper.destroy();
         }
         this._explosiveWrapper = null;
         super.destroy();
      }
   }
}


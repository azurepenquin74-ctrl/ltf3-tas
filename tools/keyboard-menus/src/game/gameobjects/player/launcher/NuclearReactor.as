package src.game.gameobjects.player.launcher
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import lbg.utils.NumberUtils;
   import sound.ExplosionFar;
   import src.audio.Audio;
   import src.compound.Mod;
   import src.game.DeltaMovieClipWrapper;
   import src.game.GameCamera;
   import src.game.GameEngine;
   import src.game.StatHooks;
   import src.game.gameobjects.player.Player;
   import src.game.particles.AbstractParticle;
   import src.game.particles.Particles;
   import src.system.GameStateItem;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol4457")]
   public class NuclearReactor extends AbstractLauncher
   {
      
      public var target:MovieClip;
      
      protected var _anim:MovieClip;
      
      protected var _wrapper:DeltaMovieClipWrapper;
      
      protected var _tickFunction:Function;
      
      protected var _cameraModY:Mod;
      
      public function NuclearReactor(param1:Player, param2:GameStateItem, param3:GameEngine)
      {
         super(param1,param2,param3);
         var _loc4_:Number = MainMenu.tasRandom("cutscene");
         if(_loc4_ <= 0.3)
         {
            this._anim = new NuclearReactorAnim1();
         }
         else if(_loc4_ <= 0.6)
         {
            this._anim = new NuclearReactorAnim4();
         }
         else if(_loc4_ <= 0.9)
         {
            this._anim = new NuclearReactorAnim3();
         }
         else
         {
            this._anim = new NuclearReactorAnim2();
         }
         this._anim.gotoAndStop(1);
         GameCamera.instance.addChildToFixedLayer(this._anim,3);
         StatHooks.cameraZoomFloor = 2;
         this._cameraModY = StatHooks.cameraYOffset.addMod2(-80);
         _player.getMovieClip().visible = false;
         this._wrapper = new DeltaMovieClipWrapper(this);
         this._wrapper.stop();
         this._tickFunction = this.tickWaitForAnim;
      }
      
      override protected function stepTick(param1:Number) : void
      {
         if(this._anim.currentFrame < this._anim.totalFrames)
         {
            this._anim.nextFrame();
         }
         if(this._anim.currentLabel == "deathStart" && this._tickFunction == this.tickWaitForAnim)
         {
            this._tickFunction = this.tickWindUp;
         }
         this._tickFunction(param1);
      }
      
      protected function tickWaitForAnim(param1:Number) : void
      {
         movePlayerOnTarget(this.target);
      }
      
      protected function tickWindUp(param1:Number) : void
      {
         this._wrapper.tick(param1);
         movePlayerOnTarget(this.target);
         if(this._wrapper.currentLabel == "specialEnd")
         {
            StatHooks.cameraYOffset.removeMod(this._cameraModY);
            Audio.playSound(ExplosionFar);
            this.applyPower();
            StatHooks.cameraZoomFloor = 0;
            finalizeTakeoff();
            _player.getMovieClip().visible = true;
            this._wrapper.setToDeath();
            this.spawnSmoke();
            this._tickFunction = this.tickFinish;
         }
      }
      
      protected function spawnSmoke() : void
      {
         var _loc1_:int = 0;
         var _loc2_:AbstractParticle = null;
         _loc1_ = 0;
         while(_loc1_ <= 10)
         {
            _loc2_ = Particles.builder.smokeGrey(0,0,1.25,2,15 + Math.random() * 15,-90 + NumberUtils.randomBoth(30),this.target);
            _loc2_.vScale = 0.03;
            _loc2_.particleLife = 0;
            _loc2_.particleFadeLife = 100;
            _loc2_.baseAlpha = 0.6;
            _loc2_.drag = 0.01;
            _loc1_++;
         }
         Particles.builder.explosiveSmoke(0,0,1,1,1 + Math.random() * 2,-90,this.target);
      }
      
      protected function applyPower() : void
      {
         var _loc1_:Number = launcherBasePower;
         var _loc2_:Number = _item.getPowerAtWeightMult(_player.getBody().mass);
         applyLauncherThrust(_loc1_ * _loc2_);
      }
      
      protected function tickFinish(param1:Number) : void
      {
         this._wrapper.tick(param1);
         if(this._wrapper.currentLabel == "deathEnd")
         {
            this.finalizeLauncher();
         }
      }
      
      override protected function finalizeLauncher() : void
      {
         super.finalizeLauncher();
         if(Boolean(this._anim) && Boolean(this._anim.stage))
         {
            this._anim.parent.removeChild(this._anim);
         }
         this._anim = null;
         if(this._wrapper)
         {
            this._wrapper.destroy();
         }
         this._wrapper = null;
         this._tickFunction = null;
      }
      
      override public function destroy() : void
      {
         if(Boolean(this._anim) && Boolean(this._anim.parent))
         {
            this._anim.parent.removeChild(this._anim);
         }
         this._anim = null;
         if(this._wrapper)
         {
            this._wrapper.destroy();
         }
         this._wrapper = null;
         this._tickFunction = null;
         super.destroy();
      }
   }
}


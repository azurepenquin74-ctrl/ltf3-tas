package src.gui
{
   import cutscene.Credits;
   import cutscene.Ending;
   import cutscene.Intro;
   import cutscene.LBGIntro;
   import cutscene.MoonCrusher;
   import cutscene.NewGame;
   import cutscene.Superman;
   import flash.display.DisplayObjectContainer;
   import flash.display.MovieClip;
   import flash.display.SimpleButton;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.KeyboardEvent;
   import flash.events.MouseEvent;
   import flash.external.ExternalInterface;
   import flash.utils.setTimeout;
   import org.osflash.signals.Signal;
   import src.Main;
   import src.ScreenManager;
   import src.UiScaler;
   import src.audio.Audio;
   import src.cutscenes.CutsceneEvents;
   import src.game.GameMediator;
   import src.system.Global;
   import src.system.Input;
   import src.system.ProfileState;
   
   public class Cutscene extends Sprite
   {
      
      protected static var _smoothing:Cutscene;
      
      // TAS fast-skip pending finish callback (see endCutscene). The finish
      // function (screen load) is stored here and run by JS right after its
      // next addFrame() report closes the cutscene record (or by the timer
      // fallback if the TAS JS is not driving this SWF).
      protected static var _tasPendingFinishFn:Function = null;
      protected static var _tasPendingFinishParams:Array = null;
      
      public static function tasRunPendingFinish() : Boolean
      {
         var fn:Function = _tasPendingFinishFn;
         var params:Array = _tasPendingFinishParams;
         if(fn == null)
         {
            return false;
         }
         _tasPendingFinishFn = null;
         _tasPendingFinishParams = null;
         if(Main.instance != null)
         {
            Main.instance.sysButtonsShow();
         }
         if(params)
         {
            fn.apply(null,params);
         }
         else
         {
            fn();
         }
         return true;
      }
      
      protected static const CREDITS_SPEED_UP:int = 4;
      
      public var signalFinished:Signal = new Signal(Cutscene);
      
      protected var _cutscene:MovieClip;
      
      public var skipButton:SimpleButton = new SkipButton();
      
      protected var _skipButtonHolder:Sprite;
      
      protected var _finishFunction:Function;
      
      protected var _finishFunctionParams:Array;
      
      protected var _cutsceneEvents:CutsceneEvents;
      
      protected var _controls:PlaybackControls;
      
      protected var _paused:Boolean = false;
      
      protected var _stoppedClips:Vector.<MovieClip> = new Vector.<MovieClip>();
      
      protected var _jumpTo:int = 0;
      
      protected var _wasDragging:Boolean = false;
      
      protected var _mouseHeld:Boolean = false;
      
      protected var _keysHeld:Object = {};
      
      public function Cutscene(param1:MovieClip, param2:Function = null, ... rest)
      {
         super();
         this._cutscene = param1;
         this._finishFunction = param2;
         this._finishFunctionParams = rest;
         this._cutsceneEvents = new CutsceneEvents(this._cutscene,param2 == ScreenManager.loadVCR);
         addEventListener(Event.ADDED_TO_STAGE,this.added);
      }
      
      public static function playLBGIntro() : Cutscene
      {
         var _loc2_:Function = null;
         var _loc3_:Cutscene = null;
         var _loc1_:MovieClip = new LBGIntro();
         _loc2_ = ScreenManager.loadMainMenu;
         _loc3_ = new Cutscene(_loc1_,_loc2_);
         Main.mainLayer.addChild(_loc3_);
         Main.setScreenFrameRate(Global.defaultFramerate);
         _loc3_.x = 720 * 0.5;
         _loc3_.y = 540 * 0.5;
         _loc3_.skipButton.visible = false;
         _loc3_.skipButton.x = 8000;
         _loc3_.addEventListener(MouseEvent.CLICK,_loc3_.endCutscene,false,0,true);
         Main.instance.muteButtonToTop();
         return _loc3_;
      }
      
      public static function playEnding() : Cutscene
      {
         ProfileState.instance.cutsceneViewedStoryEnding = true;
         var _loc1_:MovieClip = new Ending();
         var _loc2_:Cutscene = new Cutscene(_loc1_,Cutscene.playCreditsFromEndGame);
         Main.mainLayer.addChild(_loc2_);
         Main.instance.muteButtonToTop();
         return _loc2_;
      }
      
      public static function playMoonCrusher(param1:Function) : Cutscene
      {
         ProfileState.instance.cutsceneViewedMoonCrusher = true;
         var _loc2_:MovieClip = new MoonCrusher();
         var _loc3_:Cutscene = new Cutscene(_loc2_,param1);
         Main.mainLayer.addChild(_loc3_);
         Main.instance.muteButtonToTop();
         return _loc3_;
      }
      
      public static function playNewGameIntro() : Cutscene
      {
         var _loc1_:MovieClip = new NewGame();
         var _loc2_:Cutscene = new Cutscene(_loc1_,ScreenManager.loadShop);
         Main.mainLayer.addChild(_loc2_);
         Main.instance.muteButtonToTop();
         return _loc2_;
      }
      
      public static function playSuperman() : Cutscene
      {
         ProfileState.instance.cutsceneViewedClassicEnding = true;
         var _loc1_:MovieClip = new Superman();
         var _loc2_:Cutscene = new Cutscene(_loc1_,ScreenManager.loadEndGameScreen);
         Main.mainLayer.addChild(_loc2_);
         Main.instance.muteButtonToTop();
         return _loc2_;
      }
      
      public static function playIntroFromVCR() : Cutscene
      {
         var _loc1_:MovieClip = new Intro();
         var _loc2_:Cutscene = new Cutscene(_loc1_,ScreenManager.loadVCR);
         Main.mainLayer.addChild(_loc2_);
         Main.instance.muteButtonToTop();
         return _loc2_;
      }
      
      public static function playEndingFromVCR() : Cutscene
      {
         var _loc1_:MovieClip = new Ending();
         var _loc2_:Cutscene = new Cutscene(_loc1_,ScreenManager.loadVCR);
         Main.mainLayer.addChild(_loc2_);
         Main.instance.muteButtonToTop();
         return _loc2_;
      }
      
      public static function playMoonCrusherFromVCR() : Cutscene
      {
         var _loc1_:MovieClip = new MoonCrusher();
         var _loc2_:Cutscene = new Cutscene(_loc1_,ScreenManager.loadVCR);
         Main.mainLayer.addChild(_loc2_);
         Main.instance.muteButtonToTop();
         return _loc2_;
      }
      
      public static function playNewGameIntroFromVCR() : Cutscene
      {
         var _loc1_:MovieClip = new NewGame();
         var _loc2_:Cutscene = new Cutscene(_loc1_,ScreenManager.loadVCR);
         Main.mainLayer.addChild(_loc2_);
         Main.instance.muteButtonToTop();
         return _loc2_;
      }
      
      public static function playSupermanFromVCR() : Cutscene
      {
         var _loc1_:MovieClip = new Superman();
         var _loc2_:Cutscene = new Cutscene(_loc1_,ScreenManager.loadVCR);
         Main.mainLayer.addChild(_loc2_);
         Main.instance.muteButtonToTop();
         return _loc2_;
      }
      
      public static function playCreditsFromVCR() : Cutscene
      {
         var _loc1_:MovieClip = new Credits();
         var _loc2_:Cutscene = new Cutscene(_loc1_,ScreenManager.loadVCR);
         Main.mainLayer.addChild(new CloudBg());
         Main.mainLayer.addChild(_loc2_);
         Main.setScreenFrameRate(40);
         Main.instance.muteButtonToTop();
         return _loc2_;
      }
      
      public static function playCreditsFromEndGame() : Cutscene
      {
         var _loc1_:MovieClip = new Credits();
         var _loc2_:Cutscene = new Cutscene(_loc1_,ScreenManager.loadEndGameScreen);
         Main.mainLayer.addChild(new CloudBg());
         Main.mainLayer.addChild(_loc2_);
         Main.setScreenFrameRate(40);
         Main.instance.muteButtonToTop();
         return _loc2_;
      }
      
      public static function playCreditsFromMenu() : Cutscene
      {
         var _loc1_:MovieClip = new Credits();
         var _loc2_:Cutscene = new Cutscene(_loc1_,Main.returnToMainMenu);
         Main.mainLayer.addChild(new CloudBg());
         Main.mainLayer.addChild(_loc2_);
         Main.setScreenFrameRate(40);
         Main.instance.muteButtonToTop();
         return _loc2_;
      }
      
      public static function get smoothing() : Boolean
      {
         return _smoothing != null;
      }
      
      private function added(param1:Event) : void
      {
         removeEventListener(Event.ADDED_TO_STAGE,this.added);
         Audio.destroyAllAudio();
         GameMediator.gamePaused.add(this.onGamePaused);
         GameMediator.gameResumed.add(this.onGameResumed);
         Input.esc.signalCommandDown.addOnce(this.endCutscene);
         addChild(this._cutscene);
         this._skipButtonHolder = new Sprite();
         this._skipButtonHolder.addChild(this.skipButton);
         Main.parentLayer.addChild(this._skipButtonHolder);
         Main.instance.muteButtonToTop();
         this._cutscene.addEventListener(Event.ENTER_FRAME,this.onEnterFrame);
         this.skipButton.addEventListener(MouseEvent.CLICK,this.onSkip);
         UiScaler.addAbsolute(this._cutscene,false,360);
         UiScaler.addAbsolute(this._skipButtonHolder,true);
         if(this._finishFunction == ScreenManager.loadVCR)
         {
            this._controls = new PlaybackControls();
            this._controls.seekSignal.add(this.onSeekAsked);
            this._controls.pauseSignal.add(this.togglePause);
            Main.parentLayer.addChild(this._controls);
            addEventListener(MouseEvent.CLICK,this.onClickPicture);
         }
         Main.setScreenFrameRate(24);
         this.smoothTimelines(true);
         if(this._cutscene is Credits && this._controls == null)
         {
            this.listenForHolds(true);
         }
      }
      
      protected function listenForHolds(param1:Boolean) : void
      {
         if(stage == null)
         {
            return;
         }
         var _loc2_:Function = param1 ? stage.addEventListener : stage.removeEventListener;
         _loc2_(MouseEvent.MOUSE_DOWN,this.onHoldChange);
         _loc2_(MouseEvent.MOUSE_UP,this.onHoldChange);
         _loc2_(KeyboardEvent.KEY_DOWN,this.onHoldChange);
         _loc2_(KeyboardEvent.KEY_UP,this.onHoldChange);
         _loc2_(Event.MOUSE_LEAVE,this.onHoldChange);
         _loc2_(Event.DEACTIVATE,this.onHoldChange);
         this._mouseHeld = false;
         this._keysHeld = {};
      }
      
      protected function onHoldChange(param1:Event) : void
      {
         switch(param1.type)
         {
            case MouseEvent.MOUSE_DOWN:
               this._mouseHeld = true;
               break;
            case MouseEvent.MOUSE_UP:
               this._mouseHeld = false;
               break;
            case KeyboardEvent.KEY_DOWN:
               this._keysHeld[KeyboardEvent(param1).keyCode] = true;
               break;
            case KeyboardEvent.KEY_UP:
               delete this._keysHeld[KeyboardEvent(param1).keyCode];
               break;
            default:
               this._mouseHeld = false;
               this._keysHeld = {};
         }
      }
      
      protected function get holding() : Boolean
      {
         var _loc1_:String = null;
         if(this._mouseHeld)
         {
            return true;
         }
         var _loc2_:int = 0;
         var _loc3_:* = this._keysHeld;
         for(_loc1_ in _loc3_)
         {
            return true;
         }
         return false;
      }
      
      protected function smoothTimelines(param1:Boolean) : void
      {
         if(param1)
         {
            _smoothing = this;
         }
         else
         {
            if(_smoothing != this)
            {
               return;
            }
            _smoothing = null;
         }
         if(ExternalInterface.available)
         {
            ExternalInterface.call("ltf3Display","smoothTimelines",param1);
         }
      }
      
      private function onGamePaused() : void
      {
         this._cutscene.stop();
      }
      
      private function onGameResumed() : void
      {
         if(!this._paused)
         {
            this._cutscene.play();
         }
      }
      
      public function get paused() : Boolean
      {
         return this._paused;
      }
      
      public function get controls() : PlaybackControls
      {
         return this._controls;
      }
      
      public function get timeline() : MovieClip
      {
         return this._cutscene;
      }
      
      public function togglePause() : void
      {
         var _loc1_:MovieClip = null;
         if(this._cutscene == null)
         {
            return;
         }
         this._paused = !this._paused;
         if(this._paused)
         {
            this._cutscene.stop();
            this.stopNestedClips(this._cutscene);
            Audio.pauseAllAudio();
         }
         else
         {
            for each(_loc1_ in this._stoppedClips)
            {
               _loc1_.play();
            }
            this._stoppedClips.length = 0;
            this._cutscene.play();
            Audio.resumeAllAudio();
         }
      }
      
      protected function stopNestedClips(param1:DisplayObjectContainer) : void
      {
         var _loc3_:MovieClip = null;
         var _loc4_:DisplayObjectContainer = null;
         var _loc2_:int = 0;
         while(_loc2_ < param1.numChildren)
         {
            _loc3_ = param1.getChildAt(_loc2_) as MovieClip;
            if(_loc3_ != null && _loc3_.isPlaying && _loc3_.totalFrames > 1)
            {
               _loc3_.stop();
               this._stoppedClips.push(_loc3_);
            }
            _loc4_ = param1.getChildAt(_loc2_) as DisplayObjectContainer;
            if(_loc4_ != null)
            {
               this.stopNestedClips(_loc4_);
            }
            _loc2_++;
         }
      }
      
      private function onClickPicture(param1:MouseEvent) : void
      {
         this.togglePause();
      }
      
      protected function onSeekAsked(param1:Number) : void
      {
         var _loc2_:int = Math.round(param1 * stage.frameRate) + 1;
         this._jumpTo = Math.max(1,Math.min(this._cutscene.totalFrames - stage.frameRate,_loc2_));
      }
      
      protected function updateControls() : void
      {
         var _loc1_:Boolean = this._controls.dragging;
         if(!(this._cutscene is Credits))
         {
            this._cutsceneEvents.skipping = _loc1_;
         }
         if(this._jumpTo > 0)
         {
            this._stoppedClips.length = 0;
            if(this._paused)
            {
               this._cutscene.gotoAndStop(this._jumpTo);
               this.stopNestedClips(this._cutscene);
            }
            else
            {
               this._cutscene.gotoAndPlay(this._jumpTo);
            }
            this._cutsceneEvents.jumpTo(this._jumpTo,stage.frameRate,!_loc1_);
            this._jumpTo = 0;
         }
         else if(this._wasDragging && !_loc1_)
         {
            this._cutsceneEvents.jumpTo(this._cutscene.currentFrame,stage.frameRate);
         }
         this._wasDragging = _loc1_;
         if(this._paused)
         {
            Audio.pauseAllAudio();
         }
         var _loc2_:Number = stage.frameRate;
         var _loc3_:Number = Math.min(UiScaler.maxWidthAtCurrentRatio - 30,this.skipButton.getBounds(Main.parentLayer).left - 20);
         this._controls.update((this._cutscene.currentFrame - 1) / _loc2_,this._cutscene.totalFrames / _loc2_,this._paused,30,_loc3_,UiScaler.UNSCALED_STAGE_HEIGHT - 24);
      }
      
      private function onSkip(param1:MouseEvent) : void
      {
         param1.stopImmediatePropagation();
         param1.stopPropagation();
         if(this._cutsceneEvents)
         {
            this._cutsceneEvents.skipping = true;
         }
         Audio.destroyAllAudio();
         this.endCutscene();
      }
      
      private function onEnterFrame(param1:Event) : void
      {
         if(this._controls != null)
         {
            this.updateControls();
         }
         if(this._cutscene is Credits && this._controls == null && this.holding)
         {
            this._cutscene.gotoAndPlay(Math.min(this._cutscene.currentFrame + CREDITS_SPEED_UP - 1,this._cutscene.totalFrames - 1));
         }
         if(this._cutsceneEvents)
         {
            this._cutsceneEvents.checkFrame(this._cutscene.currentFrame);
         }
         if(this._cutscene.currentFrame >= this._cutscene.totalFrames - 1)
         {
            this.endCutscene();
         }
      }
      
      public function endCutscene(param1:* = null) : void
      {
         var _loc2_:int = 0;
         // TAS fast-skip path: when screen transitions are disabled (fast
         // settings / auto-skip), there is no fade to wait for. The stock
         // Transition.fadeOut() still posted a guiTick callback, which ran in
         // the SAME SWF tick and synchronously loaded the next screen (e.g.
         // the shop). The cutscene stayed in Main.mainLayer until that tick
         // finished, so the per-frame cutscene timer included the whole
         // screen load and swung from ~200 ms to >1 s. Remove the cutscene in
         // this tick (restoring Main.speedChangeAllowed immediately) and run
         // the finish function on the next ENTER_FRAME, after the next
         // addFrame() report has closed the cutscene record. Fade-enabled
         // transitions keep the stock Transition.transitionTo path.
         var fastSkip:Boolean = !ProfileState.instance.optionEnableTransition;
         var finishFn:Function = null;
         var finishParams:Array = null;
         if(fastSkip)
         {
            finishFn = this._finishFunction;
            finishParams = this._finishFunctionParams;
            if(finishFn != null)
            {
               _tasPendingFinishFn = finishFn;
               _tasPendingFinishParams = finishParams;
            }
         }
         else
         {
            Transition.transitionTo(this.callFinishFunction,this.destroy);
         }
         this.listenForHolds(false);
         Input.esc.signalCommandDown.remove(this.endCutscene);
         if(this._cutsceneEvents)
         {
            this._cutsceneEvents.skipping = true;
         }
         if(this._cutscene is Credits)
         {
            Audio.fadeAllAudio();
         }
         else if(Boolean(this._cutscene) && this._cutscene.currentFrame < this._cutscene.totalFrames - 1)
         {
            Audio.destroyAllAudio();
         }
         Main.endScreenFrameRate();
         this.smoothTimelines(false);
         if(this._cutscene)
         {
            _loc2_ = this._cutscene.currentFrame;
            this._cutscene.gotoAndStop(this._cutscene.totalFrames);
            this._cutscene.removeEventListener(Event.ENTER_FRAME,this.onEnterFrame);
            if(this._cutsceneEvents)
            {
               this._cutsceneEvents.checkFrame(this._cutscene.currentFrame);
            }
            if(_loc2_ < this._cutscene.totalFrames - 1)
            {
               this._cutscene.visible = false;
            }
         }
         if(this.skipButton)
         {
            if(this.skipButton.parent)
            {
               this.skipButton.parent.removeChild(this.skipButton);
            }
            this.skipButton.removeEventListener(MouseEvent.CLICK,this.onSkip);
         }
         if(this._controls != null)
         {
            this._controls.destroy();
         }
         removeEventListener(MouseEvent.CLICK,this.onClickPicture);
         GameMediator.gamePaused.remove(this.onGamePaused);
         GameMediator.gameResumed.remove(this.onGameResumed);
         if(this.signalFinished)
         {
            this.signalFinished.dispatch(this);
         }
         if(fastSkip)
         {
            this.destroy();
            if(Boolean(finishFn))
            {
               // JS calls TAS_cutsceneFinish right after addFrame() observes
               // the cutscene is gone (next rendered frame starts, record
               // closes, then the next screen loads). Fallback for a SWF
               // driven without the TAS web UI so the screen still loads.
               setTimeout(tasRunPendingFinish,250);
            }
         }
      }
      
      public function callFinishFunction() : void
      {
         if(Boolean(this._finishFunction))
         {
            if(this._finishFunctionParams)
            {
               this._finishFunction.apply(null,this._finishFunctionParams);
            }
            else
            {
               this._finishFunction();
            }
         }
      }
      
      public function destroy() : void
      {
         if(_smoothing == null || _smoothing == this)
         {
            Main.endScreenFrameRate();
         }
         this.smoothTimelines(false);
         this.listenForHolds(false);
         if(this._controls != null)
         {
            this._controls.destroy();
         }
         removeEventListener(MouseEvent.CLICK,this.onClickPicture);
         GameMediator.gamePaused.remove(this.onGamePaused);
         GameMediator.gameResumed.remove(this.onGameResumed);
         if(this._cutscene)
         {
            this._cutscene.stop();
            this._cutscene.removeEventListener(Event.ENTER_FRAME,this.onEnterFrame);
         }
         this._cutscene = null;
         this._finishFunction = null;
         this._finishFunctionParams = null;
         Input.esc.signalCommandDown.remove(this.endCutscene);
         if(this.skipButton)
         {
            this.skipButton.removeEventListener(MouseEvent.CLICK,this.onSkip);
         }
         this.skipButton = null;
         if(Boolean(this._skipButtonHolder) && Boolean(this._skipButtonHolder.parent))
         {
            this._skipButtonHolder.parent.removeChild(this._skipButtonHolder);
         }
         this._skipButtonHolder = null;
         if(this.signalFinished)
         {
            this.signalFinished.removeAll();
         }
         this.signalFinished = null;
         if(this._cutsceneEvents)
         {
            this._cutsceneEvents.destroy();
         }
         this._cutsceneEvents = null;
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


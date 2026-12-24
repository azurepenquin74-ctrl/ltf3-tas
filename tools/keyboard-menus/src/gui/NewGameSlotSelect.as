package src.gui
{
   import flash.display.DisplayObject;
   import flash.display.MovieClip;
   import flash.display.SimpleButton;
   import flash.events.Event;
   import flash.events.KeyboardEvent;
   import flash.events.MouseEvent;
   import flash.geom.Point;
   import flash.text.TextField;
   import src.Main;
   import src.audio.Sfx;
   import src.gui.decorators.MouseBounce2;
   import src.gui.decorators.TweenPos;
   import src.system.GameState;
   import src.system.Metrics;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol3329")]
   public class NewGameSlotSelect extends MovieClip
   {
      
      public var btnBack:SimpleButton;
      
      public var onlineSaveStatus:TextField;
      
      public var slot1:LoadGameMenuSlot;
      
      public var slot2:LoadGameMenuSlot;
      
      public var slot3:LoadGameMenuSlot;
      
      public var slot4:LoadGameMenuSlot;
      
      public var slot5:LoadGameMenuSlot;
      
      public var slot6:LoadGameMenuSlot;
      
      public var btnSaveOnline:SaveOnlineButton;
      
      protected var _slots:Vector.<LoadGameMenuSlot> = new Vector.<LoadGameMenuSlot>();
      
      protected var _controller:MainMenuController;
      
      protected var _decoBack:MouseBounce2;
      
      protected var _buttonClicked:Object;
      
      protected var _selectedSlot:LoadGameMenuSlot;
      
      protected var _closing:Boolean = false;
      
      public function NewGameSlotSelect(param1:MainMenuController)
      {
         super();
         this._controller = param1;
         TweenPos.tweenToCurrentPosition(this,new Point(0,540),30,0,TweenPos.EASE_OUT_CUBIC);
         this._decoBack = new MouseBounce2(this.btnBack);
         this._decoBack.signalClickTarget.add(this.onSlotSelectClick);
         this.btnSaveOnline.visible = false;
         this.onlineSaveStatus.visible = false;
         this._slots.push(this.slot1);
         this._slots.push(this.slot2);
         this._slots.push(this.slot3);
         this._slots.push(this.slot4);
         this._slots.push(this.slot5);
         this._slots.push(this.slot6);
         var _loc2_:int = 0;
         while(_loc2_ < this._slots.length)
         {
            this._slots[_loc2_].bounce.signalClickTarget.add(this.onSlotSelectClick);
            this._slots[_loc2_].txtSlot.text = String(_loc2_ + 1);
            this._slots[_loc2_].updateFromState(ProfileState.instance.saveSlots[_loc2_]);
            _loc2_++;
         }
         addEventListener(Event.ADDED_TO_STAGE,this.onAdded);
      }
      
      private function onAdded(param1:Event) : void
      {
         var _loc2_:LoadGameMenuSlot = null;
         removeEventListener(Event.ADDED_TO_STAGE,this.onAdded);
         this._tasKeyHandler = this.onMenuKeyDown;
         stage.addEventListener(KeyboardEvent.KEY_DOWN,this._tasKeyHandler,false,0,true);
         for each(_loc2_ in this._slots)
         {
            _loc2_.bakeInterior();
         }
      }
      
      // TAS keyboard activation (added by TAS patch): Digit1-6 select slot.
      private var _tasKeyHandler:Function;
      
      private function onMenuKeyDown(param1:KeyboardEvent) : void
      {
         var tasIdx:int = param1.keyCode - 49;
         if(this._closing)
         {
            return;
         }
         if(tasIdx >= 0 && tasIdx < this._slots.length)
         {
            this.onSlotSelectClick(this._slots[tasIdx]);
         }
      }
      
      protected function onSlotSelectClick(param1:DisplayObject) : void
      {
         if(this._closing)
         {
            return;
         }
         Sfx.playButtonClick();
         this._buttonClicked = param1;
         if(param1 is LoadGameMenuSlot)
         {
            this.selectSlot();
         }
         else
         {
            this.closeMenu();
         }
      }
      
      public function closeMenu() : void
      {
         var _loc1_:LoadGameMenuSlot = null;
         if(this._closing)
         {
            return;
         }
         this._closing = true;
         this.btnBack.removeEventListener(MouseEvent.CLICK,this.onSlotSelectClick);
         if(this._decoBack)
         {
            this._decoBack.enabled = false;
         }
         for each(_loc1_ in this._slots)
         {
            _loc1_.removeEventListener(MouseEvent.CLICK,this.onSlotSelectClick);
            if(_loc1_.bounce)
            {
               _loc1_.bounce.enabled = false;
            }
            _loc1_.mouseEnabled = false;
            _loc1_.mouseChildren = false;
         }
         this.btnBack.mouseEnabled = false;
         TweenPos.tweenFromCurrentPosition(this,new Point(0,540),30,0,TweenPos.EASE_IN).finishedSignal.addOnce(this.finishMenu);
      }
      
      protected function finishMenu() : void
      {
         switch(this._buttonClicked)
         {
            case this.btnBack:
               this._controller.gotoMainMenu();
               break;
            case this.slot1:
            case this.slot2:
            case this.slot3:
            case this.slot4:
            case this.slot5:
            case this.slot6:
               this.startGameAtSlot();
               break;
            default:
               throw new Error("LoadGameMenu finishMenu error - unknown user input...");
         }
         this.destroy();
      }
      
      protected function selectSlot() : void
      {
         var _loc1_:ScreenBlurEffect = null;
         var _loc2_:QuestionBox = null;
         if((this._buttonClicked as LoadGameMenuSlot).isEmpty)
         {
            this.selectSlot2();
         }
         else
         {
            _loc1_ = this._controller.addScreenBlur();
            _loc2_ = this._controller.addQuestionBox2("Overwrite?","Starting a game in this slot will overwrite this save. Continue?",this.selectSlot2,null,_loc1_.deblurAndDestroy);
         }
      }
      
      protected function selectSlot2() : void
      {
         if(this._closing)
         {
            return;
         }
         this._selectedSlot = this._buttonClicked as LoadGameMenuSlot;
         if(this._selectedSlot == null)
         {
            throw new Error("NewGameSlotSelect selectSlot2() ERROR: _selectedSlot is null");
         }
         ProfileState.instance.stats.totalGamesStarted += 1;
         this.closeMenu();
      }
      
      protected function startGameAtSlot() : void
      {
         var _loc1_:int = ProfileState.instance.saveSlots.indexOf(this._selectedSlot.state);
         ProfileState.instance.saveSlots[_loc1_] = GameState.getDebugInstance();
         ProfileState.instance.saveSlots[_loc1_].gameMode = this._controller.selectedNewGameMode;
         ProfileState.instance.saveSlots[_loc1_].storyModeSpaceLevel = this._controller.storyModeGoal;
         ProfileState.instance.loadState(ProfileState.instance.saveSlots[_loc1_]);
         Metrics.milestone("game-started");
         if(this._controller.selectedNewGameMode == "Story Mode")
         {
            Cutscene.playNewGameIntro();
            MainMenuController.destroy();
         }
         else
         {
            Transition.transitionTo(MainMenuController.destroy,Main.gameToShop);
         }
      }
      
      public function destroy() : void
      {
         var _loc1_:LoadGameMenuSlot = null;
         if(stage && this._tasKeyHandler != null)
         {
            stage.removeEventListener(KeyboardEvent.KEY_DOWN,this._tasKeyHandler);
            this._tasKeyHandler = null;
         }
         if(this.btnBack)
         {
            this.btnBack.removeEventListener(MouseEvent.CLICK,this.onSlotSelectClick);
         }
         for each(_loc1_ in this._slots)
         {
            _loc1_.removeEventListener(MouseEvent.CLICK,this.onSlotSelectClick);
            _loc1_.destroy();
         }
         this._slots = null;
         this.slot1 = null;
         this.slot2 = null;
         this.slot3 = null;
         this.slot4 = null;
         this.slot5 = null;
         this.slot6 = null;
         this.btnBack = null;
         this._controller = null;
         if(this._decoBack)
         {
            this._decoBack.destroy();
         }
         this._decoBack = null;
         this._buttonClicked = null;
         if(stage)
         {
            parent.removeChild(this);
         }
         while(numChildren)
         {
            removeChildAt(0);
         }
      }
   }
}


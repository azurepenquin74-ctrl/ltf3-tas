package src.gui
{
   import flash.display.DisplayObject;
   import flash.display.MovieClip;
   import flash.display.SimpleButton;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.KeyboardEvent;
   import flash.events.MouseEvent;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;
   import lbg.debug.Log;
   import lbg.utils.DisplayObjectUtil;
   import src.Main;
   import src.UiScaler;
   import src.audio.Sfx;
   import src.gui.decorators.MouseBounce2;
   import src.gui.decorators.TweenPos;
   import src.shop.ShopTooltip;
   import src.system.GameState;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol3467")]
   public class LoadGameMenu extends MovieClip
   {
      
      public var btnBack:SimpleButton;
      
      public var onlineSaveStatus:TextField;
      
      public var slot1:LoadGameMenuSlot;
      
      public var slot2:LoadGameMenuSlot;
      
      public var slot3:LoadGameMenuSlot;
      
      public var slot4:LoadGameMenuSlot;
      
      public var slot5:LoadGameMenuSlot;
      
      public var slot6:LoadGameMenuSlot;
      
      public var delete1:MovieClip;
      
      public var delete2:MovieClip;
      
      public var delete3:MovieClip;
      
      public var delete4:MovieClip;
      
      public var delete5:MovieClip;
      
      public var delete6:MovieClip;
      
      protected var _slots:Vector.<LoadGameMenuSlot> = new Vector.<LoadGameMenuSlot>();
      
      protected var _controller:MainMenuController;
      
      protected var _decoBack:MouseBounce2;
      
      protected var _buttonClicked:Object;
      
      protected var _closing:Boolean = false;
      
      protected var _deleteScales:Array = [];
      
      protected var _undoStates:Array = [];
      
      protected var _undoButtons:Array = [];
      
      protected var _undoBounces:Array = [];
      
      public function LoadGameMenu(param1:MainMenuController)
      {
         super();
         this._controller = param1;
         TweenPos.tweenToCurrentPosition(this,new Point(0,540),30,0,TweenPos.EASE_OUT_CUBIC);
         this._decoBack = new MouseBounce2(this.btnBack);
         this._decoBack.signalClickTarget.add(this.onLoadMenuClick);
         this._slots.push(this.slot1);
         this._slots.push(this.slot2);
         this._slots.push(this.slot3);
         this._slots.push(this.slot4);
         this._slots.push(this.slot5);
         this._slots.push(this.slot6);
         var _loc2_:int = 0;
         while(_loc2_ < this._slots.length)
         {
            this._slots[_loc2_].bounce.signalClickTarget.add(this.onLoadMenuClick);
            this._slots[_loc2_].txtSlot.text = String(_loc2_ + 1);
            this._slots[_loc2_].updateFromState(ProfileState.instance.saveSlots[_loc2_]);
            this._slots[_loc2_].deleteButton = this["delete" + (_loc2_ + 1)];
            this._deleteScales.push(this._slots[_loc2_].deleteButton.scaleX);
            if(this._slots[_loc2_].state.gameMode == "Empty")
            {
               DisplayObjectUtil.setColorMatrix(this._slots[_loc2_].deleteButton,0,-100,20,-40);
            }
            else
            {
               this._slots[_loc2_].deleteButtonBounce = new MouseBounce2(this._slots[_loc2_].deleteButton,true);
               this._slots[_loc2_].deleteButtonBounce.signalOverTarget.add(this.onDeleteOver);
               this._slots[_loc2_].deleteButtonBounce.signalClickTarget.add(this.onDeleteClick);
            }
            _loc2_++;
         }
         addEventListener(Event.ADDED_TO_STAGE,this.added);
      }
      
      private function added(param1:Event) : void
      {
         var _loc2_:LoadGameMenuSlot = null;
         removeEventListener(Event.ADDED_TO_STAGE,this.added);
         this._tasKeyHandler = this.onMenuKeyDown;
         stage.addEventListener(KeyboardEvent.KEY_DOWN,this._tasKeyHandler,false,0,true);
         UiScaler.addAbsolute(this,true);
         for each(_loc2_ in this._slots)
         {
            _loc2_.bakeInterior();
         }
      }
      
      protected function refreshScreen() : void
      {
         var _loc1_:int = 0;
         while(_loc1_ < this._slots.length)
         {
            if(this._slots[_loc1_].state != ProfileState.instance.saveSlots[_loc1_])
            {
               this._slots[_loc1_].txtSlot.text = String(_loc1_ + 1);
               this._slots[_loc1_].updateFromState(ProfileState.instance.saveSlots[_loc1_]);
               if(this._slots[_loc1_].state.gameMode == "Empty")
               {
                  DisplayObjectUtil.setColorMatrix(this._slots[_loc1_].deleteButton,0,-100,20,-40);
                  if(this._slots[_loc1_].deleteButtonBounce)
                  {
                     this._slots[_loc1_].deleteButtonBounce.destroy();
                     this._slots[_loc1_].deleteButtonBounce = null;
                     this._slots[_loc1_].deleteButton.scaleX = this._slots[_loc1_].deleteButton.scaleY = this._deleteScales[_loc1_];
                  }
               }
               else
               {
                  DisplayObjectUtil.setColorMatrix(this._slots[_loc1_].deleteButton,0,0,0,0);
                  if(this._slots[_loc1_].deleteButtonBounce == null)
                  {
                     this._slots[_loc1_].deleteButtonBounce = new MouseBounce2(this._slots[_loc1_].deleteButton,true);
                     this._slots[_loc1_].deleteButtonBounce.signalOverTarget.add(this.onDeleteOver);
                     this._slots[_loc1_].deleteButtonBounce.signalClickTarget.add(this.onDeleteClick);
                  }
               }
            }
            _loc1_++;
         }
      }
      
      protected function onDeleteOver(param1:DisplayObject) : void
      {
         if(this._closing)
         {
            return;
         }
         ShopTooltip.showRed(param1,"Delete save slot");
      }
      
      protected function onDeleteClick(param1:DisplayObject) : void
      {
         var _loc2_:LoadGameMenuSlot = null;
         var _loc3_:ScreenBlurEffect = null;
         var _loc4_:DeleteSaveDialog = null;
         var _loc5_:int = 0;
         if(this._closing)
         {
            return;
         }
         for each(_loc2_ in this._slots)
         {
            if(_loc2_.deleteButton == param1)
            {
               if(!ProfileState.instance.optionConfirmSaveDeletion)
               {
                  Sfx.playMediumClick();
                  ShopTooltip.hideAll();
                  _loc5_ = this.eraseSaveSlot(_loc2_.state);
                  if(_loc5_ == -1)
                  {
                     return;
                  }
                  this._undoStates[_loc5_] = _loc2_.state;
                  this.refreshScreen();
                  this.showUndo(_loc5_);
                  return;
               }
               _loc3_ = new ScreenBlurEffect();
               Main.dialogLayer.addChild(_loc3_);
               _loc4_ = new DeleteSaveDialog("Delete save slot?","Are you sure you want to delete this save?",_loc2_.state,this._slots.indexOf(_loc2_) + 1,this.deleteSaveSlot,null,_loc3_.deblurAndDestroy);
               Main.dialogLayer.addChild(_loc4_);
               return;
            }
         }
      }
      
      protected function deleteSaveSlot(param1:GameState) : void
      {
         if(this.eraseSaveSlot(param1) == -1)
         {
            return;
         }
         param1.destroy();
         this.refreshScreen();
      }
      
      protected function eraseSaveSlot(param1:GameState) : int
      {
         var _loc2_:int = ProfileState.instance.saveSlots.indexOf(param1);
         if(_loc2_ == -1)
         {
            return -1;
         }
         ProfileState.instance.saveSlots[_loc2_] = GameState.getEmptyInstance();
         Main.saveGame();
         return _loc2_;
      }
      
      protected function showUndo(param1:int) : void
      {
         var _loc3_:Rectangle = null;
         var _loc4_:TextField = null;
         var _loc6_:Sprite = null;
         var _loc2_:MovieClip = this._slots[param1].deleteButton;
         _loc3_ = _loc2_.getBounds(this);
         _loc2_.visible = false;
         _loc4_ = new TextField();
         _loc4_.embedFonts = true;
         var _loc5_:TextField = this._slots[param1].txtSlot;
         _loc4_.defaultTextFormat = new TextFormat(_loc5_.getTextFormat().font,30,_loc5_.getTextFormat().color);
         _loc4_.autoSize = TextFieldAutoSize.LEFT;
         _loc4_.selectable = false;
         _loc4_.mouseEnabled = false;
         _loc4_.text = "UNDO";
         _loc4_.filters = _loc5_.filters;
         _loc4_.x = -_loc4_.width / 2;
         _loc4_.y = -_loc4_.height / 2;
         _loc6_ = new Sprite();
         _loc6_.graphics.beginFill(0,0);
         _loc6_.graphics.drawRect(_loc4_.x,_loc4_.y,_loc4_.width,_loc4_.height);
         _loc6_.addChild(_loc4_);
         _loc6_.buttonMode = true;
         _loc6_.x = _loc3_.x + _loc3_.width / 2;
         _loc6_.y = _loc3_.y + _loc3_.height / 2;
         addChild(_loc6_);
         var _loc7_:MouseBounce2 = new MouseBounce2(_loc6_,true);
         _loc7_.signalOverTarget.add(this.onUndoOver);
         _loc7_.signalClickTarget.add(this.onUndoClick);
         this._undoButtons[param1] = _loc6_;
         this._undoBounces[param1] = _loc7_;
      }
      
      protected function onUndoOver(param1:DisplayObject) : void
      {
         if(this._closing)
         {
            return;
         }
         ShopTooltip.show(param1,"Restore save");
      }
      
      protected function onUndoClick(param1:DisplayObject) : void
      {
         if(this._closing)
         {
            return;
         }
         var _loc2_:int = this._undoButtons.indexOf(param1);
         if(_loc2_ == -1 || this._undoStates[_loc2_] == null)
         {
            return;
         }
         Sfx.playMediumClick();
         ShopTooltip.hideAll();
         var _loc3_:GameState = ProfileState.instance.saveSlots[_loc2_];
         ProfileState.instance.saveSlots[_loc2_] = this._undoStates[_loc2_];
         this._undoStates[_loc2_] = null;
         _loc3_.destroy();
         Main.saveGame();
         this.removeUndo(_loc2_);
         this.refreshScreen();
      }
      
      protected function removeUndo(param1:int) : void
      {
         if(this._undoBounces[param1])
         {
            this._undoBounces[param1].destroy();
         }
         if(Boolean(this._undoButtons[param1]) && Boolean(this._undoButtons[param1].parent))
         {
            this._undoButtons[param1].parent.removeChild(this._undoButtons[param1]);
         }
         this._undoBounces[param1] = null;
         this._undoButtons[param1] = null;
         this._slots[param1].deleteButton.visible = true;
      }
      
      private var _tasKeyHandler:Function;
      
      // TAS keyboard activation (added by TAS patch): Digit1-6 select slot.
      private function onMenuKeyDown(param1:KeyboardEvent) : void
      {
         var tasIdx:int = param1.keyCode - 49;
         if(this._closing)
         {
            return;
         }
         if(tasIdx >= 0 && tasIdx < this._slots.length)
         {
            this.onLoadMenuClick(this._slots[tasIdx]);
         }
      }
      
      protected function onLoadMenuClick(param1:DisplayObject) : void
      {
         if(this._closing)
         {
            return;
         }
         this._closing = true;
         Sfx.playButtonClick();
         this._buttonClicked = param1;
         this.closeMenu();
      }
      
      public function closeMenu() : void
      {
         var _loc1_:LoadGameMenuSlot = null;
         var _loc2_:int = 0;
         this.btnBack.removeEventListener(MouseEvent.CLICK,this.onLoadMenuClick);
         if(this._decoBack)
         {
            this._decoBack.enabled = false;
         }
         ShopTooltip.hideAll();
         for each(_loc1_ in this._slots)
         {
            _loc1_.removeEventListener(MouseEvent.CLICK,this.onLoadMenuClick);
            if(_loc1_.bounce)
            {
               _loc1_.bounce.enabled = false;
            }
            if(_loc1_.deleteButtonBounce)
            {
               _loc1_.deleteButtonBounce.enabled = false;
            }
            _loc1_.mouseEnabled = false;
            _loc1_.mouseChildren = false;
         }
         _loc2_ = 0;
         while(_loc2_ < this._undoBounces.length)
         {
            if(this._undoBounces[_loc2_])
            {
               this._undoBounces[_loc2_].enabled = false;
            }
            _loc2_++;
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
               if((this._buttonClicked as LoadGameMenuSlot).state.gameMode == "Empty")
               {
                  this._controller.selectedSlotIndex = this._slots.indexOf(this._buttonClicked);
                  this._controller.gotoNewGameMenu();
                  break;
               }
               this.loadGameFromSlot(this._buttonClicked as LoadGameMenuSlot);
               Transition.transitionTo(MainMenuController.destroy,Main.gameToShop);
               break;
            default:
               Log.log("LoadGameMenu finishMenu error - unknown user input...");
               this._controller.gotoMainMenu();
         }
         this.destroy();
      }
      
      protected function loadGameFromSlot(param1:LoadGameMenuSlot) : void
      {
         ProfileState.instance.loadState(param1.state);
      }
      
      public function destroy() : void
      {
         var _loc2_:LoadGameMenuSlot = null;
         if(stage && this._tasKeyHandler != null)
         {
            stage.removeEventListener(KeyboardEvent.KEY_DOWN,this._tasKeyHandler);
            this._tasKeyHandler = null;
         }
         if(this.btnBack)
         {
            this.btnBack.removeEventListener(MouseEvent.CLICK,this.onLoadMenuClick);
         }
         var _loc1_:int = 0;
         while(_loc1_ < this._undoButtons.length)
         {
            if(this._undoBounces[_loc1_])
            {
               this._undoBounces[_loc1_].destroy();
            }
            if(this._undoStates[_loc1_])
            {
               this._undoStates[_loc1_].destroy();
            }
            _loc1_++;
         }
         this._undoStates = [];
         this._undoButtons = [];
         this._undoBounces = [];
         if(this._slots)
         {
            for each(_loc2_ in this._slots)
            {
               _loc2_.removeEventListener(MouseEvent.CLICK,this.onLoadMenuClick);
               _loc2_.destroy();
            }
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


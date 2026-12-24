package src.gui
{
   import flash.display.DisplayObject;
   import flash.display.MovieClip;
   import flash.display.SimpleButton;
   import flash.events.Event;
   import flash.events.KeyboardEvent;
   import flash.geom.Point;
   import lbg.utils.NumberUtils;
   import src.UiScaler;
   import src.audio.Sfx;
   import src.gui.decorators.MouseBounce2;
   import src.gui.decorators.TweenPos;
   import src.system.Global;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol3352")]
   public class NewGameGoalMenu extends MovieClip
   {
      
      public var btnGoal1:NewGameGoalButton;
      
      public var btnGoal2:NewGameGoalButton;
      
      public var btnGoal3:NewGameGoalButton;
      
      public var btnGoal4:NewGameGoalButton;
      
      public var btnBack:SimpleButton;
      
      protected var _controller:MainMenuController;
      
      protected var _buttonClicked:Object;
      
      protected var _backDeco:MouseBounce2;
      
      public function NewGameGoalMenu(param1:MainMenuController)
      {
         super();
         this._controller = param1;
         this.btnGoal1.txtLabel.text = NumberUtils.numberDelimiter(Global.SPACE_ALTITUDE1) + " (default)";
         this.btnGoal2.txtLabel.text = NumberUtils.numberDelimiter(Global.SPACE_ALTITUDE2);
         this.btnGoal3.txtLabel.text = NumberUtils.numberDelimiter(Global.SPACE_ALTITUDE3);
         this.btnGoal4.txtLabel.text = NumberUtils.numberDelimiter(Global.SPACE_ALTITUDE4);
         this.btnGoal1.txtCards.text = "5 cards per game";
         this.btnGoal2.txtCards.text = "6 cards per game";
         this.btnGoal3.txtCards.text = "7 cards per game";
         this.btnGoal4.txtCards.text = "12 cards per game";
         addEventListener(Event.ADDED_TO_STAGE,this.added);
      }
      
      private function added(param1:Event) : void
      {
         removeEventListener(Event.ADDED_TO_STAGE,this.added);
         this._tasKeyHandler = this.onMenuKeyDown;
         stage.addEventListener(KeyboardEvent.KEY_DOWN,this._tasKeyHandler,false,0,true);
         TweenPos.tweenToCurrentPosition(this,new Point(0,400),30,0,TweenPos.EASE_OUT_CUBIC);
         this.btnGoal1.bounce.signalClickTarget.add(this.onGameGoalClick);
         this.btnGoal2.bounce.signalClickTarget.add(this.onGameGoalClick);
         this.btnGoal3.bounce.signalClickTarget.add(this.onGameGoalClick);
         this.btnGoal4.bounce.signalClickTarget.add(this.onGameGoalClick);
         this._backDeco = new MouseBounce2(this.btnBack);
         this._backDeco.signalClickTarget.add(this.onGameGoalClick);
         UiScaler.addAbsolute(this,true);
      }
      
      protected function onGameGoalClick(param1:DisplayObject) : void
      {
         Sfx.playButtonClick();
         this._buttonClicked = param1;
         this.closeMenu();
      }
      
      // TAS keyboard activation (added by TAS patch): Digit1-4 select goal.
      private var _tasKeyHandler:Function;
      
      private function onMenuKeyDown(param1:KeyboardEvent) : void
      {
         if(this._buttonClicked != null)
         {
            return;
         }
         if(param1.keyCode == 49)
         {
            this.onGameGoalClick(this.btnGoal1);
         }
         else if(param1.keyCode == 50)
         {
            this.onGameGoalClick(this.btnGoal2);
         }
         else if(param1.keyCode == 51)
         {
            this.onGameGoalClick(this.btnGoal3);
         }
         else if(param1.keyCode == 52)
         {
            this.onGameGoalClick(this.btnGoal4);
         }
      }
      
      public function closeMenu() : void
      {
         TweenPos.tweenFromCurrentPosition(this,new Point(0,400),30,0,TweenPos.EASE_IN).finishedSignal.addOnce(this.finishMenu);
         this.btnGoal1.disableDeco();
         this.btnGoal2.disableDeco();
         this.btnGoal3.disableDeco();
         this.btnGoal4.disableDeco();
         this._backDeco.destroy();
         this.btnBack.mouseEnabled = false;
      }
      
      protected function finishMenu() : void
      {
         switch(this._buttonClicked)
         {
            default:
               throw new Error("NewGameGoalMenu error - Unknown goal selected...");
            case this.btnGoal1:
               this._controller.storyModeGoal = Global.SPACE_ALTITUDE1;
               this._controller.startGameAtSlot();
               break;
            case this.btnGoal2:
               this._controller.storyModeGoal = Global.SPACE_ALTITUDE2;
               this._controller.startGameAtSlot();
               break;
            case this.btnGoal3:
               this._controller.storyModeGoal = Global.SPACE_ALTITUDE3;
               this._controller.startGameAtSlot();
               break;
            case this.btnGoal4:
               this._controller.storyModeGoal = Global.SPACE_ALTITUDE4;
               this._controller.startGameAtSlot();
               break;
            case this.btnBack:
               this._controller.gotoNewGameMenu();
         }
         this.destroy();
      }
      
      public function destroy() : void
      {
         if(stage && this._tasKeyHandler != null)
         {
            stage.removeEventListener(KeyboardEvent.KEY_DOWN,this._tasKeyHandler);
            this._tasKeyHandler = null;
         }
         if(this._backDeco)
         {
            this._backDeco.destroy();
         }
         this._backDeco = null;
         if(this.btnGoal1)
         {
            this.btnGoal1.destroy();
         }
         if(this.btnGoal2)
         {
            this.btnGoal2.destroy();
         }
         if(this.btnGoal3)
         {
            this.btnGoal3.destroy();
         }
         if(this.btnGoal4)
         {
            this.btnGoal4.destroy();
         }
         this.btnGoal1 = null;
         this.btnGoal2 = null;
         this.btnGoal3 = null;
         this.btnGoal4 = null;
         this.btnBack = null;
         this._buttonClicked = null;
         this._controller = null;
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


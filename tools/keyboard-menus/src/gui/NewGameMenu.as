package src.gui
{
   import flash.display.DisplayObject;
   import flash.display.MovieClip;
   import flash.display.SimpleButton;
   import flash.events.Event;
   import flash.events.KeyboardEvent;
   import flash.events.MouseEvent;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.text.TextField;
   import src.UiScaler;
   import src.audio.Sfx;
   import src.gui.decorators.MouseBounce2;
   import src.gui.decorators.TweenPos;
   import src.system.Global;
   import src.system.Mission;
   import src.system.Missions;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol3345")]
   public class NewGameMenu extends MovieClip
   {
      
      public var story:NewGameModeButton;
      
      public var classic:NewGameModeButton;
      
      public var payload:NewGameModeButton;
      
      public var sandbox:NewGameModeButton;
      
      public var btnBack:SimpleButton;
      
      public var txtInfo:TextField;
      
      public var txtInfo2:TextField;
      
      protected var _controller:MainMenuController;
      
      protected var _buttonClicked:Object;
      
      protected var _backDeco:MouseBounce2;
      
      protected var _missionTile:MissionTile;
      
      protected var _infoOwner:Object;
      
      public function NewGameMenu(param1:MainMenuController)
      {
         super();
         this._controller = param1;
         var _temp_1:* = this.txtInfo;
         this.txtInfo2.text = "";
         _temp_1.text = "";
         addEventListener(Event.ADDED_TO_STAGE,this.added);
      }
      
      private function added(param1:Event) : void
      {
         removeEventListener(Event.ADDED_TO_STAGE,this.added);
         this._tasKeyHandler = this.onMenuKeyDown;
         stage.addEventListener(KeyboardEvent.KEY_DOWN,this._tasKeyHandler,false,0,true);
         TweenPos.tweenToCurrentPosition(this,new Point(0,400),30,0,TweenPos.EASE_OUT_CUBIC);
         this.story.mc.gotoAndStop(1);
         this.classic.mc.gotoAndStop(2);
         this.payload.mc.gotoAndStop(3);
         this.sandbox.mc.gotoAndStop(4);
         this.story.bounce.signalClickTarget.add(this.onNewGameMenuClick);
         this.story.addEventListener(MouseEvent.ROLL_OVER,this.onOver);
         this.story.addEventListener(MouseEvent.ROLL_OUT,this.onOut);
         if(ProfileState.instance.modeUnlockedClassic)
         {
            this.classic.bounce.signalClickTarget.add(this.onNewGameMenuClick);
            this.classic.addEventListener(MouseEvent.ROLL_OVER,this.onOver);
            this.classic.addEventListener(MouseEvent.ROLL_OUT,this.onOut);
         }
         else
         {
            this.classic.mc.gotoAndStop(5);
            this.classic.disableDeco();
            this.classic.enable = false;
         }
         if(ProfileState.instance.modeUnlockedPayload)
         {
            this.payload.bounce.signalClickTarget.add(this.onNewGameMenuClick);
            this.payload.addEventListener(MouseEvent.ROLL_OVER,this.onOver);
            this.payload.addEventListener(MouseEvent.ROLL_OUT,this.onOut);
         }
         else
         {
            this.payload.mc.gotoAndStop(5);
            this.payload.disableDeco();
            this.payload.enable = false;
         }
         if(ProfileState.instance.modeUnlockedSandbox)
         {
            this.sandbox.bounce.signalClickTarget.add(this.onNewGameMenuClick);
            this.sandbox.addEventListener(MouseEvent.ROLL_OVER,this.onOver);
            this.sandbox.addEventListener(MouseEvent.ROLL_OUT,this.onOut);
         }
         else
         {
            this.sandbox.mc.gotoAndStop(5);
            this.sandbox.disableDeco();
            this.sandbox.enable = false;
         }
         this._backDeco = new MouseBounce2(this.btnBack);
         this._backDeco.signalClickTarget.add(this.onNewGameMenuClick);
         if(Missions.unlocked)
         {
            this.addMissionTile();
         }
         UiScaler.addAbsolute(this,true);
      }
      
      protected function addMissionTile() : void
      {
         var _loc1_:Rectangle = null;
         var _loc5_:DisplayObject = null;
         _loc1_ = this.story.getBounds(this);
         var _loc2_:Rectangle = this.payload.getBounds(this);
         var _loc3_:Rectangle = this.classic.getBounds(this);
         var _loc4_:Number = _loc2_.left - _loc1_.left;
         this._missionTile = new MissionTile(_loc1_.width,_loc3_.bottom - _loc1_.top);
         this._missionTile.x = _loc2_.left + _loc4_ + _loc1_.width / 2;
         this._missionTile.y = (_loc1_.top + _loc3_.bottom) / 2;
         addChild(this._missionTile);
         for each(_loc5_ in [this.story,this.classic,this.payload,this.sandbox,this._missionTile])
         {
            _loc5_.x -= _loc4_ / 2;
         }
         this._missionTile.signalStart.add(this.onMissionClick);
         this._missionTile.signalHover.add(this.onMissionHover);
      }
      
      protected function onMissionClick(param1:Mission) : void
      {
         Sfx.playButtonClick();
         this._buttonClicked = this._missionTile;
         this.closeMenu();
      }
      
      protected function onMissionHover(param1:Boolean) : void
      {
         var _loc2_:Mission = this._missionTile.run;
         if(!param1 && this._infoOwner != this._missionTile)
         {
            return;
         }
         if(!param1 || _loc2_ == null)
         {
            var _temp_3:* = this.txtInfo;
            this.txtInfo2.text = "";
            _temp_3.text = "";
            this._infoOwner = null;
            return;
         }
         this._infoOwner = this._missionTile;
         this.txtInfo.text = "Take on a challenge with random modifiers to earn extra cards.";
         this.txtInfo2.text = "(" + Missions.usualCardsFor(_loc2_) + " cards + " + _loc2_.extraCards + " extra cards)";
      }
      
      protected function onNewGameMenuClick(param1:DisplayObject) : void
      {
         Sfx.playButtonClick();
         this._buttonClicked = param1;
         this.closeMenu();
      }
      
      // TAS keyboard activation (added by TAS patch): Q=Story, W=Payload,
      // A=Classic, S=Sandbox - same handler as the mouse bounce signal.
      private var _tasKeyHandler:Function;
      
      private function onMenuKeyDown(param1:KeyboardEvent) : void
      {
         if(this._buttonClicked != null)
         {
            return;
         }
         if(param1.keyCode == 81)
         {
            this.onNewGameMenuClick(this.story);
         }
         else if(param1.keyCode == 87)
         {
            this.onNewGameMenuClick(this.payload);
         }
         else if(param1.keyCode == 65)
         {
            this.onNewGameMenuClick(this.classic);
         }
         else if(param1.keyCode == 83)
         {
            this.onNewGameMenuClick(this.sandbox);
         }
      }
      
      protected function onOver(param1:MouseEvent) : void
      {
         var _loc2_:String = "";
         var _loc3_:String = "";
         switch(param1.currentTarget)
         {
            case this.story:
               _loc2_ = "Earn money and get better upgrades to prove that \rpenguins can make it to space!";
               _loc3_ = "(5 to 12 cards per game)";
               break;
            case this.classic:
               _loc2_ = "No obstacles, the goal is to fly far away horizontally. The original Learn to Fly flavor.";
               _loc3_ = "(5 cards per game)";
               break;
            case this.payload:
               _loc2_ = "Sure you can fly to space, but can you make it with extra weight?";
               _loc3_ = "(6 cards per game)";
               break;
            case this.sandbox:
               _loc2_ = "Adjust every game constant as you please, crash the game to your heart\'s content.";
               _loc3_ = "(Cannot earn cards in this mode)\n(Cannot earn most medals in this mode)";
         }
         this._infoOwner = param1.currentTarget;
         this.txtInfo.text = _loc2_;
         if(ProfileState.instance.modeUnlockedPayload || ProfileState.instance.modeUnlockedClassic)
         {
            this.txtInfo2.text = _loc3_;
         }
         else
         {
            this.txtInfo2.text = "";
         }
      }
      
      protected function onOut(param1:MouseEvent) : void
      {
         if(this._infoOwner != param1.currentTarget)
         {
            return;
         }
         this.txtInfo.text = "";
         this.txtInfo2.text = "";
         this._infoOwner = null;
         if(Boolean(this._missionTile) && Boolean(stage) && this._missionTile.hitTestPoint(stage.mouseX,stage.mouseY,true))
         {
            this.onMissionHover(true);
         }
      }
      
      public function closeMenu() : void
      {
         TweenPos.tweenFromCurrentPosition(this,new Point(0,400),30,0,TweenPos.EASE_IN).finishedSignal.addOnce(this.finishMenu);
         this.story.disableDeco();
         this.classic.disableDeco();
         this.payload.disableDeco();
         this.sandbox.disableDeco();
         if(this._missionTile)
         {
            this._missionTile.disable();
         }
         this._backDeco.destroy();
         this.btnBack.mouseEnabled = false;
         this.story.removeEventListener(MouseEvent.CLICK,this.onNewGameMenuClick);
         this.classic.removeEventListener(MouseEvent.CLICK,this.onNewGameMenuClick);
         this.payload.removeEventListener(MouseEvent.CLICK,this.onNewGameMenuClick);
         this.sandbox.removeEventListener(MouseEvent.CLICK,this.onNewGameMenuClick);
         this.btnBack.removeEventListener(MouseEvent.CLICK,this.onNewGameMenuClick);
         this.story.removeEventListener(MouseEvent.ROLL_OVER,this.onOver);
         this.classic.removeEventListener(MouseEvent.ROLL_OVER,this.onOver);
         this.payload.removeEventListener(MouseEvent.ROLL_OVER,this.onOver);
         this.sandbox.removeEventListener(MouseEvent.ROLL_OVER,this.onOver);
         this.story.removeEventListener(MouseEvent.ROLL_OUT,this.onOut);
         this.classic.removeEventListener(MouseEvent.ROLL_OUT,this.onOut);
         this.payload.removeEventListener(MouseEvent.ROLL_OUT,this.onOut);
         this.sandbox.removeEventListener(MouseEvent.ROLL_OUT,this.onOut);
      }
      
      protected function finishMenu() : void
      {
         var _loc1_:Mission = null;
         this._controller.selectedMission = null;
         switch(this._buttonClicked)
         {
            default:
               throw new Error("NewGameMenu error - Unknown game type selected...");
            case this.story:
               this._controller.selectedNewGameMode = "Story Mode";
               this.goToNextScreen();
               break;
            case this.classic:
               this._controller.selectedNewGameMode = "Classic Mode";
               this.goToNextScreen();
               break;
            case this.payload:
               this._controller.selectedNewGameMode = "Payload Mode";
               this.goToNextScreen();
               break;
            case this.sandbox:
               this._controller.selectedNewGameMode = "Sandbox";
               this.goToNextScreen();
               break;
            case this.btnBack:
               this._controller.gotoMainMenu();
               break;
            case this._missionTile:
               _loc1_ = this._missionTile.run;
               this._controller.selectedNewGameMode = _loc1_.mode;
               this._controller.storyModeGoal = _loc1_.mode == "Story Mode" ? _loc1_.goal : Global.SPACE_ALTITUDE1;
               this._controller.selectedMission = _loc1_;
               this._controller.startGameAtSlot();
         }
         this.destroy();
      }
      
      protected function goToNextScreen() : void
      {
         if(this._buttonClicked == this.story && (ProfileState.instance.medals.storyMode >= 1 || ProfileState.instance.modeUnlockedSandbox))
         {
            this._controller.gotoNewGameGoalMenu();
         }
         else
         {
            this._controller.startGameAtSlot();
         }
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
         if(this.story)
         {
            this.story.removeEventListener(MouseEvent.CLICK,this.onNewGameMenuClick);
            this.story.removeEventListener(MouseEvent.ROLL_OVER,this.onOver);
            this.story.removeEventListener(MouseEvent.ROLL_OUT,this.onOut);
            this.story.destroy();
         }
         if(this.classic)
         {
            this.classic.removeEventListener(MouseEvent.CLICK,this.onNewGameMenuClick);
            this.classic.removeEventListener(MouseEvent.ROLL_OVER,this.onOver);
            this.classic.removeEventListener(MouseEvent.ROLL_OUT,this.onOut);
            this.classic.destroy();
         }
         if(this.payload)
         {
            this.payload.removeEventListener(MouseEvent.CLICK,this.onNewGameMenuClick);
            this.payload.removeEventListener(MouseEvent.ROLL_OVER,this.onOver);
            this.payload.removeEventListener(MouseEvent.ROLL_OUT,this.onOut);
            this.payload.destroy();
         }
         if(this.sandbox)
         {
            this.sandbox.removeEventListener(MouseEvent.CLICK,this.onNewGameMenuClick);
            this.sandbox.removeEventListener(MouseEvent.ROLL_OVER,this.onOver);
            this.sandbox.removeEventListener(MouseEvent.ROLL_OUT,this.onOut);
            this.sandbox.destroy();
         }
         this.classic = null;
         this.payload = null;
         this.sandbox = null;
         this.btnBack = null;
         this.story = null;
         this.classic = null;
         this.payload = null;
         this.sandbox = null;
         this.btnBack = null;
         this.txtInfo = null;
         if(this._missionTile)
         {
            this._missionTile.destroy();
         }
         this._missionTile = null;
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


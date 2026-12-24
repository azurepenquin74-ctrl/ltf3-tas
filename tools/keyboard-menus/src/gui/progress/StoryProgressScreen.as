package src.gui.progress
{
   import flash.display.MovieClip;
   import flash.events.Event;
   import lbg.debug.Log;
   import lbg.utils.DisplayObjectUtil;
   import src.KongregateStuff;
   import src.UiScaler;
   import src.gui.TutorialBox;
   import src.paidshop.PaidShopTutorial;
   import src.shop.TipWidget;
   import src.system.FreshStart;
   import src.system.Gamepad;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol2098")]
   public class StoryProgressScreen extends MovieClip
   {
      
      protected static var _instance:StoryProgressScreen;
      
      public var mainScreen:AbstractMainScreen;
      
      public var btnScreen:BtnScreen;
      
      public var btnScreenBg:MovieClip;
      
      public var tipWidget:TipWidget;
      
      public var tutorial:TutorialBox;
      
      public var baby:MovieClip;
      
      public var computers:MovieClip;
      
      public function StoryProgressScreen()
      {
         super();
         if(ProfileState.instance.receivedTutorialGift.value == true)
         {
            if(ProfileState.instance.tutorialPowers == false)
            {
               ProfileState.instance.tutorialPowers2 = true;
            }
            ProfileState.instance.tutorialPowers = true;
         }
         else if(!PaidShopTutorial.skippedForNow)
         {
            ProfileState.instance.tutorialPowers = false;
            ProfileState.instance.tutorialPowers2 = false;
         }
         this.btnScreen.init();
         // TAS offline hosts always have KongregateStuff.isLoggedIntoSteam == false
         // even though the premium/profile fallback supports the full tutorial
         // gift path. The first-time purchase bonus tutorial ("consumable", the
         // free paid-shop power purchase + 25 Sardines bonus) must still be
         // offered when the fresh profile has not received it yet. The follow-up
         // "consumable2" prompt stays online-only because the offline BtnScreen
         // tutorial gating is intentionally not enforced (so TAS plans keep
         // working); this also avoids nagging after the gift was claimed.
         var loggedIn:Boolean = KongregateStuff.isLoggedIntoSteam;
         if(ProfileState.instance.receivedTutorialGift.value == false && ProfileState.instance.tutorialPowers == false && ProfileState.instance.consumablesEnabled)
         {
            Log.log("Paidshop tutorial -","Showing tutorial consumable");
            this.tutorial.gotoAndStop("consumable");
         }
         else if(loggedIn && ProfileState.instance.tutorialPowers2 == false && ProfileState.instance.consumablesEnabled && !FreshStart.isOn)
         {
            Log.log("Paidshop tutorial -","Showing tutorial consumable2");
            this.tutorial.gotoAndStop("consumable2");
         }
         else
         {
            if(!loggedIn)
            {
               Log.log("Player is not logged in, tutorial skipped...");
            }
            this.tutorial.destroy();
         }
         addEventListener(Event.ADDED_TO_STAGE,this.added);
      }
      
      public static function get instance() : StoryProgressScreen
      {
         if(_instance == null)
         {
            _instance = new StoryProgressScreen();
         }
         return _instance;
      }
      
      public static function get instancePayload() : StoryProgressScreen
      {
         if(_instance == null)
         {
            _instance = new PayloadProgressScreen();
         }
         return _instance;
      }
      
      public static function get instanceClassic() : StoryProgressScreen
      {
         if(_instance == null)
         {
            _instance = new ClassicProgressScreen();
         }
         return _instance;
      }
      
      public static function destroy() : void
      {
         if(_instance)
         {
            _instance.destroy();
         }
      }
      
      public function padAction(param1:uint) : Boolean
      {
         if(this.tipWidget == null || !(param1 & (Gamepad.LB | Gamepad.RB)))
         {
            return false;
         }
         if(param1 & Gamepad.RB)
         {
            this.tipWidget.showNext();
         }
         else
         {
            this.tipWidget.showPrevious();
         }
         return true;
      }
      
      public function padHints() : Array
      {
         return this.tipWidget != null ? [[Gamepad.LB | Gamepad.RB,"Tips"]] : [];
      }
      
      private function added(param1:Event) : void
      {
         removeEventListener(Event.ADDED_TO_STAGE,this.added);
         UiScaler.addAbsoluteManually(this,100,-110);
         UiScaler.addAbsolute(this.computers,false,-150,-10);
         UiScaler.addAbsolute(this.baby,false,-290,-40);
         UiScaler.addAbsolute(this.btnScreen,false,-60);
         UiScaler.addAbsolute(this.btnScreenBg,false,-180);
         UiScaler.addAbsolute(this.mainScreen,false,100);
      }
      
      public function destroy() : void
      {
         _instance = null;
         if(this.mainScreen)
         {
            this.mainScreen.destroy();
         }
         this.mainScreen = null;
         if(this.btnScreen)
         {
            this.btnScreen.destroy();
         }
         this.btnScreen = null;
         if(this.tipWidget)
         {
            this.tipWidget.destroy();
         }
         this.tipWidget = null;
         if(this.tutorial)
         {
            this.tutorial.destroy();
         }
         this.tutorial = null;
         DisplayObjectUtil.removeAllChildFrom(this,true);
      }
   }
}


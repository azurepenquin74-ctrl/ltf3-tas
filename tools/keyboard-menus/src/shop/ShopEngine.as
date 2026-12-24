package src.shop
{
   import flash.display.DisplayObjectContainer;
   import flash.display.InteractiveObject;
   import flash.display.MovieClip;
   import flash.geom.Point;
   import lbg.debug.Log;
   import lbg.utils.NumberUtils;
   import org.osflash.signals.Signal;
   import src.EasterPenguin;
   import src.KongregateStuff;
   import src.Main;
   import src.MedalCheck;
   import src.UiScaler;
   import src.audio.Sfx;
   import src.game.StatHooks;
   import src.gui.EscapeBack;
   import src.gui.PadNavigator;
   import src.gui.decorators.TweenPos;
   import src.reg.Registry;
   import src.reg.RegistryEntry;
   import src.shop.bonusshop.BonusShopEngine;
   import src.shop.medals.MedalBox;
   import src.steamapi.SteamStatsAndAchievements;
   import src.steamapi.SteamStatsProgressTracker;
   import src.system.GameStateItem;
   import src.system.Gamepad;
   import src.system.Input;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol413")]
   public class ShopEngine extends MovieClip
   {
      
      protected static var _instance:ShopEngine;
      
      public static var signalSlotClick:Signal = new Signal(Slot);
      
      public static var signalItemClick:Signal = new Signal(GameStateItem);
      
      public static var singalCashChanged:Signal = new Signal(Number);
      
      protected static const STILL_SHIFT:Number = 20;
      
      public static const DRIFT_SHARE:Number = 0.05;
      
      public var bg:MovieClip;
      
      public var buyBar:BuyBar;
      
      public var upgradeBar:UpgradeBar;
      
      public var mainScreen:ShopMainScreen;
      
      public var hintScreen:ShopHintScreen;
      
      public var menuScreen:ShopMenuScreen;
      
      protected var _quickSellIcon:QuickSellIcon;
      
      protected var _quickCopyIcon:QuickCopyIcon;
      
      protected var _tutorial:ShopTutorials;
      
      protected var _easterBaby:EasterPenguin;
      
      protected var _mouseOffsetAfterTweens:Point = new Point();
      
      protected var _mainScreenTweenSignal:Signal;
      
      protected var _padMenuFocus:InteractiveObject;
      
      protected var _padPartsFocus:InteractiveObject;
      
      protected var _hintScreenOffsetX:Number = 600;
      
      protected var _hintScreenOffsetY:Number = 455;
      
      public function ShopEngine(param1:DisplayObjectContainer)
      {
         super();
         if(_instance != null)
         {
            throw new Error("Multiple instances of ShopEngine");
         }
         _instance = this;
         param1.addChild(this);
         StatHooks.initHooks();
         this._tutorial = new ShopTutorials();
         this.mainScreen = new ShopMainScreen();
         addChild(this.mainScreen);
         if(ProfileState.instance.currentGameState.gameMode == "Sandbox")
         {
            this.hintScreen = new ShopHintScreenSandbox();
         }
         else
         {
            this.hintScreen = new ShopHintScreen();
         }
         addChild(this.hintScreen);
         this.hintScreen.x = this._hintScreenOffsetX;
         this.hintScreen.y = this._hintScreenOffsetY;
         this.menuScreen = new ShopMenuScreenWithCheats();
         addChild(this.menuScreen);
         this._tutorial.aimAtMenu(this.menuScreen);
         if(ProfileState.instance.receivedTutorialGift.value == true)
         {
            ProfileState.instance.consumablesEnabled = true;
            if(ProfileState.instance.tutorialPowers == false)
            {
               ProfileState.instance.tutorialPowers = true;
               ProfileState.instance.tutorialPowers2 = true;
            }
         }
         this.buyBar = new BuyBar();
         addChild(this.buyBar);
         this.buyBar.hide();
         this.buyBar.signalBuyItem.add(this.buyItem);
         this.upgradeBar = new UpgradeBar();
         addChild(this.upgradeBar);
         this.upgradeBar.hide();
         this.upgradeBar.signalCloseBar.add(gotoMenuScreen);
         this.upgradeBar.signalSellItem.add(this.startItemSale);
         this.upgradeBar.signalMouseOut.add(this.loadFromState);
         this.upgradeBar.signalPreviewLevel.add(this.mainScreen.previewSlots);
         this.upgradeBar.signalPlusClick.add(upgradeItem);
         this.upgradeBar.signalMinusClick.add(downgradeItem);
         Input.esc.signalCommandDown.add(escPressed);
         PadNavigator.signalFocused.add(this.onPadFocused);
         this._quickCopyIcon = new QuickCopyIcon();
         addChild(this._quickCopyIcon);
         this._quickSellIcon = new QuickSellIcon();
         addChild(this._quickSellIcon);
         signalSlotClick.add(this.mainScreen.onSlotClick);
         this._mainScreenTweenSignal = TweenPos.tweenToCurrentPosition(this.mainScreen,new Point(-70,35),25,0,TweenPos.EASE_OUT_CUBIC).finishedSignal;
         this._mainScreenTweenSignal.addOnce(this.tweenFinished);
         TweenPos.tweenToCurrentPosition(this.hintScreen,new Point(30,15),25,0,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.menuScreen,new Point(20,-10),25,0,TweenPos.EASE_OUT_CUBIC);
         addChild(this._tutorial);
         BonusShopEngine.playerCameFromMainMenu = false;
         MedalBox.playerCameFromMainMenu = false;
         var _loc2_:Number = NumberUtils.interpolate2(3,0.8,0,110,ProfileState.instance.stats.totalDays,0.8,true);
         var _loc3_:Number = NumberUtils.interpolate2(0,1,5 * _loc2_,15 * _loc2_,ProfileState.instance.daysWithoutEasterEgg);
         if(_loc3_ > 0 && Math.random() <= _loc3_)
         {
            this._easterBaby = new EasterPenguin();
            Main.babiesLayer.addChild(this._easterBaby);
            ProfileState.instance.daysWithoutEasterEgg = 0;
         }
         else
         {
            ProfileState.instance.daysWithoutEasterEgg += 1;
         }
         // TAS offline hosts have no Steam login (KongregateStuff.isLoggedIntoSteam
         // is always false), so the stock day-9 consumables unlock never ran on a
         // fresh profile and the PaidShop first-time purchase bonus tutorial could
         // never become available. Keep the stock day-9 condition without the
         // Steam-login gate so a fresh Max bonus profile enables consumables and
         // its first-time purchase bonus just like a logged-in stock profile.
         if(ProfileState.instance.stats.totalDays >= 9)
         {
            ProfileState.instance.consumablesEnabled = true;
         }
         ProfileState.instance.stats.bestCash = Math.floor(Math.max(ProfileState.instance.stats.bestCash,ProfileState.instance.currentGameState.cash.value));
         MedalCheck.checkCash(ProfileState.instance.currentGameState.cash.value);
         MedalCheck.checkCashTotal(ProfileState.instance.stats.totalCash);
         MedalCheck.checkDays(ProfileState.instance.stats.totalDays);
         MedalCheck.checkCheater(ProfileState.instance.playerCheated.value);
         MedalCheck.checkObstaclesHit(ProfileState.instance.stats.totalObstaclesHit);
         MedalCheck.checkAltitudeTotal(ProfileState.instance.stats.totalAltitude);
         MedalCheck.checkAllBonus();
         MedalCheck.checkComeBack(ProfileState.instance.realLifeDaysPlayed);
         MedalCheck.checkFlightTimeTotal(ProfileState.instance.stats.totalFlightTime);
         if(ProfileState.instance.medals.completionist >= 1)
         {
            ProfileState.instance.addUnlockKey("dodoBody");
         }
         if(ProfileState.instance.boughtBundle.value == true || ProfileState.instance.boughtItems.value == true)
         {
            ProfileState.instance.addUnlockKey("ltf2");
            ProfileState.instance.addUnlockKey("extraItems");
         }
         if(ProfileState.instance.hasItemUnlockKey("ltf2"))
         {
            ProfileState.instance.shownLtF2StuffInterruption = true;
         }
         ProfileState.instance.stats.fixBrokenStats();
         switch(ProfileState.instance.currentGameState.gameMode)
         {
            case "Story Mode":
               if(ProfileState.instance.currentGameState.gameCompleted.value == true)
               {
                  MedalCheck.checkGameModeStory();
               }
               break;
            case "Payload Mode":
               if(ProfileState.instance.currentGameState.gameCompleted.value == true)
               {
                  MedalCheck.checkGameModePayload();
               }
               break;
            case "Classic  Mode":
               if(ProfileState.instance.currentGameState.gameCompleted.value == true)
               {
                  MedalCheck.checkChallengeClassic();
                  MedalCheck.checkGameModeClassic();
               }
               break;
            case "Sandbox":
               MedalCheck.checkGameModeSandbox();
         }
         MedalCheck.checkCompletionist();
         SteamStatsAndAchievements.requestsStats();
         SteamStatsProgressTracker.getAllStatsFromExistingSteamStats();
         SteamStatsAndAchievements.setAllStats();
         this.addUiScaling();
      }
      
      public static function get panelSlideDuration() : Number
      {
         switch(ProfileState.instance.optionShopAnimation)
         {
            case "Off":
               return 0;
            case "Reduced":
               return 13;
            default:
               return 40;
         }
      }
      
      public static function duplicateItem(param1:Slot, param2:Slot) : Boolean
      {
         var _loc3_:Number = NaN;
         var _loc4_:int = 0;
         var _loc5_:Number = NaN;
         if(param2.isLocked)
         {
            return false;
         }
         if(param1.getItem().type == param2.getItem().type)
         {
            _loc3_ = ProfileState.instance.currentGameState.cash.value;
            _instance.mainScreen.selectedSlot = param2;
            _instance.buyItem(param1.getItem().entry,true);
            if(param2.isEmpty)
            {
               return false;
            }
            _loc4_ = 0;
            while(_loc4_ < param1.getItem().level)
            {
               upgradeItem2(param2);
               _loc4_++;
            }
            _loc5_ = ProfileState.instance.currentGameState.cash.value;
            if(_loc3_ != _loc5_)
            {
               doCashPopup(_loc3_ - _loc5_,param2.x + param2.width / 4,param2.y + param2.height / 3);
               gotoUpgradeBar(param2.getItem());
               return true;
            }
            return false;
         }
         return false;
      }
      
      public static function startItemSaleInSlot(param1:Slot) : void
      {
         instance.mainScreen.selectedSlot = param1;
         instance.startItemSale();
      }
      
      public static function directlySellItemInSlot(param1:Slot) : void
      {
         var _loc2_:String = null;
         switch(param1.getItem().type)
         {
            case "body":
               _loc2_ = "emptyBody";
               break;
            case "launcher":
               _loc2_ = "emptyLauncher";
               break;
            case "stage":
               _loc2_ = "emptyStage";
               break;
            case "boost":
               _loc2_ = "emptyBoost";
               break;
            default:
               throw new Error("Selected slot type not found, cannot sell item");
         }
         var _loc3_:Number = param1.getItem().totalCostAtCurrentLevel;
         ProfileState.instance.currentGameState.cash.value += _loc3_;
         doCashPopup(_loc3_,param1.x + param1.width / 4,param1.y + param1.height / 3);
         var _loc4_:RegistryEntry = Registry.getEntry(_loc2_);
         param1.getItem().changeItemTo(_loc4_);
         _instance.loadFromState();
      }
      
      public static function upgradeItem(param1:Slot = null) : void
      {
         var _loc4_:int = 0;
         if(param1 == null)
         {
            param1 = _instance.mainScreen.selectedSlot;
         }
         var _loc2_:Number = ProfileState.instance.currentGameState.cash.value;
         if(Input.instance.isKeyDown(16) || UpgradeBar.padAllLevels)
         {
            _loc4_ = 0;
            while(_loc4_ <= 120)
            {
               upgradeItem2(param1);
               _loc4_++;
            }
         }
         else
         {
            upgradeItem2(param1);
         }
         var _loc3_:Number = ProfileState.instance.currentGameState.cash.value;
         if(_loc2_ != _loc3_)
         {
            doCashPopup(_loc2_ - _loc3_,param1.x + param1.width / 4,param1.y + param1.height / 3);
         }
         _instance.upgradeBar.updateStats();
         _instance.loadFromState();
      }
      
      protected static function upgradeItem2(param1:Slot) : void
      {
         if(param1.isEmpty)
         {
            return;
         }
         var _loc2_:Number = -param1.getItem().getCostAt(1);
         if(ProfileState.instance.currentGameState.cash.value >= Math.abs(_loc2_))
         {
            if(!param1.getItem().isMaxed)
            {
               ProfileState.instance.currentGameState.cash.value += _loc2_;
               param1.upgradeItem(1);
               ProfileState.instance.stats.totalItemUpgrades += 1;
            }
         }
         MedalCheck.checkItemUpgrades();
      }
      
      public static function downgradeItem(param1:Slot = null) : void
      {
         var _loc4_:int = 0;
         var _loc2_:Number = ProfileState.instance.currentGameState.cash.value;
         if(param1 == null)
         {
            param1 = _instance.mainScreen.selectedSlot;
         }
         if(Input.instance.isKeyDown(16) || UpgradeBar.padAllLevels)
         {
            _loc4_ = 0;
            while(_loc4_ <= 120)
            {
               downgradeItem2(param1);
               _loc4_++;
            }
         }
         else
         {
            downgradeItem2(param1);
         }
         var _loc3_:Number = ProfileState.instance.currentGameState.cash.value;
         if(_loc2_ != _loc3_)
         {
            doCashPopup(_loc2_ - _loc3_,param1.x + param1.width / 4,param1.y + param1.height / 3);
         }
         _instance.upgradeBar.updateStats();
         _instance.loadFromState();
         MedalCheck.checkCash(ProfileState.instance.currentGameState.cash.value);
      }
      
      protected static function downgradeItem2(param1:Slot) : void
      {
         var _loc2_:Number = NaN;
         if(param1.getItem().level >= 1)
         {
            _loc2_ = param1.getItem().getCostAt(0);
            ProfileState.instance.currentGameState.cash.value += _loc2_;
            param1.upgradeItem(-1);
         }
      }
      
      public static function doCashPopup(param1:Number, param2:Number, param3:Number) : void
      {
         if(param1 == 0)
         {
            return;
         }
         var _loc4_:CashPopup = new CashPopup(param1,param2,param3);
         _instance.addChild(_loc4_);
      }
      
      public static function gotoBuyBar(param1:GameStateItem) : void
      {
         _instance.upgradeBar.hide();
         _instance.buyBar.show(param1);
      }
      
      public static function gotoUpgradeBar(param1:GameStateItem) : void
      {
         _instance.buyBar.hide();
         _instance.upgradeBar.show(param1);
      }
      
      protected static function escPressed() : void
      {
         if(EscapeBack.dialogAbove())
         {
            return;
         }
         if(_instance.upgradeBar.shown || _instance.buyBar.shown)
         {
            gotoMenuScreen();
         }
         else
         {
            Main.showOptionsMenu();
         }
      }
      
      public static function gotoMenuScreen() : void
      {
         _instance.upgradeBar.hide();
         _instance.buyBar.hide();
         _instance.menuScreen.show();
      }
      
      public static function quickUpgradeBarCheck(param1:GameStateItem) : void
      {
         if(_instance.upgradeBar.shown)
         {
            if(_instance.upgradeBar.item != param1)
            {
               _instance.mainScreen.selectedSlot = _instance.mainScreen.getSlotByItem(param1);
               gotoUpgradeBar(param1);
            }
         }
         else
         {
            gotoMenuScreen();
         }
      }
      
      public static function get instance() : ShopEngine
      {
         if(_instance == null)
         {
            _instance = new ShopEngine(Main.mainLayer);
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
      
      public static function get instanceIsNull() : Boolean
      {
         return _instance == null;
      }
      
      private function addUiScaling() : void
      {
         var _loc1_:Number = ProfileState.instance.optionShopAnimation == "On" ? 0 : STILL_SHIFT;
         UiScaler.addAbsoluteManually(UiScaler.moveIntoNewSprite(this.mainScreen),150,-115 + _loc1_);
         UiScaler.addAbsoluteManually(UiScaler.moveIntoNewSprite(this.hintScreen),this._hintScreenOffsetX - 70,80 - this._hintScreenOffsetX + _loc1_);
         UiScaler.addAbsoluteManually(UiScaler.moveIntoNewSprite(this.menuScreen),500,-475 + _loc1_);
         UiScaler.addAbsoluteManually(UiScaler.moveIntoNewSprite(this.upgradeBar),720,-720);
         UiScaler.addAbsoluteManually(UiScaler.moveIntoNewSprite(this.buyBar),720,-740);
      }
      
      protected function tweenFinished() : void
      {
         Main.unsafeTickSignal.add(this.tick);
         this._mouseOffsetAfterTweens.x = mouseX;
         this._mouseOffsetAfterTweens.y = mouseY;
      }
      
      protected function tick(param1:Number) : void
      {
         if(stage == null)
         {
            Log.log("ShopEngine tick() warning - Ticking without stage property");
            return;
         }
         if(ProfileState.instance.optionShopAnimation == "On")
         {
            this.driftScreens(mouseX - this._mouseOffsetAfterTweens.x,mouseY - this._mouseOffsetAfterTweens.y,NumberUtils.easeShare(DRIFT_SHARE,Main.frames(param1)));
         }
      }
      
      public function driftScreens(param1:Number, param2:Number, param3:Number = 0.05) : void
      {
         var _loc5_:Number = NaN;
         var _loc4_:Number = 10 * (param1 / 720);
         _loc5_ = 7 * (param2 / 720);
         this.mainScreen.x -= (this.mainScreen.x - _loc4_ * 0.8) * param3;
         this.mainScreen.y -= (this.mainScreen.y - _loc5_ * 0.8) * param3;
         this.hintScreen.x -= (this.hintScreen.x - (_loc4_ * 1.9 + this._hintScreenOffsetX)) * param3;
         this.hintScreen.y -= (this.hintScreen.y - (_loc5_ * 3.1 + this._hintScreenOffsetY)) * param3;
         this.menuScreen.x -= (this.menuScreen.x - _loc4_ * 1.5) * param3;
         this.menuScreen.y -= (this.menuScreen.y - _loc5_ * 1.9) * param3;
         this.buyBar.y -= (this.buyBar.y - _loc5_ * 2.6) * param3;
         this.upgradeBar.x -= (this.upgradeBar.x - _loc4_ * 1.2) * param3;
         this.upgradeBar.y -= (this.upgradeBar.y - _loc5_ * 1.2) * param3;
      }
      
      public function loadFromState() : void
      {
         this.mainScreen.loadFromState();
      }
      
      public function buyItem(param1:RegistryEntry, param2:Boolean = false) : void
      {
         if(this.mainScreen.selectedSlot.isEmpty && param1.id == this.mainScreen.selectedSlot.getItem().id)
         {
            this.buyBar.hide();
            this.upgradeBar.show(this.mainScreen.selectedSlot.getItem());
            return;
         }
         var _loc3_:Number = param1.statCost.valueAt(0) - this.mainScreen.selectedSlot.getItem().totalCostAtCurrentLevel;
         if(ProfileState.instance.currentGameState.cash.value >= _loc3_)
         {
            if(!param2)
            {
               Sfx.playCash();
            }
            ProfileState.instance.stats.totalFrequentBuyer += 1;
            ProfileState.instance.currentGameState.cash.value -= _loc3_;
            singalCashChanged.dispatch(ProfileState.instance.currentGameState.cash.value);
            this.mainScreen.selectedSlot.getItem().changeItemTo(param1);
            this.buyBar.hide();
            this.upgradeBar.show(this.mainScreen.selectedSlot.getItem());
            this.loadFromState();
            doCashPopup(_loc3_,this.mainScreen.selectedSlot.x + this.mainScreen.selectedSlot.width / 4,this.mainScreen.selectedSlot.y + this.mainScreen.selectedSlot.height / 3);
            MedalCheck.checkFrequentBuyer(ProfileState.instance.stats.totalFrequentBuyer);
            if(Input.instance.basicCommands.shift.isDown && param2 == false)
            {
               upgradeItem(this.mainScreen.selectedSlot);
            }
         }
      }
      
      public function startItemSale() : void
      {
         this.loadFromState();
         this.buyBar.show(this.mainScreen.selectedSlot.getItem());
         this.upgradeBar.hide();
         ProfileState.instance.stats.bestCash = Math.floor(Math.max(ProfileState.instance.stats.bestCash,ProfileState.instance.currentGameState.cash.value));
         MedalCheck.checkCash(ProfileState.instance.currentGameState.cash.value);
      }
      
      public function get padStart() : InteractiveObject
      {
         return this.mainScreen.launcherSlot.hitBox;
      }
      
      public function padAction(param1:uint) : Boolean
      {
         var _loc2_:InteractiveObject = PadNavigator.focus;
         if(!(param1 & (Gamepad.LB | Gamepad.RB)) || this.upgradeBar.shown || this.buyBar.shown || _loc2_ == null)
         {
            return false;
         }
         if(this.menuScreen.contains(_loc2_))
         {
            PadNavigator.focusOn(this._padPartsFocus != null && this._padPartsFocus.stage != null ? this._padPartsFocus : this.mainScreen.launcherSlot.hitBox);
         }
         else
         {
            PadNavigator.focusOn(this._padMenuFocus != null && this._padMenuFocus.stage != null ? this._padMenuFocus : this.menuScreen.btnReady);
         }
         return true;
      }
      
      public function padHints() : Array
      {
         if(this.upgradeBar.shown || this.buyBar.shown || PadNavigator.focus == null)
         {
            return [[Gamepad.START,"Ready"]];
         }
         return [[Gamepad.LB | Gamepad.RB,this.menuScreen.contains(PadNavigator.focus) ? "Parts" : "Menu"],[Gamepad.START,"Ready"]];
      }
      
      protected function onPadFocused(param1:InteractiveObject) : void
      {
         if(this.menuScreen.contains(param1))
         {
            this._padMenuFocus = param1;
         }
         else if(this.mainScreen.contains(param1))
         {
            this._padPartsFocus = param1;
         }
      }
      
      public function destroy() : void
      {
         if(this._mainScreenTweenSignal)
         {
            this._mainScreenTweenSignal.removeAll();
         }
         this._mainScreenTweenSignal = null;
         Main.unsafeTickSignal.remove(this.tick);
         ShopMediator.clearAllSignals();
         signalSlotClick.removeAll();
         signalItemClick.removeAll();
         singalCashChanged.removeAll();
         Input.esc.signalCommandDown.remove(escPressed);
         PadNavigator.signalFocused.remove(this.onPadFocused);
         this._padMenuFocus = null;
         this._padPartsFocus = null;
         _instance = null;
         this.bg = null;
         if(this._easterBaby)
         {
            this._easterBaby.destroy();
         }
         this._easterBaby = null;
         if(this._tutorial)
         {
            this._tutorial.destroy();
         }
         this._tutorial = null;
         if(this._quickCopyIcon)
         {
            this._quickCopyIcon.destroy();
         }
         this._quickCopyIcon = null;
         if(this._quickSellIcon)
         {
            this._quickSellIcon.destroy();
         }
         this._quickSellIcon = null;
         if(this.buyBar)
         {
            this.buyBar.destroy();
         }
         this.buyBar = null;
         this.buyBar = null;
         if(this.upgradeBar)
         {
            this.upgradeBar.destroy();
         }
         this.upgradeBar = null;
         if(this.mainScreen)
         {
            this.mainScreen.destroy();
         }
         this.mainScreen = null;
         if(this.menuScreen)
         {
            this.menuScreen.destroy();
         }
         this.menuScreen = null;
         if(this.hintScreen)
         {
            this.hintScreen.destroy();
         }
         this.hintScreen = null;
         this._mouseOffsetAfterTweens = null;
         if(stage)
         {
            parent.removeChild(this);
         }
         while(numChildren >= 1)
         {
            removeChildAt(0);
         }
      }
   }
}


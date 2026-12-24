package src.gui
{
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.DisplayObject;
   import flash.display.DisplayObjectContainer;
   import flash.display.InteractiveObject;
   import flash.display.MovieClip;
   import flash.display.PixelSnapping;
   import flash.display.SimpleButton;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.KeyboardEvent;
   import flash.events.MouseEvent;
   import flash.external.ExternalInterface;
   import flash.filters.GlowFilter;
   import flash.geom.Matrix;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.system.Capabilities;
   import flash.text.AntiAliasType;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;
   import flash.text.TextFormatAlign;
   import flash.utils.describeType;
   import flash.utils.getQualifiedClassName;
   import flash.utils.getTimer;
   import lbg.utils.DisplayObjectUtil;
   import src.Main;
   import src.ScreenManager;
   import src.UiScaler;
   import src.audio.Sfx;
   import src.game.GameEngine;
   import src.game.GameCamera;
   import src.game.GameEngineClassic;
   import src.game.GameEnginePayload;
   import src.game.GameEngineSandbox;
   import src.game.StatHooks;
   import src.game.StatsOfTheDay;
   import src.game.WindEngine;
   import src.game.gameobjects.obstacles.ObstaclesController;
   import src.game.gameobjects.player.launcher.Slingshot;
   import src.game.gameobjects.player.stage.TheDIY;
   import src.gui.decorators.MouseBounce2;
   import src.gui.decorators.TweenPos;
   import src.paidshop.AbstractBuyDialog;
   import src.paidshop.FPBar;
   import src.paidshop.PaidShopTutorial;
   import src.paidshop.SardinePack;
   import src.paidshop.SardinePacks;
   import src.cards.CardOdds;
   import src.gui.menus.EndGameScreen;
   import src.reg.Registry;
   import src.reg.RegistryEntry;
   import src.shop.BlackMarketAds;
   import src.shop.BuyBar;
   import src.shop.ScrollList;
   import src.shop.ScrollListNode;
   import src.shop.ShopEngine;
   import src.shop.ShopMainScreen;
   import src.shop.ShopTooltip;
   import src.shop.Slot;
   import src.shop.SlotDragArrow;
   import src.shop.UpgradeBar;
   import src.shop.bonusshop.BonusShopEngine;
   import src.shop.bonusshop.BonusUpgradeBar;
   import src.steamapi.PremiumContentManager;
   import src.steamapi.SafePremiumContentObject;
   import src.steamapi.SteamMtx;
   import src.system.ContentUnlocking;
   import src.system.FreshStart;
   import src.system.GameState;
   import src.system.GameStateItem;
   import src.system.Global;
   import src.system.Input;
   import src.system.Links;
   import src.system.ProfileState;
   import src.system.SaveLoadModule;
   import src.system.SupportInfo;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol3452")]
   public class MainMenu extends MovieClip
   {
      
      protected static var _buttonCenterShifts:Array;
      
      protected static var _clickAreas:Array;
      
      protected static var _bakeCache:Object;
      
      public static const BUTTONS_LEFT_OF_CENTRE:Number = 18;
      
      protected static const BUTTONS_SLIDE:Number = 700;
      
      protected static const BLACK_MARKET_SCALE:Number = 0.8;
      
      protected static const SIGN_TOP:Point = new Point(-31,-230);
      
      protected static const CLICK_AREA_PAD:Number = 6;
      
      protected static var _bakeCacheBucket:int = -1;
      
      public var btnPlay:SimpleButton;
      
      public var btnBlackMarket:SimpleButton;
      
      public var btnMoreGames:SimpleButton;
      
      public var btnBonusShop:SimpleButton;
      
      public var btnExtras:SimpleButton;
      
      public var btnL2F:MovieClip;
      
      public var btnTipDev:MovieClip;
      
      public var btnBlackMarketPopup:MovieClip;
      
      public var fpBar:FPBar;
      
      public var kongLogo:MovieClip;
      
      public var txtVersion:TextField;
      
      public var loginProgress:LoginProgress;
      
      protected var _controller:MainMenuController;
      
      protected var _deco:Vector.<MouseBounce2> = new Vector.<MouseBounce2>();
      
      protected var _buttonClicked:DisplayObject;
      
      protected var _socialLinks:SocialLinks;
      
      protected var _bonusShopGap:Number;
      
      protected var _saleLine:TextField;
      
      protected var _checkingPurchases:WaitingText;
      
      protected var _popupSignBaked:Boolean = false;
      
      protected var _retainedBakeCaches:Array = [];
      
      public function MainMenu(param1:MainMenuController)
      {
         var _loc4_:MouseBounce2 = null;
         var _loc5_:MouseBounce2 = null;
         var _loc8_:Array = null;
         var _loc9_:DisplayObject = null;
         var _loc10_:Rectangle = null;
         var _loc11_:BitmapData = null;
         var _loc12_:Matrix = null;
         var _loc13_:Rectangle = null;
         var _loc14_:Number = NaN;
         var _loc15_:int = 0;
         var _loc16_:int = 0;
         super();
         this._controller = param1;
         ArtText.replaceInButton(this.btnBlackMarket,"Black Market","Enter Code",-1);
         var _loc2_:Array = [this.btnPlay,this.btnExtras,this.btnBonusShop,this.btnBlackMarket,this.btnMoreGames];
         if(_buttonCenterShifts == null)
         {
            _buttonCenterShifts = [];
            _loc8_ = [];
            for each(_loc9_ in _loc2_)
            {
               _loc10_ = _loc9_.getBounds(this);
               _loc11_ = new BitmapData(Math.ceil(_loc10_.width) + 2,Math.ceil(_loc10_.height) + 2,true,0);
               _loc12_ = _loc9_.transform.matrix;
               _loc12_.translate(1 - _loc10_.x,1 - _loc10_.y);
               _loc11_.draw(_loc9_,_loc12_);
               _loc13_ = _loc11_.getColorBoundsRect(4278190080,0,false);
               _loc11_.dispose();
               _loc14_ = UiScaler.UNSCALED_STAGE_WIDTH / 2 - BUTTONS_LEFT_OF_CENTRE - (_loc10_.x - 1 + _loc13_.x + _loc13_.width / 2);
               _buttonCenterShifts.push(_loc14_);
               _loc9_.x += _loc14_;
               _loc8_.push(new Rectangle(_loc10_.x - 1 + _loc13_.x + _loc14_,_loc10_.y - 1 + _loc13_.y,_loc13_.width,_loc13_.height));
            }
            _clickAreas = clickAreasFor(_loc2_,_loc8_);
         }
         else
         {
            _loc15_ = 0;
            while(_loc15_ < _loc2_.length)
            {
               _loc2_[_loc15_].x += Number(_buttonCenterShifts[_loc15_]);
               _loc15_++;
            }
         }
         this._bonusShopGap = this.btnBlackMarket.y - this.btnBonusShop.y;
         var _loc3_:Number = UiScaler.UNSCALED_STAGE_HEIGHT;
         this.btnBlackMarketPopup.scaleX *= BLACK_MARKET_SCALE;
         this.btnBlackMarketPopup.scaleY *= BLACK_MARKET_SCALE;
         this.btnBlackMarketPopup.y = _loc3_ - (_loc3_ - this.btnBlackMarketPopup.y) * BLACK_MARKET_SCALE;
         this.btnBlackMarketPopup.x += UiScaler.UNSCALED_STAGE_WIDTH - this.btnBlackMarketPopup.getBounds(this).right;
         this._socialLinks = new SocialLinks();
         this._socialLinks.x = this.txtVersion.x + 4;
         this._socialLinks.y = this.txtVersion.y - this._socialLinks.height - 4;
         addChild(this._socialLinks);
         _loc4_ = new MouseBounce2(this.btnPlay,true);
         _loc4_.signalClickTarget.add(this.onMainMenuClick);
         this._deco.push(_loc4_);
         _loc4_ = new MouseBounce2(this.btnBlackMarket,true);
         _loc4_.signalClickTarget.add(this.onEnterCodeClick);
         this._deco.push(_loc4_);
         _loc4_ = new MouseBounce2(this.btnMoreGames,true);
         _loc4_.signalClickTarget.add(this.onQuitGameClick);
         this._deco.push(_loc4_);
         _loc4_ = new MouseBounce2(this.btnBonusShop,true);
         _loc4_.signalClickTarget.add(this.onMainMenuClick);
         this._deco.push(_loc4_);
         _loc4_ = new MouseBounce2(this.btnExtras,true);
         _loc4_.signalClickTarget.add(this.onMainMenuClick);
         this._deco.push(_loc4_);
         _loc4_ = new MouseBounce2(this.btnL2F,true);
         this._deco.push(_loc4_);
         _loc4_ = new MouseBounce2(this.btnTipDev,true);
         this._deco.push(_loc4_);
         _loc4_ = new MouseBounce2(this.btnBlackMarketPopup,true);
         _loc4_.signalClickTarget.add(this.onBlackMarketClick);
         _loc4_.scaleMod = 0.05 * BLACK_MARKET_SCALE;
         this._deco.push(_loc4_);
         for each(_loc5_ in this._deco)
         {
            _loc16_ = _loc2_.indexOf(_loc5_.target);
            if(_loc16_ >= 0)
            {
               _loc5_.fixedHitArea = _clickAreas[_loc16_];
            }
         }
         TweenPos.tweenToCurrentPosition(this.btnPlay,new Point(-BUTTONS_SLIDE,0),20,0,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.btnExtras,new Point(-BUTTONS_SLIDE,0),20,3,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.btnBonusShop,new Point(-BUTTONS_SLIDE,0),20,6,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.btnBlackMarket,new Point(-BUTTONS_SLIDE,0),20,9,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.btnMoreGames,new Point(-BUTTONS_SLIDE,0),20,12,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.btnL2F,new Point(0,360),20,18,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.btnTipDev,new Point(0,360),20,18,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.btnBlackMarketPopup,new Point(0,360),20,18,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.fpBar,new Point(-409,0),20,18,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this._socialLinks,new Point(-409,0),20,18,TweenPos.EASE_OUT_CUBIC);
         this.btnL2F.addEventListener(MouseEvent.CLICK,this.onL2fClick);
         this.btnL2F.visible = false;
         this.btnTipDev.visible = false;
         this.btnMoreGames.visible = !Main.inBrowser;
         this.btnBlackMarketPopup.visible = ProfileState.instance.consumablesEnabled;
         if(ProfileState.instance.boughtUpgrades.value == false && ProfileState.instance.tutorialBonusShop == false)
         {
            this.btnBonusShop.visible = false;
            this.moveButtonsAroundBonusShop(this._bonusShopGap / 2);
            MainMenuTitle.cheatUsedSignal.addOnce(this.unlockCheatUsed);
         }
         this.fpBar.refresh();
         this.showSale();
         SardinePacks.changedSignal.add(this.showSale);
         SardinePacks.refresh();
         this._checkingPurchases = new WaitingText("Checking purchases",13);
         var _loc6_:Rectangle = this.fpBar.getBounds(this.fpBar);
         this._checkingPurchases.scaleX = 1 / this.fpBar.scaleX;
         this._checkingPurchases.scaleY = 1 / this.fpBar.scaleY;
         this._checkingPurchases.x = _loc6_.x + 4;
         this._checkingPurchases.y = _loc6_.bottom;
         this.fpBar.addChild(this._checkingPurchases);
         this.showCheckingPurchases(0);
         GuiSettings.guiTickSignal.add(this.showCheckingPurchases);
         this.txtVersion.wordWrap = false;
         this.txtVersion.autoSize = TextFieldAutoSize.LEFT;
         this.txtVersion.text = "version " + Main.VERSION + " (" + SupportInfo.player + ") - Patch notes";
         SupportInfo.saveForBundle();
         var _loc7_:Sprite = new Sprite();
         addChildAt(_loc7_,getChildIndex(this.txtVersion));
         _loc7_.addChild(this.txtVersion);
         _loc7_.buttonMode = true;
         _loc7_.mouseChildren = false;
         _loc7_.addEventListener(MouseEvent.CLICK,this.onVersionClick);
         _loc7_.addEventListener(MouseEvent.ROLL_OVER,this.underlineVersion);
         _loc7_.addEventListener(MouseEvent.ROLL_OUT,this.underlineVersion);
         addEventListener(Event.ADDED_TO_STAGE,this.added);
      }
      
      protected static function clickAreasFor(param1:Array, param2:Array) : Array
      {
         var _loc5_:Rectangle = null;
         var _loc6_:Number = NaN;
         var _loc7_:Number = NaN;
         var _loc8_:Number = NaN;
         var _loc9_:Number = NaN;
         var _loc10_:DisplayObject = null;
         var _loc3_:Array = [];
         var _loc4_:int = 0;
         while(_loc4_ < param1.length)
         {
            _loc5_ = param2[_loc4_];
            _loc6_ = _loc4_ == 0 ? _loc5_.top - CLICK_AREA_PAD : (param2[_loc4_ - 1].bottom + _loc5_.top) / 2;
            _loc7_ = _loc4_ == param1.length - 1 ? _loc5_.bottom + CLICK_AREA_PAD : (_loc5_.bottom + param2[_loc4_ + 1].top) / 2;
            _loc8_ = _loc5_.left - CLICK_AREA_PAD;
            _loc9_ = _loc5_.right + CLICK_AREA_PAD;
            _loc10_ = param1[_loc4_];
            _loc3_.push(new Rectangle(_loc8_ - _loc10_.x,_loc6_ - _loc10_.y,_loc9_ - _loc8_,_loc7_ - _loc6_));
            _loc4_++;
         }
         return _loc3_;
      }
      
      protected static function ensureBakeCache(param1:Number) : void
      {
         var _loc2_:int = Math.round(param1 * 4);
         if(Boolean(_bakeCache) && _bakeCacheBucket == _loc2_)
         {
            return;
         }
         if(_bakeCache)
         {
            if(_bakeCache.refs <= 0)
            {
               disposeBakeCache(_bakeCache);
            }
            else
            {
               _bakeCache.retired = true;
            }
         }
         _bakeCache = {
            "entries":{},
            "refs":0,
            "retired":false
         };
         _bakeCacheBucket = _loc2_;
      }
      
      protected static function disposeBakeCache(param1:Object) : void
      {
         var _loc2_:Object = null;
         if(!param1 || !param1.entries)
         {
            return;
         }
         for each(_loc2_ in param1.entries)
         {
            if(Boolean(_loc2_) && Boolean(_loc2_.bmd))
            {
               BitmapData(_loc2_.bmd).dispose();
            }
         }
         param1.entries = null;
      }
      
      protected static function bakeButtonState(param1:String, param2:DisplayObject, param3:Array, param4:Number, param5:Boolean) : Sprite
      {
         var _loc7_:Object = null;
         var _loc8_:Sprite = null;
         var _loc9_:Sprite = null;
         var _loc10_:Sprite = null;
         var _loc11_:Rectangle = null;
         var _loc12_:Number = NaN;
         var _loc13_:int = 0;
         var _loc14_:int = 0;
         var _loc15_:BitmapData = null;
         var _loc16_:Matrix = null;
         var _loc17_:Bitmap = null;
         var _loc18_:TextField = null;
         var _loc6_:Array = null;
         if(param5 && param2 is DisplayObjectContainer)
         {
            _loc6_ = [];
            collectTextFields(DisplayObjectContainer(param2),_loc6_);
         }
         _loc7_ = _bakeCache.entries[param1];
         if(_loc7_ == null && param2 != null)
         {
            _loc9_ = new Sprite();
            _loc10_ = new Sprite();
            _loc10_.addChild(param2);
            _loc10_.filters = param3;
            _loc9_.addChild(_loc10_);
            _loc11_ = param2.getBounds(_loc9_);
            _loc12_ = 12;
            _loc13_ = Math.max(1,Math.ceil((_loc11_.width + _loc12_ * 2) * param4));
            _loc14_ = Math.max(1,Math.ceil((_loc11_.height + _loc12_ * 2) * param4));
            _loc15_ = new BitmapData(_loc13_,_loc14_,true,0);
            _loc16_ = new Matrix(param4,0,0,param4,(-_loc11_.x + _loc12_) * param4,(-_loc11_.y + _loc12_) * param4);
            _loc15_.draw(_loc9_,_loc16_,null,null,null,true);
            _loc10_.filters = [];
            _loc10_.removeChild(param2);
            _loc7_ = {
               "bmd":_loc15_,
               "x":_loc11_.x - _loc12_,
               "y":_loc11_.y - _loc12_,
               "invScale":1 / param4
            };
            _bakeCache.entries[param1] = _loc7_;
         }
         _loc8_ = new Sprite();
         _loc8_.mouseEnabled = false;
         _loc8_.mouseChildren = false;
         if(_loc7_)
         {
            _loc17_ = new Bitmap(BitmapData(_loc7_.bmd),PixelSnapping.AUTO,true);
            _loc17_.x = _loc7_.x;
            _loc17_.y = _loc7_.y;
            _loc17_.scaleX = _loc17_.scaleY = _loc7_.invScale;
            _loc8_.addChild(_loc17_);
         }
         if(_loc6_)
         {
            for each(_loc18_ in _loc6_)
            {
               _loc18_.filters = [];
               _loc18_.alpha = 0;
               _loc18_.visible = true;
               _loc8_.addChild(_loc18_);
            }
         }
         return _loc8_;
      }
      
      protected static function collectTextFields(param1:DisplayObjectContainer, param2:Array) : void
      {
         var _loc4_:DisplayObject = null;
         var _loc3_:int = 0;
         while(_loc3_ < param1.numChildren)
         {
            _loc4_ = param1.getChildAt(_loc3_);
            if(_loc4_ is TextField && _loc4_.visible)
            {
               param2.push(_loc4_);
            }
            else if(_loc4_ is DisplayObjectContainer)
            {
               collectTextFields(DisplayObjectContainer(_loc4_),param2);
            }
            _loc3_++;
         }
      }
      
      protected static function findFilteredStaticTextGroup(param1:DisplayObjectContainer) : DisplayObjectContainer
      {
         var _loc5_:DisplayObject = null;
         var _loc6_:DisplayObjectContainer = null;
         var _loc7_:DisplayObjectContainer = null;
         var _loc2_:int = 0;
         var _loc3_:int = 0;
         while(_loc3_ < param1.numChildren)
         {
            _loc5_ = param1.getChildAt(_loc3_);
            if(Boolean(_loc5_.visible && _loc5_.filters) && Boolean(_loc5_.filters.length > 0) && getQualifiedClassName(_loc5_) == "flash.text::StaticText")
            {
               _loc2_++;
            }
            _loc3_++;
         }
         if(_loc2_ >= 2)
         {
            return param1;
         }
         var _loc4_:int = 0;
         while(_loc4_ < param1.numChildren)
         {
            _loc6_ = param1.getChildAt(_loc4_) as DisplayObjectContainer;
            if(Boolean(_loc6_) && _loc6_.visible)
            {
               _loc7_ = findFilteredStaticTextGroup(_loc6_);
               if(_loc7_)
               {
                  return _loc7_;
               }
            }
            _loc4_++;
         }
         return null;
      }
      
      private function added(param1:Event) : void
      {
         var buttonsUiScalerOffset:Number;
         var freshWarning:TextField = null;
         var freshHolder:Sprite = null;
         var e:Event = param1;
         removeEventListener(Event.ADDED_TO_STAGE,this.added);
         this._tasKeyHandler = this.onMenuKeyDown;
         stage.addEventListener(KeyboardEvent.KEY_DOWN,this._tasKeyHandler,false,0,true);
         try
         {
            ExternalInterface.addCallback("TAS_shop",tasShopCommand);
            ExternalInterface.addCallback("TAS_shopInput",tasShopInputCommand);
            ExternalInterface.addCallback("TAS_uiInput",tasUiInputCommand);
            ExternalInterface.addCallback("TAS_day",tasDayCommand);
            ExternalInterface.addCallback("TAS_rng",tasRngCommand);
         ExternalInterface.addCallback("TAS_profile",tasProfileCommand);
            ExternalInterface.addCallback("TAS_obstacles",tasObstaclesCommand);
            ExternalInterface.addCallback("TAS_saves",tasSavesCommand);
            ExternalInterface.addCallback("TAS_cutsceneFinish",tasCutsceneFinishCommand);
            ExternalInterface.addCallback("TAS_pack",tasPackCommand);
            ExternalInterface.addCallback("TAS_space",tasSpaceCommand);
            ExternalInterface.addCallback("TAS_exit",tasExitCommand);
            tasEnsureDayTick();
         }
         catch(_tasE:Error)
         {
         }
         try
         {
            tasNativeStartFromParams(loaderInfo.parameters);
         }
         catch(_tasNativeStartE:Error)
         {
         }
         buttonsUiScalerOffset = UiScaler.UNSCALED_STAGE_WIDTH / 2;
         UiScaler.addAbsoluteManually(UiScaler.moveIntoNewSprite(this.btnPlay),buttonsUiScalerOffset,-buttonsUiScalerOffset);
         UiScaler.addAbsoluteManually(UiScaler.moveIntoNewSprite(this.btnExtras),buttonsUiScalerOffset,-buttonsUiScalerOffset);
         UiScaler.addAbsoluteManually(UiScaler.moveIntoNewSprite(this.btnBonusShop),buttonsUiScalerOffset,-buttonsUiScalerOffset);
         UiScaler.addAbsoluteManually(UiScaler.moveIntoNewSprite(this.btnBlackMarket),buttonsUiScalerOffset,-buttonsUiScalerOffset);
         UiScaler.addAbsoluteManually(UiScaler.moveIntoNewSprite(this.btnMoreGames),buttonsUiScalerOffset,-buttonsUiScalerOffset);
         UiScaler.addAbsoluteManually(this.btnBlackMarketPopup,UiScaler.UNSCALED_STAGE_WIDTH,this.btnBlackMarketPopup.x - UiScaler.UNSCALED_STAGE_WIDTH);
         this.bakeListButtons();
         if(FreshStart.isOn)
         {
            freshWarning = new TextField();
            freshWarning.defaultTextFormat = new TextFormat("Damn Noisy Kids",16,FreshStart.COLOR,null,null,null,null,null,TextFormatAlign.RIGHT);
            freshWarning.embedFonts = true;
            freshWarning.antiAliasType = AntiAliasType.ADVANCED;
            freshWarning.width = 150;
            freshWarning.wordWrap = true;
            freshWarning.autoSize = TextFieldAutoSize.RIGHT;
            freshWarning.selectable = false;
            freshWarning.filters = [new GlowFilter(1710618,1,4,4,16,2)];
            freshWarning.text = FreshStart.menuText;
            freshHolder = new Sprite();
            freshHolder.mouseChildren = false;
            freshHolder.addChild(freshWarning);
            freshHolder.y = Global.originalBalance ? 40 : 23;
            freshHolder.graphics.beginFill(0,0);
            freshHolder.graphics.drawRect(0,-freshHolder.y,freshWarning.width,freshHolder.y + freshWarning.height);
            freshHolder.graphics.endFill();
            freshHolder.addEventListener(MouseEvent.ROLL_OVER,function(param1:MouseEvent):void
            {
               ShopTooltip.show(freshHolder,"Fresh start","Set by the --fresh launch option.\rRemove it from the game\'s launch options in Steam to play your main save.");
            });
            addChild(freshHolder);
            PadNavigator.skip(freshHolder);
            UiScaler.addAbsoluteManually(freshHolder,UiScaler.SCREEN_WIDTH_AT_MIN_RATIO,-freshWarning.width - 6);
         }
         if(Boolean(ProfileState.itemsTakenOff) && ProfileState.itemsTakenOff.length > 0)
         {
            Main.displayMessageBox("Items taken off","This save has items from a newer version of the game, which this version doesn\'t have. They were taken off:\r\r" + ProfileState.itemsTakenOff.join(", "));
            ProfileState.itemsTakenOff = null;
         }
      }
      
      protected function unlockCheatUsed() : void
      {
         this.moveButtonsAroundBonusShop(-this._bonusShopGap / 2);
         this.btnBonusShop.visible = true;
      }
      
      protected function moveButtonsAroundBonusShop(param1:Number) : void
      {
         this.btnPlay.y += param1;
         this.btnExtras.y += param1;
         this.btnBlackMarket.y -= param1;
         this.btnMoreGames.y -= param1;
      }
      
      private function onQuitGameClick(param1:DisplayObject = null) : void
      {
         Main.saveGame(true);
         Main.quitGame();
      }
      
      protected function showCheckingPurchases(param1:Number) : void
      {
         if(this._checkingPurchases == null)
         {
            return;
         }
         this._checkingPurchases.visible = SteamMtx.checkingPurchases;
         if(Boolean(!this._popupSignBaked) && Boolean(this.btnBlackMarketPopup) && this.btnBlackMarketPopup.visible)
         {
            this.tryBakeBlackMarketPopupSign();
         }
      }
      
      protected function currentBakeScale() : Number
      {
         var _loc1_:Number = Boolean(stage) && stage.contentsScaleFactor > 0 ? stage.contentsScaleFactor : 1;
         var _loc2_:Number = Boolean(Main.parentLayer) && Main.parentLayer.scaleX > 0 ? Main.parentLayer.scaleX : 1;
         return Math.max(1,Math.min(3,_loc2_ * _loc1_ * 1.15));
      }
      
      protected function retainCurrentBakeCache() : void
      {
         if(_bakeCache == null || this._retainedBakeCaches == null)
         {
            return;
         }
         if(this._retainedBakeCaches.indexOf(_bakeCache) == -1)
         {
            this._retainedBakeCaches.push(_bakeCache);
            ++_bakeCache.refs;
         }
      }
      
      protected function releaseRetainedBakeCaches() : void
      {
         var _loc1_:Object = null;
         if(this._retainedBakeCaches == null)
         {
            return;
         }
         for each(_loc1_ in this._retainedBakeCaches)
         {
            --_loc1_.refs;
            if(Boolean(_loc1_.retired) && _loc1_.refs <= 0)
            {
               disposeBakeCache(_loc1_);
            }
         }
         this._retainedBakeCaches.length = 0;
      }
      
      public function bakeListButtons(param1:Boolean = false) : void
      {
         var _loc4_:SimpleButton = null;
         var _loc5_:Array = null;
         var _loc6_:Number = NaN;
         var _loc7_:DisplayObject = null;
         var _loc8_:DisplayObject = null;
         var _loc9_:DisplayObject = null;
         if(!stage || !param1 && Capabilities.playerType == "Desktop")
         {
            return;
         }
         var _loc2_:Number = this.currentBakeScale();
         ensureBakeCache(_loc2_);
         this.retainCurrentBakeCache();
         var _loc3_:Array = [this.btnPlay,this.btnExtras,this.btnBonusShop,this.btnBlackMarket,this.btnMoreGames];
         for each(_loc4_ in _loc3_)
         {
            if(!(!_loc4_ || !_loc4_.filters || _loc4_.filters.length == 0))
            {
               _loc5_ = _loc4_.filters;
               _loc6_ = Math.max(1,Math.min(3.5,_loc2_ * Math.max(Math.abs(_loc4_.scaleX),Math.abs(_loc4_.scaleY))));
               _loc7_ = _loc4_.upState;
               _loc8_ = _loc4_.overState;
               _loc9_ = _loc4_.downState;
               _loc4_.upState = bakeButtonState(_loc4_.name + "|up",_loc7_,_loc5_,_loc6_,true);
               _loc4_.overState = _loc8_ == _loc7_ ? bakeButtonState(_loc4_.name + "|up",null,_loc5_,_loc6_,false) : bakeButtonState(_loc4_.name + "|over",_loc8_,_loc5_,_loc6_,false);
               _loc4_.downState = _loc9_ == _loc7_ ? bakeButtonState(_loc4_.name + "|up",null,_loc5_,_loc6_,false) : (_loc9_ == _loc8_ ? bakeButtonState(_loc4_.name + "|over",null,_loc5_,_loc6_,false) : bakeButtonState(_loc4_.name + "|down",_loc9_,_loc5_,_loc6_,false));
               _loc4_.filters = [];
            }
         }
      }
      
      public function tryBakeBlackMarketPopupSign() : void
      {
         var _loc7_:Rectangle = null;
         var _loc8_:Number = NaN;
         var _loc9_:int = 0;
         var _loc10_:int = 0;
         var _loc11_:BitmapData = null;
         var _loc12_:Matrix = null;
         if(!stage || !this.btnBlackMarketPopup)
         {
            return;
         }
         var _loc1_:DisplayObjectContainer = findFilteredStaticTextGroup(this.btnBlackMarketPopup);
         if(_loc1_ == null)
         {
            return;
         }
         var _loc2_:Number = this.currentBakeScale();
         ensureBakeCache(_loc2_);
         this.retainCurrentBakeCache();
         var _loc4_:Object = _bakeCache.entries["popupSign"];
         if(_loc4_ == null)
         {
            _loc7_ = _loc1_.getBounds(_loc1_);
            _loc8_ = 16;
            _loc9_ = Math.max(1,Math.ceil((_loc7_.width + _loc8_ * 2) * _loc2_));
            _loc10_ = Math.max(1,Math.ceil((_loc7_.height + _loc8_ * 2) * _loc2_));
            _loc11_ = new BitmapData(_loc9_,_loc10_,true,0);
            _loc12_ = new Matrix(_loc2_,0,0,_loc2_,(-_loc7_.x + _loc8_) * _loc2_,(-_loc7_.y + _loc8_) * _loc2_);
            _loc11_.draw(_loc1_,_loc12_,null,null,null,true);
            _loc4_ = {
               "bmd":_loc11_,
               "x":_loc7_.x - _loc8_,
               "y":_loc7_.y - _loc8_,
               "invScale":1 / _loc2_
            };
            _bakeCache.entries["popupSign"] = _loc4_;
         }
         var _loc5_:int = 0;
         while(_loc5_ < _loc1_.numChildren)
         {
            _loc1_.getChildAt(_loc5_).visible = false;
            _loc5_++;
         }
         var _loc6_:Bitmap = new Bitmap(BitmapData(_loc4_.bmd),PixelSnapping.AUTO,true);
         _loc6_.x = _loc4_.x;
         _loc6_.y = _loc4_.y;
         _loc6_.scaleX = _loc6_.scaleY = _loc4_.invScale;
         _loc1_.addChild(_loc6_);
         this._popupSignBaked = true;
      }
      
      protected function showSale() : void
      {
         var _loc1_:SardinePack = null;
         var _loc2_:SardinePack = null;
         for each(_loc2_ in SardinePacks.OFFERED)
         {
            if(_loc2_.onSale && (_loc1_ == null || _loc2_.saleEnds.time > _loc1_.saleEnds.time))
            {
               _loc1_ = _loc2_;
            }
         }
         if(_loc1_ == null)
         {
            if(this._saleLine)
            {
               this._saleLine.visible = false;
            }
            return;
         }
         if(this._saleLine == null)
         {
            this._saleLine = new TextField();
            this._saleLine.defaultTextFormat = new TextFormat("Damn Noisy Kids",20,16768307);
            this._saleLine.embedFonts = true;
            this._saleLine.antiAliasType = AntiAliasType.ADVANCED;
            this._saleLine.autoSize = TextFieldAutoSize.LEFT;
            this._saleLine.selectable = false;
            this._saleLine.mouseEnabled = false;
            this._saleLine.filters = [new GlowFilter(1710618,1,4,4,16,2)];
            this.btnBlackMarketPopup.addChild(this._saleLine);
         }
         this._saleLine.visible = true;
         this._saleLine.text = "Sardine sale until " + _loc1_.saleEndText + "!";
         this._saleLine.rotation = -4;
         this._saleLine.x = SIGN_TOP.x - this._saleLine.width / 2;
         this._saleLine.y = SIGN_TOP.y - this._saleLine.height;
      }
      
      private function onVersionClick(param1:MouseEvent) : void
      {
         Sfx.playButtonClick();
         Links.linkPatchNotes();
      }
      
      private function underlineVersion(param1:MouseEvent) : void
      {
         var _loc2_:TextFormat = new TextFormat();
         _loc2_.underline = param1.type == MouseEvent.ROLL_OVER;
         this.txtVersion.setTextFormat(_loc2_);
      }
      
      private function onEnterCodeClick(param1:DisplayObject) : void
      {
         Sfx.playButtonClick();
         EnterCodeBox.open();
      }
      
      private function onBlackMarketClick(param1:DisplayObject) : void
      {
         Sfx.playButtonClick();
         Transition.transitionTo(MainMenuController.destroy,ScreenManager.loadPaidShop);
      }
      
      private function onL2fClick(param1:MouseEvent) : void
      {
         Sfx.playButtonClick();
         Links.linkMobile();
      }
      
      protected function onMainMenuClick(param1:DisplayObject) : void
      {
         Sfx.playButtonClick();
         this._buttonClicked = param1;
         this.closeMenu();
      }
      
      // TAS keyboard activation (added by TAS patch): Enter activates Play
      // through the exact same handler path as a mouse click.
      private var _tasKeyHandler:Function;
      
      protected function onMenuKeyDown(param1:KeyboardEvent) : void
      {
         if(this._buttonClicked != null)
         {
            return;
         }
         if(param1.keyCode == 13)
         {
            this.onMainMenuClick(this.btnPlay);
         }
      }
      
      // TAS shop bridge (added by TAS patch): JS calls
      // player.callExternalInterface("TAS_shop", action, slot, arg1, arg2).
      // Every action invokes the same public ShopEngine / Slot / UI methods
      // the stock shop buttons call (ShopEngine.gotoBuyBar, buyItem,
      // directlySellItemInSlot, startItemSale, upgradeItem, downgradeItem,
      // duplicateItem). No physics, RNG, profile or state fields are touched
      // directly; only the normal shop transaction methods run, charging/
      // spending cash and updating the UI exactly like clicking the buttons.
      private static function tasTrim2(param1:String) : String
      {
         if(param1 == null)
         {
            return "";
         }
         return String(param1).replace(/^\s+|\s+$/g,"");
      }
      
      private static function tasFmt6(param1:Number) : String
      {
         if(isNaN(param1)) { return "nan"; }
         return String(Math.round(param1 * 1000000) / 1000000);
      }
      
      private static function tasNum(param1:Number) : String
      {
         if(isNaN(param1))
         {
            return "0";
         }
         if(Math.abs(param1 - Math.round(param1)) < 0.0001)
         {
            return String(Math.round(param1));
         }
         return String(Math.round(param1 * 100) / 100);
      }
      
      // =====================================================================
      // Native Steam Ruffle HTTP bridge
      // =====================================================================
      private static function tasNativeDecode(param1:String) : String
      {
         try { return decodeURIComponent(param1); }
         catch(_tasNatDecE:Error) { return param1; }
      }

      private static function tasNativeArg(param1:Array, param2:int) : String
      {
         if(param1 == null || param2 < 0 || param2 >= param1.length) { return ""; }
         if(param1[param2] == null) { return ""; }
         return String(param1[param2]);
      }

      public static function tasNativeStartFromParams(param1:Object) : void
      {
         if(_tasNativeInitTried || _tasNativeEnabled || param1 == null) { return; }
         var flag:String = "";
         try { if(param1.native != null) { flag = String(param1.native); } } catch(_tasNatP0:Error) {}
         if(flag == "" || (flag != "1" && flag != "true"))
         {
            try { flag = param1.Pnative != null ? String(param1.Pnative) : ""; } catch(_tasNatP1:Error) { flag = ""; }
         }
         if(flag != "1" && flag != "true") { return; }
         _tasNativeInitTried = true;
         try { if(param1.cid != null && String(param1.cid) != "") { _tasNativeCid = String(param1.cid); } } catch(_tasNatP2:Error) {}
         try { if(param1.bridge != null && String(param1.bridge) != "") { _tasNativeBase = String(param1.bridge); } } catch(_tasNatP3:Error) {}
         while(_tasNativeBase.length > 0 && _tasNativeBase.charAt(_tasNativeBase.length - 1) == "/")
         {
            _tasNativeBase = _tasNativeBase.substr(0,_tasNativeBase.length - 1);
         }
         _tasNativeEnabled = true;
         _tasNativeFrame = 0;
         _tasNativeRawTicks = 0;
         _tasNativeLastCutscene = false;
         _tasNativeEventCutscene = false;
         _tasNativeAutoEnter = false;
         _tasNativeStartActive = false;
         _tasNativeStartKeys = null;
         _tasNativeStartIdx = 0;
         _tasNativeStateFrame = -1;
         _tasNativeStateBusy = false;
         _tasNativeStateDirty = false;
         _tasNativePollBusy = false;
         _tasNativeEventBusy = false;
         _tasNativePollHits = 0;
         _tasNativePollErrors = 0;
         _tasNativeStatePosted = 0;
         _tasNativeResultsPosted = 0;
         _tasNativeEventsPosted = 0;
         _tasNativeLastScreen = "";
         _tasNativeLastDaySig = "";
         _tasNativePollTimer = new flash.utils.Timer(500);
         _tasNativePollTimer.addEventListener(flash.events.TimerEvent.TIMER,tasNativePollTick);
         _tasNativePollTimer.start();
         // Push screen/day events and handle native auto-Enter from the same
         // post-tasDayTick guiTick point the browser bridge uses, so native
         // events carry the frame where the change actually happened instead
         // of the next enterFrameTick (one frame later).
         try
         {
            if(!_tasNativeGuiHooked)
            {
               Main.guiTickSignal.add(tasNativeOnGuiTick);
               _tasNativeGuiHooked = true;
            }
         }
         catch(_tasNatGuiHookE:Error) {}
         tasNativeDoPoll();
      }

      private static function tasNativeOnGuiTick(param1:Number) : void
      {
         if(!_tasNativeEnabled) { return; }
         tasNativePushEvents();
         tasNativeFlushEvent();
      }

      private static function tasNativePollTick(param1:flash.events.TimerEvent) : void
      {
         tasNativeDoPoll();
      }

      private static function tasNativeDoPoll() : void
      {
         if(!_tasNativeEnabled || _tasNativePollBusy) { return; }
         _tasNativePollBusy = true;
         var req:flash.net.URLRequest = new flash.net.URLRequest(_tasNativeBase + "/api/native/poll?cid=" + encodeURIComponent(_tasNativeCid) + "&wait=750&t=" + getTimer());
         req.method = "GET";
         var ldr:flash.net.URLLoader = new flash.net.URLLoader();
         ldr.dataFormat = flash.net.URLLoaderDataFormat.TEXT;
         ldr.addEventListener(Event.COMPLETE,tasNativePollDone);
         ldr.addEventListener(flash.events.IOErrorEvent.IO_ERROR,tasNativePollFail);
         ldr.addEventListener(flash.events.SecurityErrorEvent.SECURITY_ERROR,tasNativePollFail);
         try
         {
            ldr.load(req);
         }
         catch(_tasNatDoPollE:Error)
         {
            _tasNativePollBusy = false;
            _tasNativePollErrors++;
         }
      }

      private static function tasNativePollDone(param1:Event) : void
      {
         _tasNativePollBusy = false;
         var data:String = "";
         try
         {
            var ldr:flash.net.URLLoader = param1.target as flash.net.URLLoader;
            if(ldr != null && ldr.data != null) { data = String(ldr.data); }
         }
         catch(_tasNatPollDoneE:Error) { data = ""; }
         if(data != null && data.length > 0)
         {
            _tasNativePollHits++;
            var lines:Array = data.split("\n");
            var i:int = 0;
            while(i < lines.length)
            {
               var line:String = String(lines[i]);
               if(line.length > 0) { tasNativeHandleLine(line); }
               i++;
            }
            tasNativeStateDirty = true;
         }
         tasNativePostState(false);
         // Immediately start the next long-poll so a newly queued browser
         // command wakes this pending GET instead of waiting for a timer.
         if(_tasNativeEnabled) { tasNativeDoPoll(); }
      }

      private static function tasNativePollFail(param1:Event) : void
      {
         _tasNativePollBusy = false;
         _tasNativePollErrors++;
      }

      private static function tasNativeHandleLine(param1:String) : void
      {
         var parts:Array = String(param1).split("~");
         if(parts.length < 2) { return; }
         var reqId:String = tasNativeDecode(String(parts[0]));
         var name:String = tasNativeDecode(String(parts[1]));
         var args:Array = [];
         var i:int = 2;
         while(i < parts.length)
         {
            args.push(tasNativeDecode(String(parts[i])));
            i++;
         }
         var result:String = "";
         try
         {
            result = tasNativeDispatch(name,args);
         }
         catch(_tasNatDispE:Error)
         {
            result = "err|msg=Native command exception (" + name + "): " + String(_tasNatDispE.message);
         }
         if(reqId != "") { tasNativePostResult(reqId,result); }
      }

      private static function tasNativeDispatchKey(param1:int, param2:Boolean) : String
      {
         if(param1 <= 0) { return "err|msg=invalid key code"; }
         try
         {
            var st:flash.display.Stage = null;
            try { st = Main.instance.stage; } catch(_tasNatKeySt0:Error) { st = null; }
            if(st == null) { return "err|msg=stage unavailable"; }
            // A Ready Enter tap on the shop screen arms the native auto-Enter:
            // the next ProgressScreen frame gets Enter dispatched from
            // tasNativeFrameTick so shop -> progress -> game completes in the
            // same two frames as the browser bridge (no JS round-trip).
            if(param1 == 13 && param2)
            {
               try { if(tasScreenState() == "shop") { _tasNativeAutoEnter = true; } } catch(_tasNatAeE:Error) {}
            }
            var type:String = param2 ? KeyboardEvent.KEY_DOWN : KeyboardEvent.KEY_UP;
            var ev:KeyboardEvent = new KeyboardEvent(type,true,true,0,param1);
            st.dispatchEvent(ev);
            return "ok|key=" + param1 + "|down=" + (param2 ? "1" : "0");
         }
         catch(_tasNatKeyE:Error)
         {
            return "err|msg=key dispatch exception: " + String(_tasNatKeyE.message);
         }
      }

      private static function tasNativeApplyFastNow() : void
      {
         try
         {
            var ps:ProfileState = ProfileState.instance;
            if(ps == null) { return; }
            ps.optionResolution = "50%";
            ps.optionQuality = "low";
            ps.optionAntialiasing = "Off";
            ps.optionSmoke = "Off";
            ps.optionFallingObjects = "Off";
            ps.optionClouds = "Off";
            ps.optionShopAnimation = "Off";
            ps.optionEnableShopAnim = false;
            ps.optionEnableTransition = false;
            ps.optionConfirmSaveDeletion = false;
            Main.applyRenderQuality();
         }
         catch(_tasNatFastE:Error) {}
      }

      private static function tasNativeDispatch(param1:String, param2:Array) : String
      {
         var name:String = String(param1);
         if(name == "TAS_shop") { return tasShopCommand(tasNativeArg(param2,0),tasNativeArg(param2,1),tasNativeArg(param2,2),tasNativeArg(param2,3)); }
         if(name == "TAS_shopInput") { return tasShopInputCommand(tasNativeArg(param2,0),tasNativeArg(param2,1)); }
         if(name == "TAS_uiInput") { return tasUiInputCommand(tasNativeArg(param2,0),tasNativeArg(param2,1)); }
         if(name == "TAS_day") { return tasDayCommand(tasNativeArg(param2,0),tasNativeArg(param2,1),tasNativeArg(param2,2),tasNativeArg(param2,3)); }
         if(name == "TAS_nativeStartMenu")
         {
            // Frame-synced START menu macro: Play(Enter), save slot, mode,
            // goal, dispatched from tasNativeFrameTick every stepFrames SWF
            // frames (matching the browser's waitMenuStep cadence) with no
            // per-key HTTP round-trips.
            var smSlot:int = int(Number(tasNativeArg(param2,0)));
            var smMode:int = int(Number(tasNativeArg(param2,1)));
            var smGoal:int = int(Number(tasNativeArg(param2,2)));
            var smStep:int = int(Number(tasNativeArg(param2,3)));
            if(smStep < 1) { smStep = 2; }
            if(smSlot <= 0) { smSlot = 49; }
            if(smMode <= 0) { smMode = 81; }
            var smKeys:Array = [13, smSlot, smMode];
            if(smGoal > 0) { smKeys.push(smGoal); }
            _tasNativeStartKeys = smKeys;
            _tasNativeStartIdx = 0;
            _tasNativeStartStep = smStep;
            _tasNativeStartNextFrame = _tasNativeFrame + 1;
            _tasNativeStartActive = true;
            return "ok|start=armed|keys=" + String(smSlot) + "," + String(smMode) + "," + String(smGoal) + "|step=" + String(smStep) + "|frame=" + String(int(_tasNativeFrame));
         }
         if(name == "TAS_nativeBeginDayEnter")
         {
            // Combined native END prep: arm the next DAY config and press the
            // shop Ready/Enter in one command (one HTTP round-trip instead of
            // separate TAS_day begin + TAS_keyTap commands).
            var bdeRes:String = tasDayCommand("begin", tasNativeArg(param2,0), tasNativeArg(param2,1), tasNativeArg(param2,2));
            if(bdeRes.substr(0,3) != "ok") { return bdeRes; }
            var bdeScr:String = tasScreenState();
            if(bdeScr == "shop" || bdeScr == "progress")
            {
               tasNativeDispatchKey(13,true);
               tasNativeDispatchKey(13,false);
               return bdeRes + "|enter=1";
            }
            return bdeRes;
         }
         if(name == "TAS_rng") { return tasRngCommand(tasNativeArg(param2,0),tasNativeArg(param2,1),tasNativeArg(param2,2),tasNativeArg(param2,3)); }
         if(name == "TAS_profile") { return tasProfileCommand(tasNativeArg(param2,0),tasNativeArg(param2,1),tasNativeArg(param2,2),tasNativeArg(param2,3)); }
         if(name == "TAS_pack") { return tasPackCommand(tasNativeArg(param2,0),tasNativeArg(param2,1),tasNativeArg(param2,2),tasNativeArg(param2,3)); }
         if(name == "TAS_space") { return tasSpaceCommand(tasNativeArg(param2,0),tasNativeArg(param2,1),tasNativeArg(param2,2),tasNativeArg(param2,3)); }
         if(name == "TAS_exit") { return tasExitCommand(tasNativeArg(param2,0),tasNativeArg(param2,1),tasNativeArg(param2,2),tasNativeArg(param2,3)); }
         if(name == "TAS_plannerPrepStart") { return tasPlannerPrepStart(tasNativeArg(param2,0),tasNativeArg(param2,1),tasNativeArg(param2,2),tasNativeArg(param2,3)); }
         if(name == "TAS_saves") { return tasSavesCommand(tasNativeArg(param2,0),tasNativeArg(param2,1),tasNativeArg(param2,2),tasNativeArg(param2,3)); }
         if(name == "TAS_cutsceneFinish") { return tasCutsceneFinishCommand(tasNativeArg(param2,0),tasNativeArg(param2,1),tasNativeArg(param2,2),tasNativeArg(param2,3)); }
         if(name == "TAS_obstacles") { return tasObstaclesCommand(tasNativeArg(param2,0),tasNativeArg(param2,1),tasNativeArg(param2,2),tasNativeArg(param2,3),tasNativeArg(param2,4),tasNativeArg(param2,5)); }
         if(name == "TAS_nativeOptions")
         {
            _tasNativeAutoSkip = tasNativeArg(param2,0) == "1";
            _tasNativeFast = tasNativeArg(param2,1) == "1";
            var fdTxt:String = tasNativeArg(param2,2);
            var fdv:Number = Number(fdTxt);
            _tasNativeFixedDelta = (!isNaN(fdv) && fdv > 0) ? fdv : 0;
            if(_tasNativeFast) { tasNativeApplyFastNow(); }
            return "ok|type=steam-native|autoSkip=" + (_tasNativeAutoSkip ? "1" : "0") + "|fast=" + (_tasNativeFast ? "1" : "0") + "|fixedDelta=" + String(_tasNativeFixedDelta) + "|frame=" + String(_tasNativeFrame);
         }
         if(name == "TAS_applyFastSettings")
         {
            _tasNativeFast = true;
            tasNativeApplyFastNow();
            return "ok|fast=1";
         }
         if(name == "TAS_pause")
         {
            try { if(Main.instance != null) { Main.instance.pauseGame(); } } catch(_tasNatPauseE:Error) {}
            return "ok|paused=1";
         }
         if(name == "TAS_resume" || name == "TAS_play")
         {
            try { if(Main.instance != null) { Main.instance.resumeGame(); } } catch(_tasNatResumeE:Error) {}
            return "ok|paused=0";
         }
         if(name == "TAS_step") { return "ok|step=1"; }
         if(name == "TAS_key")
         {
            return tasNativeDispatchKey(int(Number(tasNativeArg(param2,0))),tasNativeArg(param2,1) == "1");
         }
         if(name == "TAS_keyTap")
         {
            // One command = key down + key up, like the browser bridge's
            // synchronous tap. Halves HTTP command roundtrips for menu keys
            // (START macro taps, Ready/Enter, speed keys) in native mode.
            var tapKc:int = int(Number(tasNativeArg(param2,0)));
            var tapDownRes:String = tasNativeDispatchKey(tapKc,true);
            if(tapDownRes.substr(0,3) == "err") { return tapDownRes; }
            var tapUpRes:String = tasNativeDispatchKey(tapKc,false);
            if(tapUpRes.substr(0,3) == "err") { return tapUpRes; }
            return "ok|key=" + tapKc + "|tap=1";
         }
         if(name == "TAS_keyDown")
         {
            return tasNativeDispatchKey(int(Number(tasNativeArg(param2,0))),true);
         }
         if(name == "TAS_keyUp")
         {
            return tasNativeDispatchKey(int(Number(tasNativeArg(param2,0))),false);
         }
         if(name == "TAS_nativePing")
         {
            return "ok|pong=1|frame=" + String(_tasNativeFrame) + "|screen=" + tasScreenState();
         }
         return "ok|ignored=1|name=" + name;
      }

      private static function tasNativePostResult(param1:String, param2:String) : void
      {
         if(!_tasNativeEnabled) { return; }
         try
         {
            var req:flash.net.URLRequest = new flash.net.URLRequest(_tasNativeBase + "/api/native/result?cid=" + encodeURIComponent(_tasNativeCid) + "&reqId=" + encodeURIComponent(param1));
            req.method = "POST";
            req.data = String(param2 == null ? "" : param2);
            var ldr:flash.net.URLLoader = new flash.net.URLLoader();
            ldr.dataFormat = flash.net.URLLoaderDataFormat.TEXT;
            ldr.addEventListener(Event.COMPLETE,tasNativeSimpleDone);
            ldr.addEventListener(flash.events.IOErrorEvent.IO_ERROR,tasNativeSimpleDone);
            ldr.addEventListener(flash.events.SecurityErrorEvent.SECURITY_ERROR,tasNativeSimpleDone);
            _tasNativeResultsPosted++;
            ldr.load(req);
         }
         catch(_tasNatPostResE:Error) {}
      }

      private static function tasNativeSimpleDone(param1:Event) : void
      {
      }

      private static function tasNativePut(param1:Array, param2:String, param3:String) : void
      {
         param1.push(encodeURIComponent(param2) + "=" + encodeURIComponent(String(param3 == null ? "" : param3)));
      }

      private static function tasNativeBuildState() : String
      {
         var parts:Array = [];
         tasNativePut(parts,"type","steam-native");
         tasNativePut(parts,"frame",String(_tasNativeFrame));
         tasNativePut(parts,"rawTicks",String(_tasNativeRawTicks));
         tasNativePut(parts,"clock",String(_tasTickClock));
         tasNativePut(parts,"screen",tasScreenState());
         tasNativePut(parts,"cutsceneActive",_tasNativeLastCutscene ? "1" : "0");
         var sp:Number = 1;
         var gp:Boolean = false;
         try
         {
            if(Main.instance != null)
            {
               sp = Number(Main.instance.speedMultiplier);
               gp = Boolean(Main.instance.gamePaused);
            }
         }
         catch(_tasNatStateMainE:Error) {}
         tasNativePut(parts,"speedMultiplier",String(sp));
         tasNativePut(parts,"gamePaused",gp ? "1" : "0");
         tasNativePut(parts,"dayPhase",String(_tasDayPhase));
         tasNativePut(parts,"dayActive",_tasDayActive ? "1" : "0");
         tasNativePut(parts,"dayReady",_tasDayReady ? "1" : "0");
         tasNativePut(parts,"dayLauncher",String(_tasDayLauncher));
         tasNativePut(parts,"dayFrame",String(_tasDayFrame));
         tasNativePut(parts,"dayReadyFrame",String(_tasDayReadyFrame));
         tasNativePut(parts,"plannerActive","0");
         tasNativePut(parts,"plannerIndex","0");
         tasNativePut(parts,"plannerCount","0");
         tasNativePut(parts,"plannerError","");
         var td:String = "0";
         var tp:String = "0";
         var tg:String = "0";
         try
         {
            var ps:ProfileState = ProfileState.instance;
            if(ps != null && ps.stats != null)
            {
               td = String(ps.stats.totalDays);
               tp = String(ps.stats.totalPlayTime);
               tg = String(ps.stats.totalGamesStarted);
            }
         }
         catch(_tasNatStatePsE:Error) {}
         tasNativePut(parts,"totalDays",td);
         tasNativePut(parts,"totalPlayTime",tp);
         tasNativePut(parts,"totalGamesStarted",tg);
         var cashNow:String = "0";
         var dayNow:String = "0";
         try
         {
            var gsNow:* = ProfileState.instance.currentGameState;
            if(gsNow != null)
            {
               cashNow = String(Number(gsNow.cash.value));
               dayNow = String(Number(gsNow.day.value));
            }
         }
         catch(_tasNatCdE:Error) {}
         var sortNow:String = "price";
         try
         {
            if(ProfileState.instance != null && ProfileState.instance.shopSortMethod != null)
            {
               sortNow = String(ProfileState.instance.shopSortMethod);
            }
         }
         catch(_tasNatSortE:Error) {}
         tasNativePut(parts,"cash",cashNow);
         tasNativePut(parts,"day",dayNow);
         tasNativePut(parts,"sort",sortNow);
         tasNativePut(parts,"pollHits",String(_tasNativePollHits));
         tasNativePut(parts,"pollErrors",String(_tasNativePollErrors));
         tasNativePut(parts,"statePosted",String(_tasNativeStatePosted));
         tasNativePut(parts,"resultsPosted",String(_tasNativeResultsPosted));
         tasNativePut(parts,"eventsPosted",String(_tasNativeEventsPosted));
         return parts.join("&");
      }

      private static function tasNativePostState(param1:Boolean) : void
      {
         if(!_tasNativeEnabled) { return; }
         if(_tasNativeStateBusy)
         {
            _tasNativeStateDirty = true;
            return;
         }
         if(!param1 && _tasNativeFrame == _tasNativeStateFrame && !_tasNativeStateDirty) { return; }
         var body:String = tasNativeBuildState();
         _tasNativeStateFrame = _tasNativeFrame;
         _tasNativeStateBusy = true;
         _tasNativeStateDirty = false;
         try
         {
            var req:flash.net.URLRequest = new flash.net.URLRequest(_tasNativeBase + "/api/native/state?cid=" + encodeURIComponent(_tasNativeCid) + "&t=" + getTimer());
            req.method = "POST";
            req.data = body;
            var ldr:flash.net.URLLoader = new flash.net.URLLoader();
            ldr.dataFormat = flash.net.URLLoaderDataFormat.TEXT;
            ldr.addEventListener(Event.COMPLETE,tasNativeStateDone);
            ldr.addEventListener(flash.events.IOErrorEvent.IO_ERROR,tasNativeStateDone);
            ldr.addEventListener(flash.events.SecurityErrorEvent.SECURITY_ERROR,tasNativeStateDone);
            ldr.load(req);
         }
         catch(_tasNatStatePostE:Error)
         {
            _tasNativeStateBusy = false;
         }
      }

      private static function tasNativeStateDone(param1:Event) : void
      {
         _tasNativeStateBusy = false;
         _tasNativeStatePosted++;
         if(_tasNativeStateDirty || _tasNativeFrame != _tasNativeStateFrame)
         {
            _tasNativeStateDirty = false;
            tasNativePostState(true);
         }
      }

      private static function tasNativeQueueEvent(param1:String) : void
      {
         if(!_tasNativeEnabled) { return; }
         _tasNativeEventQueue.push(String(param1));
         tasNativeFlushEvent();
      }

      private static function tasNativeFlushEvent() : void
      {
         // Batch all queued event lines into one POST and don't serialize
         // across frames (previously one in-flight event blocked later screen/
         // day/cut events for frames, delaying END/DAY observations).
         if(!_tasNativeEnabled || _tasNativeEventQueue.length == 0) { return; }
         var batch:Array = _tasNativeEventQueue.splice(0,_tasNativeEventQueue.length);
         var body:String = batch.join("\n");
         _tasNativeEventsPosted += batch.length;
         try
         {
            var req:flash.net.URLRequest = new flash.net.URLRequest(_tasNativeBase + "/api/native/event?cid=" + encodeURIComponent(_tasNativeCid) + "&t=" + getTimer());
            req.method = "POST";
            req.data = body;
            var ldr:flash.net.URLLoader = new flash.net.URLLoader();
            ldr.dataFormat = flash.net.URLLoaderDataFormat.TEXT;
            ldr.addEventListener(Event.COMPLETE,tasNativeSimpleDone);
            ldr.addEventListener(flash.events.IOErrorEvent.IO_ERROR,tasNativeSimpleDone);
            ldr.addEventListener(flash.events.SecurityErrorEvent.SECURITY_ERROR,tasNativeSimpleDone);
            ldr.load(req);
         }
         catch(_tasNatEvE:Error) {}
      }

      public static function tasNativeFixedDelta() : Number
      {
         if(!_tasNativeEnabled) { return 0; }
         return _tasNativeFixedDelta > 0 ? _tasNativeFixedDelta : 0;
      }

      public static function tasNativeFrameTick(param1:Boolean, param2:Number) : void
      {
         if(!_tasNativeEnabled) { return; }
         _tasNativeRawTicks++;
         _tasNativeFrame++;
         // Pre-armed fast space exit (TAS_exit arm space): when the SpaceIndicator
         // has reached space (space entry recorded in the previous tick), exit to
         // the main menu at the start of the next frame before SpaceStage/ending/
         // credits/EndGameScreen run.
         if(_tasFastExitPending)
         {
            _tasFastExitPending = false;
            try { tasPerformFastExit(_tasFastExitMode != "nosave", "space"); } catch(_tasFEX:Error) {}
         }
         // Accurate shop input driver: one driver tick per SWF frame (native
         // path; browser calls the same method from the enterFrameTick bridge).
         tasShopInputFrameTick();
         // Native START menu macro: dispatch the next queued menu key at the
         // frame start (Play -> slot -> mode -> goal, spaced stepFrames apart).
         if(_tasNativeStartActive)
         {
            if(_tasNativeFrame >= _tasNativeStartNextFrame)
            {
               if(_tasNativeStartKeys != null && _tasNativeStartIdx < _tasNativeStartKeys.length)
               {
                  var startKc:int = int(_tasNativeStartKeys[_tasNativeStartIdx]);
                  _tasNativeStartIdx++;
                  tasNativeDispatchKey(startKc,true);
                  tasNativeDispatchKey(startKc,false);
                  _tasNativeStartNextFrame = _tasNativeFrame + _tasNativeStartStep;
               }
               if(_tasNativeStartKeys == null || _tasNativeStartIdx >= _tasNativeStartKeys.length)
               {
                  _tasNativeStartActive = false;
               }
            }
         }
         // Cutscene skip / fast-skip finish, mirrored from the browser frame
         // bridge's window.addFrame() edge logic. Input.esc.signalCommandDown
         // is the same signal a real Escape keydown produces; dispatching it
         // once on the false->true edge makes Cutscene.endCutscene skip on
         // the first available frame. On the true->false edge run the pending
         // finish callback immediately so the next screen loads in the same
         // frame, like the browser TAS does from scheduleCutsceneFinish().
         if(param1)
         {
            if(!_tasNativeLastCutscene)
            {
               if(_tasNativeAutoSkip)
               {
                  try { Input.esc.signalCommandDown.dispatch(); } catch(_tasNatEscE:Error) {}
               }
            }
         }
         else if(_tasNativeLastCutscene)
         {
            try { Cutscene.tasRunPendingFinish(); } catch(_tasNatFinE:Error) {}
         }
         _tasNativeLastCutscene = param1;
         // Push cutscene edges as their own event (state POSTs can be
         // coalesced while one is in flight, so a 1-frame skipped cutscene
         // state might never be posted; START still needs its anchor/skip).
         if(_tasNativeLastCutscene != _tasNativeEventCutscene)
         {
            _tasNativeEventCutscene = _tasNativeLastCutscene;
            tasNativeQueueEvent("cut~" + (_tasNativeEventCutscene ? "1" : "0") + "~" + String(int(_tasNativeFrame)));
         }
         // Fallback push at enterFrameTick start; the guiTick callback
         // (tasNativeOnGuiTick) normally reports changes in the frame where
         // they happen.
         tasNativePushEvents();
         tasNativeFlushEvent();
         tasNativePostState(false);
      }

      // Screen + day-driver event pushes (native equivalent of tasNotifyEvents'
      // ExternalInterface.call("tasSwfScreenEvent"/"tasSwfDayEvent")) plus the
      // native auto-Enter handoff. Called from tasNativeOnGuiTick (post
      // tasDayTick, same frame as the change) and tasNativeFrameTick (fallback).
      private static function tasNativePushEvents() : void
      {
         if(!_tasNativeEnabled) { return; }
         try
         {
            var scr:String = tasScreenState();
            if(scr != _tasNativeLastScreen)
            {
               _tasNativeLastScreen = scr;
               if(scr == "shop" || scr == "menu")
               {
                  // A pre-armed End Game pack open only applies to a winning DAY;
                  // returning to the shop/menu means it is stale.
                  if(EndGameScreen.tasHasPendingOpen()) { EndGameScreen.tasCancelPendingOpen(); }
                  // A pre-armed fast space exit also only applies to the current
                  // flight; returning to shop/menu without triggering it is stale.
                  _tasFastExitArmed = false;
                  _tasFastExitPending = false;
               }
               if(_tasNativeFast) { tasNativeApplyFastNow(); }
               var scrMode:String = "";
               var scrCash:String = "0";
               var scrDay:String = "0";
               try
               {
                  var gsMode:* = ProfileState.instance.currentGameState;
                  if(gsMode != null)
                  {
                     scrMode = String(gsMode.gameMode);
                     scrCash = String(Number(gsMode.cash.value));
                     scrDay = String(Number(gsMode.day.value));
                  }
               }
               catch(_tasNatModeE:Error) { scrMode = ""; }
               tasNativeQueueEvent("screen~" + encodeURIComponent(scr) + "~" + String(int(_tasTickClock)) + "~" + encodeURIComponent(String(_tasDayPhase)) + "~" + (_tasDayActive ? "1" : "0") + "~" + (_tasDayReady ? "1" : "0") + "~" + encodeURIComponent(String(_tasDayError)) + "~" + encodeURIComponent(scrMode) + "~" + String(int(_tasNativeFrame)) + "~" + encodeURIComponent(scrCash) + "~" + encodeURIComponent(scrDay));
            }
            // Native END/Ready handoff: after a Ready Enter tap on the shop
            // screen, press Enter again on the first ProgressScreen frame so
            // shop -> progress -> game takes the same two SWF frames as the
            // browser bridge's synchronous JS dispatch, without waiting for a
            // JS round-trip between the two screens.
            if(_tasNativeAutoEnter)
            {
               if(scr == "progress")
               {
                  // First-time purchase bonus: let the auto-tutorial finisher
                  // handle the progress-screen TutorialBox before pressing
                  // Enter for takeoff; if no tutorial is pending, take off now.
                  if(!tasTutAutoPending())
                  {
                     _tasNativeAutoEnter = false;
                     tasNativeDispatchKey(13,true);
                     tasNativeDispatchKey(13,false);
                  }
               }
               else if(scr != "shop" && scr != "tutorial" && scr != "other")
               {
                  _tasNativeAutoEnter = false;
               }
            }
            var dsig:String = String(_tasDayPhase) + "|" + (_tasDayReady ? "1" : "0") + "|" + (_tasDayActive ? "1" : "0") + "|" + (_tasFlightDone ? "1" : "0") + "|" + (_tasResultSeen ? "1" : "0");
            if(dsig != _tasNativeLastDaySig)
            {
               _tasNativeLastDaySig = dsig;
               tasNativeQueueEvent("day~" + String(int(_tasTickClock)) + "~" + encodeURIComponent(tasDayStateString()) + "~" + String(int(_tasNativeFrame)));
            }
         }
         catch(_tasNatEvPushE:Error) {}
      }

      public static function tasScreenState() : String
      {
         try
         {
            if(tasSpaceStageActive()) { return "space"; }
            if(GameEngine.instance != null || GameEngineClassic.instance != null || GameEnginePayload.instance != null || GameEngineSandbox.instance != null)
            {
               return "game";
            }
            if(!ShopEngine.instanceIsNull)
            {
               return "shop";
            }
            if(EndGameScreen.tasHasInstance()) { return "endgame"; }
            var i:int = 0;
            while(i < ScreenManager.loadedScreens.length)
            {
               var sc:DisplayObjectContainer = ScreenManager.loadedScreens[i];
               if(sc != null && sc.parent != null)
               {
                  var cn:String = getQualifiedClassName(sc);
                  if(cn.indexOf("PaidShopTutorial") >= 0)
                  {
                     return "tutorial";
                  }
                  if(cn.indexOf("ProgressScreen") >= 0)
                  {
                     return "progress";
                  }
                  if(cn.indexOf("ShopEngine") >= 0)
                  {
                     return "shop";
                  }
                  if(cn.indexOf("EndGameScreen") >= 0 || cn.indexOf("BoosterPackScreen") >= 0)
                  {
                     return "endgame";
                  }
                  if(cn.indexOf("Menu") >= 0)
                  {
                     return "menu";
                  }
               }
               i++;
            }
            return "other";
         }
         catch(_tasS:Error)
         {
            return "error";
         }
      }
      
      private static function tasSlotByName(param1:String) : Slot
      {
         try
         {
            if(ShopEngine.instanceIsNull)
            {
               return null;
            }
            var se:ShopEngine = ShopEngine.instance;
            if(se == null || se.mainScreen == null)
            {
               return null;
            }
            var ms:ShopMainScreen = se.mainScreen;
            var n:String = tasTrim2(String(param1 == null ? "" : param1)).toLowerCase().replace(/\s+/g," ");
            if(n == "body")
            {
               return ms.bodySlot;
            }
            if(n == "launcher")
            {
               return ms.launcherSlot;
            }
            if(n == "stage 1" || n == "stage1")
            {
               return ms.stageSlot0;
            }
            if(n == "stage 2" || n == "stage2")
            {
               return ms.stageSlot1;
            }
            if(n == "stage 3" || n == "stage3")
            {
               return ms.stageSlot2;
            }
            if(n == "stage 4" || n == "stage4")
            {
               return ms.stageSlot3;
            }
            if(n == "boost 1" || n == "boost1")
            {
               return ms.boostSlot0;
            }
            if(n == "boost 2" || n == "boost2")
            {
               return ms.boostSlot1;
            }
            if(n == "boost 3" || n == "boost3")
            {
               return ms.boostSlot2;
            }
            if(n == "boost 4" || n == "boost4")
            {
               return ms.boostSlot3;
            }
         }
         catch(_tasSlotE:Error)
         {
         }
         return null;
      }
      
      private static function tasNormName(param1:String) : String
      {
         return String(param1 == null ? "" : param1).toLowerCase().replace(/[^a-z0-9]/g,"");
      }
      
      private static function tasFindEntry(param1:String, param2:String) : RegistryEntry
      {
         try
         {
            var want:String = tasNormName(tasTrim2(param2));
            if(want == "" || want == "nothing" || want == "none" || want == "empty")
            {
               return null;
            }
            Registry.init();
            var entries:Vector.<RegistryEntry> = Registry.getEntriesOfType(param1);
            if(entries == null)
            {
               return null;
            }
            var best:RegistryEntry = null;
            var i:int = 0;
            while(i < entries.length)
            {
               var e:RegistryEntry = entries[i];
               if(e != null && e.id != "empty" && e.id.indexOf("empty") != 0)
               {
                  var en:String = tasNormName(String(e.name));
                  var eid:String = tasNormName(String(e.id));
                  if(en == want || eid == want)
                  {
                     return e;
                  }
                  if(best == null && (en.indexOf(want) >= 0 || eid.indexOf(want) >= 0))
                  {
                     best = e;
                  }
               }
               i++;
            }
            return best;
         }
         catch(_tasFindE:Error)
         {
         }
         return null;
      }
      
      public static function tasShopCommand(action:String, slotName:String, arg1:String, arg2:String) : String
      {
         var act:String = tasTrim2(String(action == null ? "" : action)).toLowerCase();
         var se:ShopEngine = null;
         var slot:Slot = null;
         var cur:GameStateItem = null;
         var entry:RegistryEntry = null;
         var cash:Number = 0;
         var cost:Number = 0;
         var oldId:String = "";
         var oldName:String = "";
         var oldCost:Number = 0;
         var buyMaxMode:Boolean = false;
         var buyArg2:String = "";
         var buyStartCash:Number = 0;
         var buyTotalSpent:Number = 0;
         var buyUpgradeCost:Number = 0;
         var buyMaxStop:String = "";
         var buyShiftWasDown:Boolean = false;
         var buyBc:* = null;
         var buyCallErr:String = "";
         var copyTarget:Slot = null;
         var copyTargetName:String = "";
         var copyBeforeCash:Number = 0;
         var copyBeforeTargetId:String = "";
         var copySourceId:String = "";
         var copySourceName:String = "";
         var copySourceLevel:int = 0;
         var copySourceType:String = "";
         var copyAfterCash:Number = 0;
         var copyAfterItem:GameStateItem = null;
         var copyAfterId:String = "";
         var copyPrice:Number = 0;
         var copySpent:Number = 0;
         var copyPartial:int = 0;
         try
         {
            if(_tasUnlockDirty) { tasApplyUnlockConfigNow(); }
            if(act == "state" || act == "screen")
            {
               var scr:String = tasScreenState();
               var mode:String = "";
               var cashStr:String = "0";
               var dayStr:String = "0";
               try
               {
                  var gs:* = ProfileState.instance.currentGameState;
                  if(gs != null)
                  {
                     mode = String(gs.gameMode);
                     cashStr = tasNum(Number(gs.cash.value));
                     dayStr = tasNum(Number(gs.day.value));
                  }
               }
               catch(_tasGsE:Error)
               {
               }
               var sortStr:String = "price";
               try
               {
                  if(ProfileState.instance != null && ProfileState.instance.shopSortMethod != null)
                  {
                     sortStr = String(ProfileState.instance.shopSortMethod);
                  }
               }
               catch(_tasSortE:Error)
               {
               }
               return "ok|screen=" + scr + "|mode=" + mode + "|cash=" + cashStr + "|day=" + dayStr + "|sort=" + sortStr + tasTutorialStateSuffix();
            }
            if(ShopEngine.instanceIsNull)
            {
               return "err|msg=Shop is not open";
            }
            se = ShopEngine.instance;
            if(se == null || se.mainScreen == null)
            {
               return "err|msg=Shop main screen not ready";
            }
            slot = tasSlotByName(slotName);
            if(slot == null)
            {
               return "err|msg=Unknown slot: " + String(slotName);
            }
            cur = slot.getItem();
            if(cur == null)
            {
               return "err|msg=Slot has no item state";
            }
            if(act == "slot" || act == "info")
            {
               return "ok|action=slot|slot=" + String(slotName) + "|id=" + cur.id + "|name=" + cur.name + "|level=" + cur.level + "|maxLevel=" + cur.maxLevel + "|empty=" + (slot.isEmpty ? "1" : "0") + "|locked=" + (slot.isLocked ? "1" : "0") + "|cost=" + tasNum(cur.totalCostAtCurrentLevel) + "|cash=" + tasNum(Number(ProfileState.instance.currentGameState.cash.value)) + "|screen=" + tasScreenState();
            }
            if(act == "buy")
            {
               if(slot.isLocked)
               {
                  return "err|msg=Slot is locked: " + String(slotName);
               }
               entry = tasFindEntry(cur.type,tasTrim2(arg1));
               if(entry == null)
               {
                  return "err|msg=Item not found for slot type " + cur.type + ": " + String(arg1);
               }
               if(!ContentUnlocking.IdIsUnlocked(entry.id))
               {
                  return "err|msg=Item is locked by Custom Unlock Settings: " + entry.name + " (" + entry.id + ")";
               }
               if(!slot.isEmpty && cur.id == entry.id)
               {
                  return "ok|action=buy|slot=" + String(slotName) + "|id=" + cur.id + "|name=" + cur.name + "|level=" + cur.level + "|cost=0|already=1|cash=" + tasNum(Number(ProfileState.instance.currentGameState.cash.value));
               }
               buyArg2 = tasLower2(tasTrim2(arg2));
               buyMaxMode = buyArg2 == "max" || buyArg2 == "full" || buyArg2 == "all";
               se.mainScreen.selectedSlot = slot;
               ShopEngine.gotoBuyBar(cur);
               cost = Number(entry.statCost.valueAt(0)) - Number(cur.totalCostAtCurrentLevel);
               cash = Number(ProfileState.instance.currentGameState.cash.value);
               if(cash < cost)
               {
                  return "err|msg=Cannot buy " + entry.name + " (not affordable): cost=" + tasNum(cost) + " cash=" + tasNum(cash);
               }
               buyStartCash = cash;
               if(buyMaxMode)
               {
                  // Stock Shift+click buy-max path: create the basic commands
                  // first (so the Shift InputCommand is listening), then hold
                  // the virtual Shift key (keyCode 16) while buyItem(entry,false)
                  // runs. ShopEngine.buyItem sees basicCommands.shift.isDown and
                  // calls upgradeItem(), whose own Shift/isKeyDown(16) branch
                  // buys every affordable level. Shift is released right after.
                  try { buyBc = Input.instance.basicCommands; buyBc = buyBc.shift; } catch(_eBuyBc:Error) { buyBc = null; }
                  buyShiftWasDown = false;
                  try { buyShiftWasDown = Boolean(Input.instance.isKeyDown(16)); } catch(_eBuySh0:Error) { buyShiftWasDown = false; }
                  if(!buyShiftWasDown)
                  {
                     try { Input.instance.pressVirtualKey(16); } catch(_eBuySh1:Error) {}
                  }
               }
               buyCallErr = "";
               try
               {
                  se.buyItem(entry,false);
               }
               catch(eBuyCall:Error)
               {
                  buyCallErr = String(eBuyCall.message);
               }
               if(buyMaxMode && !buyShiftWasDown)
               {
                  try { Input.instance.releaseVirtualKey(16); } catch(_eBuySh2:Error) {}
               }
               if(buyCallErr != "")
               {
                  return "err|msg=Buy failed: " + buyCallErr;
               }
               cur = slot.getItem();
               if(cur == null || cur.id != entry.id)
               {
                  return "err|msg=Buy failed: wanted " + entry.id + " got " + (cur == null ? "null" : cur.id);
               }
               if(buyMaxMode)
               {
                  buyTotalSpent = buyStartCash - Number(ProfileState.instance.currentGameState.cash.value);
                  buyUpgradeCost = buyTotalSpent - cost;
                  if(buyUpgradeCost < 0) { buyUpgradeCost = 0; }
                  buyMaxStop = cur.isMaxed ? "maxed" : "max_affordable";
                  return "ok|action=buy|slot=" + String(slotName) + "|id=" + cur.id + "|name=" + cur.name + "|level=" + cur.level + "|cost=" + tasNum(cost) + "|cash=" + tasNum(Number(ProfileState.instance.currentGameState.cash.value)) + "|max=1|upgraded=" + cur.level + "|maxLevel=" + cur.maxLevel + "|stopped=" + buyMaxStop + "|upgradeCost=" + tasNum(buyUpgradeCost) + "|totalCost=" + tasNum(buyTotalSpent);
               }
               return "ok|action=buy|slot=" + String(slotName) + "|id=" + cur.id + "|name=" + cur.name + "|level=" + cur.level + "|cost=" + tasNum(cost) + "|cash=" + tasNum(Number(ProfileState.instance.currentGameState.cash.value));
            }
            if(act == "copy")
            {
               // Stock Shift+drag copy path: ShopEngine.duplicateItem(source,target)
               // buys the source item into an unlocked empty same-type target slot and
               // upgrades it up to the source level while affordable, charging the same
               // costs as buying+upgrading the target. Source stays unchanged.
               if(slot.isEmpty)
               {
                  return "err|msg=Cannot copy empty slot: " + String(slotName);
               }
               copyTargetName = tasTrim2(arg2);
               if(copyTargetName == "")
               {
                  return "err|msg=Copy requires a target slot (e.g. Stage 1 copy -> Stage 2)";
               }
               copyTarget = tasSlotByName(copyTargetName);
               if(copyTarget == null)
               {
                  return "err|msg=Unknown target slot: " + copyTargetName;
               }
               if(copyTarget == slot)
               {
                  return "err|msg=Copy source and target slots must differ: " + String(slotName);
               }
               if(copyTarget.isLocked)
               {
                  return "err|msg=Target slot is locked: " + copyTargetName;
               }
               if(!copyTarget.isEmpty)
               {
                  return "err|msg=Target slot is not empty: " + copyTargetName + " (copy needs an empty same-type target)";
               }
               copySourceId = String(slot.getItem().id);
               copySourceName = String(slot.getItem().name);
               copySourceLevel = int(slot.getItem().level);
               copySourceType = String(slot.getItem().type);
               if(copySourceType != String(copyTarget.getItem().type))
               {
                  return "err|msg=Cannot copy between different slot types: " + copySourceType + " -> " + String(copyTarget.getItem().type);
               }
               copyBeforeCash = Number(ProfileState.instance.currentGameState.cash.value);
               copyBeforeTargetId = String(copyTarget.getItem().id);
               ShopEngine.duplicateItem(slot,copyTarget);
               copyAfterItem = copyTarget.getItem();
               copyAfterId = copyAfterItem == null ? "" : String(copyAfterItem.id);
               copyAfterCash = Number(ProfileState.instance.currentGameState.cash.value);
               if(copyAfterItem == null || copyAfterId == copyBeforeTargetId || copyAfterId.indexOf("empty") == 0)
               {
                  copyPrice = Number(slot.getItem().entry.statCost.valueAt(0)) - Number(copyTarget.getItem().totalCostAtCurrentLevel);
                  if(copyPrice < 0) { copyPrice = 0; }
                  return "err|msg=Cannot copy " + copySourceName + " to " + copyTargetName + " (not affordable or copy failed): cost=" + tasNum(copyPrice) + " cash=" + tasNum(copyBeforeCash);
               }
               copySpent = copyBeforeCash - copyAfterCash;
               if(copySpent < 0) { copySpent = 0; }
               copyPartial = copyAfterItem.level < copySourceLevel ? 1 : 0;
               return "ok|action=copy|slot=" + String(slotName) + "|from=" + String(slotName) + "|to=" + copyTargetName + "|sourceId=" + copySourceId + "|sourceLevel=" + String(copySourceLevel) + "|id=" + copyAfterItem.id + "|name=" + copyAfterItem.name + "|level=" + String(copyAfterItem.level) + "|maxLevel=" + String(copyAfterItem.maxLevel) + "|partial=" + String(copyPartial) + "|cost=" + tasNum(copySpent) + "|cash=" + tasNum(copyAfterCash);
            }
            if(act == "sell")
            {
               var replaceName:String = tasTrim2(arg2);
               var rn:String = tasNormName(replaceName);
               if(slot.isEmpty)
               {
                  return "err|msg=Cannot sell empty slot: " + String(slotName);
               }
               if(rn == "" || rn == "nothing" || rn == "none" || rn == "empty")
               {
                  oldId = cur.id;
                  oldName = cur.name;
                  oldCost = Number(cur.totalCostAtCurrentLevel);
                  se.mainScreen.selectedSlot = slot;
                  ShopEngine.directlySellItemInSlot(slot);
                  cur = slot.getItem();
                  return "ok|action=sell|slot=" + String(slotName) + "|sold=" + oldId + "|soldName=" + oldName + "|refund=" + tasNum(oldCost) + "|id=" + (cur == null ? "" : cur.id) + "|cash=" + tasNum(Number(ProfileState.instance.currentGameState.cash.value));
               }
               entry = tasFindEntry(cur.type,replaceName);
               if(entry == null)
               {
                  return "err|msg=Replacement item not found for slot type " + cur.type + ": " + replaceName;
               }
               if(!ContentUnlocking.IdIsUnlocked(entry.id))
               {
                  return "err|msg=Replacement item is locked by Custom Unlock Settings: " + entry.name + " (" + entry.id + ")";
               }
               if(entry.id == cur.id)
               {
                  return "err|msg=Slot already has " + entry.name + ": " + replaceName;
               }
               cost = Number(entry.statCost.valueAt(0)) - Number(cur.totalCostAtCurrentLevel);
               cash = Number(ProfileState.instance.currentGameState.cash.value);
               if(cash < cost)
               {
                  return "err|msg=Cannot swap to " + entry.name + " (not affordable): cost=" + tasNum(cost) + " cash=" + tasNum(cash);
               }
               oldId = cur.id;
               oldName = cur.name;
               oldCost = Number(cur.totalCostAtCurrentLevel);
               se.mainScreen.selectedSlot = slot;
               ShopEngine.gotoUpgradeBar(cur);
               se.startItemSale();
               se.buyItem(entry,false);
               cur = slot.getItem();
               if(cur == null || cur.id != entry.id)
               {
                  return "err|msg=Sell/swap failed: wanted " + entry.id + " got " + (cur == null ? "null" : cur.id);
               }
               return "ok|action=sell|slot=" + String(slotName) + "|sold=" + oldId + "|soldName=" + oldName + "|refund=" + tasNum(oldCost) + "|id=" + cur.id + "|name=" + cur.name + "|level=" + cur.level + "|cost=" + tasNum(cost) + "|cash=" + tasNum(Number(ProfileState.instance.currentGameState.cash.value));
            }
            if(act == "upgrade" || act == "downgrade")
            {
               var isUp:Boolean = act == "upgrade";
               if(slot.isEmpty)
               {
                  return "err|msg=Cannot " + act + " empty slot: " + String(slotName);
               }
               se.mainScreen.selectedSlot = slot;
               ShopEngine.gotoUpgradeBar(cur);
               var amtStr:String = tasLower2(tasTrim2(arg1));
               var maxMode:Boolean = amtStr == "" || amtStr == "max" || amtStr == "full" || amtStr == "all";
               var amount:int = 1;
               if(maxMode)
               {
                  amount = 999;
               }
               else
               {
                  var numAmt:Number = Number(amtStr);
                  if(isNaN(numAmt) || numAmt <= 0)
                  {
                     return "err|msg=Bad " + act + " amount: " + String(arg1);
                  }
                  amount = int(numAmt);
               }
               // MAX BUY semantics: max/full/all (and bare upgrade/downgrade)
               // use the game's own all-levels path (ShopEngine.upgradeItem /
               // downgradeItem with UpgradeBar.padAllLevels, the flag the
               // gamepad "hold all levels" button sets). That stock loop
               // repeatedly buys individual levels while affordable and stops
               // when cash runs out or the item reaches max/min, so "upgrade
               // max" now succeeds with as many levels as can be afforded
               // instead of erroring just because the item is not maxed.
               if(maxMode)
               {
                  var maxStartLevel:int = cur.level;
                  var prevPadAll:Boolean = UpgradeBar.padAllLevels;
                  UpgradeBar.padAllLevels = true;
                  try
                  {
                     if(isUp)
                     {
                        ShopEngine.upgradeItem(slot);
                     }
                     else
                     {
                        ShopEngine.downgradeItem(slot);
                     }
                  }
                  finally
                  {
                     UpgradeBar.padAllLevels = prevPadAll;
                  }
                  cur = slot.getItem();
                  var maxDone:int = isUp ? (cur.level - maxStartLevel) : (maxStartLevel - cur.level);
                  var maxStop:String = "";
                  if(isUp && cur.isMaxed)
                  {
                     maxStop = "maxed";
                  }
                  else if(!isUp && cur.level <= 0)
                  {
                     maxStop = "min";
                  }
                  else
                  {
                     maxStop = isUp ? "max_affordable" : "all";
                  }
                  return "ok|action=" + act + "|slot=" + String(slotName) + "|id=" + cur.id + "|name=" + cur.name + "|upgraded=" + maxDone + "|level=" + cur.level + "|maxLevel=" + cur.maxLevel + "|stopped=" + maxStop + "|cash=" + tasNum(Number(ProfileState.instance.currentGameState.cash.value));
               }
               var limit:int = Math.min(amount,200);
               var done:int = 0;
               var stopReason:String = "";
               var guard:int = 0;
               while(guard < limit)
               {
                  cur = slot.getItem();
                  if(isUp ? cur.isMaxed : cur.level <= 0)
                  {
                     stopReason = isUp ? "maxed" : "min";
                     break;
                  }
                  var beforeLevel:int = cur.level;
                  if(isUp)
                  {
                     ShopEngine.upgradeItem(slot);
                  }
                  else
                  {
                     ShopEngine.downgradeItem(slot);
                  }
                  cur = slot.getItem();
                  if(cur.level == beforeLevel)
                  {
                     stopReason = "cant_afford";
                     break;
                  }
                  done++;
                  guard++;
               }
               cur = slot.getItem();
               if(isUp && cur.isMaxed)
               {
                  stopReason = "maxed";
               }
               if(!isUp && cur.level <= 0)
               {
                  stopReason = "min";
               }
               if(stopReason == "cant_afford")
               {
                  var why:String = isUp ? "not affordable" : "could not downgrade";
                  return "err|action=" + act + "|slot=" + String(slotName) + "|id=" + cur.id + "|name=" + cur.name + "|upgraded=" + done + "|level=" + cur.level + "|maxLevel=" + cur.maxLevel + "|cash=" + tasNum(Number(ProfileState.instance.currentGameState.cash.value)) + "|msg=" + act + " stopped after " + done + " level(s) (" + why + "): " + cur.name + " level " + cur.level + "/" + cur.maxLevel;
               }
               if(stopReason == "")
               {
                  stopReason = "requested";
               }
               return "ok|action=" + act + "|slot=" + String(slotName) + "|id=" + cur.id + "|name=" + cur.name + "|upgraded=" + done + "|level=" + cur.level + "|maxLevel=" + cur.maxLevel + "|stopped=" + stopReason + "|cash=" + tasNum(Number(ProfileState.instance.currentGameState.cash.value));
            }
            return "err|msg=Unknown shop action: " + act;
         }
         catch(e:Error)
         {
            return "err|msg=Shop action exception: " + String(e.message);
         }
      }
      
      // =====================================================================
      // TAS accurate shop input driver (real UI click/scroll/drag sequences)
      // =====================================================================
      // Executes shop planner lines by dispatching the same MouseEvents and
      // held Ctrl/Shift modifiers a real player produces on the real shop
      // display objects (slot hit boxes, UpgradeBar Sell button, BuyBar item
      // rows, quick upgrade/downgrade arrows, Shift+drag copy arrow). It never
      // calls ShopEngine.buyItem / upgradeItem / downgradeItem /
      // directlySellItemInSlot / startItemSale / duplicateItem / gotoBuyBar /
      // gotoUpgradeBar directly: the stock UI listeners do that. The driver
      // runs on the per-SWF-frame bridge hook (one pointer action at most per
      // frame) and waits on real UI state between actions, so UI animation/
      // scroll/lag frames are counted. Works in browser + native via event.
      private static var _tasShopInputHooked:Boolean = false;
      private static var _tasShopSeqActive:Boolean = false;
      private static var _tasShopSeqId:String = "";
      private static var _tasShopSeqOp:String = "";
      private static var _tasShopSeqSlotName:String = "";
      private static var _tasShopSeqItemArg:String = "";
      private static var _tasShopSeqReplace:String = "";
      private static var _tasShopSeqMax:Boolean = false;
      private static var _tasShopSeqAmount:int = 0;
      private static var _tasShopSeqTick:int = -1;
      private static var _tasShopSeqPhase:String = "";
      private static var _tasShopSeqTrace:Array = [];
      private static var _tasShopSeqSlot:Slot = null;
      private static var _tasShopSeqTarget:RegistryEntry = null;
      private static var _tasShopSeqCopyTarget:Slot = null;
      private static var _tasShopSeqStartCash:Number = 0;
      private static var _tasShopSeqStartLevel:int = 0;
      private static var _tasShopSeqStartId:String = "";
      private static var _tasShopSeqStartName:String = "";
      private static var _tasShopSeqStartCost:Number = 0;
      private static var _tasShopSeqCost:Number = 0;
      private static var _tasShopSeqBeforeTargetId:String = "";
      private static var _tasShopSeqClicksDone:int = 0;
      private static var _tasShopSeqWheelTicks:int = 0;
      private static var _tasShopSeqWaitTicks:int = 0;
      private static var _tasShopSeqShiftHeld:Boolean = false;
      private static var _tasShopSeqCtrlHeld:Boolean = false;
      private static var _tasShopSeqDragActive:Boolean = false;
      private static var _tasShopSeqSortTried:Boolean = false;

      private static function tasShopInputParseSpec(param1:String) : Object
      {
         var out:Object = {};
         var parts:Array = String(param1 == null ? "" : param1).split(";");
         var i:int = 0;
         while(i < parts.length)
         {
            var kv:String = String(parts[i]);
            var eq:int = kv.indexOf("=");
            if(eq > 0)
            {
               var k:String = kv.substring(0,eq);
               var v:String = kv.substring(eq + 1);
               out[k] = tasNativeDecode(v);
            }
            i++;
         }
         return out;
      }

      public static function tasShopInputCommand(seqId:String, spec:String) : String
      {
         var sid:String = tasTrim2(String(seqId == null ? "" : seqId));
         var sp:String = String(spec == null ? "" : spec);
         if(sid == "cancel" || sp == "cancel" || sp.indexOf("op=cancel") == 0)
         {
            if(!_tasShopSeqActive) { return "ok|action=shopseq|cancel=1|active=0"; }
            var cancelledId:String = _tasShopSeqId;
            tasShopSeqFinish("err|msg=Shop input sequence cancelled");
            return "ok|action=shopseq|cancel=1|seq=" + cancelledId;
         }
         if(_tasShopSeqActive) { return "err|msg=Shop input sequence already active: " + _tasShopSeqId; }
         var fields:Object = tasShopInputParseSpec(sp);
         var op:String = String(fields.op == null ? "" : fields.op).toLowerCase();
         if(op == "") { return "err|msg=Shop input sequence missing op"; }
         _tasShopSeqId = sid == "" ? "seq" : sid;
         _tasShopSeqOp = op;
         _tasShopSeqSlotName = String(fields.slot == null ? "" : fields.slot);
         _tasShopSeqItemArg = String(fields.item == null ? "" : fields.item);
         _tasShopSeqReplace = String(fields.replace == null ? "" : fields.replace);
         _tasShopSeqMax = String(fields.max == null ? "" : fields.max) == "1";
         var amtRaw:String = String(fields.amount == null ? "" : fields.amount);
         var amtNum:Number = Number(amtRaw);
         _tasShopSeqAmount = (!isNaN(amtNum) && amtNum > 0) ? int(amtNum) : 0;
         _tasShopSeqPhase = "";
         _tasShopSeqTick = -1;
         _tasShopSeqTrace = [];
         _tasShopSeqSlot = null;
         _tasShopSeqTarget = null;
         _tasShopSeqCopyTarget = null;
         _tasShopSeqClicksDone = 0;
         _tasShopSeqWheelTicks = 0;
         _tasShopSeqWaitTicks = 0;
         _tasShopSeqShiftHeld = false;
         _tasShopSeqCtrlHeld = false;
         _tasShopSeqDragActive = false;
         _tasShopSeqSortTried = false;
         _tasShopSeqStartCash = 0;
         _tasShopSeqStartLevel = 0;
         _tasShopSeqStartId = "";
         _tasShopSeqStartName = "";
         _tasShopSeqStartCost = 0;
         _tasShopSeqCost = 0;
         _tasShopSeqBeforeTargetId = "";
         _tasShopSeqActive = true;
         return "ok|action=shopseq|seq=" + _tasShopSeqId + "|started=1|op=" + op;
      }

      private static function tasSwfPlannerFrame() : int
      {
         // Planner action durations count accepted SWF frames: native uses
         // _tasNativeFrame (the same value native state/events report to JS);
         // browser uses the once-per-accepted-frame hook counter.
         if(_tasNativeEnabled) { return _tasNativeFrame; }
         return _tasAcceptedFrame;
      }

      public static function tasShopInputFrameTick() : void
      {
         _tasAcceptedFrame++;
         tasDayStateTick();
         tasUiSeqFrameTick();
         tasTutorialAutoTick();
         if(!_tasShopSeqActive) { return; }
         _tasShopSeqTick++;
         try
         {
            if(_tasShopSeqOp == "buy") { tasShopSeqStepBuy(); return; }
            if(_tasShopSeqOp == "sellquick") { tasShopSeqStepSellQuick(); return; }
            if(_tasShopSeqOp == "swap") { tasShopSeqStepSwap(); return; }
            if(_tasShopSeqOp == "upgrade") { tasShopSeqStepLevel(true); return; }
            if(_tasShopSeqOp == "downgrade") { tasShopSeqStepLevel(false); return; }
            if(_tasShopSeqOp == "copy") { tasShopSeqStepCopy(); return; }
            tasShopSeqFinish("err|msg=Unknown shop sequence op: " + _tasShopSeqOp);
         }
         catch(_tasShopSeqErr:Error)
         {
            if(_tasShopSeqActive)
            {
               tasShopSeqFinish("err|msg=Shop input sequence exception: " + String(_tasShopSeqErr.message));
            }
         }
      }

      private static function tasShopSeqEngine() : ShopEngine
      {
         try
         {
            if(ShopEngine.instanceIsNull) { return null; }
            return ShopEngine.instance;
         }
         catch(_tasSeqSeE:Error) { return null; }
      }

      private static function tasShopSeqTracePush(param1:String) : void
      {
         if(_tasShopSeqTrace.length < 200)
         {
            _tasShopSeqTrace.push(param1 + "@" + String(_tasShopSeqTick));
         }
      }

      private static function tasShopSeqReleaseModifiers() : void
      {
         if(_tasShopSeqShiftHeld)
         {
            _tasShopSeqShiftHeld = false;
            try { Input.instance.releaseVirtualKey(16); } catch(_tasSeqShR:Error) {}
         }
         if(_tasShopSeqCtrlHeld)
         {
            _tasShopSeqCtrlHeld = false;
            try { Input.instance.releaseVirtualKey(17); } catch(_tasSeqCtR:Error) {}
         }
      }

      private static function tasShopInputHoldModifier(param1:int) : Boolean
      {
         var was:Boolean = false;
         try { was = Boolean(Input.instance.isKeyDown(param1)); } catch(_tasSeqHoldE:Error) { was = false; }
         if(!was)
         {
            try { Input.instance.pressVirtualKey(param1); } catch(_tasSeqHoldE2:Error) {}
         }
         return !was;
      }

      private static function tasShopSeqFinish(param1:String) : void
      {
         if(!_tasShopSeqActive) { return; }
         var sid:String = _tasShopSeqId;
         var traceStr:String = _tasShopSeqTrace.join(";");
         _tasShopSeqActive = false;
         tasShopSeqReleaseModifiers();
         if(_tasShopSeqDragActive)
         {
            _tasShopSeqDragActive = false;
            try { SlotDragArrow.cancel(); } catch(_tasSeqCancelE:Error) {}
         }
         _tasShopSeqPhase = "";
         _tasShopSeqSlot = null;
         _tasShopSeqTarget = null;
         _tasShopSeqCopyTarget = null;
         try
         {
            if(_tasNativeEnabled)
            {
               tasNativeQueueEvent("shop~" + encodeURIComponent(sid) + "~" + encodeURIComponent(param1) + "~" + encodeURIComponent(traceStr) + "~" + String(int(_tasNativeFrame)));
            }
            else if(ExternalInterface.available)
            {
               ExternalInterface.call("tasSwfShopEvent",sid,param1,traceStr);
            }
         }
         catch(_tasSeqFinE:Error) {}
      }

      private static function tasShopSeqCash() : Number
      {
         try { return Number(ProfileState.instance.currentGameState.cash.value); } catch(_tasSeqCashE:Error) { return 0; }
      }

      private static function tasShopSeqObjectCenter(param1:Object) : Point
      {
         var w:Number = 1;
         var h:Number = 1;
         try { w = Number(param1.width); h = Number(param1.height); } catch(_tasSeqCtrE:Error) {}
         if(!(w > 0)) { w = 10; }
         if(!(h > 0)) { h = 10; }
         return new Point(w / 2,h / 2);
      }

      private static function tasShopSeqMouseEvent(param1:String, param2:Number, param3:Number, param4:Boolean, param5:Boolean, param6:Number, param7:int = 0) : MouseEvent
      {
         return new MouseEvent(param1,true,false,param2,param3,null,param4,false,param5,param7,param6);
      }

      private static function tasShopSeqClick(param1:InteractiveObject, param2:Boolean = false, param3:Boolean = false) : void
      {
         var pt:Point = tasShopSeqObjectCenter(param1);
         param1.dispatchEvent(tasShopSeqMouseEvent(MouseEvent.MOUSE_DOWN,pt.x,pt.y,param2,param3,0,0));
         param1.dispatchEvent(tasShopSeqMouseEvent(MouseEvent.MOUSE_UP,pt.x,pt.y,param2,param3,0,0));
         param1.dispatchEvent(tasShopSeqMouseEvent(MouseEvent.CLICK,pt.x,pt.y,param2,param3,0,0));
      }

      private static function tasShopSeqWheel(param1:DisplayObject) : void
      {
         var pt:Point = tasShopSeqObjectCenter(param1);
         var notch:Number = Capabilities.playerType == "Desktop" ? 3 : 1;
         var ev:MouseEvent = new MouseEvent(MouseEvent.MOUSE_WHEEL,true,false,pt.x,pt.y,null,false,false,false,0,-notch);
         param1.dispatchEvent(ev);
      }

      private static function tasShopSeqBtnReady(param1:Object) : Boolean
      {
         if(param1 == null) { return false; }
         try { return Boolean(param1.visible) && Boolean(param1.enabled); } catch(_tasSeqBtnE:Error) { return false; }
      }

      private static function tasShopSeqListAction(param1:RegistryEntry, param2:Boolean, param3:String) : String
      {
         var se:ShopEngine = tasShopSeqEngine();
         if(se == null) { return "err|msg=Shop is not open"; }
         var bb:BuyBar = null;
         try { bb = se.buyBar; } catch(_tasSeqBbE:Error) { bb = null; }
         if(bb == null || !bb.tasIsShown())
         {
            if(_tasShopSeqTick > 90) { return "err|msg=Buy failed: buy bar did not open"; }
            return "";
         }
         var sl:ScrollList = null;
         try { sl = bb.tasGetScrollList(); } catch(_tasSeqSlE:Error) { sl = null; }
         if(sl == null) { return "err|msg=Buy failed: buy list missing"; }
         var node:ScrollListNode = sl.tasFindNodeById(String(param1.id));
         if(node == null)
         {
            if(_tasShopSeqTick > 90) { return "err|msg=Buy failed: wanted " + String(param1.id) + " not found in buy list"; }
            return "";
         }
         if(!node.tasClickable())
         {
            if(_tasShopSeqTick <= 2) { return ""; }
            var curE:GameStateItem = _tasShopSeqSlot.getItem();
            var cst:Number = Number(param1.statCost.valueAt(0)) - Number(curE.totalCostAtCurrentLevel);
            if(cst < 0) { cst = 0; }
            if(_tasShopSeqOp == "swap")
            {
               return "err|msg=Cannot swap to " + param1.name + " (not affordable): cost=" + tasNum(cst) + " cash=" + tasNum(tasShopSeqCash());
            }
            return "err|msg=Cannot buy " + param1.name + " (not affordable): cost=" + tasNum(cst) + " cash=" + tasNum(tasShopSeqCash());
         }
         if(!sl.tasNodeCenterInMask(node))
         {
            // Accurate-input optimization: if the target item is unlocked and
            // a stock SortButton click cycle can bring it into the visible top
            // rows, click the real sort button then click the item in the same
            // accepted frame (2-frame buy: slot click frame 0, sort+item frame 1).
            // For example Slingshot with magic/name sort returns to price sort
            // and is bought in 2 frames instead of scrolling first.
            if(!_tasShopSeqSortTried)
            {
               _tasShopSeqSortTried = true;
               var sortClicks:int = sl.tasSortClicksForVisible(String(param1.id));
               var sortBtn:InteractiveObject = null;
               try { sortBtn = bb.sortButton as InteractiveObject; } catch(_tasSeqSrtBtnE:Error) { sortBtn = null; }
               if(sortClicks > 0 && sortBtn != null)
               {
                  var sortStep:int = 0;
                  while(sortStep < sortClicks)
                  {
                     tasShopSeqClick(sortBtn,false,false);
                     tasShopSeqTracePush("sort click");
                     sortStep++;
                  }
                  node = sl.tasFindNodeById(String(param1.id));
                  if(node != null && sl.tasNodeCenterInMask(node))
                  {
                     // fall through to the stock item click below in this frame
                  }
                  else
                  {
                     return "";
                  }
               }
               else
               {
                  tasShopSeqWheel(sl);
                  _tasShopSeqWheelTicks++;
                  if(_tasShopSeqWheelTicks <= 120) { tasShopSeqTracePush("wheel"); }
                  else { return "err|msg=Buy failed: target row not reachable by scrolling (" + sl.tasListInfo() + ")"; }
                  return "";
               }
            }
            else
            {
               tasShopSeqWheel(sl);
               _tasShopSeqWheelTicks++;
               if(_tasShopSeqWheelTicks <= 120) { tasShopSeqTracePush("wheel"); }
               else { return "err|msg=Buy failed: target row not reachable by scrolling (" + sl.tasListInfo() + ")"; }
               return "";
            }
         }
         if(param2)
         {
            var shiftWas:Boolean = false;
            try { shiftWas = Boolean(Input.instance.isKeyDown(16)); } catch(_tasSeqShW:Error) { shiftWas = false; }
            if(!shiftWas)
            {
               try { Input.instance.pressVirtualKey(16); } catch(_tasSeqShP:Error) {}
            }
            tasShopSeqClick(node,false,true);
            if(!shiftWas)
            {
               try { Input.instance.releaseVirtualKey(16); } catch(_tasSeqShR:Error) {}
            }
         }
         else
         {
            tasShopSeqClick(node,false,false);
         }
         tasShopSeqTracePush(param3);
         return "ok";
      }

      private static function tasShopSeqStepBuy() : void
      {
         var se:ShopEngine = tasShopSeqEngine();
         if(se == null) { tasShopSeqFinish("err|msg=Shop is not open"); return; }
         if(_tasShopSeqTick == 0)
         {
            var slot:Slot = null;
            try { slot = tasSlotByName(_tasShopSeqSlotName); } catch(_tasSeqBuySlE:Error) { slot = null; }
            if(slot == null) { tasShopSeqFinish("err|msg=Unknown slot: " + _tasShopSeqSlotName); return; }
            if(slot.isLocked) { tasShopSeqFinish("err|msg=Slot is locked: " + _tasShopSeqSlotName); return; }
            var cur:GameStateItem = slot.getItem();
            if(cur == null) { tasShopSeqFinish("err|msg=Slot has no item state"); return; }
            var entry:RegistryEntry = tasFindEntry(String(cur.type),tasTrim2(_tasShopSeqItemArg));
            if(entry == null) { tasShopSeqFinish("err|msg=Item not found for slot type " + String(cur.type) + ": " + _tasShopSeqItemArg); return; }
            if(!ContentUnlocking.IdIsUnlocked(entry.id)) { tasShopSeqFinish("err|msg=Item is locked by Custom Unlock Settings: " + entry.name + " (" + entry.id + ")"); return; }
            if(!slot.isEmpty && String(cur.id) == String(entry.id))
            {
               tasShopSeqFinish("ok|action=buy|slot=" + _tasShopSeqSlotName + "|id=" + cur.id + "|name=" + cur.name + "|level=" + String(cur.level) + "|cost=0|already=1|cash=" + tasNum(tasShopSeqCash()));
               return;
            }
            var cost:Number = Number(entry.statCost.valueAt(0)) - Number(cur.totalCostAtCurrentLevel);
            var cashNow:Number = tasShopSeqCash();
            if(cashNow < cost)
            {
               tasShopSeqFinish("err|msg=Cannot buy " + entry.name + " (not affordable): cost=" + tasNum(cost) + " cash=" + tasNum(cashNow));
               return;
            }
            _tasShopSeqSlot = slot;
            _tasShopSeqTarget = entry;
            _tasShopSeqCost = cost;
            _tasShopSeqStartCash = cashNow;
            _tasShopSeqStartLevel = int(cur.level);
            _tasShopSeqStartId = String(cur.id);
            _tasShopSeqStartName = String(cur.name);
            tasShopSeqClick(slot.hitBox,false,false);
            tasShopSeqTracePush("slot click");
            _tasShopSeqPhase = slot.isEmpty ? "wait_list" : "occ_wait_upgrade";
            return;
         }
         if(_tasShopSeqPhase == "occ_wait_upgrade")
         {
            var ubShown:Boolean = false;
            try { ubShown = Boolean(se.upgradeBar.shown); } catch(_tasSeqUbE:Error) { ubShown = false; }
            if(!ubShown)
            {
               if(_tasShopSeqTick > 90) { tasShopSeqFinish("err|msg=Buy failed: upgrade bar did not open"); }
               return;
            }
            var sellBtn:InteractiveObject = null;
            try { sellBtn = se.upgradeBar.btnSell as InteractiveObject; } catch(_tasSeqSellBtnE:Error) { sellBtn = null; }
            if(sellBtn == null) { tasShopSeqFinish("err|msg=Buy failed: sell button missing"); return; }
            tasShopSeqClick(sellBtn,false,false);
            tasShopSeqTracePush("sell click");
            _tasShopSeqPhase = "wait_list";
            return;
         }
         if(_tasShopSeqPhase == "wait_list")
         {
            var la:String = tasShopSeqListAction(_tasShopSeqTarget,_tasShopSeqMax,_tasShopSeqMax ? "shift+item click" : "item click");
            if(la == "") { return; }
            if(la.substr(0,3) == "err") { tasShopSeqFinish(la); return; }
            var cur2:GameStateItem = _tasShopSeqSlot.getItem();
            if(cur2 == null || String(cur2.id) != String(_tasShopSeqTarget.id))
            {
               tasShopSeqFinish("err|msg=Buy failed: wanted " + String(_tasShopSeqTarget.id) + " got " + (cur2 == null ? "null" : String(cur2.id)));
               return;
            }
            var cashAfter:Number = tasShopSeqCash();
            if(_tasShopSeqMax)
            {
               var totalSpent:Number = _tasShopSeqStartCash - cashAfter;
               var upgradeCost:Number = totalSpent - _tasShopSeqCost;
               if(upgradeCost < 0) { upgradeCost = 0; }
               var stopMax:String = cur2.isMaxed ? "maxed" : "max_affordable";
               tasShopSeqFinish("ok|action=buy|slot=" + _tasShopSeqSlotName + "|id=" + cur2.id + "|name=" + cur2.name + "|level=" + String(cur2.level) + "|cost=" + tasNum(_tasShopSeqCost) + "|cash=" + tasNum(cashAfter) + "|max=1|upgraded=" + String(cur2.level) + "|maxLevel=" + String(cur2.maxLevel) + "|stopped=" + stopMax + "|upgradeCost=" + tasNum(upgradeCost) + "|totalCost=" + tasNum(totalSpent));
               return;
            }
            tasShopSeqFinish("ok|action=buy|slot=" + _tasShopSeqSlotName + "|id=" + cur2.id + "|name=" + cur2.name + "|level=" + String(cur2.level) + "|cost=" + tasNum(_tasShopSeqCost) + "|cash=" + tasNum(cashAfter));
            return;
         }
         tasShopSeqFinish("err|msg=Buy failed: unknown driver phase " + _tasShopSeqPhase);
      }

      private static function tasShopSeqStepSellQuick() : void
      {
         var se:ShopEngine = tasShopSeqEngine();
         if(se == null) { tasShopSeqFinish("err|msg=Shop is not open"); return; }
         if(_tasShopSeqTick == 0)
         {
            var slot:Slot = null;
            try { slot = tasSlotByName(_tasShopSeqSlotName); } catch(_tasSeqSqSlE:Error) { slot = null; }
            if(slot == null) { tasShopSeqFinish("err|msg=Unknown slot: " + _tasShopSeqSlotName); return; }
            if(slot.isEmpty) { tasShopSeqFinish("err|msg=Cannot sell empty slot: " + _tasShopSeqSlotName); return; }
            var cur:GameStateItem = slot.getItem();
            _tasShopSeqSlot = slot;
            _tasShopSeqStartId = String(cur.id);
            _tasShopSeqStartName = String(cur.name);
            _tasShopSeqStartCost = Number(cur.totalCostAtCurrentLevel);
            _tasShopSeqCtrlHeld = tasShopInputHoldModifier(17);
            tasShopSeqClick(slot.hitBox,true,false);
            tasShopSeqTracePush("ctrl+slot click");
            _tasShopSeqClicksDone = 1;
            _tasShopSeqPhase = "second";
            return;
         }
         if(_tasShopSeqPhase == "second")
         {
            var slot2:Slot = _tasShopSeqSlot;
            if(slot2 == null) { tasShopSeqFinish("err|msg=Cannot sell slot: slot unavailable"); return; }
            tasShopSeqClick(slot2.hitBox,true,false);
            _tasShopSeqClicksDone++;
            tasShopSeqTracePush("ctrl+slot click");
            var cur2:GameStateItem = slot2.getItem();
            var afterId:String = cur2 == null ? "" : String(cur2.id);
            if(slot2.isEmpty || afterId.indexOf("empty") == 0)
            {
               tasShopSeqReleaseModifiers();
               tasShopSeqFinish("ok|action=sell|slot=" + _tasShopSeqSlotName + "|sold=" + _tasShopSeqStartId + "|soldName=" + _tasShopSeqStartName + "|refund=" + tasNum(_tasShopSeqStartCost) + "|id=" + afterId + "|cash=" + tasNum(tasShopSeqCash()));
               return;
            }
            // The stock quick-sell double-click window is 500 ms wall clock. If
            // frame lag let it expire, that Ctrl-click restarted the window (it
            // ran startItemSaleInSlot again); a real player clicks again. Keep
            // retrying on following frames a few times before failing.
            if(_tasShopSeqClicksDone < 8) { return; }
            tasShopSeqReleaseModifiers();
            tasShopSeqFinish("err|msg=Quick sell failed: slot still has " + afterId + " after " + String(_tasShopSeqClicksDone) + " Ctrl+clicks (500 ms double-click window never met)");
            return;
         }
         tasShopSeqFinish("err|msg=Cannot sell slot: unknown driver phase " + _tasShopSeqPhase);
      }

      private static function tasShopSeqStepSwap() : void
      {
         var se:ShopEngine = tasShopSeqEngine();
         if(se == null) { tasShopSeqFinish("err|msg=Shop is not open"); return; }
         if(_tasShopSeqTick == 0)
         {
            var slot:Slot = null;
            try { slot = tasSlotByName(_tasShopSeqSlotName); } catch(_tasSeqSwSlE:Error) { slot = null; }
            if(slot == null) { tasShopSeqFinish("err|msg=Unknown slot: " + _tasShopSeqSlotName); return; }
            if(slot.isEmpty) { tasShopSeqFinish("err|msg=Cannot sell empty slot: " + _tasShopSeqSlotName); return; }
            var cur:GameStateItem = slot.getItem();
            var replaceName:String = tasTrim2(_tasShopSeqItemArg);
            var entry:RegistryEntry = tasFindEntry(String(cur.type),replaceName);
            if(entry == null) { tasShopSeqFinish("err|msg=Replacement item not found for slot type " + String(cur.type) + ": " + replaceName); return; }
            if(!ContentUnlocking.IdIsUnlocked(entry.id)) { tasShopSeqFinish("err|msg=Replacement item is locked by Custom Unlock Settings: " + entry.name + " (" + entry.id + ")"); return; }
            if(String(entry.id) == String(cur.id)) { tasShopSeqFinish("err|msg=Slot already has " + entry.name + ": " + replaceName); return; }
            var cost:Number = Number(entry.statCost.valueAt(0)) - Number(cur.totalCostAtCurrentLevel);
            var cashNow:Number = tasShopSeqCash();
            if(cashNow < cost)
            {
               tasShopSeqFinish("err|msg=Cannot swap to " + entry.name + " (not affordable): cost=" + tasNum(cost) + " cash=" + tasNum(cashNow));
               return;
            }
            _tasShopSeqSlot = slot;
            _tasShopSeqTarget = entry;
            _tasShopSeqCost = cost;
            _tasShopSeqStartCash = cashNow;
            _tasShopSeqStartId = String(cur.id);
            _tasShopSeqStartName = String(cur.name);
            _tasShopSeqStartLevel = int(cur.level);
            _tasShopSeqStartCost = Number(cur.totalCostAtCurrentLevel);
            _tasShopSeqCtrlHeld = tasShopInputHoldModifier(17);
            tasShopSeqClick(slot.hitBox,true,false);
            tasShopSeqTracePush("ctrl+slot click");
            tasShopSeqReleaseModifiers();
            _tasShopSeqPhase = "wait_list";
            return;
         }
         if(_tasShopSeqPhase == "wait_list")
         {
            var la:String = tasShopSeqListAction(_tasShopSeqTarget,false,"replacement click");
            if(la == "") { return; }
            if(la.substr(0,3) == "err") { tasShopSeqFinish(la); return; }
            var cur2:GameStateItem = _tasShopSeqSlot.getItem();
            if(cur2 == null || String(cur2.id) != String(_tasShopSeqTarget.id))
            {
               tasShopSeqFinish("err|msg=Sell/swap failed: wanted " + String(_tasShopSeqTarget.id) + " got " + (cur2 == null ? "null" : String(cur2.id)));
               return;
            }
            tasShopSeqFinish("ok|action=sell|slot=" + _tasShopSeqSlotName + "|sold=" + _tasShopSeqStartId + "|soldName=" + _tasShopSeqStartName + "|refund=" + tasNum(_tasShopSeqStartCost) + "|id=" + cur2.id + "|name=" + cur2.name + "|level=" + String(cur2.level) + "|cost=" + tasNum(_tasShopSeqCost) + "|cash=" + tasNum(tasShopSeqCash()));
            return;
         }
         tasShopSeqFinish("err|msg=Cannot swap slot: unknown driver phase " + _tasShopSeqPhase);
      }

      private static function tasLower2(param1:String) : String
      {
         return String(param1 == null ? "" : param1).toLowerCase();
      }

      private static function tasShopSeqStepDowngrade() : void
      {
         var se:ShopEngine = tasShopSeqEngine();
         if(se == null) { tasShopSeqFinish("err|msg=Shop is not open"); return; }
         var slot:Slot = _tasShopSeqSlot;
         if(_tasShopSeqTick == 0)
         {
            try { slot = tasSlotByName(_tasShopSeqSlotName); } catch(_tasSeqDgSlE:Error) { slot = null; }
            if(slot == null) { tasShopSeqFinish("err|msg=Unknown slot: " + _tasShopSeqSlotName); return; }
            if(slot.isEmpty) { tasShopSeqFinish("err|msg=Cannot downgrade empty slot: " + _tasShopSeqSlotName); return; }
            var argRaw:String = tasTrim2(_tasShopSeqItemArg);
            var argLow:String = tasLower2(argRaw);
            var isMax:Boolean = argLow == "" || argLow == "max" || argLow == "full" || argLow == "all";
            if(isMax)
            {
               _tasShopSeqMax = true;
               _tasShopSeqAmount = 0;
            }
            else
            {
               var numVal:Number = Number(argLow);
               if(isNaN(numVal) || numVal <= 0) { tasShopSeqFinish("err|msg=Bad downgrade amount: " + argRaw); return; }
               _tasShopSeqMax = false;
               _tasShopSeqAmount = Math.min(int(numVal),200);
            }
            _tasShopSeqSlot = slot;
            var cur:GameStateItem = slot.getItem();
            _tasShopSeqStartCash = tasShopSeqCash();
            _tasShopSeqStartLevel = int(cur.level);
            _tasShopSeqStartId = String(cur.id);
            _tasShopSeqStartName = String(cur.name);
            _tasShopSeqClicksDone = 0;
            _tasShopSeqWaitTicks = 0;
            if(cur.level <= 0)
            {
               tasShopSeqFinish("ok|action=downgrade|slot=" + _tasShopSeqSlotName + "|id=" + cur.id + "|name=" + cur.name + "|upgraded=0|level=" + String(cur.level) + "|maxLevel=" + String(cur.maxLevel) + "|stopped=min|cash=" + tasNum(_tasShopSeqStartCash));
               return;
            }
            // Real player downgrade: click the slot (opens its UpgradeBar), then
            // click the UpgradeBar minus button per level (Shift = all levels).
            tasShopSeqClick(slot.hitBox,false,false);
            tasShopSeqTracePush("slot click");
            _tasShopSeqPhase = "down_wait_bar";
            return;
         }
         slot = _tasShopSeqSlot;
         if(slot == null) { tasShopSeqFinish("err|msg=Shop is not open"); return; }
         var ubShown:Boolean = false;
         try { ubShown = Boolean(se.upgradeBar.shown); } catch(_tasSeqDgUbE:Error) { ubShown = false; }
         if(_tasShopSeqPhase == "down_wait_bar")
         {
            if(!ubShown)
            {
               if(_tasShopSeqTick > 90) { tasShopSeqFinish("err|msg=Downgrade failed: upgrade bar did not open"); }
               return;
            }
            _tasShopSeqPhase = "down_clicks";
            _tasShopSeqWaitTicks = 0;
         }
         var cur2:GameStateItem = slot.getItem();
         if(cur2 == null) { tasShopSeqFinish("err|msg=Slot has no item state"); return; }
         if(cur2.level <= 0)
         {
            tasShopSeqFinish("ok|action=downgrade|slot=" + _tasShopSeqSlotName + "|id=" + cur2.id + "|name=" + cur2.name + "|upgraded=" + String(_tasShopSeqClicksDone) + "|level=" + String(cur2.level) + "|maxLevel=" + String(cur2.maxLevel) + "|stopped=min|cash=" + tasNum(tasShopSeqCash()));
            return;
         }
         if(!_tasShopSeqMax && _tasShopSeqClicksDone >= _tasShopSeqAmount)
         {
            var stopReq:String = "requested";
            if(cur2.level <= 0) { stopReq = "min"; }
            tasShopSeqFinish("ok|action=downgrade|slot=" + _tasShopSeqSlotName + "|id=" + cur2.id + "|name=" + cur2.name + "|upgraded=" + String(_tasShopSeqClicksDone) + "|level=" + String(cur2.level) + "|maxLevel=" + String(cur2.maxLevel) + "|stopped=" + stopReq + "|cash=" + tasNum(tasShopSeqCash()));
            return;
         }
         var minusObj:Object = null;
         try { minusObj = se.upgradeBar.tasGetMinusButton(); } catch(_tasSeqDgMbE:Error) { minusObj = null; }
         var minusInt:InteractiveObject = minusObj as InteractiveObject;
         if(minusInt == null) { tasShopSeqFinish("err|msg=Downgrade failed: minus button missing"); return; }
         if(!tasShopSeqBtnReady(minusObj))
         {
            _tasShopSeqWaitTicks++;
            if(_tasShopSeqWaitTicks > 30)
            {
               var doneW:int = _tasShopSeqClicksDone;
               tasShopSeqFinish("err|action=downgrade|slot=" + _tasShopSeqSlotName + "|id=" + cur2.id + "|name=" + cur2.name + "|upgraded=" + String(doneW) + "|level=" + String(cur2.level) + "|maxLevel=" + String(cur2.maxLevel) + "|cash=" + tasNum(tasShopSeqCash()) + "|msg=downgrade stopped after " + String(doneW) + " level(s) (minus button not ready): " + cur2.name + " level " + String(cur2.level) + "/" + String(cur2.maxLevel));
            }
            return;
         }
         _tasShopSeqWaitTicks = 0;
         if(_tasShopSeqMax)
         {
            var shiftWas:Boolean = false;
            try { shiftWas = Boolean(Input.instance.isKeyDown(16)); } catch(_tasSeqDgSh:Error) { shiftWas = false; }
            if(!shiftWas)
            {
               try { Input.instance.pressVirtualKey(16); } catch(_tasSeqDgSh2:Error) {}
            }
            tasShopSeqClick(minusInt,false,true);
            if(!shiftWas)
            {
               try { Input.instance.releaseVirtualKey(16); } catch(_tasSeqDgSh3:Error) {}
            }
            tasShopSeqTracePush("shift+minus click");
            cur2 = slot.getItem();
            var maxDone:int = _tasShopSeqStartLevel - int(cur2.level);
            var maxStop:String = cur2.level <= 0 ? "min" : "all";
            tasShopSeqFinish("ok|action=downgrade|slot=" + _tasShopSeqSlotName + "|id=" + cur2.id + "|name=" + cur2.name + "|upgraded=" + String(maxDone) + "|level=" + String(cur2.level) + "|maxLevel=" + String(cur2.maxLevel) + "|stopped=" + maxStop + "|cash=" + tasNum(tasShopSeqCash()));
            return;
         }
         tasShopSeqClick(minusInt,false,false);
         _tasShopSeqClicksDone++;
         tasShopSeqTracePush("minus click");
         cur2 = slot.getItem();
         if(_tasShopSeqClicksDone >= _tasShopSeqAmount || cur2.level <= 0)
         {
            var stopEnd:String = cur2.level <= 0 ? "min" : "requested";
            tasShopSeqFinish("ok|action=downgrade|slot=" + _tasShopSeqSlotName + "|id=" + cur2.id + "|name=" + cur2.name + "|upgraded=" + String(_tasShopSeqClicksDone) + "|level=" + String(cur2.level) + "|maxLevel=" + String(cur2.maxLevel) + "|stopped=" + stopEnd + "|cash=" + tasNum(tasShopSeqCash()));
            return;
         }
      }

      private static function tasShopSeqStepLevel(param1:Boolean) : void
      {
         if(!param1) { tasShopSeqStepDowngrade(); return; }
         var se:ShopEngine = tasShopSeqEngine();
         if(se == null) { tasShopSeqFinish("err|msg=Shop is not open"); return; }
         var actName:String = param1 ? "upgrade" : "downgrade";
         var slot:Slot = _tasShopSeqSlot;
         var cur:GameStateItem = null;
         if(_tasShopSeqTick == 0)
         {
            try { slot = tasSlotByName(_tasShopSeqSlotName); } catch(_tasSeqLvSlE:Error) { slot = null; }
            if(slot == null) { tasShopSeqFinish("err|msg=Unknown slot: " + _tasShopSeqSlotName); return; }
            if(slot.isEmpty) { tasShopSeqFinish("err|msg=Cannot " + actName + " empty slot: " + _tasShopSeqSlotName); return; }
            var argRaw:String = tasTrim2(_tasShopSeqItemArg);
            var argLow:String = tasLower2(argRaw);
            var isMax:Boolean = argLow == "" || argLow == "max" || argLow == "full" || argLow == "all";
            if(isMax)
            {
               _tasShopSeqMax = true;
               _tasShopSeqAmount = 0;
            }
            else
            {
               var numVal:Number = Number(argLow);
               if(isNaN(numVal) || numVal <= 0) { tasShopSeqFinish("err|msg=Bad " + actName + " amount: " + argRaw); return; }
               _tasShopSeqMax = false;
               _tasShopSeqAmount = Math.min(int(numVal),200);
            }
            _tasShopSeqSlot = slot;
            cur = slot.getItem();
            _tasShopSeqStartCash = tasShopSeqCash();
            _tasShopSeqStartLevel = int(cur.level);
            _tasShopSeqStartId = String(cur.id);
            _tasShopSeqStartName = String(cur.name);
            _tasShopSeqClicksDone = 0;
            _tasShopSeqPhase = "clicks";
         }
         slot = _tasShopSeqSlot;
         if(slot == null) { tasShopSeqFinish("err|msg=Shop is not open"); return; }
         cur = slot.getItem();
         if(cur == null) { tasShopSeqFinish("err|msg=Slot has no item state"); return; }
         var btnObj:Object = param1 ? slot.quickUpgradeBtn : slot.quickDowngradeBtn;
         var btnInt:InteractiveObject = btnObj as InteractiveObject;
         if(btnInt == null) { tasShopSeqFinish("err|msg=" + (param1 ? "Quick upgrade" : "Quick downgrade") + " button missing"); return; }
         if(_tasShopSeqTick == 0 && _tasShopSeqMax)
         {
            if(!tasShopSeqBtnReady(btnObj))
            {
               var stop0:String = "";
               if(param1 && cur.isMaxed) { stop0 = "maxed"; }
               else if(!param1 && cur.level <= 0) { stop0 = "min"; }
               else { stop0 = param1 ? "max_affordable" : "all"; }
               tasShopSeqFinish("ok|action=" + actName + "|slot=" + _tasShopSeqSlotName + "|id=" + cur.id + "|name=" + cur.name + "|upgraded=0|level=" + String(cur.level) + "|maxLevel=" + String(cur.maxLevel) + "|stopped=" + stop0 + "|cash=" + tasNum(tasShopSeqCash()));
               return;
            }
            var shiftWas:Boolean = false;
            try { shiftWas = Boolean(Input.instance.isKeyDown(16)); } catch(_tasSeqLvSh:Error) { shiftWas = false; }
            if(!shiftWas)
            {
               try { Input.instance.pressVirtualKey(16); } catch(_tasSeqLvSh2:Error) {}
            }
            tasShopSeqClick(btnInt,false,true);
            if(!shiftWas)
            {
               try { Input.instance.releaseVirtualKey(16); } catch(_tasSeqLvSh3:Error) {}
            }
            tasShopSeqTracePush("shift+quick " + actName + " click");
            cur = slot.getItem();
            var maxDone:int = param1 ? int(cur.level) - _tasShopSeqStartLevel : _tasShopSeqStartLevel - int(cur.level);
            var maxStop:String = "";
            if(param1 && cur.isMaxed) { maxStop = "maxed"; }
            else if(!param1 && cur.level <= 0) { maxStop = "min"; }
            else { maxStop = param1 ? "max_affordable" : "all"; }
            tasShopSeqFinish("ok|action=" + actName + "|slot=" + _tasShopSeqSlotName + "|id=" + cur.id + "|name=" + cur.name + "|upgraded=" + String(maxDone) + "|level=" + String(cur.level) + "|maxLevel=" + String(cur.maxLevel) + "|stopped=" + maxStop + "|cash=" + tasNum(tasShopSeqCash()));
            return;
         }
         // numeric clicks (at most one quick-arrow click per frame)
         if(param1 && cur.isMaxed)
         {
            tasShopSeqFinish("ok|action=" + actName + "|slot=" + _tasShopSeqSlotName + "|id=" + cur.id + "|name=" + cur.name + "|upgraded=" + String(_tasShopSeqClicksDone) + "|level=" + String(cur.level) + "|maxLevel=" + String(cur.maxLevel) + "|stopped=maxed|cash=" + tasNum(tasShopSeqCash()));
            return;
         }
         if(!param1 && cur.level <= 0)
         {
            tasShopSeqFinish("ok|action=" + actName + "|slot=" + _tasShopSeqSlotName + "|id=" + cur.id + "|name=" + cur.name + "|upgraded=" + String(_tasShopSeqClicksDone) + "|level=" + String(cur.level) + "|maxLevel=" + String(cur.maxLevel) + "|stopped=min|cash=" + tasNum(tasShopSeqCash()));
            return;
         }
         if(_tasShopSeqClicksDone >= _tasShopSeqAmount)
         {
            var stopReq:String = "requested";
            if(param1 && cur.isMaxed) { stopReq = "maxed"; }
            else if(!param1 && cur.level <= 0) { stopReq = "min"; }
            tasShopSeqFinish("ok|action=" + actName + "|slot=" + _tasShopSeqSlotName + "|id=" + cur.id + "|name=" + cur.name + "|upgraded=" + String(_tasShopSeqClicksDone) + "|level=" + String(cur.level) + "|maxLevel=" + String(cur.maxLevel) + "|stopped=" + stopReq + "|cash=" + tasNum(tasShopSeqCash()));
            return;
         }
         if(!tasShopSeqBtnReady(btnObj))
         {
            var why:String = param1 ? "not affordable" : "could not downgrade";
            var done:int = _tasShopSeqClicksDone;
            tasShopSeqFinish("err|action=" + actName + "|slot=" + _tasShopSeqSlotName + "|id=" + cur.id + "|name=" + cur.name + "|upgraded=" + String(done) + "|level=" + String(cur.level) + "|maxLevel=" + String(cur.maxLevel) + "|cash=" + tasNum(tasShopSeqCash()) + "|msg=" + actName + " stopped after " + String(done) + " level(s) (" + why + "): " + cur.name + " level " + String(cur.level) + "/" + String(cur.maxLevel));
            return;
         }
         tasShopSeqClick(btnInt,false,false);
         _tasShopSeqClicksDone++;
         tasShopSeqTracePush("quick " + actName + " click");
         cur = slot.getItem();
         if(_tasShopSeqClicksDone >= _tasShopSeqAmount)
         {
            var stopEnd:String = "requested";
            if(param1 && cur.isMaxed) { stopEnd = "maxed"; }
            else if(!param1 && cur.level <= 0) { stopEnd = "min"; }
            tasShopSeqFinish("ok|action=" + actName + "|slot=" + _tasShopSeqSlotName + "|id=" + cur.id + "|name=" + cur.name + "|upgraded=" + String(_tasShopSeqClicksDone) + "|level=" + String(cur.level) + "|maxLevel=" + String(cur.maxLevel) + "|stopped=" + stopEnd + "|cash=" + tasNum(tasShopSeqCash()));
            return;
         }
      }

      private static function tasShopSeqStageCenter(param1:Slot) : Point
      {
         var pt:Point = new Point(0,0);
         try
         {
            var b:Rectangle = param1.box.getBounds(Main.instance.stage);
            pt.x = b.x + b.width / 2;
            pt.y = b.y + b.height / 2;
            return pt;
         }
         catch(_tasSeqStCtrE:Error) {}
         try
         {
            var p2:Point = tasShopSeqObjectCenter(param1.hitBox);
            var gp:Point = param1.hitBox.localToGlobal(p2);
            pt.x = gp.x;
            pt.y = gp.y;
            return pt;
         }
         catch(_tasSeqStCtr2E:Error) { return new Point(0,0); }
      }

      private static function tasShopSeqStepCopy() : void
      {
         var se:ShopEngine = tasShopSeqEngine();
         if(se == null) { tasShopSeqFinish("err|msg=Shop is not open"); return; }
         if(_tasShopSeqTick == 0)
         {
            var slot:Slot = null;
            try { slot = tasSlotByName(_tasShopSeqSlotName); } catch(_tasSeqCpSlE:Error) { slot = null; }
            if(slot == null) { tasShopSeqFinish("err|msg=Unknown slot: " + _tasShopSeqSlotName); return; }
            if(slot.isEmpty) { tasShopSeqFinish("err|msg=Cannot copy empty slot: " + _tasShopSeqSlotName); return; }
            var targetName:String = tasTrim2(_tasShopSeqReplace);
            if(targetName == "") { tasShopSeqFinish("err|msg=Copy requires a target slot (e.g. Stage 1 copy -> Stage 2)"); return; }
            var target:Slot = null;
            try { target = tasSlotByName(targetName); } catch(_tasSeqCpTgE:Error) { target = null; }
            if(target == null) { tasShopSeqFinish("err|msg=Unknown target slot: " + targetName); return; }
            if(target == slot) { tasShopSeqFinish("err|msg=Copy source and target slots must differ: " + _tasShopSeqSlotName); return; }
            if(target.isLocked) { tasShopSeqFinish("err|msg=Target slot is locked: " + targetName); return; }
            if(!target.isEmpty) { tasShopSeqFinish("err|msg=Target slot is not empty: " + targetName + " (copy needs an empty same-type target)"); return; }
            var srcItem:GameStateItem = slot.getItem();
            var tgtItem:GameStateItem = target.getItem();
            if(String(srcItem.type) != String(tgtItem.type)) { tasShopSeqFinish("err|msg=Cannot copy between different slot types: " + String(srcItem.type) + " -> " + String(tgtItem.type)); return; }
            if(!(String(srcItem.type) == Registry.TYPE_BOOST || String(srcItem.type) == Registry.TYPE_STAGE))
            {
               tasShopSeqFinish("err|msg=Copy by Shift+drag is only available for stage/boost slots (not " + String(srcItem.type) + ")");
               return;
            }
            _tasShopSeqSlot = slot;
            _tasShopSeqCopyTarget = target;
            _tasShopSeqStartId = String(srcItem.id);
            _tasShopSeqStartName = String(srcItem.name);
            _tasShopSeqStartLevel = int(srcItem.level);
            _tasShopSeqBeforeTargetId = String(tgtItem.id);
            _tasShopSeqStartCash = tasShopSeqCash();
            _tasShopSeqShiftHeld = tasShopInputHoldModifier(16);
            var hp:Point = tasShopSeqObjectCenter(slot.hitBox);
            slot.hitBox.dispatchEvent(tasShopSeqMouseEvent(MouseEvent.MOUSE_DOWN,hp.x,hp.y,false,true,0,0));
            _tasShopSeqDragActive = true;
            tasShopSeqTracePush("drag down");
            var dragOk:Boolean = false;
            try { dragOk = SlotDragArrow.isActive; } catch(_tasSeqCpActE:Error) { dragOk = false; }
            if(!dragOk) { tasShopSeqFinish("err|msg=Copy failed: drag arrow did not start (slot type " + String(srcItem.type) + ")"); return; }
            _tasShopSeqPhase = "move";
            return;
         }
         var src:Slot = _tasShopSeqSlot;
         var tgt:Slot = _tasShopSeqCopyTarget;
         if(src == null || tgt == null) { tasShopSeqFinish("err|msg=Copy failed: slot unavailable"); return; }
         var stageObj:DisplayObject = null;
         try { stageObj = Main.instance.stage as DisplayObject; } catch(_tasSeqCpStE:Error) { stageObj = null; }
         if(stageObj == null) { tasShopSeqFinish("err|msg=Copy failed: stage unavailable"); return; }
         if(_tasShopSeqPhase == "move")
         {
            var actNow:Boolean = false;
            try { actNow = SlotDragArrow.isActive; } catch(_tasSeqCpAct2E:Error) { actNow = false; }
            if(!actNow) { tasShopSeqFinish("err|msg=Copy failed: drag arrow ended before drop"); return; }
            var tgtCenter:Point = tasShopSeqStageCenter(tgt);
            stageObj.dispatchEvent(tasShopSeqMouseEvent(MouseEvent.MOUSE_MOVE,tgtCenter.x,tgtCenter.y,false,true,0,0));
            var thp:Point = tasShopSeqObjectCenter(tgt.hitBox);
            tgt.hitBox.dispatchEvent(tasShopSeqMouseEvent(MouseEvent.MOUSE_OVER,thp.x,thp.y,false,true,0,0));
            tasShopSeqTracePush("drag over");
            _tasShopSeqPhase = "drop";
            return;
         }
         if(_tasShopSeqPhase == "drop")
         {
            var tgtCenter2:Point = tasShopSeqStageCenter(tgt);
            stageObj.dispatchEvent(tasShopSeqMouseEvent(MouseEvent.MOUSE_UP,tgtCenter2.x,tgtCenter2.y,false,true,0,0));
            tasShopSeqTracePush("drag drop");
            tasShopSeqReleaseModifiers();
            var srcAfter:GameStateItem = src.getItem();
            if(src.isEmpty || srcAfter == null || String(srcAfter.id) != _tasShopSeqStartId)
            {
               tasShopSeqFinish("err|msg=Copy failed: Shift+drag was handled as a swap (source slot changed to " + (srcAfter == null ? "null" : String(srcAfter.id)) + "; Shift key state was not honored)");
               return;
            }
            var after:GameStateItem = tgt.getItem();
            var afterId:String = after == null ? "" : String(after.id);
            if(after == null || afterId == _tasShopSeqBeforeTargetId || afterId.indexOf("empty") == 0)
            {
               var price:Number = Number(src.getItem().entry.statCost.valueAt(0)) - Number(after == null ? 0 : after.totalCostAtCurrentLevel);
               if(price < 0) { price = 0; }
               tasShopSeqFinish("err|msg=Cannot copy " + _tasShopSeqStartName + " to " + tasTrim2(_tasShopSeqReplace) + " (not affordable or copy failed): cost=" + tasNum(price) + " cash=" + tasNum(_tasShopSeqStartCash));
               return;
            }
            var spent:Number = _tasShopSeqStartCash - tasShopSeqCash();
            if(spent < 0) { spent = 0; }
            var partial:int = int(after.level) < _tasShopSeqStartLevel ? 1 : 0;
            tasShopSeqFinish("ok|action=copy|slot=" + _tasShopSeqSlotName + "|from=" + _tasShopSeqSlotName + "|to=" + tasTrim2(_tasShopSeqReplace) + "|sourceId=" + _tasShopSeqStartId + "|sourceLevel=" + String(_tasShopSeqStartLevel) + "|id=" + after.id + "|name=" + after.name + "|level=" + String(after.level) + "|maxLevel=" + String(after.maxLevel) + "|partial=" + String(partial) + "|cost=" + tasNum(spent) + "|cash=" + tasNum(tasShopSeqCash()));
            return;
         }
         tasShopSeqFinish("err|msg=Copy failed: unknown driver phase " + _tasShopSeqPhase);
      }

      // ------------------------------------------------------------------
      // TAS UI driver (bonus shop, black market, My Purchases, code entry,
      // bought Booster Pack screen): real SWF menu input sequence driver.
      // JS calls TAS_uiInput(seqId, spec). One driver tick runs per accepted
      // SWF frame from tasShopInputFrameTick(), dispatching the same UI
      // handlers/clicks/wheel notches a real player uses (slot clicks, plus /
      // Shift+plus, mouse wheel scrolling, tile clicks, dialog OK/Cancel,
      // Buy Another Pack / Done, Enter Code + confirm + result confirm). No
      // direct profile mutations are performed here; all state changes go
      // through the stock UI code paths.
      // Completion is pushed through the existing tasSwfShopEvent / native
      // "shop" event channel using the caller's seqId.
      // ------------------------------------------------------------------
      private static var _tasUiSeqActive:Boolean = false;
      private static var _tasUiSeqId:String = "";
      private static var _tasUiSeqOp:String = "";
      private static var _tasUiSeqTick:int = 0;
      private static var _tasUiSeqPhase:String = "";
      private static var _tasUiSeqTrace:Array = [];
      private static var _tasUiSeqFields:Object = null;
      private static var _tasUiSeqData:Object = null;
      private static var _tasUiSeqPhaseTick:int = 0;
      private static var _tasUiShiftHeld:Boolean = false;

      // ------------------------------------------------------------------
      // First-time purchase bonus / PaidShop tutorial auto-finisher.
      // Runs once per SWF frame (after the explicit UI driver tick) whenever
      // no explicit UI sequence is active. It recognizes the StoryProgressScreen
      // TutorialBox frame "consumable" (shown on a fresh profile with
      // receivedTutorialGift=false, tutorialPowers=false, consumablesEnabled=true),
      // clicks its real Yes button, clicks a real power tile in PaidShopTutorial
      // (the first-free purchase), confirms the PowerBuyDialog OK and the
      // BuyCompleteDialog OK, and waits for the transition back to the progress
      // screen with receivedTutorialGift=true. No profile mutations are done
      // directly; all effects come from the stock UI handlers.
      // ------------------------------------------------------------------
      private static var _tasTutAutoPhase:String = "idle";
      private static var _tasTutAutoTick:int = 0;
      private static var _tasTutAutoPowerDialog:* = null;
      private static var _tasTutAutoChosen:int = 0;
      private static var _tasTutAutoDone:Boolean = false;
      private static var _tasTutAutoResult:String = "";
      private static var _tasTutAutoTrace:String = "";

      private static function tasTutTrace(param1:String) : void
      {
         if(_tasTutAutoTrace.length < 600)
         {
            _tasTutAutoTrace += ( _tasTutAutoTrace != "" ? ";" : "" ) + param1;
         }
      }

      private static function tasTutFindProgressScreen() : *
      {
         try
         {
            if(ScreenManager.loadedScreens == null) { return null; }
            var i:int = 0;
            while(i < int(ScreenManager.loadedScreens.length))
            {
               var sc:* = ScreenManager.loadedScreens[i];
               if(sc != null && sc.parent != null)
               {
                  var cn:String = String(getQualifiedClassName(sc)).toLowerCase();
                  if(cn.indexOf("progressscreen") >= 0) { return sc; }
               }
               i++;
            }
         }
         catch(_eTutFindProg:Error) {}
         return null;
      }

      private static function tasTutFindShop() : *
      {
         try
         {
            if(ScreenManager.loadedScreens == null) { return null; }
            var i:int = 0;
            while(i < int(ScreenManager.loadedScreens.length))
            {
               var sc:* = ScreenManager.loadedScreens[i];
               if(sc != null && sc.parent != null)
               {
                  var cn:String = String(getQualifiedClassName(sc)).toLowerCase();
                  if(cn.indexOf("paidshoptutorial") >= 0) { return sc; }
               }
               i++;
            }
         }
         catch(_eTutFindShop:Error) {}
         return null;
      }

      private static function tasTutBoxLabel() : String
      {
         try
         {
            var sc:* = tasTutFindProgressScreen();
            if(sc == null) { return ""; }
            var tb:* = sc.tutorial;
            if(tb != null && tb.parent != null && Boolean(tb.visible))
            {
               return String(tb.currentLabel);
            }
         }
         catch(_eTutBoxLbl:Error) {}
         return "";
      }

      private static function tasTutBoxTarget() : *
      {
         try
         {
            var sc:* = tasTutFindProgressScreen();
            if(sc == null) { return null; }
            var tb:* = sc.tutorial;
            if(tb != null && tb.parent != null && Boolean(tb.visible) && String(tb.currentLabel) == "consumable")
            {
               return tb;
            }
         }
         catch(_eTutBoxTgt:Error) {}
         return null;
      }

      private static function tasTutAutoBusy() : Boolean
      {
         var p:String = _tasTutAutoPhase;
         return p != "" && p != "idle" && p != "done" && p != "error";
      }

      private static function tasTutAutoPending() : Boolean
      {
         if(tasTutAutoBusy()) { return true; }
         if(tasTutFindShop() != null) { return true; }
         if(tasTutBoxTarget() != null) { return true; }
         return false;
      }

      private static function tasTutAutoReset(param1:String) : void
      {
         _tasTutAutoPhase = "idle";
         _tasTutAutoTick = 0;
         _tasTutAutoPowerDialog = null;
         _tasTutAutoChosen = 0;
         _tasTutAutoDone = false;
         _tasTutAutoResult = String(param1 == null ? "" : param1);
         _tasTutAutoTrace = "";
      }

      private static function tasTutorialStateSuffix() : String
      {
         try
         {
            return "|tutorialShop=" + (tasTutFindShop() != null ? "1" : "0")
               + "|tutorialBox=" + encodeURIComponent(tasTutBoxLabel())
               + "|tutorialAuto=" + encodeURIComponent(_tasTutAutoPhase)
               + "|tutorialAutoBusy=" + (tasTutAutoBusy() ? "1" : "0")
               + "|tutorialAutoDone=" + (_tasTutAutoDone ? "1" : "0")
               + "|tutorialGift=" + (ProfileState.instance.receivedTutorialGift.value ? "1" : "0");
         }
         catch(_eTutSuffix:Error) {}
         return "|tutorialShop=0|tutorialBox=|tutorialAuto=error|tutorialAutoBusy=0|tutorialAutoDone=0|tutorialGift=0";
      }

      // ------------------------------------------------------------------
      // TAS per-day full-profile save states (rewind).
      // When enabled (TAS_profile savestate auto on), each time the shop opens
      // for a new day the live ProfileState is serialized with
      // SaveLoadModule.profileToString() and kept in SWF memory under dayN.
      // That string is the game's own compressed full profile: active save
      // slot (cash/day/items/upgrades), all save slots, item/reward unlock
      // keys, bonus shop items/levels, mode unlocks, Black Market purchases
      // (Sardines, consumables, Time Warp, autopilot), tutorial flags, stats
      // and medals. Rewinding deserializes the snapshot, replaces the live
      // ProfileState singleton and loads the stock shop screen for that day.
      // Snapshots are in-memory for this SWF/game session; a new game run
      // (day 1 with a new totalGamesStarted value/slot/profile id) or
      // TAS_profile stockfresh clears them. Rewinding to day N discards
      // snapshots for later days (so replaying from N records fresh branches).
      // ------------------------------------------------------------------
      private static var _tasDayStates:Object = {};
      private static var _tasDayStatesAuto:Boolean = false;
      private static var _tasDayStateLastShopDay:int = -1;
      private static var _tasDayStateSkipDay:int = -1;
      private static var _tasDayStateLastDay:int = 0;
      private static var _tasDayStateRestorePending:String = "";
      private static var _tasDayStateRestoreDay:int = 0;
      private static var _tasDayStateRestoreDone:Boolean = false;
      private static var _tasDayStateRestoreOk:Boolean = false;
      private static var _tasDayStateRestoreError:String = "";

      // Brute force baseline: a full ProfileState serialization + RNG stream
      // snapshot kept separately from user day save states, so BF can reset
      // the live state before every candidate without overwriting or trimming
      // day1..dayN rewind snapshots. Restore is processed on the next GUI tick
      // (same profile-install path as day rewind) and optionally persists the
      // baseline with Main.saveGame.
      private static var _tasBfBaselineData:String = "";
      private static var _tasBfBaselineDay:int = 0;
      private static var _tasBfBaselineCash:Number = 0;
      private static var _tasBfBaselineMode:String = "";
      private static var _tasBfRestorePending:Boolean = false;
      private static var _tasBfRestoreSave:Boolean = false;
      private static var _tasBfRestoreDone:Boolean = false;
      private static var _tasBfRestoreOk:Boolean = false;
      private static var _tasBfRestoreError:String = "";
      private static var _tasBfRngStreams:Object = null;
      private static var _tasBfRngSeedAll:Boolean = false;
      private static var _tasBfRngBaseSeed:uint = 1;
      // Per-flight telemetry (StatsOfTheDay maxAltitude/maxSpeed/distances and
      // result-screen total cash). StatsOfTheDay is destroyed when the game
      // engine unloads, so snapshot the values on every GUI tick and keep them
      // available to TAS_day("state") after the flight/shop return.
      private static var _tasFlightMaxAlt:Number = 0;
      private static var _tasFlightMaxSpeed:Number = 0;
      private static var _tasFlightMaxDistL:Number = 0;
      private static var _tasFlightMaxDistR:Number = 0;
      private static var _tasFlightFinishAlt:Number = NaN;
      private static var _tasFlightFinish:Boolean = false;
      private static var _tasFlightResultCash:Number = NaN;
      private static var _tasFlightTimeMs:Number = 0;
      // Fixed interest base cash for BF (used by patched Result.as when set).
      public static var tasInterestOverrideEnabled:Boolean = false;
      public static var tasInterestBaseCash:Number = 0;

      private static function tasDayStateKey(param1:int) : String
      {
         return "day" + String(param1);
      }

      private static function tasDayStateDays() : Array
      {
         var out:Array = [];
         try
         {
            for(var k:String in _tasDayStates)
            {
               var s:Object = _tasDayStates[k];
               if(s != null)
               {
                  var d:int = int(Number(s["day"]));
                  if(d > 0 && out.indexOf(d) < 0) { out.push(d); }
               }
            }
         }
         catch(_eDsDays:Error) {}
         out.sort(Array.NUMERIC);
         return out;
      }

      private static function tasDayStateResolveDay(param1:String) : int
      {
         var s:String = tasTrim2(String(param1 == null ? "" : param1)).toLowerCase();
         if(s == "") { return 0; }
         if(s.indexOf("day") == 0) { s = tasTrim2(s.substring(3)); }
         if(s == "last" || s == "latest" || s == "newest" || s == "prev")
         {
            var days:Array = tasDayStateDays();
            if(days.length == 0) { return -1; }
            return int(days[days.length - 1]);
         }
         if(s == "" || isNaN(Number(s))) { return -1; }
         var n:Number = Number(s);
         if(n < 1) { return -1; }
         return int(Math.floor(n));
      }

      private static function tasDayStateCurrentShopDay() : int
      {
         try
         {
            var ps:ProfileState = ProfileState.instance;
            if(ps == null) { return 0; }
            var gs:* = ps.currentGameState;
            if(gs == null) { return 0; }
            var d:int = int(Number(gs.day.value));
            return d > 0 ? d : 1;
         }
         catch(_eDsCurDay:Error) {}
         return 0;
      }

      private static function tasDayStateUnlockCount(ps:ProfileState) : int
      {
         var count:int = 0;
         try
         {
            Registry.init();
            var types:Array = ["body","launcher","stage","boost"];
            var t:int = 0;
            while(t < types.length)
            {
               var vec:Vector.<RegistryEntry> = Registry.getEntriesOfType(String(types[t]));
               if(vec != null)
               {
                  var i:int = 0;
                  while(i < vec.length)
                  {
                     var e:RegistryEntry = vec[i];
                     if(e != null && tasEntryIsUnlockable(e))
                     {
                        try { if(ContentUnlocking.IdIsUnlocked(e.id)) { count++; } } catch(_eDsUnlOne:Error) {}
                     }
                     i++;
                  }
               }
               t++;
            }
         }
         catch(_eDsUnl:Error) {}
         return count;
      }

      private static function tasDayStateCapture(day:int, ps:ProfileState) : Boolean
      {
         try
         {
            if(ps == null) { return false; }
            var gs:* = null;
            try { gs = ps.currentGameState; } catch(_eDsCapGs:Error) { gs = null; }
            if(day <= 0 && gs != null)
            {
               try { day = int(Number(gs.day.value)); } catch(_eDsCapDay:Error) {}
            }
            if(day <= 0) { day = 1; }
            var data:String = SaveLoadModule.profileToString(ps);
            if(data == null || data == "") { return false; }
            var snap:Object = {};
            snap["day"] = day;
            snap["data"] = data;
            snap["profileId"] = String(ps.profileStateIdString == null ? "" : ps.profileStateIdString);
            var cash:Number = 0;
            var mode:String = "";
            try
            {
               if(gs != null)
               {
                  cash = Number(gs.cash.value);
                  mode = String(gs.gameMode == null ? "" : gs.gameMode);
               }
            }
            catch(_eDsCapCash:Error) {}
            var games:int = 0;
            try { games = int(ps.stats.totalGamesStarted); } catch(_eDsCapGames:Error) {}
            var slotIdx:int = 0;
            try { slotIdx = int(ps.saveSlots.indexOf(ps.currentGameState)); } catch(_eDsCapSlot:Error) {}
            var items:int = 0;
            try { items = ps.itemUnlockKeys != null ? int(ps.itemUnlockKeys.length) : 0; } catch(_eDsCapItems:Error) {}
            var rewards:int = 0;
            try { rewards = ps.rewardKeys != null ? int(ps.rewardKeys.length) : 0; } catch(_eDsCapRewards:Error) {}
            var modes:int = 0;
            try
            {
               if(ps.modeUnlockedPayload) { modes++; }
               if(ps.modeUnlockedClassic) { modes++; }
               if(ps.modeUnlockedSandbox) { modes++; }
            }
            catch(_eDsCapModes:Error) {}
            var sardines:Number = 0;
            try { sardines = Number(ps.sardines.value); } catch(_eDsCapSard:Error) {}
            var bp:Number = 0;
            try { bp = Number(ps.bonusPoints.value); } catch(_eDsCapBp:Error) {}
            var upgrades:int = 0;
            try { if(ps.boughtUpgrades.value) { upgrades = 1; } } catch(_eDsCapUpg:Error) {}
            var timewarp:int = 0;
            try { if(ps.boughtTimeWarp.value) { timewarp = 1; } } catch(_eDsCapTw:Error) {}
            snap["cash"] = String(Math.round(cash * 100) / 100);
            snap["mode"] = mode;
            snap["games"] = games;
            snap["slot"] = slotIdx;
            snap["items"] = items;
            snap["rewards"] = rewards;
            snap["unlocked"] = tasDayStateUnlockCount(ps);
            snap["modes"] = modes;
            snap["sardines"] = String(Math.round(sardines * 100) / 100);
            snap["bp"] = String(Math.round(bp * 100) / 100);
            snap["upgrades"] = upgrades;
            snap["timewarp"] = timewarp;
            snap["at"] = String(new Date().getTime());
            _tasDayStates[tasDayStateKey(day)] = snap;
            _tasDayStateLastDay = day;
            return true;
         }
         catch(_eDsCap:Error) {}
         return false;
      }

      private static function tasDayStateMetaString(snap:Object) : String
      {
         if(snap == null) { return ""; }
         return "day=" + String(snap["day"])
            + ",cash=" + String(snap["cash"])
            + ",sardines=" + String(snap["sardines"])
            + ",bp=" + String(snap["bp"])
            + ",items=" + String(snap["items"])
            + ",rewards=" + String(snap["rewards"])
            + ",unlocked=" + String(snap["unlocked"])
            + ",modes=" + String(snap["modes"])
            + ",upgrades=" + String(snap["upgrades"])
            + ",timewarp=" + String(snap["timewarp"])
            + ",games=" + String(snap["games"])
            + ",slot=" + String(snap["slot"])
            + ",mode=" + String(snap["mode"] == null ? "" : snap["mode"]).split(",").join(" ")
            + ",at=" + String(snap["at"]);
      }

      private static function tasDayStateSameRun(snap:Object, ps:ProfileState) : Boolean
      {
         if(snap == null || ps == null) { return false; }
         try
         {
            var curId:String = String(ps.profileStateIdString == null ? "" : ps.profileStateIdString);
            if(String(snap["profileId"]) != curId) { return false; }
            var games:int = int(ps.stats.totalGamesStarted);
            if(int(Number(snap["games"])) != games) { return false; }
            var slotIdx:int = int(ps.saveSlots.indexOf(ps.currentGameState));
            if(slotIdx >= 0 && int(Number(snap["slot"])) != slotIdx) { return false; }
         }
         catch(_eDsSameRun:Error) { return false; }
         return true;
      }

      private static function tasDayStateTrimAbove(day:int) : void
      {
         try
         {
            var keys:Array = [];
            for(var k:String in _tasDayStates)
            {
               var s:Object = _tasDayStates[k];
               if(s != null && int(Number(s["day"])) > day) { keys.push(k); }
            }
            var i:int = 0;
            while(i < keys.length)
            {
               delete _tasDayStates[String(keys[i])];
               i++;
            }
            if(_tasDayStateLastDay > day) { _tasDayStateLastDay = day; }
         }
         catch(_eDsTrim:Error) {}
      }

      private static function tasDayStateClearSnapshotsOnly() : void
      {
         _tasDayStates = {};
         _tasDayStateLastDay = 0;
         _tasDayStateLastShopDay = -1;
         _tasDayStateSkipDay = -1;
      }

      private static function tasDayStateResetAll() : void
      {
         tasDayStateClearSnapshotsOnly();
         _tasDayStateRestorePending = "";
         _tasDayStateRestoreDay = 0;
         _tasDayStateRestoreDone = false;
         _tasDayStateRestoreOk = false;
         _tasDayStateRestoreError = "";
         tasBfBaselineClear();
      }

      private static function tasDayStateListString() : String
      {
         var days:Array = tasDayStateDays();
         var out:String = "ok|action=savestate|auto=" + (_tasDayStatesAuto ? "1" : "0")
            + "|count=" + String(days.length)
            + "|days=" + days.join(",")
            + "|lastDay=" + String(_tasDayStateLastDay)
            + "|pending=" + encodeURIComponent(_tasDayStateRestorePending)
            + "|restoreDay=" + String(_tasDayStateRestoreDay)
            + "|restoreDone=" + (_tasDayStateRestoreDone ? "1" : "0")
            + "|restoreOk=" + (_tasDayStateRestoreOk ? "1" : "0")
            + "|restoreError=" + encodeURIComponent(_tasDayStateRestoreError)
            + "|screen=" + tasScreenState()
            + "|currentDay=" + String(tasDayStateCurrentShopDay());
         var i:int = 0;
         while(i < days.length)
         {
            var d:int = int(days[i]);
            var snap:Object = _tasDayStates[tasDayStateKey(d)];
            out += "|meta_day" + String(d) + "=" + encodeURIComponent(tasDayStateMetaString(snap));
            i++;
         }
         return out;
      }

      private static function tasDayStateCaptureCurrentIfNeeded() : void
      {
         try
         {
            if(tasScreenState() != "shop") { return; }
            var day:int = tasDayStateCurrentShopDay();
            if(day <= 0) { return; }
            var ps:ProfileState = ProfileState.instance;
            if(ps == null) { return; }
            var key:String = tasDayStateKey(day);
            var existing:Object = _tasDayStates[key];
            if(existing != null && !tasDayStateSameRun(existing, ps))
            {
               tasDayStateClearSnapshotsOnly();
               existing = null;
            }
            if(existing == null)
            {
               if(tasDayStateCapture(day, ps)) { tasDayStateTrimAbove(day); }
            }
            _tasDayStateLastShopDay = day;
            _tasDayStateSkipDay = -1;
         }
         catch(_eDsCapCur:Error) {}
      }

      // Copy every public ProfileState field from the deserialized snapshot
      // onto the live ProfileState singleton in place (all screens and helpers
      // hold the same object reference, so replacing the singleton would leave
      // stale references). Only _currentGameState is non-public; it is restored
      // from the snapshot's active GameState via loadState(), preserving the
      // snapshot's tutorialPowers2 value (loadState() has a side effect there).
      private static function tasDayStateApplyProfile(src:ProfileState) : Boolean
      {
         try
         {
            var dst:ProfileState = ProfileState.instance;
            if(dst == null || src == null) { return false; }
            var active:GameState = null;
            try { active = src.currentGameState; } catch(_eDsApplyActive:Error) { active = null; }
            var desc:XML = describeType(src);
            var vars:XMLList = desc.variable;
            var copied:int = 0;
            for each(var v:XML in vars)
            {
               var fname:String = String(v.@name);
               try
               {
                  dst[fname] = src[fname];
                  copied++;
               }
               catch(_eDsApplyField:Error) {}
            }
            if(copied <= 0) { return false; }
            try
            {
               var keepTp2:Boolean = dst.tutorialPowers2;
               if(active != null && dst.saveSlots != null && dst.saveSlots.indexOf(active) >= 0)
               {
                  dst.loadState(active);
               }
               dst.tutorialPowers2 = keepTp2;
            }
            catch(_eDsApplyCur:Error) {}
            return true;
         }
         catch(_eDsApply:Error) {}
         return false;
      }

      private static function tasDayStatePerformRestore(key:String) : void
      {
         try
         {
            var snap:Object = _tasDayStates[key];
            if(snap == null)
            {
               _tasDayStateRestoreDay = 0;
               _tasDayStateRestoreOk = false;
               _tasDayStateRestoreDone = true;
               _tasDayStateRestoreError = "No saved state for " + key;
               return;
            }
            var data:String = String(snap["data"] == null ? "" : snap["data"]);
            var newPs:ProfileState = SaveLoadModule.loadProfileFromString(data);
            if(newPs == null)
            {
               _tasDayStateRestoreOk = false;
               _tasDayStateRestoreDone = true;
               _tasDayStateRestoreError = "Could not deserialize saved state " + key;
               return;
            }
            try { tasDayCleanup(); } catch(_eDsRestDay:Error) {}
            try { tasTutAutoReset(""); } catch(_eDsRestTut:Error) {}
            try { _tasUiSeqActive = false; _tasShopSeqActive = false; } catch(_eDsRestSeq:Error) {}
            _tasFastExitPending = false;
            _tasFastExitArmed = false;
            _tasNativeAutoEnter = false;
            var applied:Boolean = false;
            try { applied = tasDayStateApplyProfile(newPs); } catch(_eDsRestRep:Error) { applied = false; }
            if(!applied)
            {
               _tasDayStateRestoreOk = false;
               _tasDayStateRestoreDone = true;
               _tasDayStateRestoreError = "Could not install restored ProfileState";
               return;
            }
            try { ProfileState.itemsTakenOff = null; } catch(_eDsRestTaken:Error) {}
            try { Input.updateControlsFromProfile(ProfileState.instance); } catch(_eDsRestInput:Error) {}
            try { ScreenManager.loadShop(); } catch(_eDsRestShop:Error)
            {
               _tasDayStateRestoreOk = false;
               _tasDayStateRestoreDone = true;
               _tasDayStateRestoreError = "loadShop failed: " + String(_eDsRestShop.message);
               return;
            }
            var rd:int = int(Number(snap["day"]));
            _tasDayStateRestoreDay = rd;
            _tasDayStateSkipDay = rd;
            _tasDayStateLastShopDay = rd;
            tasDayStateTrimAbove(rd);
            _tasDayStateRestoreOk = true;
            _tasDayStateRestoreDone = true;
            _tasDayStateRestoreError = "";
            try { Main.saveGame(true); } catch(_eDsRestSave:Error) {}
         }
         catch(_eDsRest:Error)
         {
            _tasDayStateRestoreOk = false;
            _tasDayStateRestoreDone = true;
            _tasDayStateRestoreError = "Restore exception: " + String(_eDsRest.message);
         }
      }

      private static function tasBfRngClone(param1:Object) : Object
      {
         var out:Object = {};
         if(param1 == null) { return out; }
         for(var k:String in param1)
         {
            var s:* = param1[k];
            if(s == null) { continue; }
            var q:Array = s.queue as Array;
            out[k] = {enabled:Boolean(s.enabled), seed:uint(s.seed), calls:int(s.calls), queue:q != null ? q.slice() : []};
         }
         return out;
      }

      private static function tasBfBaselineClear() : void
      {
         _tasBfBaselineData = "";
         _tasBfBaselineDay = 0;
         _tasBfBaselineCash = 0;
         _tasBfBaselineMode = "";
         _tasBfRestorePending = false;
         _tasBfRestoreSave = false;
         _tasBfRestoreDone = false;
         _tasBfRestoreOk = false;
         _tasBfRestoreError = "";
         _tasBfRngStreams = null;
         _tasBfRngSeedAll = false;
         _tasBfRngBaseSeed = 1;
      }

      private static function tasBfStateString() : String
      {
         return "ok|action=bfstate|saved=" + (_tasBfBaselineData != "" ? "1" : "0")
            + "|pending=" + (_tasBfRestorePending ? "1" : "0")
            + "|done=" + (_tasBfRestoreDone ? "1" : "0")
            + "|ok=" + (_tasBfRestoreOk ? "1" : "0")
            + "|error=" + encodeURIComponent(_tasBfRestoreError)
            + "|screen=" + tasScreenState()
            + "|day=" + String(_tasBfBaselineDay)
            + "|cash=" + tasNum(_tasBfBaselineCash)
            + "|mode=" + encodeURIComponent(_tasBfBaselineMode)
            + "|rngStreams=" + String(_tasBfRngStreams != null ? 1 : 0)
            + "|rngSeedAll=" + (_tasBfRngSeedAll ? "1" : "0")
            + "|rngBaseSeed=" + String(_tasBfRngBaseSeed);
      }

      private static function tasBfExportString() : String
      {
         if(_tasBfBaselineData == "") { return "err|msg=No BF baseline captured"; }
         var meta:Object = {
            day: _tasBfBaselineDay,
            cash: _tasBfBaselineCash,
            mode: _tasBfBaselineMode,
            seedAll: _tasBfRngSeedAll,
            baseSeed: uint(_tasBfRngBaseSeed),
            streams: _tasBfRngStreams
         };
         var metaJson:String = "";
         try { metaJson = JSON.stringify(meta); } catch(_eBfExJson:Error) { metaJson = ""; }
         return "ok|action=bfexport|saved=1|day=" + String(_tasBfBaselineDay)
            + "|cash=" + tasNum(_tasBfBaselineCash)
            + "|mode=" + encodeURIComponent(_tasBfBaselineMode)
            + "|rngStreams=" + String(_tasBfRngStreams != null ? 1 : 0)
            + "|data=" + encodeURIComponent(_tasBfBaselineData)
            + "|meta=" + encodeURIComponent(metaJson);
      }

      private static function tasBfImportCommand(param1:String, param2:String) : String
      {
         var dataIn:String = String(param1 == null ? "" : param1);
         try { dataIn = decodeURIComponent(dataIn); } catch(_eBfImD:Error) {}
         if(dataIn == "") { return "err|msg=BF import missing baseline data"; }
         var metaRaw:String = String(param2 == null ? "" : param2);
         try { metaRaw = decodeURIComponent(metaRaw); } catch(_eBfImM:Error) {}
         var meta:* = null;
         if(metaRaw != "") { try { meta = JSON.parse(metaRaw); } catch(_eBfImJ:Error) { meta = null; } }
         if(meta == null || typeof meta != "object") { return "err|msg=BF import invalid baseline metadata"; }
         var streamsIn:Object = null;
         try { streamsIn = meta.streams as Object; } catch(_eBfImS:Error) { streamsIn = null; }
         _tasBfBaselineData = dataIn;
         _tasBfBaselineDay = int(Number(meta.day));
         _tasBfBaselineCash = Number(meta.cash);
         if(isNaN(_tasBfBaselineCash) || _tasBfBaselineCash < 0) { _tasBfBaselineCash = 0; }
         _tasBfBaselineMode = String(meta.mode == null ? "" : meta.mode);
         _tasBfRngSeedAll = Boolean(meta.seedAll);
         var seedNum:Number = Number(meta.baseSeed);
         var seedIn:uint = uint(seedNum);
         _tasBfRngBaseSeed = (isNaN(seedNum) || seedIn == 0) ? 1 : seedIn;
         _tasBfRngStreams = tasBfRngClone(streamsIn);
         _tasBfRestorePending = false;
         _tasBfRestoreDone = false;
         _tasBfRestoreOk = false;
         _tasBfRestoreError = "";
         return "ok|action=bfimport|imported=1|day=" + String(_tasBfBaselineDay)
            + "|cash=" + tasNum(_tasBfBaselineCash)
            + "|mode=" + encodeURIComponent(_tasBfBaselineMode)
            + "|rngStreams=" + String(_tasBfRngStreams != null ? 1 : 0);
      }

      private static function tasBfPerformRestore(param1:Boolean) : void
      {
         try
         {
            if(_tasBfBaselineData == "")
            {
               _tasBfRestoreOk = false;
               _tasBfRestoreDone = true;
               _tasBfRestoreError = "No BF baseline captured";
               return;
            }
            var newPs:ProfileState = SaveLoadModule.loadProfileFromString(_tasBfBaselineData);
            if(newPs == null)
            {
               _tasBfRestoreOk = false;
               _tasBfRestoreDone = true;
               _tasBfRestoreError = "Could not deserialize BF baseline";
               return;
            }
            try { tasDayCleanup(); } catch(_eBfRestDay:Error) {}
            try { tasTutAutoReset(""); } catch(_eBfRestTut:Error) {}
            try { _tasUiSeqActive = false; _tasShopSeqActive = false; } catch(_eBfRestSeq:Error) {}
            _tasFastExitPending = false;
            _tasFastExitArmed = false;
            _tasNativeAutoEnter = false;
            if(!tasDayStateApplyProfile(newPs))
            {
               _tasBfRestoreOk = false;
               _tasBfRestoreDone = true;
               _tasBfRestoreError = "Could not install restored BF ProfileState";
               return;
            }
            try { ProfileState.itemsTakenOff = null; } catch(_eBfRestTaken:Error) {}
            try { Input.updateControlsFromProfile(ProfileState.instance); } catch(_eBfRestInput:Error) {}
            try { ScreenManager.loadShop(); } catch(_eBfRestShop:Error)
            {
               _tasBfRestoreOk = false;
               _tasBfRestoreDone = true;
               _tasBfRestoreError = "loadShop failed: " + String(_eBfRestShop.message);
               return;
            }
            // Restore the exact RNG stream snapshot captured with the baseline
            // (seeds, queues, call counts, seedAll/baseSeed).
            _tasRngStreams = tasBfRngClone(_tasBfRngStreams);
            _tasRngSeedAll = _tasBfRngSeedAll;
            _tasRngBaseSeed = _tasBfRngBaseSeed;
            try { ObstaclesController.tasSetCleanPath(false,false); } catch(_eBfRestClean:Error) {}
            try { TheDIY.tasSetFullPower(false,false); } catch(_eBfRestDiy:Error) {}
            _tasBfRestoreOk = true;
            _tasBfRestoreDone = true;
            _tasBfRestoreError = "";
            if(param1) { try { Main.saveGame(true); } catch(_eBfRestSave:Error) {} }
         }
         catch(eBfRest:Error)
         {
            _tasBfRestoreOk = false;
            _tasBfRestoreDone = true;
            _tasBfRestoreError = "BF restore exception: " + String(eBfRest.message);
         }
      }

      private static function tasDayStateTick() : void
      {
         try
         {
            if(_tasBfRestorePending)
            {
               _tasBfRestorePending = false;
               tasBfPerformRestore(_tasBfRestoreSave);
               return;
            }
            if(_tasDayStateRestorePending != "")
            {
               var pKey:String = _tasDayStateRestorePending;
               _tasDayStateRestorePending = "";
               tasDayStatePerformRestore(pKey);
               return;
            }
            if(!_tasDayStatesAuto) { return; }
            var scr:String = tasScreenState();
            if(scr == "menu")
            {
               _tasDayStateLastShopDay = -1;
               return;
            }
            if(scr != "shop") { return; }
            var day:int = tasDayStateCurrentShopDay();
            if(day <= 0) { return; }
            if(_tasDayStateSkipDay == day)
            {
               _tasDayStateSkipDay = -1;
               _tasDayStateLastShopDay = day;
               return;
            }
            if(_tasDayStateLastShopDay == day) { return; }
            var ps:ProfileState = ProfileState.instance;
            if(ps == null) { return; }
            var key:String = tasDayStateKey(day);
            var existing:Object = _tasDayStates[key];
            if(existing != null && !tasDayStateSameRun(existing, ps))
            {
               tasDayStateClearSnapshotsOnly();
               existing = null;
            }
            if(existing == null)
            {
               if(!tasDayStateCapture(day, ps)) { return; }
            }
            tasDayStateTrimAbove(day);
            _tasDayStateLastShopDay = day;
         }
         catch(_eDsTick:Error) {}
      }

      private static function tasDayStateCommand(subRaw:String, argRaw:String, arg2:String) : String
      {
         var sub:String = tasTrim2(String(subRaw == null ? "" : subRaw)).toLowerCase();
         try
         {
            if(sub == "bfcapture" || sub == "capturebf" || sub == "bfsave")
            {
               if(tasScreenState() != "shop") { return "err|msg=BF baseline capture requires the shop screen"; }
               var psBf:ProfileState = ProfileState.instance;
               if(psBf == null) { return "err|msg=BF baseline capture: ProfileState unavailable"; }
               var dataBf:String = SaveLoadModule.profileToString(psBf);
               if(dataBf == null || dataBf == "") { return "err|msg=BF baseline serialization failed"; }
               _tasBfBaselineData = dataBf;
               _tasBfBaselineDay = tasDayStateCurrentShopDay();
               _tasBfBaselineCash = 0;
               _tasBfBaselineMode = "";
               try { _tasBfBaselineCash = Number(psBf.currentGameState.cash.value); } catch(_eBfCapCash:Error) {}
               try { _tasBfBaselineMode = String(psBf.currentGameState.gameMode); } catch(_eBfCapMode:Error) {}
               _tasBfRngStreams = tasBfRngClone(_tasRngStreams);
               _tasBfRngSeedAll = _tasRngSeedAll;
               _tasBfRngBaseSeed = _tasRngBaseSeed;
               _tasBfRestorePending = false;
               _tasBfRestoreDone = false;
               _tasBfRestoreOk = false;
               _tasBfRestoreError = "";
               return "ok|action=bfcapture|saved=1|screen=" + tasScreenState()
                  + "|day=" + String(_tasBfBaselineDay)
                  + "|cash=" + tasNum(_tasBfBaselineCash)
                  + "|mode=" + encodeURIComponent(_tasBfBaselineMode)
                  + "|len=" + String(dataBf.length);
            }
            if(sub == "bfrestore" || sub == "restorebf" || sub == "bfload")
            {
               if(_tasBfBaselineData == "") { return "err|msg=No BF baseline captured"; }
               var saveArg:String = tasTrim2(String(argRaw == null ? "" : argRaw)).toLowerCase();
               _tasBfRestoreSave = (saveArg == "save" || saveArg == "1" || saveArg == "true" || saveArg == "on");
               _tasBfRestorePending = true;
               _tasBfRestoreDone = false;
               _tasBfRestoreOk = false;
               _tasBfRestoreError = "";
               return "ok|action=bfrestore|pending=1|save=" + (_tasBfRestoreSave ? "1" : "0")
                  + "|day=" + String(_tasBfBaselineDay)
                  + "|cash=" + tasNum(_tasBfBaselineCash)
                  + "|mode=" + encodeURIComponent(_tasBfBaselineMode);
            }
            if(sub == "bfstate" || sub == "bflist" || sub == "bfstatus") { return tasBfStateString(); }
            if(sub == "bfexport" || sub == "exportbf") { return tasBfExportString(); }
            if(sub == "bfimport" || sub == "importbf") { return tasBfImportCommand(argRaw, arg2); }
            if(sub == "bfclear" || sub == "clearbf" || sub == "bfreset")
            {
               tasBfBaselineClear();
               return tasBfStateString();
            }
            if(sub == "interest" || sub == "bfinterest")
            {
               var iv:String = tasTrim2(String(argRaw == null ? "" : argRaw)).toLowerCase();
               var cashI:Number = Number(arg2);
               tasInterestOverrideEnabled = (iv == "1" || iv == "on" || iv == "true" || iv == "yes");
               if(isNaN(cashI) || cashI < 0) { cashI = 0; }
               tasInterestBaseCash = cashI;
               return "ok|action=interest|enabled=" + (tasInterestOverrideEnabled ? "1" : "0") + "|cash=" + tasNum(tasInterestBaseCash);
            }
            if(sub == "auto" || sub == "enable" || sub == "set")
            {
               var v:String = tasTrim2(String(argRaw == null ? "" : argRaw)).toLowerCase();
               _tasDayStatesAuto = (v == "1" || v == "on" || v == "true" || v == "yes" || v == "enable");
               if(_tasDayStatesAuto) { tasDayStateCaptureCurrentIfNeeded(); }
               return tasDayStateListString();
            }
            if(sub == "" || sub == "list" || sub == "state") { return tasDayStateListString(); }
            if(sub == "capture" || sub == "save")
            {
               if(tasScreenState() != "shop") { return "err|msg=Day state capture requires the shop screen"; }
               var dayC:int = tasDayStateResolveDay(argRaw);
               if(dayC <= 0) { dayC = tasDayStateCurrentShopDay(); }
               if(dayC <= 0) { return "err|msg=No active day to capture"; }
               var psC:ProfileState = ProfileState.instance;
               if(!tasDayStateCapture(dayC, psC)) { return "err|msg=Could not serialize profile for day " + String(dayC); }
               tasDayStateTrimAbove(dayC);
               _tasDayStateLastShopDay = dayC;
               _tasDayStateSkipDay = -1;
               return tasDayStateListString();
            }
            if(sub == "restore" || sub == "rewind" || sub == "load")
            {
               var dayR:int = tasDayStateResolveDay(argRaw);
               if(dayR <= 0) { return "err|msg=Specify a saved day to rewind to"; }
               var keyR:String = tasDayStateKey(dayR);
               if(_tasDayStates[keyR] == null) { return "err|msg=No saved state for day " + String(dayR); }
               _tasDayStateRestorePending = keyR;
               _tasDayStateRestoreDay = dayR;
               _tasDayStateRestoreDone = false;
               _tasDayStateRestoreOk = false;
               _tasDayStateRestoreError = "";
               return "ok|action=savestate|restore=1|pending=" + encodeURIComponent(keyR) + "|day=" + String(dayR) + "|count=" + String(tasDayStateDays().length);
            }
            if(sub == "clear" || sub == "clearall" || sub == "reset")
            {
               var scrClr:String = tasScreenState();
               var dayClr:int = tasDayStateCurrentShopDay();
               tasDayStateClearSnapshotsOnly();
               _tasDayStateRestorePending = "";
               _tasDayStateRestoreDone = false;
               _tasDayStateRestoreOk = false;
               _tasDayStateRestoreError = "";
               if(scrClr == "shop" && dayClr > 0)
               {
                  _tasDayStateLastShopDay = dayClr;
                  _tasDayStateSkipDay = dayClr;
               }
               return tasDayStateListString();
            }
            return "err|msg=Unknown savestate action: " + sub;
         }
         catch(eDsCmd:Error)
         {
            return "err|msg=Day state command exception: " + String(eDsCmd.message);
         }
      }

      private static function tasTutorialAutoTick() : void
      {
         try
         {
            if(_tasUiSeqActive || _tasShopSeqActive) { return; }
            var ps:ProfileState = ProfileState.instance;
            if(ps == null) { return; }
            var phase:String = _tasTutAutoPhase;
            if(phase == "" || phase == "idle")
            {
               if(ps.receivedTutorialGift.value == true) { return; }
               if(tasTutAutoPending() && tasTutFindShop() != null)
               {
                  // Tutorial paid shop already open (e.g. manual click).
                  _tasTutAutoPowerDialog = null;
                  _tasTutAutoChosen = 0;
                  _tasTutAutoTick = 0;
                  _tasTutAutoPhase = "wait_shop";
                  tasTutTrace("shop-detected");
                  return;
               }
               var tb:* = tasTutBoxTarget();
               if(tb == null) { return; }
               // Wait until the TutorialBox frame bounce is ready.
               if(!tasUiPressBounce(tb.btnYes)) { return; }
               _tasTutAutoTick = 0;
               _tasTutAutoResult = "clicked tutorial box";
               _tasTutAutoPhase = "wait_shop";
               tasTutTrace("box-click");
               return;
            }
            if(phase == "done" || phase == "error") { return; }
            _tasTutAutoTick++;
            if(_tasTutAutoTick > 900)
            {
               _tasTutAutoPhase = "error";
               _tasTutAutoResult = "timeout at phase " + phase;
               tasTutTrace("timeout-" + phase);
               return;
            }
            if(phase == "wait_shop")
            {
               var tut:* = tasTutFindShop();
               if(tut == null) { return; }
               var chosen:* = null;
               var chosenIdx:int = 0;
               try
               {
                  var tiles:Array = [tut.btnConsumable1, tut.btnConsumable2, tut.btnConsumable3, tut.btnConsumable4];
                  var ti:int = 0;
                  while(ti < tiles.length)
                  {
                     var tl:* = tiles[ti];
                     if(tl != null && MouseBounce2.isTarget(tl)) { chosen = tl; chosenIdx = ti + 1; break; }
                     ti++;
                  }
               }
               catch(_eTutTiles:Error) { chosen = null; }
               if(chosen == null) { return; }
               if(!tasUiPressBounce(chosen)) { return; }
               _tasTutAutoPowerDialog = null;
               _tasTutAutoChosen = chosenIdx;
               _tasTutAutoTick = 0;
               _tasTutAutoResult = "clicked consumable " + String(chosenIdx);
               _tasTutAutoPhase = "wait_power_dialog";
               tasTutTrace("tile-click-" + String(chosenIdx));
               return;
            }
            if(phase == "wait_power_dialog")
            {
               var pd:* = tasUiFindDialogClass("powerbuydialog");
               if(pd == null) { return; }
               _tasTutAutoPowerDialog = pd;
               if(!tasUiPressBounce(pd.btnOk)) { return; }
               _tasTutAutoTick = 0;
               _tasTutAutoResult = "confirmed first-free PowerBuyDialog";
               _tasTutAutoPhase = "wait_complete_dialog";
               tasTutTrace("power-ok");
               return;
            }
            if(phase == "wait_complete_dialog")
            {
               var cd:* = tasUiFindDialogClass("buycompletedialog");
               if(cd == null) { return; }
               if(!tasUiPressBounce(cd.btnOk)) { return; }
               _tasTutAutoTick = 0;
               _tasTutAutoResult = "confirmed BuyCompleteDialog";
               _tasTutAutoPhase = "wait_return";
               tasTutTrace("complete-ok");
               return;
            }
            if(phase == "wait_return")
            {
               if(tasTutFindShop() != null) { return; }
               if(ps.receivedTutorialGift.value != true) { return; }
               if(tasTutFindProgressScreen() == null) { return; }
               if(tasTutBoxTarget() != null) { return; }
               if(_tasTutAutoTick < 3) { return; }
               _tasTutAutoDone = true;
               _tasTutAutoPhase = "done";
               _tasTutAutoResult = "completed: +25 sardines and first-free consumable bonus";
               tasTutTrace("done@" + String(_tasTutAutoChosen));
               return;
            }
         }
         catch(_eTutAutoTick:Error)
         {
            _tasTutAutoPhase = "error";
            _tasTutAutoResult = "exception: " + String(_eTutAutoTick.message);
         }
      }

      private static function tasUiTrace(param1:String) : void
      {
         if(_tasUiSeqTrace.length < 400)
         {
            _tasUiSeqTrace.push(param1 + "@" + String(_tasUiSeqTick));
         }
      }

      private static function tasUiSeqFinish(param1:String) : void
      {
         if(!_tasUiSeqActive) { return; }
         var sid:String = _tasUiSeqId;
         var traceStr:String = _tasUiSeqTrace.join(";");
         _tasUiSeqActive = false;
         _tasUiSeqPhase = "";
         _tasUiSeqFields = null;
         _tasUiSeqData = null;
         if(_tasUiShiftHeld)
         {
            _tasUiShiftHeld = false;
            try { Input.instance.releaseVirtualKey(16); } catch(_eUiShRel:Error) {}
         }
         try
         {
            if(_tasNativeEnabled)
            {
               tasNativeQueueEvent("shop~" + encodeURIComponent(sid) + "~" + encodeURIComponent(param1) + "~" + encodeURIComponent(traceStr) + "~" + String(int(_tasNativeFrame)));
            }
            else if(ExternalInterface.available)
            {
               ExternalInterface.call("tasSwfShopEvent",sid,param1,traceStr);
            }
         }
         catch(_eUiFin:Error) {}
      }

      private static function tasUiFindLoaded(frag:String) : *
      {
         try
         {
            var f:String = frag.toLowerCase();
            if(ScreenManager.loadedScreens != null)
            {
               var n:int = int(ScreenManager.loadedScreens.length);
               var i:int = 0;
               while(i < n)
               {
                  var sc:* = ScreenManager.loadedScreens[i];
                  if(sc != null && sc.parent != null)
                  {
                     var cn:String = String(getQualifiedClassName(sc)).toLowerCase();
                     if(cn.indexOf(f) >= 0) { return sc; }
                  }
                  i++;
               }
            }
            // PaidShop.show() (used by the My Purchases GoToShopButton)
            // attaches the paid shop directly to Main.mainLayer without
            // registering it in ScreenManager.loadedScreens, so also scan
            // active mainLayer children for live screens.
            var layer:* = Main.mainLayer;
            if(layer != null)
            {
               var ln:int = int(layer.numChildren);
               var li:int = 0;
               while(li < ln)
               {
                  var lc:* = layer.getChildAt(li);
                  if(lc != null && lc.parent != null)
                  {
                     var lcn:String = String(getQualifiedClassName(lc)).toLowerCase();
                     if(lcn.indexOf(f) >= 0) { return lc; }
                  }
                  li++;
               }
            }
         }
         catch(_eUiLoadE:Error) {}
         return null;
      }

      private static function tasUiFindMainMenuChild(childShort:String) : *
      {
         try
         {
            var ctrl:* = tasUiFindLoaded("mainmenucontroller");
            if(ctrl == null) { return null; }
            var cont:DisplayObjectContainer = ctrl as DisplayObjectContainer;
            if(cont == null) { return null; }
            var want:String = childShort.toLowerCase();
            var n:int = int(cont.numChildren);
            var i:int = 0;
            while(i < n)
            {
               var ch:* = cont.getChildAt(i);
               if(ch != null && tasUiShortClass(ch).toLowerCase() == want) { return ch; }
               i++;
            }
         }
         catch(_eUiFindChildE:Error) {}
         return null;
      }

      private static function tasUiFindTitleMenu() : *
      {
         var m:* = tasUiFindMainMenuChild("MainMenu");
         if(m != null)
         {
            try { if(m.btnExtras != null || m.btnPlay != null) { return m; } } catch(_eUiTitleProbeE:Error) {}
         }
         return null;
      }

      private static function tasUiFindExtrasMenu() : *
      {
         var m:* = tasUiFindMainMenuChild("ExtrasMenu");
         if(m != null)
         {
            try { if(m.btnReward != null || m.btnBack != null) { return m; } } catch(_eUiExtrasProbeE:Error) {}
         }
         return null;
      }

      private static function tasUiTitleShadyPenguin() : *
      {
         try
         {
            var m:* = tasUiFindTitleMenu();
            if(m != null && m.btnBlackMarketPopup != null && Boolean(m.btnBlackMarketPopup.visible) && m.btnBlackMarketPopup.parent != null)
            {
               return m.btnBlackMarketPopup;
            }
         }
         catch(_eUiShadyE:Error) {}
         return null;
      }

      private static function tasUiShortClass(param1:*) : String
      {
         try
         {
            var s:String = String(getQualifiedClassName(param1));
            var idx:int = s.indexOf("::");
            return idx >= 0 ? s.substring(idx + 2) : s;
         }
         catch(_eUiShortE:Error) {}
         return "";
      }

      private static function tasUiDialogRawAt(param1:int) : *
      {
         try { return Main.dialogLayer.getChildAt(param1); } catch(_eUiDlgAt:Error) {}
         return null;
      }

      private static function tasUiLatestDialog() : *
      {
         try
         {
            if(Main.dialogLayer == null) { return null; }
            var i:int = int(Main.dialogLayer.numChildren) - 1;
            while(i >= 0)
            {
               var ch:* = Main.dialogLayer.getChildAt(i);
               if(ch != null && ch.parent != null && ch is AbstractBuyDialog) { return ch; }
               i--;
            }
         }
         catch(_eUiDlgE:Error) {}
         return null;
      }

      private static function tasUiFindDialogClass(frag:String) : *
      {
         try
         {
            if(Main.dialogLayer == null) { return null; }
            var f:String = frag.toLowerCase();
            var i:int = int(Main.dialogLayer.numChildren) - 1;
            while(i >= 0)
            {
               var ch:* = Main.dialogLayer.getChildAt(i);
               if(ch != null && ch.parent != null)
               {
                  var cn:String = String(getQualifiedClassName(ch)).toLowerCase();
                  if(cn.indexOf(f) >= 0) { return ch; }
               }
               i--;
            }
         }
         catch(_eUiDlgF:Error) {}
         return null;
      }

      private static function tasUiLatestNonBuyDialog():*
      {
         try
         {
            if(Main.dialogLayer == null) { return null; }
            var i:int = int(Main.dialogLayer.numChildren) - 1;
            while(i >= 0)
            {
               var ch:* = Main.dialogLayer.getChildAt(i);
               if(ch != null && ch.parent != null && !(ch is AbstractBuyDialog)) { return ch; }
               i--;
            }
         }
         catch(_eUiNbd:Error) {}
         return null;
      }

      private static function tasUiPressBounce(target:*) : Boolean
      {
         if(target == null) { return false; }
         try
         {
            return Boolean(MouseBounce2.pressTarget(target as DisplayObject));
         }
         catch(_eUiPressE:Error) {}
         return false;
      }

      private static function tasUiClickDirect(target:*) : void
      {
         if(target == null) { return; }
         try { tasShopSeqClick(target as InteractiveObject,false,false); } catch(_eUiClickE:Error) {}
      }

      private static function tasUiClickDirectOver(target:*) : void
      {
         if(target == null) { return; }
         try
         {
            var io:InteractiveObject = target as InteractiveObject;
            var pt:Point = tasShopSeqObjectCenter(io);
            io.dispatchEvent(tasShopSeqMouseEvent(MouseEvent.MOUSE_OVER,pt.x,pt.y,false,true,0,0));
            io.dispatchEvent(tasShopSeqMouseEvent(MouseEvent.MOUSE_DOWN,pt.x,pt.y,false,true,0,0));
            io.dispatchEvent(tasShopSeqMouseEvent(MouseEvent.MOUSE_UP,pt.x,pt.y,false,true,0,0));
            io.dispatchEvent(tasShopSeqMouseEvent(MouseEvent.CLICK,pt.x,pt.y,false,true,0,0));
         }
         catch(_eUiClickOE:Error) {}
      }

      private static function tasUiCurrentScreen() : String
      {
         if(tasUiFindLoaded("bonusshopengine") != null) { return "bonusshop"; }
         if(tasUiFindLoaded("boosterpackscreen") != null) { return "boosterpack"; }
         if(tasUiFindLoaded("::paidshop") != null) { return "blackmarket"; }
         if(tasUiFindLoaded("purchasescreen") != null) { return "purchases"; }
         try { if(!ShopEngine.instanceIsNull) { return "shop"; } } catch(_eUiScSh:Error) {}
         try { if(EndGameScreen.tasHasInstance()) { return "endgame"; } } catch(_eUiScEg:Error) {}
         return tasScreenState();
      }

      private static function tasUiStateString() : String
      {
         var bonus:* = tasUiFindLoaded("bonusshopengine");
         var paid:* = tasUiFindLoaded("::paidshop");
         var purch:* = tasUiFindLoaded("purchasescreen");
         var boost:* = tasUiFindLoaded("boosterpackscreen");
         var eg:Boolean = false;
         try { eg = EndGameScreen.tasHasInstance(); } catch(_eUiStEg:Error) {}
         var shop:Boolean = false;
         try { shop = !ShopEngine.instanceIsNull; } catch(_eUiStSh:Error) {}
         var scr:String = "other";
         var tutShopUi:* = null;
         try { tutShopUi = tasUiFindLoaded("paidshoptutorial"); } catch(_eUiStTut:Error) {}
         if(tutShopUi != null) { scr = "tutorial"; }
         else if(bonus != null) { scr = "bonusshop"; }
         else if(boost != null) { scr = "boosterpack"; }
         else if(paid != null) { scr = "blackmarket"; }
         else if(purch != null) { scr = "purchases"; }
         else if(shop) { scr = "shop"; }
         else if(eg) { scr = "endgame"; }
         else { scr = tasScreenState(); }
         var dlg:String = "";
         try
         {
            var d:* = tasUiLatestDialog();
            if(d != null) { dlg = tasUiShortClass(d); }
         }
         catch(_eUiStDlg:Error) {}
         var titleM:* = null;
         var extrasM:* = null;
         var shady:* = null;
         try { titleM = tasUiFindTitleMenu(); } catch(_eUiStTitle:Error) {}
         try { extrasM = tasUiFindExtrasMenu(); } catch(_eUiStExtras:Error) {}
         try { shady = tasUiTitleShadyPenguin(); } catch(_eUiStShady:Error) {}
         var monAd:String = "";
         try
         {
            if(shop && ShopEngine.instance.hintScreen != null && ShopEngine.instance.hintScreen.ad != null)
            {
               monAd = String(ShopEngine.instance.hintScreen.ad.id);
            }
         }
         catch(_eUiStAd:Error) {}
         var ps:ProfileState = ProfileState.instance;
         return "ok|action=uistate|screen=" + scr
            + "|bonusShop=" + (bonus != null ? "1" : "0")
            + "|blackMarket=" + (paid != null ? "1" : "0")
            + "|purchases=" + (purch != null ? "1" : "0")
            + "|boosterPack=" + (boost != null ? "1" : "0")
            + "|endGame=" + (eg ? "1" : "0")
            + "|titleMenu=" + (titleM != null ? "1" : "0")
            + "|extrasMenu=" + (extrasM != null ? "1" : "0")
            + "|shadyPenguin=" + (shady != null ? "1" : "0")
            + "|monitorAd=" + encodeURIComponent(monAd)
            + tasTutorialStateSuffix()
            + "|freeStart=" + (FreshStart.isOn ? "1" : "0")
            + "|dialog=" + encodeURIComponent(dlg)
            + "|sardines=" + tasNum(Number(ps.sardines.value))
            + "|bonusPoints=" + tasNum(Number(ps.bonusPoints.value))
            + "|timeAtLastRpEarned=" + String(Number(ps.timeAtLastRpEarned))
            + "|lastSardineEarnedAt=" + String(Number(ps.lastSardineEarnedAt))
            + "|boughtItems=" + (ps.boughtItems.value ? "1" : "0")
            + "|boughtUpgrades=" + (ps.boughtUpgrades.value ? "1" : "0")
            + "|boughtCheats=" + (ps.boughtCheats.value ? "1" : "0")
            + "|boughtTimeWarp=" + (ps.boughtTimeWarp.value ? "1" : "0")
            + "|boughtAutopilot=" + (ps.boughtAutopilot.value ? "1" : "0")
            + "|boughtBundle=" + (ps.boughtBundle.value ? "1" : "0");
      }

      public static function tasUiInputCommand(seqId:String, spec:String) : String
      {
         try
         {
            var sid:String = tasTrim2(String(seqId == null ? "" : seqId));
            var sp:String = String(spec == null ? "" : spec);
            if(sid == "cancel" || sp == "cancel" || sp.indexOf("op=cancel") == 0)
            {
               if(_tasUiSeqActive)
               {
                  var cancelledId:String = _tasUiSeqId;
                  tasUiSeqFinish("err|msg=UI input sequence cancelled");
                  return "ok|action=ui|cancel=1|seq=" + cancelledId;
               }
               return "ok|action=ui|cancel=1|active=0";
            }
            var f:Object = tasShopInputParseSpec(sp);
            var op:String = String(f.op == null ? "" : f.op).toLowerCase();
            if(op == "state") { return tasUiStateString(); }
            if(_tasUiSeqActive) { return "err|msg=UI input sequence already active: " + _tasUiSeqId; }
            if(op == "") { return "err|msg=UI input sequence missing op"; }
            if(op != "openbp" && op != "bpupgrade" && op != "leavebonus" && op != "openbm" && op != "openpurchases" && op != "leavepurchases" && op != "leaveblack" && op != "entercode" && op != "buy" && op != "convert" && op != "bmpack")
            {
               return "err|msg=Unknown UI input op: " + op;
            }
            _tasUiSeqId = sid == "" ? "ui" : sid;
            _tasUiSeqOp = op;
            _tasUiSeqFields = f;
            _tasUiSeqTick = -1;
            _tasUiSeqPhase = "";
            _tasUiSeqPhaseTick = 0;
            _tasUiSeqTrace = [];
            _tasUiSeqData = {
               "startSardines": Number(ProfileState.instance.sardines.value),
               "startBonusPoints": Number(ProfileState.instance.bonusPoints.value),
               "startRewardKeys": int(ProfileState.instance.rewardKeys.length),
               "startUnlockKeys": int(ProfileState.instance.itemUnlockKeys.length),
               "closingDialog": null,
               "closedDialogs": 0,
               "quiet": 0
            };
            _tasUiSeqActive = true;
            return "ok|action=ui|seq=" + _tasUiSeqId + "|started=1|op=" + op;
         }
         catch(_eUiStartE:Error)
         {
            return "err|msg=UI input start exception: " + String(_eUiStartE.message);
         }
      }

      private static function tasUiSeqFrameTick() : void
      {
         if(!_tasUiSeqActive) { return; }
         _tasUiSeqTick++;
         try
         {
            if(_tasUiSeqOp == "openbp") { tasUiTickOpenBp(); return; }
            if(_tasUiSeqOp == "bpupgrade") { tasUiTickBpUpgrade(); return; }
            if(_tasUiSeqOp == "leavebonus") { tasUiTickLeaveBonus(); return; }
            if(_tasUiSeqOp == "openbm") { tasUiTickOpenBm(); return; }
            if(_tasUiSeqOp == "openpurchases") { tasUiTickOpenPurchases(); return; }
            if(_tasUiSeqOp == "leavepurchases") { tasUiTickLeavePurchases(); return; }
            if(_tasUiSeqOp == "leaveblack") { tasUiTickLeaveBlack(); return; }
            if(_tasUiSeqOp == "entercode") { tasUiTickEnterCode(); return; }
            if(_tasUiSeqOp == "buy" || _tasUiSeqOp == "convert") { tasUiTickBuy(); return; }
            if(_tasUiSeqOp == "bmpack") { tasUiTickBmPack(); return; }
            tasUiSeqFinish("err|msg=Unknown UI input op: " + _tasUiSeqOp);
         }
         catch(_eUiTickE:Error)
         {
            if(_tasUiSeqActive)
            {
               tasUiSeqFinish("err|msg=UI input sequence exception (" + _tasUiSeqOp + "): " + String(_eUiTickE.message));
            }
         }
      }

      // ---- open bp shop --------------------------------------------------
      private static function tasUiTickOpenBp() : void
      {
         if(_tasUiSeqPhase == "")
         {
            var bonus0:* = tasUiFindLoaded("bonusshopengine");
            if(bonus0 != null)
            {
               tasUiSeqFinish("ok|action=openbp|already=1|screen=bonusshop|ticks=" + String(_tasUiSeqTick));
               return;
            }
            var se:ShopEngine = null;
            try { if(!ShopEngine.instanceIsNull) { se = ShopEngine.instance; } } catch(_eOpenBpSe:Error) {}
            if(se == null || se.menuScreen == null || se.menuScreen.btnBonusShop == null)
            {
               tasUiSeqFinish("err|msg=Open bonus shop requires the shop menu screen (run after START)");
               return;
            }
            tasShopSeqClick(se.menuScreen.btnBonusShop,false,false);
            tasUiTrace("bonus shop button click");
            _tasUiSeqPhase = "wait";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "wait")
         {
            _tasUiSeqPhaseTick++;
            var bonus:* = tasUiFindLoaded("bonusshopengine");
            if(bonus != null)
            {
               var gy:Number = Number(bonus.glassBoard.y);
               var prev:Number = Number(_tasUiSeqData.lastGlassY);
               if(!isNaN(prev) && Math.abs(gy - prev) < 0.01)
               {
                  tasUiSeqFinish("ok|action=openbp|already=0|screen=bonusshop|ticks=" + String(_tasUiSeqTick));
                  return;
               }
               _tasUiSeqData.lastGlassY = gy;
            }
            if(_tasUiSeqPhaseTick > 300)
            {
               tasUiSeqFinish("err|msg=Open bonus shop timed out");
            }
         }
      }

      // ---- upgrade x y (bonus shop) --------------------------------------
      private static function tasUiFindBonusSlot(bonus:*, spec:String) : *
      {
         var want:String = tasNormName(spec);
         if(want == "") { return null; }
         var slots:* = null;
         try { slots = bonus.slots; } catch(_eFbsE:Error) { slots = null; }
         if(slots == null) { return null; }
         var best:* = null;
         var bestCount:int = 0;
         var i:int = 0;
         while(i < int(slots.length))
         {
            var sl:* = slots[i];
            i++;
            if(sl == null) { continue; }
            var it:* = null;
            try { it = sl.item; } catch(_eFbsIt:Error) { it = null; }
            if(it == null) { continue; }
            var idn:String = tasNormName(String(it.id));
            var nm:String = tasNormName(String(it.name));
            var shortId:String = idn.indexOf("bonus") == 0 ? idn.substring(5) : idn;
            if(nm == want || idn == want || shortId == want) { return sl; }
            if(nm.indexOf(want) >= 0 || idn.indexOf(want) >= 0 || shortId.indexOf(want) >= 0)
            {
               best = sl;
               bestCount++;
            }
         }
         return bestCount == 1 ? best : null;
      }

      private static function tasUiFindBonusBar(bonus:*) : *
      {
         try
         {
            var n:int = int(bonus.numChildren);
            var i:int = 0;
            while(i < n)
            {
               var ch:* = bonus.getChildAt(i);
               if(ch is BonusUpgradeBar) { return ch; }
               i++;
            }
         }
         catch(_eFbarE:Error) {}
         return null;
      }

      private static function tasUiBpResult(param1:String, stopped:String) : String
      {
         var d:Object = _tasUiSeqData;
         var it:* = d.item;
         var up:int = int(it.level) - int(d.startLevel);
         var nowBp:Number = Number(ProfileState.instance.bonusPoints.value);
         return "ok|action=" + param1
            + "|slot=" + String(it.id)
            + "|name=" + encodeURIComponent(String(it.name))
            + "|upgraded=" + String(up)
            + "|level=" + String(it.level)
            + "|maxLevel=" + String(it.maxLevel)
            + "|cost=" + tasNum(Number(d.startBonusPoints) - nowBp)
            + "|bp=" + tasNum(nowBp)
            + "|stopped=" + stopped
            + "|ticks=" + String(_tasUiSeqTick);
      }

      private static function tasUiTickBpUpgrade() : void
      {
         var d:Object = _tasUiSeqData;
         if(_tasUiSeqPhase == "")
         {
            var bonus:* = tasUiFindLoaded("bonusshopengine");
            if(bonus == null)
            {
               tasUiSeqFinish("err|msg=Bonus shop is not open (run 'open bp shop' first)");
               return;
            }
            var slotArg:String = String(_tasUiSeqFields.slot == null ? "" : _tasUiSeqFields.slot);
            var slot:* = tasUiFindBonusSlot(bonus,slotArg);
            if(slot == null)
            {
               tasUiSeqFinish("err|msg=Unknown bonus shop slot: " + slotArg + " (use the bonus shop item name or id, e.g. 'upgrade boost income max')");
               return;
            }
            var it:* = slot.item;
            d.slotObj = slot;
            d.item = it;
            d.startLevel = int(it.level);
            d.startBonusPoints = Number(ProfileState.instance.bonusPoints.value);
            var amtRaw:String = tasTrim2(String(_tasUiSeqFields.amount == null ? "" : _tasUiSeqFields.amount)).toLowerCase();
            var isMax:Boolean = amtRaw == "" || amtRaw == "max" || amtRaw == "full" || amtRaw == "all";
            if(isMax)
            {
               d.maxMode = true;
               d.targetAmount = 0;
            }
            else
            {
               var amtNum:Number = Number(amtRaw);
               if(isNaN(amtNum) || amtNum <= 0 || Math.floor(amtNum) != amtNum)
               {
                  tasUiSeqFinish("err|msg=Bad upgrade amount for " + String(it.name) + ": " + amtRaw + " (use a positive whole number or max)");
                  return;
               }
               d.maxMode = false;
               d.targetAmount = Math.min(9999,int(amtNum));
            }
            if(it.isMaxed)
            {
               d.startBonusPoints = Number(ProfileState.instance.bonusPoints.value);
               tasUiSeqFinish(tasUiBpResult("bpupgrade","maxed"));
               return;
            }
            tasShopSeqClick(slot as InteractiveObject,false,false);
            tasUiTrace("slot click");
            _tasUiSeqPhase = "wait_bar";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "wait_bar")
         {
            _tasUiSeqPhaseTick++;
            var bonus2:* = tasUiFindLoaded("bonusshopengine");
            if(bonus2 == null)
            {
               tasUiSeqFinish("err|msg=Bonus shop closed unexpectedly");
               return;
            }
            var bar:* = tasUiFindBonusBar(bonus2);
            if(bar == null)
            {
               if(_tasUiSeqPhaseTick > 90) { tasUiSeqFinish("err|msg=Bonus shop upgrade bar did not open"); }
               return;
            }
            var shown:Boolean = false;
            try { shown = Boolean(bar.shown); } catch(_eBpShown:Error) { shown = false; }
            if(!shown)
            {
               if(_tasUiSeqPhaseTick > 160) { tasUiSeqFinish("err|msg=Bonus shop upgrade bar did not show"); }
               return;
            }
            if(_tasUiSeqPhaseTick < 2) { return; }
            d.bar = bar;
            d.clicksDone = 0;
            _tasUiSeqPhase = "act";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "act")
         {
            var it2:* = d.item;
            var bar2:* = d.bar;
            if(it2 == null || bar2 == null)
            {
               tasUiSeqFinish("err|msg=Bonus shop upgrade state unavailable");
               return;
            }
            if(d.maxMode == true)
            {
               if(it2.isMaxed) { tasUiSeqFinish(tasUiBpResult("bpupgrade","maxed")); return; }
               var bpNowM:Number = Number(ProfileState.instance.bonusPoints.value);
               var costM:Number = Number(it2.getCostAt(1));
               var freeM:Boolean = int(it2.bonusUnlockedLevel) > int(it2.level);
               if(freeM) { costM = 0; }
               if(!freeM && costM > bpNowM)
               {
                  tasUiSeqFinish(tasUiBpResult("bpupgrade","max_affordable"));
                  return;
               }
               var plusM:* = null;
               try { plusM = bar2.tasGetPlusButton(); } catch(_eBpPlusM:Error) { plusM = null; }
               if(plusM == null) { tasUiSeqFinish("err|msg=Bonus shop plus button missing"); return; }
               var wasShiftM:Boolean = false;
               try { wasShiftM = Boolean(Input.instance.isKeyDown(16)); } catch(_eBpShM:Error) { wasShiftM = false; }
               if(!wasShiftM)
               {
                  try { Input.instance.pressVirtualKey(16); } catch(_eBpShM2:Error) {}
                  _tasUiShiftHeld = true;
               }
               tasShopSeqClick(plusM as InteractiveObject,false,false);
               tasUiTrace("shift+plus click");
               if(!wasShiftM && _tasUiShiftHeld)
               {
                  _tasUiShiftHeld = false;
                  try { Input.instance.releaseVirtualKey(16); } catch(_eBpShM3:Error) {}
               }
               var stopM:String = it2.isMaxed ? "maxed" : "max_affordable";
               tasUiSeqFinish(tasUiBpResult("bpupgrade",stopM));
               return;
            }
            if(int(d.clicksDone) >= int(d.targetAmount))
            {
               tasUiSeqFinish(tasUiBpResult("bpupgrade","requested"));
               return;
            }
            if(it2.isMaxed)
            {
               tasUiSeqFinish(tasUiBpResult("bpupgrade","maxed"));
               return;
            }
            var bpNowN:Number = Number(ProfileState.instance.bonusPoints.value);
            var costN:Number = Number(it2.getCostAt(1));
            var freeN:Boolean = int(it2.bonusUnlockedLevel) > int(it2.level);
            if(freeN) { costN = 0; }
            if(!freeN && costN > bpNowN)
            {
               tasUiSeqFinish("err|msg=Not enough BP to upgrade " + String(it2.name) + " after " + String(int(d.clicksDone)) + " level(s): need " + tasNum(costN) + " BP, have " + tasNum(bpNowN) + " BP");
               return;
            }
            var plusN:* = null;
            try { plusN = bar2.tasGetPlusButton(); } catch(_eBpPlusN:Error) { plusN = null; }
            if(plusN == null) { tasUiSeqFinish("err|msg=Bonus shop plus button missing"); return; }
            tasShopSeqClick(plusN as InteractiveObject,false,false);
            d.clicksDone = int(d.clicksDone) + 1;
            tasUiTrace("plus click");
            if(int(d.clicksDone) >= int(d.targetAmount))
            {
               tasUiSeqFinish(tasUiBpResult("bpupgrade","requested"));
            }
            return;
         }
      }

      // ---- leave bonus shop ----------------------------------------------
      private static function tasUiTickLeaveBonus() : void
      {
         var d:Object = _tasUiSeqData;
         if(_tasUiSeqPhase == "")
         {
            var bonus:* = tasUiFindLoaded("bonusshopengine");
            if(bonus == null)
            {
               if(tasUiCurrentScreen() == "shop") { tasUiSeqFinish("ok|action=leavebonus|already=1|screen=shop|ticks=" + String(_tasUiSeqTick)); return; }
               tasUiSeqFinish("err|msg=Bonus shop is not open");
               return;
            }
            var board:* = null;
            var btn:* = null;
            try { board = bonus.glassBoard; btn = board.btnBack; } catch(_eLbBtnE:Error) { btn = null; }
            if(btn == null) { tasUiSeqFinish("err|msg=Bonus shop back button missing"); return; }
            tasShopSeqClick(btn as InteractiveObject,false,false);
            tasUiTrace("back click");
            _tasUiSeqPhase = "wait";
            _tasUiSeqPhaseTick = 0;
            d.leftSeen = false;
            return;
         }
         if(_tasUiSeqPhase == "wait")
         {
            _tasUiSeqPhaseTick++;
            var bonus2:* = tasUiFindLoaded("bonusshopengine");
            if(bonus2 == null)
            {
               if(d.leftSeen != true) { d.leftSeen = true; return; }
               var scr:String = tasUiCurrentScreen();
               if(scr == "shop" || scr == "menu" || scr == "bonusshop" || scr == "other")
               {
                  if(scr == "other")
                  {
                     if(_tasUiSeqPhaseTick < 3) { return; }
                  }
                  tasUiSeqFinish("ok|action=leavebonus|already=0|screen=" + scr + "|ticks=" + String(_tasUiSeqTick));
                  return;
               }
            }
            if(_tasUiSeqPhaseTick > 300) { tasUiSeqFinish("err|msg=Leave bonus shop timed out"); }
         }
      }

      private static function tasUiFindSaleAd(adId:String) : Object
      {
         try
         {
            var ads:Array = BlackMarketAds.forSale();
            var i:int = 0;
            while(i < int(ads.length))
            {
               var ad:Object = ads[i];
               if(ad != null && String(ad.id) == adId) { return ad; }
               i++;
            }
         }
         catch(_eFindSaleAd:Error) {}
         return null;
      }

      private static function tasUiAdOfferDialogClass(adId:String) : String
      {
         if(adId == "items") { return "buyitemsdialog"; }
         if(adId == "upgrades") { return "buyupgradesdialog"; }
         if(adId == "cheats" || adId == "autopilot") { return "buycheatsdialog"; }
         if(adId == "time-warp") { return "buytimedialog"; }
         if(adId == "bundle") { return "buybundledialog"; }
         if(adId == "power-pack" || adId == "booster") { return "buyboosterdialog"; }
         if(adId == "power1" || adId == "power2" || adId == "power3" || adId == "power4") { return "powerbuydialog"; }
         if(adId == "bonus-points") { return "buybpdialog"; }
         return "";
      }

      // ---- open black market -----------------------------------------------
      // Supports: shop monitor/hint ad click; My Purchases GoToShop button;
      // title-screen shady penguin (only when actually visible) or Extras tab
      // -> purchase/rewards (My Purchases) -> GoToShop button; ExtrasMenu direct.
      // Shop monitor ads: a plain "Visit the black market!" ad goes straight to
      // PaidShop. A specific-item ad opens that item's purchase popup after
      // PaidShop loads; openbm rejects/declines the popup as soon as it appears
      // (Cancel click) and finishes in the Black Market. Exception: when JS
      // passes buyAd=<ad id> (next planner line is buy <advertisable item> and
      // Force RNG is checked), openbm forces the monitor's ad to that item via
      // ShopHintScreen.showAd, clicks the monitor, waits for the expected offer
      // popup and finishes with offerOpen=1 so the next buy line confirms the
      // popup directly (via ad popup path, no tile scrolling/clicking).
      private static function tasUiTickOpenBm() : void
      {
         var d:Object = _tasUiSeqData;
         if(_tasUiSeqPhase == "")
         {
            var paid0:* = tasUiFindLoaded("::paidshop");
            if(paid0 != null)
            {
               tasUiSeqFinish("ok|action=openbm|already=1|screen=blackmarket|ticks=" + String(_tasUiSeqTick));
               return;
            }
            // 1) Normal shop screen: click the shop monitor/hint ad.
            var se:ShopEngine = null;
            try { if(!ShopEngine.instanceIsNull) { se = ShopEngine.instance; } } catch(_eObmSe:Error) {}
            if(se != null && se.hintScreen != null && se.hintScreen.fpBar != null)
            {
               var curAdId:String = BlackMarketAds.PLAIN;
               try
               {
                  if(se.hintScreen.ad != null && se.hintScreen.ad.id != null) { curAdId = String(se.hintScreen.ad.id); }
               }
               catch(_eCurAdId:Error) {}
               d.adId = curAdId;
               d.forcedAd = "";
               d.offerOpen = false;
               d.offerClass = "";
               var wantAd:String = tasTrim2(String(_tasUiSeqFields.buyAd == null ? "" : _tasUiSeqFields.buyAd));
               if(wantAd != "")
               {
                  var saleAd:Object = tasUiFindSaleAd(wantAd);
                  if(saleAd != null)
                  {
                     try
                     {
                        se.hintScreen.showAd(saleAd);
                        d.adId = wantAd;
                        d.forcedAd = wantAd;
                        tasUiTrace("force ad " + wantAd);
                     }
                     catch(_eForceAd:Error) { d.forcedAd = ""; }
                  }
               }
               if(!tasUiPressBounce(se.hintScreen.fpBar))
               {
                  tasUiSeqFinish("err|msg=Shop monitor (black market ad) is not clickable here");
                  return;
               }
               d.source = "shop-monitor";
               tasUiTrace("monitor click");
               _tasUiSeqPhase = "wait_paid";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            // 2) My Purchases screen: its GoToShop button opens the paid shop.
            var purch:* = tasUiFindLoaded("purchasescreen");
            if(purch != null)
            {
               var shopBtn:* = null;
               try { if(purch.sidebar != null) { shopBtn = purch.sidebar.btnShop; } } catch(_eObmPs:Error) { shopBtn = null; }
               if(shopBtn == null || !tasUiPressBounce(shopBtn))
               {
                  tasUiSeqFinish("err|msg=Black Market button is not available on My Purchases");
                  return;
               }
               d.source = "my-purchases";
               tasUiTrace("my purchases black market button click");
               _tasUiSeqPhase = "wait_paid";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            // 3) Title screen: click the shady penguin bottom-left only when it
            // is actually visible; otherwise go through Extras -> My Purchases.
            var menu:* = tasUiFindTitleMenu();
            if(menu != null)
            {
               var shady:* = tasUiTitleShadyPenguin();
               if(shady != null && tasUiPressBounce(shady))
               {
                  d.source = "title-shady-penguin";
                  tasUiTrace("title shady penguin click");
                  _tasUiSeqPhase = "wait_paid";
                  _tasUiSeqPhaseTick = 0;
                  return;
               }
               if(!tasUiPressBounce(menu.btnExtras))
               {
                  tasUiSeqFinish("err|msg=Open black market requires the shop screen, a title-screen Extras tab/shady penguin, or My Purchases");
                  return;
               }
               d.source = "title-extras";
               tasUiTrace("title extras click");
               _tasUiSeqPhase = "wait_extras";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            // 4) Already on the Extras menu (e.g. called mid-transition).
            var extras0:* = tasUiFindExtrasMenu();
            if(extras0 != null)
            {
               if(extras0.btnReward == null)
               {
                  tasUiSeqFinish("err|msg=Extras purchase/rewards button is not available");
                  return;
               }
               tasUiClickDirect(extras0.btnReward);
               d.source = "extras";
               tasUiTrace("extras rewards click");
               _tasUiSeqPhase = "wait_purchases";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            tasUiSeqFinish("err|msg=Open black market requires the shop screen, title screen (shady penguin/Extras) or My Purchases");
            return;
         }
         if(_tasUiSeqPhase == "wait_extras")
         {
            _tasUiSeqPhaseTick++;
            var ex:* = tasUiFindExtrasMenu();
            if(ex != null)
            {
               if(ex.btnReward == null)
               {
                  tasUiSeqFinish("err|msg=Extras purchase/rewards button is not available");
                  return;
               }
               tasUiClickDirect(ex.btnReward);
               tasUiTrace("extras rewards click");
               _tasUiSeqPhase = "wait_purchases";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            if(_tasUiSeqPhaseTick > 300) { tasUiSeqFinish("err|msg=Extras menu did not open"); }
            return;
         }
         if(_tasUiSeqPhase == "wait_purchases")
         {
            _tasUiSeqPhaseTick++;
            var purchW:* = tasUiFindLoaded("purchasescreen");
            if(purchW != null)
            {
               var shopBtnW:* = null;
               try { if(purchW.sidebar != null) { shopBtnW = purchW.sidebar.btnShop; } } catch(_eObmPsW:Error) { shopBtnW = null; }
               if(shopBtnW == null || !tasUiPressBounce(shopBtnW))
               {
                  tasUiSeqFinish("err|msg=Black Market button is not available on My Purchases");
                  return;
               }
               tasUiTrace("my purchases black market button click");
               _tasUiSeqPhase = "wait_paid";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            if(_tasUiSeqPhaseTick > 300) { tasUiSeqFinish("err|msg=My Purchases did not open from Extras"); }
            return;
         }
         if(_tasUiSeqPhase == "wait_paid")
         {
            _tasUiSeqPhaseTick++;
            var paid:* = tasUiFindLoaded("::paidshop");
            if(paid != null)
            {
               if(d.forcedAd != null && String(d.forcedAd) != "")
               {
                  _tasUiSeqPhase = "wait_offer";
                  _tasUiSeqPhaseTick = 0;
                  return;
               }
               // Non-forced offer popup: decline it as soon as it exists.
               var dlgNow:* = tasUiLatestDialog();
               if(dlgNow != null)
               {
                  d.offerClass = tasUiShortClass(dlgNow);
                  if(tasUiPressBounce(dlgNow.btnCancel))
                  {
                     d.closingDialog = dlgNow;
                     d.closedDialogs = int(d.closedDialogs) + 1;
                     tasUiTrace("offer reject click");
                     _tasUiSeqPhase = "clean_offer_close";
                     _tasUiSeqPhaseTick = 0;
                     return;
                  }
                  if(tasUiPressBounce(dlgNow.btnOk))
                  {
                     d.closingDialog = dlgNow;
                     d.closedDialogs = int(d.closedDialogs) + 1;
                     tasUiTrace("offer ok click");
                     _tasUiSeqPhase = "clean_offer_close";
                     _tasUiSeqPhaseTick = 0;
                     return;
                  }
               }
               _tasUiSeqPhase = "clean_offer";
               _tasUiSeqPhaseTick = 0;
               d.quiet = 0;
               return;
            }
            if(_tasUiSeqPhaseTick > 300) { tasUiSeqFinish("err|msg=Open black market timed out"); }
            return;
         }
         if(_tasUiSeqPhase == "wait_offer")
         {
            _tasUiSeqPhaseTick++;
            var paidO:* = tasUiFindLoaded("::paidshop");
            if(paidO != null)
            {
               var dlgO:* = tasUiLatestDialog();
               if(dlgO != null)
               {
                  var clsO:String = tasUiShortClass(dlgO);
                  var expClsO:String = tasUiAdOfferDialogClass(String(d.forcedAd));
                  if(expClsO != "" && clsO.toLowerCase() != expClsO.toLowerCase())
                  {
                     tasUiSeqFinish("err|msg=Forced advertised offer opened unexpected dialog " + clsO + " (expected " + expClsO + " for ad " + String(d.forcedAd) + ")");
                     return;
                  }
                  d.offerClass = clsO;
                  d.offerOpen = true;
                  tasUiTrace("offer popup found " + clsO);
                  tasUiSeqFinish("ok|action=openbm|already=0|screen=blackmarket|from=" + encodeURIComponent(String(d.source == null ? "" : d.source))
                     + "|ad=" + encodeURIComponent(String(d.adId == null ? "" : d.adId))
                     + "|forcedAd=" + encodeURIComponent(String(d.forcedAd))
                     + "|offerOpen=1|popup=" + encodeURIComponent(clsO)
                     + "|ticks=" + String(_tasUiSeqTick));
                  return;
               }
            }
            if(_tasUiSeqPhaseTick > 300) { tasUiSeqFinish("err|msg=Forced advertised offer popup did not open for ad " + String(d.forcedAd)); }
            return;
         }
         if(_tasUiSeqPhase == "clean_offer" || _tasUiSeqPhase == "clean_offer_close")
         {
            if(_tasUiSeqPhase == "clean_offer_close")
            {
               _tasUiSeqPhaseTick++;
               if(d.closingDialog != null && d.closingDialog.parent != null)
               {
                  if(_tasUiSeqPhaseTick > 180) { tasUiSeqFinish("err|msg=Black market offer dialog would not close"); }
                  return;
               }
               d.closingDialog = null;
               _tasUiSeqPhase = "quiet";
               d.quiet = 0;
               return;
            }
            _tasUiSeqPhaseTick++;
            var dlg:* = tasUiLatestDialog();
            if(dlg != null)
            {
               d.offerClass = tasUiShortClass(dlg);
               if(tasUiPressBounce(dlg.btnCancel))
               {
                  d.closingDialog = dlg;
                  d.closedDialogs = int(d.closedDialogs) + 1;
                  tasUiTrace("offer reject click");
                  _tasUiSeqPhase = "clean_offer_close";
                  _tasUiSeqPhaseTick = 0;
                  return;
               }
               if(tasUiPressBounce(dlg.btnOk))
               {
                  d.closingDialog = dlg;
                  d.closedDialogs = int(d.closedDialogs) + 1;
                  tasUiTrace("offer ok click");
                  _tasUiSeqPhase = "clean_offer_close";
                  _tasUiSeqPhaseTick = 0;
                  return;
               }
            }
            if(_tasUiSeqPhaseTick >= 3)
            {
               _tasUiSeqPhase = "quiet";
               d.quiet = 0;
            }
            return;
         }
         if(_tasUiSeqPhase == "quiet")
         {
            var paidQ:* = tasUiFindLoaded("::paidshop");
            if(paidQ == null) { tasUiSeqFinish("err|msg=Black market closed unexpectedly"); return; }
            var dlgQ:* = tasUiLatestDialog();
            if(dlgQ != null)
            {
               if(tasUiPressBounce(dlgQ.btnCancel) || tasUiPressBounce(dlgQ.btnOk))
               {
                  d.offerClass = tasUiShortClass(dlgQ);
                  d.closingDialog = dlgQ;
                  d.closedDialogs = int(d.closedDialogs) + 1;
                  tasUiTrace("offer reject click");
                  _tasUiSeqPhase = "clean_offer_close";
                  _tasUiSeqPhaseTick = 0;
                  return;
               }
               return;
            }
            d.quiet = int(d.quiet) + 1;
            if(int(d.quiet) >= 2)
            {
               var rejCls:String = String(d.offerClass == null ? "" : d.offerClass);
               tasUiSeqFinish("ok|action=openbm|already=0|screen=blackmarket|from=" + encodeURIComponent(String(d.source == null ? "" : d.source))
                  + "|ad=" + encodeURIComponent(String(d.adId == null ? "" : d.adId))
                  + "|offerRejected=" + (rejCls != "" ? "1" : "0")
                  + "|rejectedOffer=" + encodeURIComponent(rejCls)
                  + "|closedOffer=" + encodeURIComponent(rejCls)
                  + "|ticks=" + String(_tasUiSeqTick));
            }
         }
      }

      // ---- open my purchases ----------------------------------------------
      // Supports: Black Market My Purchases button; title screen Extras tab ->
      // Extras purchase/rewards button -> PurchaseScreen; ExtrasMenu direct.
      private static function tasUiTickOpenPurchases() : void
      {
         var d:Object = _tasUiSeqData;
         if(_tasUiSeqPhase == "")
         {
            var purch0:* = tasUiFindLoaded("purchasescreen");
            if(purch0 != null)
            {
               tasUiSeqFinish("ok|action=openpurchases|already=1|screen=purchases|ticks=" + String(_tasUiSeqTick));
               return;
            }
            var paid:* = tasUiFindLoaded("::paidshop");
            if(paid != null)
            {
               if(!tasUiPressBounce(paid.btnMyPurchases))
               {
                  tasUiSeqFinish("err|msg=My Purchases button is not available");
                  return;
               }
               d.source = "blackmarket";
               tasUiTrace("my purchases click");
               _tasUiSeqPhase = "wait";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            var extras:* = tasUiFindExtrasMenu();
            if(extras != null)
            {
               if(extras.btnReward == null)
               {
                  tasUiSeqFinish("err|msg=Extras purchase/rewards button is not available");
                  return;
               }
               tasUiClickDirect(extras.btnReward);
               d.source = "extras";
               tasUiTrace("extras rewards click");
               _tasUiSeqPhase = "wait";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            var menu:* = tasUiFindTitleMenu();
            if(menu != null)
            {
               if(!tasUiPressBounce(menu.btnExtras))
               {
                  tasUiSeqFinish("err|msg=Extras button is not available on the title screen");
                  return;
               }
               d.source = "title-extras";
               tasUiTrace("title extras click");
               _tasUiSeqPhase = "wait_extras";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            tasUiSeqFinish("err|msg=Open My Purchases requires the title screen (Extras tab) or an open Black Market");
            return;
         }
         if(_tasUiSeqPhase == "wait_extras")
         {
            _tasUiSeqPhaseTick++;
            var ex:* = tasUiFindExtrasMenu();
            if(ex != null)
            {
               if(ex.btnReward == null)
               {
                  tasUiSeqFinish("err|msg=Extras purchase/rewards button is not available");
                  return;
               }
               tasUiClickDirect(ex.btnReward);
               tasUiTrace("extras rewards click");
               _tasUiSeqPhase = "wait";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            if(_tasUiSeqPhaseTick > 300) { tasUiSeqFinish("err|msg=Extras menu did not open"); }
            return;
         }
         if(_tasUiSeqPhase == "wait")
         {
            _tasUiSeqPhaseTick++;
            var purch:* = tasUiFindLoaded("purchasescreen");
            if(purch != null)
            {
               if(_tasUiSeqPhaseTick < 2) { return; }
               tasUiSeqFinish("ok|action=openpurchases|already=0|screen=purchases|from=" + encodeURIComponent(String(d.source == null ? "" : d.source)) + "|ticks=" + String(_tasUiSeqTick));
               return;
            }
            if(_tasUiSeqPhaseTick > 300) { tasUiSeqFinish("err|msg=Open My Purchases timed out"); }
         }
      }

      // ---- leave my purchases / leave black market -----------------------
      private static function tasUiTickLeavePurchases() : void
      {
         var d:Object = _tasUiSeqData;
         if(_tasUiSeqPhase == "")
         {
            var purch:* = tasUiFindLoaded("purchasescreen");
            if(purch == null) { tasUiSeqFinish("err|msg=My Purchases screen is not open"); return; }
            if(!tasUiPressBounce(purch.btnDone))
            {
               tasUiSeqFinish("err|msg=My Purchases Done button is not available");
               return;
            }
            tasUiTrace("done click");
            _tasUiSeqPhase = "wait";
            _tasUiSeqPhaseTick = 0;
            d.leftSeen = false;
            return;
         }
         if(_tasUiSeqPhase == "wait")
         {
            _tasUiSeqPhaseTick++;
            var purch2:* = tasUiFindLoaded("purchasescreen");
            if(purch2 == null)
            {
               if(d.leftSeen != true) { d.leftSeen = true; return; }
               var scr:String = tasUiCurrentScreen();
               if(scr == "other" && _tasUiSeqPhaseTick < 4) { return; }
               tasUiSeqFinish("ok|action=leavepurchases|screen=" + scr + "|ticks=" + String(_tasUiSeqTick));
               return;
            }
            if(_tasUiSeqPhaseTick > 300) { tasUiSeqFinish("err|msg=Leave My Purchases timed out"); }
         }
      }

      private static function tasUiTickLeaveBlack() : void
      {
         var d:Object = _tasUiSeqData;
         if(_tasUiSeqPhase == "")
         {
            var paid:* = tasUiFindLoaded("::paidshop");
            if(paid == null)
            {
               var scr0:String = tasUiCurrentScreen();
               if(scr0 == "shop" || scr0 == "menu") { tasUiSeqFinish("ok|action=leaveblack|already=1|screen=" + scr0 + "|ticks=" + String(_tasUiSeqTick)); return; }
               tasUiSeqFinish("err|msg=Black market is not open");
               return;
            }
            if(tasUiLatestDialog() != null)
            {
               tasUiSeqFinish("err|msg=A black market dialog is open; close it before leaving");
               return;
            }
            if(!tasUiPressBounce(paid.btnDone))
            {
               tasUiSeqFinish("err|msg=Black market Done button is not available");
               return;
            }
            tasUiTrace("done click");
            _tasUiSeqPhase = "wait";
            _tasUiSeqPhaseTick = 0;
            d.leftSeen = false;
            return;
         }
         if(_tasUiSeqPhase == "wait")
         {
            _tasUiSeqPhaseTick++;
            var paid2:* = tasUiFindLoaded("::paidshop");
            if(paid2 == null)
            {
               if(d.leftSeen != true) { d.leftSeen = true; return; }
               var scr:String = tasUiCurrentScreen();
               if(scr == "other" && _tasUiSeqPhaseTick < 4) { return; }
               tasUiSeqFinish("ok|action=leaveblack|screen=" + scr + "|ticks=" + String(_tasUiSeqTick));
               return;
            }
            if(_tasUiSeqPhaseTick > 300) { tasUiSeqFinish("err|msg=Leave black market timed out"); }
         }
      }

      // ---- enter code: x (My Purchases sidebar) --------------------------
      private static function tasUiTickEnterCode() : void
      {
         var d:Object = _tasUiSeqData;
         if(_tasUiSeqPhase == "")
         {
            if(FreshStart.isOn)
            {
               tasUiSeqFinish("err|msg=enter code is not supported in --fresh (FreshStart temporary profile) mode");
               return;
            }
            var code:String = String(_tasUiSeqFields.code == null ? "" : _tasUiSeqFields.code);
            code = tasTrim2(code);
            if(code == "")
            {
               tasUiSeqFinish("err|msg=enter code needs a code: enter code: <code>");
               return;
            }
            if(tasUiFindDialogClass("entercodebox") != null || tasUiFindDialogClass("coderesultbox") != null || tasUiLatestDialog() != null)
            {
               tasUiSeqFinish("err|msg=A code or purchase dialog is already open");
               return;
            }
            var btnCode:* = null;
            var codeSource:String = "";
            var purch:* = tasUiFindLoaded("purchasescreen");
            if(purch != null)
            {
               try { btnCode = purch.sidebar.btnCode; } catch(_eEcBtn:Error) { btnCode = null; }
               codeSource = "purchases";
               if(btnCode == null || !tasUiPressBounce(btnCode))
               {
                  tasUiSeqFinish("err|msg=Enter Code button is not available on My Purchases");
                  return;
               }
            }
            else
            {
               var extrasC:* = tasUiFindExtrasMenu();
               if(extrasC != null)
               {
                  try { btnCode = extrasC.btnCode; } catch(_eEcExtrasBtn:Error) { btnCode = null; }
                  codeSource = "extras";
                  if(btnCode == null)
                  {
                     tasUiSeqFinish("err|msg=Enter Code button is not available on the Extras menu");
                     return;
                  }
                  tasUiClickDirect(btnCode);
               }
               else
               {
                  var menuC:* = tasUiFindTitleMenu();
                  if(menuC == null)
                  {
                     tasUiSeqFinish("err|msg=Enter Code button is not available (open the title screen or My Purchases)");
                     return;
                  }
                  try { btnCode = menuC.btnBlackMarket; } catch(_eEcTitleBtn:Error) { btnCode = null; }
                  codeSource = "title";
                  if(btnCode == null || !tasUiPressBounce(btnCode))
                  {
                     tasUiSeqFinish("err|msg=Enter Code button is not available on the title screen");
                     return;
                  }
               }
            }
            d.code = code;
            d.codeSource = codeSource;
            d.startSardines = Number(ProfileState.instance.sardines.value);
            d.startBonusPoints = Number(ProfileState.instance.bonusPoints.value);
            d.startRewardKeys = int(ProfileState.instance.rewardKeys.length);
            d.startUnlockKeys = int(ProfileState.instance.itemUnlockKeys.length);
            tasUiTrace(codeSource + " enter code button click");
            _tasUiSeqPhase = "wait_box";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "wait_box")
         {
            _tasUiSeqPhaseTick++;
            var box:* = tasUiFindDialogClass("entercodebox");
            if(box == null)
            {
               if(_tasUiSeqPhaseTick > 120) { tasUiSeqFinish("err|msg=Enter Code dialog did not open"); }
               return;
            }
            d.box = box;
            try { box.txtInput.text = String(d.code); } catch(_eEcType2:Error) { tasUiSeqFinish("err|msg=Could not set Enter Code input text"); return; }
            tasUiTrace("type code");
            if(!tasUiPressBounce(box.btnYes)) { tasUiSeqFinish("err|msg=Enter Code confirm button is not available"); return; }
            tasUiTrace("confirm click");
            _tasUiSeqPhase = "wait_result";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "type_code")
         {
            _tasUiSeqPhaseTick++;
            var box2:* = d.box;
            if(box2 == null || box2.parent == null)
            {
               var again:* = tasUiFindDialogClass("entercodebox");
               tasUiSeqFinish("err|msg=Enter Code dialog closed unexpectedly [box=" + (box2 == null ? "null" : tasUiShortClass(box2)) + ",parent=" + (box2 != null && box2.parent != null ? "1" : "0") + ",stage=" + (box2 != null && box2.stage != null ? "1" : "0") + ",again=" + (again != null ? "1" : "0") + ",tick=" + String(_tasUiSeqTick) + "]");
               return;
            }
            try { box2.txtInput.text = String(d.code); } catch(_eEcType:Error) { tasUiSeqFinish("err|msg=Could not set Enter Code input text"); return; }
            tasUiTrace("type code");
            _tasUiSeqPhase = "confirm_code";
            return;
         }
         if(_tasUiSeqPhase == "confirm_code")
         {
            var box3:* = d.box;
            if(box3 == null || box3.parent == null) { tasUiSeqFinish("err|msg=Enter Code dialog closed unexpectedly"); return; }
            if(!tasUiPressBounce(box3.btnYes)) { tasUiSeqFinish("err|msg=Enter Code confirm button is not available"); return; }
            tasUiTrace("confirm click");
            _tasUiSeqPhase = "wait_result";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "wait_result")
         {
            _tasUiSeqPhaseTick++;
            var res:* = tasUiFindDialogClass("coderesultbox");
            if(res == null)
            {
               if(_tasUiSeqPhaseTick > 900)
               {
                  var ebTimeout:* = tasUiFindDialogClass("entercodebox");
                  if(ebTimeout != null) { tasUiPressBounce(ebTimeout.btnNo); }
                  tasUiSeqFinish("err|msg=Code redemption produced no result dialog (timed out; server code?)");
               }
               return;
            }
            d.resultBox = res;
            var title:String = "";
            var message:String = "";
            try { title = String(res.txtTitle.text); } catch(_eEcTitle:Error) { title = ""; }
            try { message = String(res.txtMessage.text); } catch(_eEcMsg:Error) { message = ""; }
            d.resultTitle = title;
            d.resultMessage = message;
            d.resultGood = title == "Success!";
            _tasUiSeqPhase = "dismiss_result";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "dismiss_result")
         {
            var res2:* = d.resultBox;
            if(res2 == null || res2.parent == null)
            {
               _tasUiSeqPhase = "post_code";
               _tasUiSeqData.quiet = 0;
               _tasUiSeqPhaseTick = 0;
               return;
            }
            if(!tasUiPressBounce(res2.btnYes)) { tasUiSeqFinish("err|msg=Code result dialog OK button is not available"); return; }
            tasUiTrace("result confirm click");
            _tasUiSeqPhase = "wait_result_closed";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "wait_result_closed")
         {
            _tasUiSeqPhaseTick++;
            var res3:* = d.resultBox;
            if(res3 != null && res3.parent != null)
            {
               if(_tasUiSeqPhaseTick > 240) { tasUiSeqFinish("err|msg=Code result dialog did not close"); }
               return;
            }
            d.resultBox = null;
            _tasUiSeqPhase = "post_code";
            d.quiet = 0;
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "post_code")
         {
            _tasUiSeqPhaseTick++;
            if(d.closingDialog != null)
            {
               if(d.closingDialog.parent != null)
               {
                  if(_tasUiSeqPhaseTick > 260) { tasUiSeqFinish("err|msg=Post-code reward dialog did not close"); }
                  return;
               }
               d.closingDialog = null;
               d.quiet = 0;
               _tasUiSeqPhaseTick = 0;
               return;
            }
            var dlg:* = tasUiLatestDialog();
            if(dlg != null)
            {
               if(tasUiPressBounce(dlg.btnOk))
               {
                  d.closingDialog = dlg;
                  d.closedDialogs = int(d.closedDialogs) + 1;
                  tasUiTrace("reward dialog OK click");
                  return;
               }
               if(tasUiPressBounce(dlg.btnCancel))
               {
                  d.closingDialog = dlg;
                  d.closedDialogs = int(d.closedDialogs) + 1;
                  tasUiTrace("reward dialog cancel click");
                  return;
               }
               return;
            }
            var eb:* = tasUiFindDialogClass("entercodebox");
            if(eb != null)
            {
               if(eb.parent == null) { return; }
               tasUiPressBounce(eb.btnNo);
               d.closingDialog = eb;
               tasUiTrace("reopened code box cancel click");
               return;
            }
            if(_tasUiSeqPhaseTick > 600) { tasUiSeqFinish("err|msg=Timed out closing post-code dialogs"); return; }
            d.quiet = int(d.quiet) + 1;
            if(int(d.quiet) < 3) { return; }
            var ps:ProfileState = ProfileState.instance;
            var titleT:String = String(d.resultTitle);
            var msgT:String = String(d.resultMessage).replace(/\|/g,"/");
            var codeScreenNow:String = "menu";
            if(tasUiFindLoaded("purchasescreen") != null) { codeScreenNow = "purchases"; }
            else if(tasUiFindTitleMenu() == null && tasUiFindExtrasMenu() == null) { codeScreenNow = tasUiCurrentScreen(); }
            if(d.resultGood == true)
            {
               tasUiSeqFinish("ok|action=entercode|code=" + encodeURIComponent(String(d.code))
                  + "|title=" + encodeURIComponent(titleT)
                  + "|message=" + encodeURIComponent(msgT)
                  + "|bpBefore=" + tasNum(Number(d.startBonusPoints))
                  + "|bpAfter=" + tasNum(Number(ps.bonusPoints.value))
                  + "|sardinesBefore=" + tasNum(Number(d.startSardines))
                  + "|sardinesAfter=" + tasNum(Number(ps.sardines.value))
                  + "|rewardKeysBefore=" + String(int(d.startRewardKeys))
                  + "|rewardKeysAfter=" + String(int(ps.rewardKeys.length))
                  + "|unlockKeysBefore=" + String(int(d.startUnlockKeys))
                  + "|unlockKeysAfter=" + String(int(ps.itemUnlockKeys.length))
                  + "|dialogsClosed=" + String(int(d.closedDialogs))
                  + "|codeSource=" + encodeURIComponent(String(d.codeSource == null ? "" : d.codeSource))
                  + "|screen=" + codeScreenNow + "|ticks=" + String(_tasUiSeqTick));
            }
            else
            {
               tasUiSeqFinish("err|action=entercode|code=" + encodeURIComponent(String(d.code)) + "|title=" + encodeURIComponent(titleT) + "|msg=" + encodeURIComponent(titleT + ": " + msgT) + "|codeSource=" + encodeURIComponent(String(d.codeSource == null ? "" : d.codeSource)) + "|screen=" + codeScreenNow);
            }
            return;
         }
      }

      // ---- black market shared helpers -----------------------------------
      private static function tasUiResolveBmItem(paid:*, arg:String) : Object
      {
         var want:String = tasNormName(arg);
         if(want == "") { return {"error":"buy needs a black market item name"}; }
         if(want == "booster" || want == "boosters" || want == "boosterpack" || want == "boosterpacks" || want == "pack" || want == "packs" || want == "cards" || want == "cardpack") { return {"key":"booster","label":"Booster packs","tile":paid.btnBooster}; }
         if(want == "powerpack" || want == "powerpacks" || want == "packofpowers" || want == "powerpack10") { return {"key":"powerpack","label":"Power pack","tile":paid.btnPowerPack}; }
         if(want == "items" || want == "extraitem" || want == "extraitems" || want == "extraitems") { return {"key":"items","label":"Extra items","tile":paid.btnItems}; }
         if(want == "upgrades" || want == "upgrade" || want == "extendedupgrade" || want == "extendedupgrades") { return {"key":"upgrades","label":"Extended upgrades","tile":paid.btnUpgrades}; }
         if(want == "cheats" || want == "cheat" || want == "cheatoptions" || want == "cheatoption" || want == "cheatoptions") { return {"key":"cheats","label":"Cheat options","tile":paid.btnCheats}; }
         if(want == "timewarp" || want == "warp" || want == "fastforward" || want == "fastforwarding" || want == "timesuredoesfly") { return {"key":"timewarp","label":"Time warp","tile":paid.btnTime}; }
         if(want == "autopilot" || want == "autopilotroutines" || want == "autopilotroutine" || want == "routines" || want == "programs" || want == "flightprograms") { return {"key":"autopilot","label":"Autopilot routines","tile":paid.btnAutopilot}; }
         if(want == "bundle" || want == "thebundle" || want == "bestvaluebundle" || want == "bestvalue" || want == "extrasbundle") { return {"key":"bundle","label":"Best value bundle","tile":paid.btnBundle}; }
         if(want == "earninator" || want == "earninators" || want == "power1" || want == "consumable1" || want == "earninatorbooster") { return {"key":"consumable1","label":"Earninator","tile":paid.btnConsumable1}; }
         if(want == "floatifier" || want == "floatifiers" || want == "power2" || want == "consumable2" || want == "floatifierbooster") { return {"key":"consumable2","label":"Floatifier","tile":paid.btnConsumable2}; }
         if(want == "speedifier" || want == "speedifiers" || want == "power3" || want == "consumable3" || want == "speedifierbooster") { return {"key":"consumable3","label":"Speedifier","tile":paid.btnConsumable3}; }
         if(want == "smashifier" || want == "smashifiers" || want == "power4" || want == "consumable4" || want == "smashifierbooster") { return {"key":"consumable4","label":"Smashifier","tile":paid.btnConsumable4}; }
         if(want == "bonuspoints" || want == "bonuspoint" || want == "bp" || want == "bps" || want == "points") { return {"key":"bonuspoints","label":"Bonus points","tile":paid.btnBonusPoints}; }
         return {"error":"Unknown black market item: " + arg};
      }

      private static function tasUiBpAmountForSardineBudget(maxCost:int) : int
      {
         if(maxCost >= 300)
         {
            if(maxCost >= 4000) { return 100000; }
            if(maxCost >= 2000) { return 50000; }
            if(maxCost >= 1000) { return 25000; }
            if(maxCost >= 600) { return 15000; }
            if(maxCost >= 400) { return 10000; }
            return 7500;
         }
         if(maxCost < 4) { return 0; }
         var bp:int = int(Math.floor(maxCost / 4)) * 100;
         if(bp > 5000) { bp = 5000; }
         return bp;
      }

      private static function tasUiBpSliderValue(bpAmount:int) : Number
      {
         if(bpAmount <= 5000)
         {
            var idx:Number = bpAmount / 100 - 1;
            if(idx < 0) { idx = 0; }
            return idx / 49 * 0.7;
         }
         var notch:int = 0;
         if(bpAmount >= 100000) { notch = 5; }
         else if(bpAmount >= 50000) { notch = 4; }
         else if(bpAmount >= 25000) { notch = 3; }
         else if(bpAmount >= 15000) { notch = 2; }
         else if(bpAmount >= 10000) { notch = 1; }
         return 0.7 + (notch + 1) / 6 * 0.3;
      }

      private static function tasUiTileVisible(paid:*, tile:*) : Boolean
      {
         try
         {
            var b:Rectangle = tile.getBounds(paid.scroll);
            return b.width > 0 && b.height > 0 && b.top >= 79 && b.bottom <= 453 && b.left >= 49 && b.right <= 851;
         }
         catch(_eTvE:Error) {}
         return false;
      }

      private static function tasUiTileDesiredScroll(paid:*, tile:*) : Number
      {
         try
         {
            var b:Rectangle = tile.getBounds(paid.scroll);
            var cur:Number = Number(paid.scrollPosition);
            var topInList:Number = b.top - 80 + cur;
            var h:Number = b.height;
            var desired:Number = topInList - (372 - h) * 0.5;
            var maxS:Number = Number(paid.maxScroll);
            if(desired < 0) { desired = 0; }
            if(desired > maxS) { desired = maxS; }
            return desired;
         }
         catch(_eTdE:Error) {}
         return 0;
      }

      private static function tasUiWheel(paid:*, delta:int) : void
      {
         try
         {
            var ev:MouseEvent = new MouseEvent(MouseEvent.MOUSE_WHEEL,true,false,0,0,null,false,false,false,0,delta);
            paid.dispatchEvent(ev);
         }
         catch(_eTwE:Error) {}
      }

      private static function tasUiBuyNeedCost(key:String, count:int, paid:*) : Number
      {
         if(key == "booster") { return Number(Global.PREMIUM_BOOSTER_COST); }
         if(key == "powerpack") { return Number(Global.POWER_PACK_COST); }
         if(key == "items") { return Number(Global.PREMIUM_ITEMS_COST); }
         if(key == "upgrades") { return Number(Global.PREMIUM_UPGRADES_COST); }
         if(key == "cheats") { return Number(Global.PREMIUM_CHEATS_COST); }
         if(key == "timewarp") { return Number(Global.PREMIUM_TIMEWARP_COST); }
         if(key == "autopilot") { return Number(Global.PREMIUM_AUTOPILOT_COST); }
         if(key == "bundle")
         {
            try { return Number(paid.btnBundle.totalCost.value); } catch(_eCostB:Error) { return 700; }
         }
         if(key == "consumable1" || key == "consumable2" || key == "consumable3" || key == "consumable4")
         {
            return count * Number(Global.PREMIUM_CONSUMABLE_COST);
         }
         return 0;
      }

      private static function tasUiResetScrollData(d:Object) : void
      {
         d.wheelLeft = 0;
         d.wheelDir = 1;
         d.wheelCount = 0;
         d.scrollWait = false;
         d.prevScroll = NaN;
         _tasUiSeqPhase = "scroll";
         _tasUiSeqPhaseTick = 0;
      }

      // ---- buy x / convert x sardines to bp (black market) ---------------
      private static function tasUiTickBuy() : void
      {
         var d:Object = _tasUiSeqData;
         if(_tasUiSeqPhase == "")
         {
            d.isConvertOp = _tasUiSeqOp == "convert";
            if(FreshStart.isOn)
            {
               tasUiSeqFinish("err|msg=Black market buy/convert is not supported in --fresh (FreshStart temporary profile) mode");
               return;
            }
            var paid:* = tasUiFindLoaded("::paidshop");
            if(paid == null)
            {
               tasUiSeqFinish("err|msg=Black market is not open (run 'open black market' first)");
               return;
            }
            var offerMode:Boolean = String(_tasUiSeqFields.offer == null ? "" : _tasUiSeqFields.offer) == "1";
            var existingDlg:* = tasUiLatestDialog();
            if(existingDlg != null && !offerMode)
            {
               tasUiSeqFinish("err|msg=A black market purchase dialog is already open");
               return;
            }
            if(existingDlg == null && offerMode)
            {
               tasUiSeqFinish("err|msg=Advertised offer popup is not open (run 'open black market' immediately before buy with Force RNG checked)");
               return;
            }
            if(offerMode && existingDlg != null)
            {
               var offerAd:String = tasTrim2(String(_tasUiSeqFields.offerAd == null ? "" : _tasUiSeqFields.offerAd));
               var expOfferCls:String = tasUiAdOfferDialogClass(offerAd);
               var gotOfferCls:String = tasUiShortClass(existingDlg);
               if(expOfferCls != "" && gotOfferCls.toLowerCase() != expOfferCls.toLowerCase())
               {
                  tasUiSeqFinish("err|msg=Advertised offer popup mismatch: got " + gotOfferCls + ", expected " + expOfferCls + " for ad " + offerAd);
                  return;
               }
            }
            var tile:* = null;
            var key:String = "";
            var label:String = "";
            var count:int = 1;
            var needCost:Number = 0;
            var isBpFlow:Boolean = false;
            if(d.isConvertOp == true)
            {
               tile = paid.btnBonusPoints;
               key = "bonuspoints";
               label = "Bonus points";
               isBpFlow = true;
               var reqRaw:Number = Number(String(_tasUiSeqFields.sardines == null ? "" : _tasUiSeqFields.sardines));
               if(isNaN(reqRaw) || reqRaw < 4)
               {
                  tasUiSeqFinish("err|msg=convert needs at least 4 Sardines (4 Sardines = 100 BP); usage: convert x sardines to bp");
                  return;
               }
               var wantCost:int = int(Math.floor(reqRaw));
               var pickBp:int = tasUiBpAmountForSardineBudget(wantCost);
               if(pickBp < 100) { tasUiSeqFinish("err|msg=convert needs at least 4 Sardines (4 Sardines = 100 BP)"); return; }
               d.convertBp = pickBp;
               d.convertCost = pickBp * Number(Global.PREMIUM_100BP_COST) / 100;
               d.convertRequested = wantCost;
               needCost = Number(d.convertCost);
            }
            else
            {
               var itemArg:String = tasTrim2(String(_tasUiSeqFields.item == null ? "" : _tasUiSeqFields.item));
               var resolved:Object = tasUiResolveBmItem(paid,itemArg);
               if(resolved == null || resolved.error != null)
               {
                  tasUiSeqFinish("err|msg=" + (resolved != null && resolved.error != null ? String(resolved.error) : "Unknown black market item: " + itemArg));
                  return;
               }
               tile = resolved.tile;
               key = String(resolved.key);
               label = String(resolved.label);
               count = int(Number(_tasUiSeqFields.count == null ? 1 : _tasUiSeqFields.count));
               if(isNaN(count) || count < 1) { count = 1; }
               var isConsumable:Boolean = key == "consumable1" || key == "consumable2" || key == "consumable3" || key == "consumable4";
               if(count > 1 && !isConsumable)
               {
                  tasUiSeqFinish("err|msg=buy count is only supported for black market consumables (earninator/floatifier/speedifier/smashifier)");
                  return;
               }
               if(isConsumable)
               {
                  if(count > 50) { count = 50; }
                  d.count = count;
                  needCost = tasUiBuyNeedCost(key,count,paid);
               }
               else if(key == "bonuspoints")
               {
                  isBpFlow = true;
                  d.convertBp = 100;
                  d.convertCost = Number(Global.PREMIUM_100BP_COST);
                  d.convertRequested = int(d.convertCost);
                  needCost = Number(d.convertCost);
               }
               else
               {
                  needCost = tasUiBuyNeedCost(key,1,paid);
               }
            }
            if(tile == null)
            {
               tasUiSeqFinish("err|msg=Black market item is not available: " + label);
               return;
            }
            d.key = key;
            d.label = label;
            d.count = count;
            d.needCost = needCost;
            d.tile = tile;
            d.buyMode = isBpFlow ? "bp" : key;
            d.offerPopup = offerMode;
            if(!MouseBounce2.isTarget(tile))
            {
               tasUiSeqFinish("err|msg=Black market item is already owned / sold out: " + label);
               return;
            }
            var sardNow:Number = Number(ProfileState.instance.sardines.value);
            if(sardNow < needCost)
            {
               tasUiSeqFinish("err|msg=Not enough Sardines for " + label + ": need " + tasNum(needCost) + ", have " + tasNum(sardNow));
               return;
            }
            if(offerMode)
            {
               // Popup already opened by the forced monitor offer from the
               // preceding open black market line: skip scroll/tile click and
               // adopt the existing dialog in wait_dialog.
               _tasUiSeqPhase = "wait_dialog";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            tasUiResetScrollData(d);
            return;
         }
         if(_tasUiSeqPhase == "scroll")
         {
            var paidS:* = tasUiFindLoaded("::paidshop");
            if(paidS == null) { tasUiSeqFinish("err|msg=Black market closed unexpectedly"); return; }
            var tileS:* = d.tile;
            if(int(d.wheelLeft) > 0)
            {
               d.wheelLeft = int(d.wheelLeft) - 1;
               d.wheelCount = int(d.wheelCount) + 1;
               tasUiWheel(paidS,int(d.wheelDir));
               tasUiTrace(int(d.wheelDir) < 0 ? "wheel down" : "wheel up");
               return;
            }
            if(d.scrollWait == true)
            {
               var pos:Number = Number(paidS.scrollPosition);
               var prevP:Number = Number(d.prevScroll);
               if(!isNaN(prevP) && Math.abs(pos - prevP) < 0.05)
               {
                  d.scrollWait = false;
                  d.prevScroll = NaN;
               }
               else
               {
                  d.prevScroll = pos;
                  return;
               }
            }
            if(tasUiTileVisible(paidS,tileS))
            {
               d.prevScroll = NaN;
               _tasUiSeqPhase = "click_tile";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            if(int(d.wheelCount) > 90)
            {
               tasUiSeqFinish("err|msg=Could not scroll the black market far enough to show " + String(d.label));
               return;
            }
            var pos2:Number = Number(paidS.scrollPosition);
            var prevP2:Number = Number(d.prevScroll);
            if(isNaN(prevP2)) { d.prevScroll = pos2; return; }
            if(Math.abs(pos2 - prevP2) > 0.05) { d.prevScroll = pos2; return; }
            var desired:Number = tasUiTileDesiredScroll(paidS,tileS);
            var diff:Number = desired - pos2;
            if(Math.abs(diff) < 1)
            {
               tasUiSeqFinish("err|msg=Black market item is not fully visible after scrolling: " + String(d.label));
               return;
            }
            var steps:int = int(Math.round(Math.abs(diff) / 85));
            if(steps < 1) { steps = 1; }
            if(steps > 12) { steps = 12; }
            d.wheelLeft = steps;
            d.wheelDir = diff > 0 ? -1 : 1;
            d.scrollWait = true;
            d.prevScroll = NaN;
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "click_tile")
         {
            var paidC:* = tasUiFindLoaded("::paidshop");
            if(paidC == null) { tasUiSeqFinish("err|msg=Black market closed unexpectedly"); return; }
            if(!tasUiPressBounce(d.tile))
            {
               tasUiSeqFinish("err|msg=Black market item is already owned / sold out: " + String(d.label));
               return;
            }
            tasUiTrace("tile click");
            _tasUiSeqPhase = "wait_dialog";
            _tasUiSeqPhaseTick = 0;
            d.dlgY = NaN;
            return;
         }
         if(_tasUiSeqPhase == "wait_dialog")
         {
            _tasUiSeqPhaseTick++;
            var dlg:* = tasUiLatestDialog();
            if(dlg == null)
            {
               if(_tasUiSeqPhaseTick > 120) { tasUiSeqFinish("err|msg=Black market purchase dialog did not open for " + String(d.label)); }
               return;
            }
            d.dialog = dlg;
            d.dialogClass = tasUiShortClass(dlg);
            if(d.buyMode == "bp")
            {
               var bp:int = int(d.convertBp);
               var val:Number = tasUiBpSliderValue(bp);
               try { dlg.slider.value = val; } catch(_eBuySlE:Error)
               {
                  tasUiSeqFinish("err|msg=Bonus points dialog slider is not available");
                  return;
               }
            }
            else if(d.key == "consumable1" || d.key == "consumable2" || d.key == "consumable3" || d.key == "consumable4")
            {
               var cnt:int = int(d.count);
               var cval:Number = cnt <= 1 ? 0 : (cnt - 0.5) / 49;
               if(cval > 1) { cval = 1; }
               try { dlg.slider.value = cval; } catch(_eBuySl2E:Error) {}
            }
            d.dlgY = NaN;
            _tasUiSeqPhase = "dialog_ready";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "dialog_ready")
         {
            _tasUiSeqPhaseTick++;
            var dlg2:* = d.dialog;
            if(dlg2 == null || dlg2.parent == null) { tasUiSeqFinish("err|msg=Black market dialog closed before confirmation"); return; }
            var dy:Number = Number(dlg2.y);
            var pdy:Number = Number(d.dlgY);
            if(isNaN(pdy) || Math.abs(dy - pdy) >= 0.01)
            {
               d.dlgY = dy;
               if(_tasUiSeqPhaseTick > 90)
               {
                  // Fall through after a generous settle timeout.
               }
               else
               {
                  return;
               }
            }
            if(!tasUiPressBounce(dlg2.btnOk))
            {
               tasUiSeqFinish("err|msg=Black market dialog OK button is not available");
               return;
            }
            tasUiTrace("OK click");
            _tasUiSeqPhase = "dialog_close";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "dialog_close")
         {
            _tasUiSeqPhaseTick++;
            var dlg3:* = d.dialog;
            if(dlg3 != null && dlg3.parent != null)
            {
               if(_tasUiSeqPhaseTick > 300) { tasUiSeqFinish("err|msg=Black market purchase dialog did not close"); }
               return;
            }
            d.dialog = null;
            if(d.key == "booster")
            {
               _tasUiSeqPhase = "wait_booster_screen";
               _tasUiSeqPhaseTick = 0;
               d.boosterSeen = false;
               return;
            }
            _tasUiSeqPhase = "post_dialogs";
            _tasUiSeqPhaseTick = 0;
            d.closingDialog = null;
            d.quiet = 0;
            d.closedDialogs = 0;
            return;
         }
         if(_tasUiSeqPhase == "wait_booster_screen")
         {
            _tasUiSeqPhaseTick++;
            var bs:* = tasUiFindLoaded("boosterpackscreen");
            if(bs != null)
            {
               if(d.boosterSeen != true) { d.boosterSeen = true; return; }
               tasUiSeqFinish("ok|action=buyitem|key=booster|item=" + encodeURIComponent(String(d.label)) + "|count=1|charged=0|pendingCost=" + tasNum(Number(Global.PREMIUM_BOOSTER_COST)) + "|spent=0|sardinesBefore=" + tasNum(Number(d.startSardines)) + "|sardinesAfter=" + tasNum(Number(ProfileState.instance.sardines.value)) + "|via=" + (d.offerPopup == true ? "ad-popup" : "tile") + "|screen=boosterpack|ticks=" + String(_tasUiSeqTick));
               return;
            }
            if(_tasUiSeqPhaseTick > 360) { tasUiSeqFinish("err|msg=Booster Pack screen did not open after confirming the purchase"); }
            return;
         }
         if(_tasUiSeqPhase == "post_dialogs")
         {
            _tasUiSeqPhaseTick++;
            if(d.closingDialog != null)
            {
               if(d.closingDialog.parent != null)
               {
                  if(_tasUiSeqPhaseTick > 360) { tasUiSeqFinish("err|msg=Post-purchase dialog did not close"); }
                  return;
               }
               d.closingDialog = null;
               d.quiet = 0;
               _tasUiSeqPhaseTick = 0;
               return;
            }
            var dlg4:* = tasUiLatestDialog();
            if(dlg4 != null)
            {
               if(tasUiPressBounce(dlg4.btnOk))
               {
                  d.closingDialog = dlg4;
                  d.closedDialogs = int(d.closedDialogs) + 1;
                  tasUiTrace("complete dialog OK click");
                  return;
               }
               if(tasUiPressBounce(dlg4.btnCancel))
               {
                  d.closingDialog = dlg4;
                  d.closedDialogs = int(d.closedDialogs) + 1;
                  tasUiTrace("complete dialog cancel click");
                  return;
               }
               return;
            }
            var eb2:* = tasUiFindDialogClass("entercodebox");
            if(eb2 != null) { return; }
            if(_tasUiSeqPhaseTick > 1200) { tasUiSeqFinish("err|msg=Timed out waiting for post-purchase dialogs to close"); return; }
            d.quiet = int(d.quiet) + 1;
            if(int(d.quiet) < 3) { return; }
            var ps:ProfileState = ProfileState.instance;
            var spent:Number = Number(d.startSardines) - Number(ps.sardines.value);
            if(spent < Number(d.needCost) - 0.01)
            {
               tasUiSeqFinish("err|action=" + (_tasUiSeqOp == "convert" ? "convert" : "buyitem") + "|msg=" + encodeURIComponent("Purchase did not complete: Sardines were not spent (need " + tasNum(Number(d.needCost)) + ", spent " + tasNum(spent) + "). Is Steam / the Steam overlay available?") + "|sardinesBefore=" + tasNum(Number(d.startSardines)) + "|sardinesAfter=" + tasNum(Number(ps.sardines.value)) + "|ticks=" + String(_tasUiSeqTick));
               return;
            }
            if(_tasUiSeqOp == "convert")
            {
               tasUiSeqFinish("ok|action=convert|requested=" + String(int(d.convertRequested))
                  + "|spent=" + tasNum(Number(d.convertCost))
                  + "|bp=" + String(int(d.convertBp))
                  + "|unspent=" + String(int(d.convertRequested) - int(d.convertCost))
                  + "|sardinesBefore=" + tasNum(Number(d.startSardines))
                  + "|sardinesAfter=" + tasNum(Number(ps.sardines.value))
                  + "|bpBefore=" + tasNum(Number(d.startBonusPoints))
                  + "|bpAfter=" + tasNum(Number(ps.bonusPoints.value))
                  + "|dialogsClosed=" + String(int(d.closedDialogs))
                  + "|screen=blackmarket|ticks=" + String(_tasUiSeqTick));
               return;
            }
            var extra:String = "";
            if(d.buyMode == "bp") { extra = "|bp=" + String(int(d.convertBp)); }
            tasUiSeqFinish("ok|action=buyitem|key=" + String(d.key) + "|item=" + encodeURIComponent(String(d.label)) + "|count=" + String(int(d.count)) + extra
               + "|spent=" + tasNum(spent)
               + "|sardinesBefore=" + tasNum(Number(d.startSardines))
               + "|sardinesAfter=" + tasNum(Number(ps.sardines.value))
               + "|bpBefore=" + tasNum(Number(d.startBonusPoints))
               + "|bpAfter=" + tasNum(Number(ps.bonusPoints.value))
               + "|dialogsClosed=" + String(int(d.closedDialogs))
               + "|boughtItems=" + (ps.boughtItems.value ? "1" : "0")
               + "|boughtUpgrades=" + (ps.boughtUpgrades.value ? "1" : "0")
               + "|boughtCheats=" + (ps.boughtCheats.value ? "1" : "0")
               + "|boughtTimeWarp=" + (ps.boughtTimeWarp.value ? "1" : "0")
               + "|boughtAutopilot=" + (ps.boughtAutopilot.value ? "1" : "0")
               + "|boughtBundle=" + (ps.boughtBundle.value ? "1" : "0")
               + "|via=" + (d.offerPopup == true ? "ad-popup" : "tile")
               + "|screen=blackmarket|ticks=" + String(_tasUiSeqTick));
            return;
         }
      }

      // ---- bought Booster Pack screen opening (+ Buy Another Pack repeat) -
      private static function tasUiPackBringInFrames() : int
      {
         var mode:String = "On";
         try { mode = String(ProfileState.instance.optionShopAnimation); } catch(_ePbiE:Error) { mode = "On"; }
         if(mode == "Off") { return 1; }
         if(mode == "Reduced") { return 39; }
         return 76;
      }

      private static function tasUiTickBmPack() : void
      {
         var d:Object = _tasUiSeqData;
         if(_tasUiSeqPhase == "")
         {
            d.slot = int(Number(_tasUiSeqFields.slot == null ? 1 : _tasUiSeqFields.slot));
            if(isNaN(d.slot) || int(d.slot) < 1 || int(d.slot) > 4) { tasUiSeqFinish("err|msg=open pack slot must be 1-4"); return; }
            var rep:int = int(Number(_tasUiSeqFields.repeat == null ? 0 : _tasUiSeqFields.repeat));
            if(isNaN(rep) || rep < 0) { rep = 0; }
            if(rep > 99) { rep = 99; }
            d.repeat = rep;
            d.targetPacks = rep + 1;
            d.packsOpened = 0;
            d.cards = [];
            d.cardCounts = [];
            d.forceApplied = [];
            d.forceErrors = [];
            d.packSlots = [];
            var bs0:* = tasUiFindLoaded("boosterpackscreen");
            if(bs0 == null)
            {
               tasUiSeqFinish("err|msg=Booster Pack screen is not open (buy a booster pack first, or use 'open pack' directly in the black market)");
               return;
            }
            d.inst = bs0;
            _tasUiSeqPhase = "wait_packs";
            _tasUiSeqPhaseTick = 0;
            d.packWaitLeft = tasUiPackBringInFrames();
            return;
         }
         if(_tasUiSeqPhase == "wait_packs")
         {
            _tasUiSeqPhaseTick++;
            var inst:* = d.inst;
            if(inst == null || inst.parent == null)
            {
               tasUiSeqFinish("err|msg=Booster Pack screen closed unexpectedly");
               return;
            }
            var pack:* = null;
            try { pack = inst["pack" + String(int(d.slot))]; } catch(_eBmpPk:Error) { pack = null; }
            if(pack == null || !pack.visible || !MouseBounce2.isTarget(pack))
            {
               if(_tasUiSeqPhaseTick > 360) { tasUiSeqFinish("err|msg=Pack slot " + String(int(d.slot)) + " is not available on the Booster Pack screen"); }
               return;
            }
            if(int(d.packWaitLeft) > 0)
            {
               d.packWaitLeft = int(d.packWaitLeft) - 1;
               return;
            }
            if(!tasUiPressBounce(pack))
            {
               tasUiSeqFinish("err|msg=Pack slot " + String(int(d.slot)) + " could not be clicked");
               return;
            }
            tasUiTrace("pack " + String(int(d.slot)) + " click");
            _tasUiSeqPhase = "wait_cards";
            _tasUiSeqPhaseTick = 0;
            d.btnY = NaN;
            return;
         }
         if(_tasUiSeqPhase == "wait_cards")
         {
            _tasUiSeqPhaseTick++;
            var inst2:* = d.inst;
            if(inst2 == null || inst2.parent == null) { tasUiSeqFinish("err|msg=Booster Pack screen closed unexpectedly while opening"); return; }
            var cnt:int = int(inst2.tasLastCardCount);
            if(cnt < 1)
            {
               if(_tasUiSeqPhaseTick > 900)
               {
                  var errMsg:String = "Pack cards were not generated (purchase failed or Steam unavailable)";
                  tasUiSeqFinish("err|msg=" + errMsg);
               }
               return;
            }
            var btnDone:* = inst2.btnDone;
            if(btnDone == null || !btnDone.visible)
            {
               if(_tasUiSeqPhaseTick > 900) { tasUiSeqFinish("err|msg=Booster Pack Done button did not appear"); }
               return;
            }
            // BoosterPackScreen tweens btnDone to y=487 (delay 45 + 60 frames)
            // and btnAnother to y=427; wait until Done reaches its resting y.
            if(Math.abs(Number(btnDone.y) - 487) >= 0.5)
            {
               if(_tasUiSeqPhaseTick > 900) { tasUiSeqFinish("err|msg=Booster Pack Done button did not finish animating"); }
               return;
            }
            d.packsOpened = int(d.packsOpened) + 1;
            d.cards.push(String(inst2.tasLastCards));
            d.cardCounts.push(String(int(inst2.tasLastCardCount)));
            d.forceApplied.push(String(int(inst2.tasLastForceApplied)));
            d.forceErrors.push(String(inst2.tasLastForceError));
            d.packSlots.push(String(int(inst2.tasLastPackSlot)));
            _tasUiSeqPhase = "after_cards";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "after_cards")
         {
            var inst3:* = d.inst;
            if(inst3 == null || inst3.parent == null) { tasUiSeqFinish("err|msg=Booster Pack screen closed unexpectedly after dealing"); return; }
            if(int(d.packsOpened) < int(d.targetPacks))
            {
               var sardNow:Number = Number(ProfileState.instance.sardines.value);
               if(sardNow < Number(Global.PREMIUM_BOOSTER_COST))
               {
                  tasUiSeqFinish("err|action=openpackbm|packs=" + String(int(d.packsOpened)) + "|cards=" + encodeURIComponent(d.cards.join("/")) + "|msg=" + encodeURIComponent("Not enough Sardines for Buy Another Pack: need " + tasNum(Number(Global.PREMIUM_BOOSTER_COST)) + ", have " + tasNum(sardNow) + " after " + String(int(d.packsOpened)) + " pack(s)") + "|screen=boosterpack");
                  return;
               }
               if(!tasUiPressBounce(inst3.btnAnother))
               {
                  tasUiSeqFinish("err|msg=Buy Another Pack button is not available");
                  return;
               }
               tasUiTrace("buy another click");
               d.oldInst = inst3;
               d.dialog = null;
               d.dlgY = NaN;
               _tasUiSeqPhase = "wait_another_dialog";
               _tasUiSeqPhaseTick = 0;
               return;
            }
            if(!tasUiPressBounce(inst3.btnDone))
            {
               tasUiSeqFinish("err|msg=Booster Pack Done button is not available");
               return;
            }
            tasUiTrace("done click");
            d.oldInst = inst3;
            _tasUiSeqPhase = "wait_done_back";
            _tasUiSeqPhaseTick = 0;
            d.backSeen = false;
            return;
         }
         if(_tasUiSeqPhase == "wait_another_dialog")
         {
            _tasUiSeqPhaseTick++;
            var dlgA:* = tasUiLatestDialog();
            if(dlgA == null)
            {
               if(_tasUiSeqPhaseTick > 160) { tasUiSeqFinish("err|msg=Buy Another Pack dialog did not open"); }
               return;
            }
            d.dialog = dlgA;
            d.dlgY = NaN;
            _tasUiSeqPhase = "another_dialog_ready";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "another_dialog_ready")
         {
            _tasUiSeqPhaseTick++;
            var dlgB:* = d.dialog;
            if(dlgB == null || dlgB.parent == null) { tasUiSeqFinish("err|msg=Buy Another Pack dialog closed before confirmation"); return; }
            var ay:Number = Number(dlgB.y);
            var pay:Number = Number(d.dlgY);
            if(isNaN(pay) || Math.abs(ay - pay) >= 0.01)
            {
               d.dlgY = ay;
               if(_tasUiSeqPhaseTick > 120) { /* fall through */ }
               else { return; }
            }
            if(!tasUiPressBounce(dlgB.btnOk))
            {
               tasUiSeqFinish("err|msg=Buy Another Pack OK button is not available");
               return;
            }
            tasUiTrace("another OK click");
            _tasUiSeqPhase = "wait_another_close";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "wait_another_close")
         {
            _tasUiSeqPhaseTick++;
            var dlgC:* = d.dialog;
            if(dlgC != null && dlgC.parent != null)
            {
               if(_tasUiSeqPhaseTick > 300) { tasUiSeqFinish("err|msg=Buy Another Pack dialog did not close"); }
               return;
            }
            d.dialog = null;
            _tasUiSeqPhase = "wait_new_pack";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "wait_new_pack")
         {
            _tasUiSeqPhaseTick++;
            var bsNew:* = tasUiFindLoaded("boosterpackscreen");
            if(bsNew == null || bsNew == d.oldInst)
            {
               if(_tasUiSeqPhaseTick > 420) { tasUiSeqFinish("err|msg=New Booster Pack screen did not open after Buy Another Pack"); }
               return;
            }
            if(_tasUiSeqPhaseTick < 2) { return; }
            d.inst = bsNew;
            d.packWaitLeft = tasUiPackBringInFrames();
            d.btnY = NaN;
            _tasUiSeqPhase = "wait_packs";
            _tasUiSeqPhaseTick = 0;
            return;
         }
         if(_tasUiSeqPhase == "wait_done_back")
         {
            _tasUiSeqPhaseTick++;
            var bs2:* = tasUiFindLoaded("boosterpackscreen");
            var paidB:* = tasUiFindLoaded("::paidshop");
            if(paidB != null && bs2 == null)
            {
               if(d.backSeen != true) { d.backSeen = true; return; }
               var sardAfter:Number = Number(ProfileState.instance.sardines.value);
               var spentB:Number = Number(d.startSardines) - sardAfter;
               tasUiSeqFinish("ok|action=openpackbm|packs=" + String(int(d.packsOpened)) + "|repeat=" + String(int(d.repeat)) + "|slot=" + String(int(d.slot))
                  + "|cards=" + encodeURIComponent(d.cards.join("/"))
                  + "|cardCounts=" + encodeURIComponent(d.cardCounts.join(","))
                  + "|forceApplied=" + encodeURIComponent(d.forceApplied.join(","))
                  + "|forceError=" + encodeURIComponent(d.forceErrors.join(","))
                  + "|packSlots=" + encodeURIComponent(d.packSlots.join(","))
                  + "|sardinesBefore=" + tasNum(Number(d.startSardines))
                  + "|sardinesAfter=" + tasNum(sardAfter)
                  + "|spent=" + tasNum(spentB)
                  + "|screen=blackmarket|ticks=" + String(_tasUiSeqTick));
               return;
            }
            if(_tasUiSeqPhaseTick > 420) { tasUiSeqFinish("err|msg=Did not return to the black market after Done"); }
         }
      }

      // ------------------------------------------------------------------
      // TAS DAY launcher-phase driver (added by TAS patch, v1).
      // JS calls TAS_day(action, a, b, c). The driver runs on
      // Main.guiTickSignal, waits until the game is in the launcher-ready
      // state (GameEngine + player present, no Cutscene, player.enableTicking
      // false, active launcher matches), then feeds the launcher the same
      // virtual key input a real key press produces (Input.instance.
      // pressVirtualKey/releaseVirtualKey -> InputManager signalKeyDown/Up ->
      // InputCommand anyKeyOrMouse / metaLeft / metaRight). No game state,
      // physics, RNG or profile fields are modified directly.
      // Modes: none (auto launcher), click (down/up pulses: offset/hold/gap/
      // key), special (explicit frame-relative down/up events). Tilt launchers
      // (TiltCannon/BigBertha) get the model-predictive auto-aim controller
      // called from patched TiltCannon.stepTick with the target launch angle.
      // ------------------------------------------------------------------
      private static var _tasUnlockIdsCsv:String = "";
      private static var _tasUnlockDirty:Boolean = false;
      private static var _tasUnlockRegistryPatched:Boolean = false;
      private static var _tasOrigUnlockKeys:Object = {};
      private static var _tasDayTickHooked:Boolean = false;
      private static var _tasDayActive:Boolean = false;
      private static var _tasDayReady:Boolean = false;
      private static var _tasDayPhase:String = "idle";
      private static var _tasDayClock:int = 0;
      private static var _tasDayLauncher:String = "";
      private static var _tasDayActualLauncher:String = "";
      private static var _tasDayMode:String = "none";
      private static var _tasDayFrame:int = -1;
      private static var _tasDayReadyFrame:int = -1;
      private static var _tasDayReadyTick:int = -1;
      private static var _tasDayReadySwfFrame:int = -1;
      private static var _tasDayReadyMs:Number = -1;
      private static var _tasDayDoneTick:int = -1;
      private static var _tasDayDoneSwfFrame:int = -1;
      private static var _tasDayDoneMs:Number = -1;
      // Accepted-SWF-frame counter (incremented once per accepted rendered
      // frame in tasShopInputFrameTick; both browser and native call it from
      // their per-frame hooks). Used for planner DAY timing child frames so
      // they use the same unit as planner action durations instead of the
      // faster _tasTickClock game-tick counter.
      private static var _tasAcceptedFrame:int = 0;
      private static var _tasDayClicks:int = 1;
      private static var _tasDayOffset:int = 0;
      private static var _tasDayHold:int = 1;
      private static var _tasDayGap:int = 2;
      private static var _tasDayKeyCode:int = 90;
      private static var _tasDayEvents:Array = [];
      private static var _tasDayEventIndex:int = 0;
      private static var _tasDayApplied:int = 0;
      private static var _tasDayPressed:Array = [];
      private static var _tasDayError:String = "";
      private static var _tasDayAngleEnabled:Boolean = false;
      private static var _tasDayAngleTarget:Number = NaN;
      private static var _tasDayAngleActual:Number = NaN;
      private static var _tasDayAngleError:Number = NaN;
      private static var _tasDayAngleVel:Number = NaN;
      private static var _tasDayAngleSettled:Boolean = false;
      private static var _tasDayAngleLeftDown:Boolean = false;
      private static var _tasDayAngleRightDown:Boolean = false;
      private static var _tasTickClock:int = 0;
      private static var _tasFlightDone:Boolean = false;
      // Push-event state for JS (tasSwfScreenEvent/tasSwfDayEvent). JS no
      // longer polls TAS_shop/TAS_day in timers for END/DAY/day-return
      // handoffs; MainMenu reports screen/day transitions from the GUI tick.
      private static var _tasLastEventScreen:String = "";
      private static var _tasLastEventDayPhase:String = "";
      private static var _tasLastEventDayReady:Boolean = false;
      private static var _tasLastEventDayActive:Boolean = false;
      private static var _tasLastEventFlightDone:Boolean = false;
      private static var _tasLastEventResultSeen:Boolean = false;
      // Space entry recorder (TAS_space; exact SpaceIndicator trigger frame)
      private static var _tasSpaceSeen:Boolean = false;
      private static var _tasSpaceCount:int = 0;
      private static var _tasSpaceFrame:int = -1;
      private static var _tasSpaceTick:int = -1;
      private static var _tasSpaceMs:Number = -1;
      private static var _tasSpaceAlt:Number = NaN;
      private static var _tasSpaceThreshold:Number = NaN;
      private static var _tasSpaceSpeed:Number = NaN;
      private static var _tasSpaceAngle:Number = NaN;
      private static var _tasSpaceMode:String = "";
      // TAS_exit (fast return to main menu / Save & Exit automation):
      // - "arm [save|nosave]": on the next recorded space entry, exit to main menu
      //   at the start of the next SWF frame (before SpaceStage/ending/credits/
      //   EndGameScreen).
      // - "saveexit [nosave]": immediately run the fast exit now.
      // - "state": report current screen/OptionsMenu Save&Exit availability.
      // - "openoptions": open the stock OptionsMenu for diagnostics.
      private static var _tasFastExitArmed:Boolean = false;
      private static var _tasFastExitMode:String = "save";
      private static var _tasFastExitPending:Boolean = false;
      private static var _tasFastExitCount:int = 0;
      private static var _tasFastExitLast:String = "";
      // TAS obstacle/flight diagnostics (TAS_obstacles callback)
      private static var _tasTraceOn:Boolean = false;
      private static var _tasTraceLines:Array = [];
      private static var _tasObsHitLines:Array = [];
      private static var _tasTraceSkip:int = 0;

      // ---- Native Steam Ruffle HTTP bridge (steam-based TAS port) ----
      // Enabled only when launched with FlashVars native=1 (by LTF3TASSteam.exe).
      // The browser SWF leaves _tasNativeEnabled=false and never starts timers
      // or network requests; the native SWF polls the local Node server for
      // commands, runs the exact same TAS_* handlers and posts state/results/
      // events back over plain HTTP (so no ExternalInterface is needed inside
      // Steam's ruffle_desktop.exe). In native mode Main.enterFrameTick calls
      // tasNativeFrameTick and DeltaTimer.tickTimer calls tasNativeFixedDelta.
      private static var _tasNativeEnabled:Boolean = false;
      private static var _tasNativeInitTried:Boolean = false;
      private static var _tasNativeBase:String = "http://127.0.0.1:8788";
      private static var _tasNativeCid:String = "native";
      private static var _tasNativeFrame:int = 0;
      private static var _tasNativeRawTicks:int = 0;
      private static var _tasNativeLastCutscene:Boolean = false;
      private static var _tasNativeEventCutscene:Boolean = false;
      private static var _tasNativeAutoSkip:Boolean = false;
      private static var _tasNativeAutoEnter:Boolean = false;
      private static var _tasNativeStartActive:Boolean = false;
      private static var _tasNativeStartKeys:Array = null;
      private static var _tasNativeStartIdx:int = 0;
      private static var _tasNativeStartNextFrame:int = 0;
      private static var _tasNativeStartStep:int = 2;
      private static var _tasNativeFast:Boolean = false;
      private static var _tasNativeFixedDelta:Number = 0;
      private static var _tasNativeLastScreen:String = "";
      private static var _tasNativeLastDaySig:String = "";
      private static var _tasNativePollTimer:flash.utils.Timer = null;
      private static var _tasNativePollBusy:Boolean = false;
      private static var _tasNativeStateBusy:Boolean = false;
      private static var _tasNativeStateDirty:Boolean = false;
      private static var _tasNativeStateFrame:int = -1;
      private static var _tasNativeEventQueue:Array = [];
      private static var _tasNativeEventBusy:Boolean = false;
      private static var _tasNativeGuiHooked:Boolean = false;
      private static var _tasNativePollHits:int = 0;
      private static var _tasNativePollErrors:int = 0;
      private static var _tasNativeStatePosted:int = 0;
      private static var _tasNativeResultsPosted:int = 0;
      private static var _tasNativeEventsPosted:int = 0;
      // Pilot (flight) config + state
      private static var _tasPilotConfigured:Boolean = false;
      private static var _tasPilotDisabled:Boolean = false;
      private static var _tasPilotEnabled:Boolean = false;
      private static var _tasPilotTiltTarget:Number = 0;
      private static var _tasPilotTiltDeadband:Number = 4;
      private static var _tasPilotBoostOnStart:Boolean = false;
      private static var _tasPilotBoostMask:int = 0;
      private static var _tasPilotBoostMode:String = "tap";
      private static var _tasPilotBoostDuration:int = 20;
      private static var _tasPilotBoostOnHeightK:Number = NaN;
      private static var _tasPilotBoostOnTime:int = -1;
      private static var _tasPilotBoostOnFuel:Boolean = false;
      private static var _tasPilotBoostOnSpeed:Number = NaN;
      private static var _tasPilotFlightStartFrame:int = -1;
      private static var _tasPilotBoostFiredOnStart:Boolean = false;
      private static var _tasPilotBoostActiveUntil:int = -1;
      private static var _tasPilotConditionsFired:String = "";
      private static var _tasPilotAirborne:Boolean = false;
      private static var _tasPilotElapsed:int = -1;
      private static var _tasPilotRotation:Number = NaN;
      private static var _tasPilotError:Number = NaN;
      private static var _tasPilotRotVel:Number = NaN;
      private static var _tasPilotSteer:int = 0;
      private static var _tasPilotRotLast:Number = NaN;
      private static var _tasPilotRotLastFrame:int = -1;
      // Abort (flight) config + state
      private static var _tasTakeoffFrame:int = -1;
      private static var _tasTakeoffSwfFrame:int = -1;
      private static var _tasAbortEnabled:Boolean = false;
      private static var _tasAbortAfter:int = -1;
      private static var _tasAbortTriggered:Boolean = false;
      private static var _tasAbortRegistered:Boolean = false;
      private static var _tasAbortHolding:Boolean = false;
      private static var _tasAbortRetryDown:Boolean = false;
      private static var _tasAbortPressFrame:int = -1;
      private static var _tasAbortRegisteredFrame:int = -1;
      private static var _tasAbortTriggeredFrame:int = -1;
      private static var _tasAbortPressMs:Number = -1;
      private static var _tasAbortRegisteredMs:Number = -1;
      private static var _tasAbortTriggeredMs:Number = -1;
      private static var _tasTakeoffMs:Number = -1;
      private static var _tasResultSeenMs:Number = -1;
      private static var _tasAbortPhase:String = "";
      private static var _tasResultSeen:Boolean = false;
      private static var _tasResultSeenFrame:int = -1;
      private static var _tasResultSeenSwfFrame:int = -1;
      private static var _tasAbortTriggeredSwfFrame:int = -1;
      private static var _tasAbortRegisteredSwfFrame:int = -1;
      private static var _tasAbortPressSwfFrame:int = -1;
      // RNG override (TAS_rng): per-stream controllable random queues/seeds.
      // Streams used by patched game classes: roulette, cutscene, obstacleType,
      // obstacleSpawn, obstacleFlip, obstacleAI, wind, num; probe uses raw
      // Math.random().
      private static var _tasRngStreams:Object = null;
      private static var _tasRngBaseSeed:uint = 1;
      private static var _tasRngSeedAll:Boolean = false;
      
      private static function tasDayNorm(param1:String) : String
      {
         var n:String = tasTrim2(param1).toLowerCase();
         if(n == "") { return ""; }
         if(n == "omega coil" || n == "omegacoil") { return "coil"; }
         if(n == "launch pad" || n == "launchpad") { return "launchpad"; }
         if(n == "empty" || n == "emptylauncher") { return "emptylauncher"; }
         if(n == "kick starter" || n == "kickstarter" || n == "kick") { return "catapult"; }
         if(n == "tilt" || n == "tilt cannon" || n == "tiltcannon") { return "tiltcannon"; }
         if(n == "big bertha" || n == "bigbertha") { return "bigbertha"; }
         if(n == "powder cannon" || n == "cannonpowder" || n == "powder") { return "cannonpowder"; }
         if(n == "steamshot" || n == "steam launcher" || n == "steamlauncher") { return "steamlauncher"; }
         if(n == "alien bait" || n == "ufo") { return "ufo"; }
         if(n == "orbital cannon" || n == "orbitalcannon" || n == "orbital") { return "orbital"; }
         if(n == "russian roulette" || n == "russianroulette" || n == "roulette") { return "russianroulette"; }
         if(n == "explosives" || n == "explosive") { return "explosive"; }
         if(n == "nuclear reactor" || n == "nuclearreactor" || n == "nuclear") { return "nuclearreactor"; }
         return n;
      }
      
      private static function tasDayIsTilt(param1:String) : Boolean
      {
         var n:String = tasDayNorm(param1);
         return n == "tiltcannon" || n == "bigbertha";
      }
      
      private static function tasEnsureDayTick() : void
      {
         if(_tasDayTickHooked) { return; }
         try
         {
            Main.guiTickSignal.add(tasDayTick);
            // Registered after tasDayTick so state changes made during the
            // tick are pushed immediately; even if tasDayTick returns early
            // this callback still runs for the tick.
            Main.guiTickSignal.add(tasNotifyEvents);
            _tasDayTickHooked = true;
         }
         catch(_tasTickE:Error)
         {
            _tasDayTickHooked = false;
         }
      }
      
      // Push JSON-ish state transitions to JS: screen changes (for END/day
      // return waits) and day-driver phase/ready/flight/result changes (for
      // launcher completion/flight completion waits and phase frame stamps).
      // Only called on actual changes, not every idle tick.
      private static function tasNotifyEvents(param1:Number) : void
      {
         if(!ExternalInterface.available) { return; }
         try
         {
            var scr:String = tasScreenState();
            if(scr != _tasLastEventScreen)
            {
               _tasLastEventScreen = scr;
               try
               {
                  ExternalInterface.call("tasSwfScreenEvent", scr, int(_tasTickClock), String(_tasDayPhase), (_tasDayActive ? "1" : "0"), (_tasDayReady ? "1" : "0"), String(_tasDayError));
               }
               catch(_eSc:Error) {}
            }
            var phaseChanged:Boolean = (_tasDayPhase != _tasLastEventDayPhase) || (_tasDayReady != _tasLastEventDayReady) || (_tasDayActive != _tasLastEventDayActive);
            var flightChanged:Boolean = (_tasFlightDone != _tasLastEventFlightDone) || (_tasResultSeen != _tasLastEventResultSeen);
            if(phaseChanged || flightChanged)
            {
               _tasLastEventDayPhase = _tasDayPhase;
               _tasLastEventDayReady = _tasDayReady;
               _tasLastEventDayActive = _tasDayActive;
               _tasLastEventFlightDone = _tasFlightDone;
               _tasLastEventResultSeen = _tasResultSeen;
               try
               {
                  ExternalInterface.call("tasSwfDayEvent", tasDayStateString(), int(_tasTickClock));
               }
               catch(_eDy:Error) {}
            }
         }
         catch(_eEv:Error) {}
      }
      
      private static function tasActiveEngine() : *
      {
         try
         {
            if(GameEngine.instance != null) { return GameEngine.instance; }
            if(GameEngineClassic.instance != null) { return GameEngineClassic.instance; }
            if(GameEnginePayload.instance != null) { return GameEnginePayload.instance; }
            if(GameEngineSandbox.instance != null) { return GameEngineSandbox.instance; }
         }
         catch(_tasGeE:Error)
         {
         }
         return null;
      }
      
      private static function tasActivePlayer() : *
      {
         try
         {
            var ge:* = tasActiveEngine();
            if(ge == null) { return null; }
            return ge.player;
         }
         catch(_tasGeP:Error)
         {
            return null;
         }
      }
      
      private static function tasPlayerGearList(pl:*) : *
      {
         if(pl == null) { return null; }
         try { return pl.tasGearList(); } catch(_eGear0:Error) {}
         try { return pl._gearList; } catch(_eGear1:Error) {}
         return null;
      }
      
      private static function tasCutsceneVisible() : Boolean
      {
         try
         {
            var layer:* = Main.mainLayer;
            if(layer == null) { return false; }
            var i:int = 0;
            while(i < layer.numChildren)
            {
               var cn:String = getQualifiedClassName(layer.getChildAt(i));
               if(cn.indexOf("Cutscene") >= 0 || cn.indexOf("InputBox") >= 0)
               {
                  return true;
               }
               i++;
            }
         }
         catch(_tasCsE:Error)
         {
         }
         return false;
      }
      
      private static function tasFindByProps(root:*, names:Array, depth:int) : *
      {
         if(root == null || depth < 0) { return null; }
         var i:int = 0;
         try
         {
            var ok:Boolean = true;
            i = 0;
            while(i < names.length)
            {
               try
               {
                  var v:* = root[String(names[i])];
                  if(v == null) { ok = false; break; }
               }
               catch(_eProp:Error)
               {
                  ok = false;
                  break;
               }
               i++;
            }
            if(ok) { return root; }
         }
         catch(_eRoot:Error)
         {
         }
         var c:int = 0;
         try { c = int(root.numChildren); }
         catch(_eNum:Error) { return null; }
         i = 0;
         while(i < c)
         {
            var ch:* = null;
            try { ch = root.getChildAt(i); }
            catch(_eChild:Error) { ch = null; }
            if(ch != null)
            {
               var found:* = tasFindByProps(ch,names,depth - 1);
               if(found != null) { return found; }
            }
            i++;
         }
         return null;
      }
      
      private static function tasFindAbortButton() : *
      {
         var root:* = null;
         try { root = Main.mainLayer; } catch(_eAr0:Error) { root = null; }
         var found:* = tasFindByProps(root,["circleTimer","abortWarning","button"],10);
         if(found != null) { return found; }
         try { root = Main.mainLayer.stage; } catch(_eAr1:Error) { root = null; }
         return tasFindByProps(root,["circleTimer","abortWarning","button"],12);
      }
      
      private static function tasAbortButtonRegistered(btn:*) : Boolean
      {
         if(btn == null) { return false; }
         try { if(btn.abortWarning != null && Boolean(btn.abortWarning.visible)) { return true; } } catch(_eReg0:Error) {}
         try { if(btn.circleTimer != null && Boolean(btn.circleTimer.visible)) { return true; } } catch(_eReg1:Error) {}
         return false;
      }
      
      private static function tasFindResultScreen() : *
      {
         var root:* = null;
         try { root = Main.mainLayer; } catch(_eRs0:Error) { root = null; }
         var found:* = tasFindByProps(root,["resultScreen","dim"],10);
         if(found != null) { return found; }
         try { root = Main.mainLayer.stage; } catch(_eRs1:Error) { root = null; }
         return tasFindByProps(root,["resultScreen","dim"],12);
      }
      
      private static function tasResultAdvanceTap() : void
      {
         try { Input.instance.pressVirtualKey(13); } catch(_eTap0:Error) {}
         try { Input.instance.releaseVirtualKey(13); } catch(_eTap1:Error) {}
      }
      
      private static function tasPilotBindKeys() : void
      {
         try
         {
            var im:* = Input.instance;
            if(im == null) { return; }
            if(Input.boost1 != null) { im.changeCommandTriggers(Input.boost1,[49]); }
            if(Input.boost2 != null) { im.changeCommandTriggers(Input.boost2,[50]); }
            if(Input.boost3 != null) { im.changeCommandTriggers(Input.boost3,[51]); }
            if(Input.boost4 != null) { im.changeCommandTriggers(Input.boost4,[52]); }
            if(Input.metaBoost != null) { im.changeCommandTriggers(Input.metaBoost,[87,38,90]); }
            if(Input.metaLeft != null) { im.changeCommandTriggers(Input.metaLeft,[65,37,81]); }
            if(Input.metaRight != null) { im.changeCommandTriggers(Input.metaRight,[68,39]); }
         }
         catch(_ePb:Error)
         {
         }
      }
      
      private static function tasPilotReleaseBoosts() : void
      {
         try { Input.instance.releaseVirtualKey(49); } catch(_eRb0:Error) {}
         try { Input.instance.releaseVirtualKey(50); } catch(_eRb1:Error) {}
         try { Input.instance.releaseVirtualKey(51); } catch(_eRb2:Error) {}
         try { Input.instance.releaseVirtualKey(52); } catch(_eRb3:Error) {}
         try { Input.instance.releaseVirtualKey(87); } catch(_eRb4:Error) {}
         try { Input.instance.releaseVirtualKey(38); } catch(_eRb5:Error) {}
         try { Input.instance.releaseVirtualKey(90); } catch(_eRb6:Error) {}
      }
      
      private static function tasPilotReleaseKeys() : void
      {
         try { Input.instance.releaseVirtualKey(65); } catch(_ePk0:Error) {}
         try { Input.instance.releaseVirtualKey(68); } catch(_ePk1:Error) {}
         tasPilotReleaseBoosts();
      }
      
      private static function tasPilotResetFlight() : void
      {
         if(_tasPilotBoostActiveUntil >= 0) { tasPilotReleaseBoosts(); }
         if(_tasPilotSteer != 0)
         {
            try { Input.instance.releaseVirtualKey(65); } catch(_ePr0:Error) {}
            try { Input.instance.releaseVirtualKey(68); } catch(_ePr1:Error) {}
         }
         _tasPilotFlightStartFrame = -1;
         _tasPilotBoostFiredOnStart = false;
         _tasPilotBoostActiveUntil = -1;
         _tasPilotConditionsFired = "";
         _tasPilotAirborne = false;
         _tasPilotElapsed = -1;
         _tasPilotRotation = NaN;
         _tasPilotError = NaN;
         _tasPilotRotVel = NaN;
         _tasPilotSteer = 0;
         _tasPilotRotLast = NaN;
         _tasPilotRotLastFrame = -1;
      }
      
      private static function tasAbortResetState() : void
      {
         _tasAbortEnabled = false;
         _tasAbortAfter = -1;
         _tasAbortTriggered = false;
         _tasAbortRegistered = false;
         _tasAbortHolding = false;
         _tasAbortRetryDown = false;
         _tasAbortPressFrame = -1;
         _tasAbortRegisteredFrame = -1;
         _tasAbortTriggeredFrame = -1;
         _tasAbortPressMs = -1;
         _tasAbortRegisteredMs = -1;
         _tasAbortTriggeredMs = -1;
         _tasTakeoffMs = -1;
         _tasResultSeenMs = -1;
         _tasAbortPhase = "";
         _tasTakeoffFrame = -1;
         _tasResultSeen = false;
         _tasResultSeenFrame = -1;
         _tasResultSeenSwfFrame = -1;
         _tasTakeoffSwfFrame = -1;
         _tasAbortTriggeredSwfFrame = -1;
         _tasAbortRegisteredSwfFrame = -1;
         _tasAbortPressSwfFrame = -1;
         try { Input.instance.releaseVirtualKey(13); } catch(_eArR:Error) {}
      }
      
      private static function tasPilotFireBoosts(mask:int, mode:String, duration:int) : void
      {
         var keys:Array = [49,50,51,52];
         var i:int = 0;
         while(i < 4)
         {
            if((mask & (1 << i)) != 0)
            {
               try { Input.instance.pressVirtualKey(int(keys[i])); } catch(_eFb:Error) {}
            }
            i++;
         }
         if(mode == "tap")
         {
            _tasPilotBoostActiveUntil = _tasTickClock + 3;
         }
         else
         {
            if(duration < 1) { duration = 1; }
            _tasPilotBoostActiveUntil = _tasTickClock + duration;
         }
      }
      
      private static function tasPilotTick(player:*) : void
      {
         if(player == null) { return; }
         var ge:* = tasActiveEngine();
         if(ge == null) { return; }
         var rot:Number = NaN;
         var err:Number = NaN;
         var airborne:Boolean = false;
         var elapsed:int = 0;
         var altitude:Number = NaN;
         var speed:Number = NaN;
         var boostIdx:int = 0;
         var boostObj:* = null;
         var bc:* = null;
         var i:int = 0;
         var mask:int = 0;
         var fired:Boolean = false;
         try
         {
            var ticking:Boolean = Boolean(player.enableTicking);
            var alt:Number = NaN;
            try { alt = Number(ge.ground.groundLevel - player.getPositionY()); } catch(_eAlt0:Error) { alt = NaN; }
            if(ticking)
            {
               if(!isNaN(alt) && alt > 50) { airborne = true; }
               if(!airborne)
               {
                  try { airborne = !Boolean(player.isTouchingGround); } catch(_eTouch:Error) { airborne = true; }
               }
            }
            if(!airborne)
            {
               _tasPilotFlightStartFrame = -1;
               _tasPilotElapsed = -1;
               _tasPilotBoostFiredOnStart = false;
               if(_tasPilotBoostActiveUntil >= 0)
               {
                  _tasPilotBoostActiveUntil = -1;
                  tasPilotReleaseBoosts();
               }
               if(_tasPilotSteer != 0)
               {
                  try { Input.instance.releaseVirtualKey(65); } catch(_eAir0:Error) {}
                  try { Input.instance.releaseVirtualKey(68); } catch(_eAir1:Error) {}
               }
               _tasPilotRotLast = NaN;
               _tasPilotRotLastFrame = -1;
               _tasPilotRotVel = NaN;
               _tasPilotRotation = NaN;
               _tasPilotError = NaN;
               _tasPilotSteer = 0;
               return;
            }
            _tasPilotAirborne = true;
            if(_tasPilotFlightStartFrame < 0)
            {
               _tasPilotFlightStartFrame = _tasTickClock;
               if(_tasTakeoffFrame < 0)
               {
                  _tasTakeoffFrame = _tasTickClock;
                  _tasTakeoffSwfFrame = tasSwfPlannerFrame();
                  if(_tasTakeoffMs < 0) { _tasTakeoffMs = getTimer(); }
               }
               _tasPilotBoostFiredOnStart = false;
               _tasPilotConditionsFired = "";
            }
            if(!_tasPilotEnabled) { return; }
            elapsed = _tasTickClock - _tasPilotFlightStartFrame;
            _tasPilotElapsed = elapsed;
            // --- steering ---
            rot = NaN;
            try { rot = Number(player.getMovieClip().rotation); } catch(_eRot0:Error) { rot = NaN; }
            if(isNaN(rot))
            {
               try { rot = Number(player.rotation); } catch(_eRot1:Error) { rot = NaN; }
            }
            _tasPilotRotation = rot;
            if(!isNaN(rot))
            {
               err = rot - _tasPilotTiltTarget;
               while(err > 180) { err -= 360; }
               while(err < -180) { err += 360; }
               _tasPilotError = err;
               var dRot:Number = 0;
               var frameNow:int = _tasTickClock;
               if(!isNaN(_tasPilotRotLast) && _tasPilotRotLastFrame >= 0 && frameNow - _tasPilotRotLastFrame <= 2)
               {
                  dRot = rot - _tasPilotRotLast;
                  while(dRot > 180) { dRot -= 360; }
                  while(dRot < -180) { dRot += 360; }
                  if(dRot > 40) { dRot = 40; }
                  if(dRot < -40) { dRot = -40; }
                  _tasPilotRotVel = dRot;
               }
               else
               {
                  _tasPilotRotVel = NaN;
               }
               _tasPilotRotLast = rot;
               _tasPilotRotLastFrame = frameNow;
               var predErr:Number = err + dRot * 2;
               while(predErr > 180) { predErr -= 360; }
               while(predErr < -180) { predErr += 360; }
               if(predErr > _tasPilotTiltDeadband)
               {
                  try { Input.instance.pressVirtualKey(65); } catch(_eSt0:Error) {}
                  try { Input.instance.releaseVirtualKey(68); } catch(_eSt1:Error) {}
                  _tasPilotSteer = -1;
               }
               else if(predErr < -_tasPilotTiltDeadband)
               {
                  try { Input.instance.pressVirtualKey(68); } catch(_eSt2:Error) {}
                  try { Input.instance.releaseVirtualKey(65); } catch(_eSt3:Error) {}
                  _tasPilotSteer = 1;
               }
               else
               {
                  try { Input.instance.releaseVirtualKey(65); } catch(_eSt4:Error) {}
                  try { Input.instance.releaseVirtualKey(68); } catch(_eSt5:Error) {}
                  _tasPilotSteer = 0;
               }
            }
            // --- active boost window release ---
            if(_tasPilotBoostActiveUntil >= 0 && _tasTickClock >= _tasPilotBoostActiveUntil)
            {
               tasPilotReleaseBoosts();
               _tasPilotBoostActiveUntil = -1;
            }
            // --- boost on start ---
            if(_tasPilotBoostOnStart && !_tasPilotBoostFiredOnStart && elapsed <= 3)
            {
               _tasPilotBoostFiredOnStart = true;
               mask = _tasPilotBoostMask;
               if(mask == 0) { mask = 15; }
               tasPilotFireBoosts(mask,_tasPilotBoostMode,_tasPilotBoostDuration);
            }
            // --- conditions ---
            try { altitude = Number(ge.ground.groundLevel - player.getPositionY()); } catch(_eAlt1:Error) { altitude = NaN; }
            try { speed = Number(player.speed); } catch(_eSpd:Error) { speed = NaN; }
            if(!isNaN(_tasPilotBoostOnHeightK) && !isNaN(altitude))
            {
               if(_tasPilotConditionsFired.indexOf("height") < 0 && altitude >= _tasPilotBoostOnHeightK * 1000)
               {
                  _tasPilotConditionsFired += "height,";
                  mask = _tasPilotBoostMask;
                  if(mask == 0) { mask = 15; }
                  tasPilotFireBoosts(mask,_tasPilotBoostMode,_tasPilotBoostDuration);
               }
            }
            if(_tasPilotBoostOnTime >= 0)
            {
               if(_tasPilotConditionsFired.indexOf("time") < 0 && elapsed >= _tasPilotBoostOnTime)
               {
                  _tasPilotConditionsFired += "time,";
                  mask = _tasPilotBoostMask;
                  if(mask == 0) { mask = 15; }
                  tasPilotFireBoosts(mask,_tasPilotBoostMode,_tasPilotBoostDuration);
               }
            }
            if(!isNaN(_tasPilotBoostOnSpeed) && !isNaN(speed))
            {
               if(_tasPilotConditionsFired.indexOf("speed") < 0 && speed < _tasPilotBoostOnSpeed)
               {
                  _tasPilotConditionsFired += "speed,";
                  mask = _tasPilotBoostMask;
                  if(mask == 0) { mask = 15; }
                  tasPilotFireBoosts(mask,_tasPilotBoostMode,_tasPilotBoostDuration);
               }
            }
            if(_tasPilotBoostOnFuel && _tasPilotConditionsFired.indexOf("fuel") < 0)
            {
               fired = false;
               try
               {
                  var gearList:* = tasPlayerGearList(player);
                  if(gearList != null)
                  {
                     i = 0;
                     while(i < gearList.length)
                     {
                        bc = gearList[i];
                        if(bc != null && bc.boosts != null)
                        {
                           boostIdx = 0;
                           while(boostIdx < bc.boosts.length)
                           {
                              boostObj = bc.boosts[boostIdx];
                              if(boostObj != null)
                              {
                                 try { if(Boolean(boostObj.isOutOfFuel())) { fired = true; } } catch(_eFuel0:Error) {}
                              }
                              boostIdx++;
                           }
                        }
                        i++;
                     }
                  }
               }
               catch(_eFuel1:Error) {}
               if(fired)
               {
                  _tasPilotConditionsFired += "fuel,";
                  mask = _tasPilotBoostMask;
                  if(mask == 0) { mask = 15; }
                  tasPilotFireBoosts(mask,_tasPilotBoostMode,_tasPilotBoostDuration);
               }
            }
         }
         catch(_ePilot:Error)
         {
         }
      }
      
      private static function tasAbortTick() : void
      {
         var ge:* = null;
         var btn:* = null;
         var rs:* = null;
         var rel:int = 0;
         var takeoffFrame:int = -1;
         try
         {
            ge = tasActiveEngine();
            try
            {
               if(ge != null && ge.player != null && Boolean(ge.player.enableTicking) && _tasTakeoffFrame < 0)
               {
                  _tasTakeoffFrame = _tasTickClock;
                  _tasTakeoffSwfFrame = tasSwfPlannerFrame();
                  if(_tasTakeoffMs < 0) { _tasTakeoffMs = getTimer(); }
               }
            }
            catch(_eAbTo:Error) {}
            rs = null;
            if(_tasAbortTriggered || _tasResultSeen || _tasTakeoffFrame >= 0 || _tasPilotAirborne)
            {
               rs = tasFindResultScreen();
            }
            if(rs != null)
            {
               _tasAbortPhase = "result";
               if(!_tasResultSeen)
               {
                  _tasResultSeen = true;
                  _tasResultSeenFrame = _tasTickClock;
                  _tasResultSeenSwfFrame = tasSwfPlannerFrame();
                  _tasResultSeenMs = getTimer();
                  tasPilotReleaseKeys();
                  _tasPilotSteer = 0;
                  _tasPilotBoostActiveUntil = -1;
               }
               if(_tasAbortHolding)
               {
                  _tasAbortHolding = false;
                  try { Input.instance.releaseVirtualKey(13); } catch(_eAbRes:Error) {}
               }
               try
               {
                  if(rs.resultScreen != null)
                  {
                     if(Boolean(rs.resultScreen.animationCompleted))
                     {
                        tasResultAdvanceTap();
                        _tasAbortPhase = "result-exit";
                     }
                     else
                     {
                        tasResultAdvanceTap();
                        _tasAbortPhase = "result-skip";
                     }
                  }
               }
               catch(_eAbRs:Error)
               {
               }
               return;
            }
            if(_tasResultSeen)
            {
               if(ge == null)
               {
                  _tasAbortPhase = "post-result";
                  _tasAbortEnabled = false;
                  _tasAbortTriggered = false;
                  _tasFlightDone = true;
                  tasPilotReleaseKeys();
                  _tasPilotSteer = 0;
                  _tasPilotBoostActiveUntil = -1;
               }
               return;
            }
            if(!_tasAbortEnabled || _tasAbortAfter < 0) { return; }
            if(ge == null || ge.player == null) { return; }
            var player:* = ge.player;
            if(Boolean(player.enableTicking))
            {
               if(_tasTakeoffFrame < 0)
               {
                  _tasTakeoffFrame = _tasTickClock;
                  _tasTakeoffSwfFrame = tasSwfPlannerFrame();
                  if(_tasTakeoffMs < 0) { _tasTakeoffMs = getTimer(); }
               }
            }
            else
            {
               return;
            }
            takeoffFrame = _tasTakeoffFrame;
            rel = takeoffFrame >= 0 ? _tasTickClock - takeoffFrame : -1;
            if(rel < 0) { return; }
            if(!_tasAbortTriggered && rel >= _tasAbortAfter)
            {
               _tasAbortTriggered = true;
               _tasAbortTriggeredFrame = _tasTickClock;
               _tasAbortTriggeredSwfFrame = tasSwfPlannerFrame();
               _tasAbortTriggeredMs = getTimer();
               _tasAbortPhase = "triggered";
            }
            if(!_tasAbortTriggered) { return; }
            btn = tasFindAbortButton();
            if(btn == null)
            {
               _tasAbortPhase = "waiting-button";
               try { Input.instance.pressVirtualKey(13); } catch(_eAbW0:Error) {}
               try { Input.instance.releaseVirtualKey(13); } catch(_eAbW1:Error) {}
               return;
            }
            if(_tasAbortHolding)
            {
               try { Input.instance.pressVirtualKey(13); } catch(_eAbH0:Error) {}
               _tasAbortPhase = "holding";
               if(tasAbortButtonRegistered(btn))
               {
                  _tasAbortRegistered = true;
                  if(_tasAbortRegisteredSwfFrame < 0) { _tasAbortRegisteredSwfFrame = tasSwfPlannerFrame(); }
                  if(_tasAbortPressSwfFrame < 0) { _tasAbortPressSwfFrame = tasSwfPlannerFrame(); }
               }
               return;
            }
            if(tasAbortButtonRegistered(btn))
            {
               _tasAbortRegistered = true;
               _tasAbortRegisteredFrame = _tasTickClock;
               _tasAbortPressFrame = _tasTickClock;
               _tasAbortRegisteredSwfFrame = tasSwfPlannerFrame();
               _tasAbortPressSwfFrame = tasSwfPlannerFrame();
               _tasAbortRegisteredMs = getTimer();
               _tasAbortPressMs = _tasAbortRegisteredMs;
               _tasAbortHolding = true;
               _tasAbortPhase = "holding";
               try { Input.instance.pressVirtualKey(13); } catch(_eAbH1:Error) {}
               return;
            }
            _tasAbortPhase = "retry";
            _tasAbortPressFrame = _tasTickClock;
            _tasAbortPressSwfFrame = tasSwfPlannerFrame();
            _tasAbortPressMs = getTimer();
            try { Input.instance.releaseVirtualKey(13); } catch(_eAbR0:Error) {}
            try { Input.instance.pressVirtualKey(13); } catch(_eAbR1:Error) {}
            _tasAbortRetryDown = true;
            if(tasAbortButtonRegistered(btn))
            {
               _tasAbortRegistered = true;
               _tasAbortRegisteredFrame = _tasTickClock;
               _tasAbortRegisteredSwfFrame = tasSwfPlannerFrame();
               _tasAbortRegisteredMs = getTimer();
               _tasAbortHolding = true;
               _tasAbortPhase = "holding";
               try { Input.instance.pressVirtualKey(13); } catch(_eAbR2:Error) {}
            }
         }
         catch(_eAbort:Error)
         {
         }
      }
      
      private static function tasDayKey(param1:int, param2:Boolean) : void
      {
         try
         {
            var im:* = Input.instance;
            if(im == null) { return; }
            if(param2)
            {
               if(_tasDayPressed.indexOf(param1) < 0) { _tasDayPressed.push(param1); }
               im.pressVirtualKey(param1);
            }
            else
            {
               var idx:int = _tasDayPressed.indexOf(param1);
               if(idx >= 0) { _tasDayPressed.splice(idx,1); }
               im.releaseVirtualKey(param1);
            }
         }
         catch(_tasKeyE:Error)
         {
         }
      }
      
      private static function tasDayReleaseKeys() : void
      {
         var i:int = _tasDayPressed.length - 1;
         while(i >= 0)
         {
            var code:int = int(_tasDayPressed[i]);
            try
            {
               Input.instance.releaseVirtualKey(code);
            }
            catch(_tasRelE:Error)
            {
            }
            i--;
         }
         _tasDayPressed = [];
      }
      
      private static function tasDayAngleSetKey(param1:Boolean, param2:Boolean) : void
      {
         var code:int = param1 ? 65 : 68;
         var was:Boolean = param1 ? _tasDayAngleLeftDown : _tasDayAngleRightDown;
         if(was == param2) { return; }
         if(param1) { _tasDayAngleLeftDown = param2; }
         else { _tasDayAngleRightDown = param2; }
         try
         {
            if(param2) { Input.instance.pressVirtualKey(code); }
            else { Input.instance.releaseVirtualKey(code); }
         }
         catch(_tasAngKeyE:Error)
         {
         }
      }
      
      private static function tasDayAngleReleaseKeys() : void
      {
         tasDayAngleSetKey(true,false);
         tasDayAngleSetKey(false,false);
      }
      
      private static function tasBfTrackTick() : void
      {
         try
         {
            var geT:* = tasActiveEngine();
            var gmT:String = "";
            try { gmT = String(ProfileState.instance.currentGameState.gameMode); } catch(_eBfTrMode:Error) {}
            var fhT:Number = NaN;
            if(gmT == "Classic Mode") { try { fhT = Number(Global.classicModeGoal); } catch(_eBfTrFh1:Error) {} }
            else if(gmT == "Payload Mode") { fhT = 200000; }
            else { try { fhT = Number(Global.spaceAltitude); } catch(_eBfTrFh2:Error) {} }
            if(!isNaN(fhT) && fhT > 0) { _tasFlightFinishAlt = fhT; }
            if(geT != null)
            {
               try
               {
                  var sodT:* = StatsOfTheDay.instance;
                  if(sodT != null)
                  {
                     var maT:Number = Number(sodT.maxAltitude);
                     var msT:Number = Number(sodT.maxSpeed);
                     var mdlT:Number = Number(sodT.maxDistanceLeft);
                     var mdrT:Number = Number(sodT.maxDistanceRight);
                     if(!isNaN(maT) && maT > _tasFlightMaxAlt) { _tasFlightMaxAlt = maT; }
                     if(!isNaN(msT) && msT > _tasFlightMaxSpeed) { _tasFlightMaxSpeed = msT; }
                     if(!isNaN(mdlT) && mdlT < _tasFlightMaxDistL) { _tasFlightMaxDistL = mdlT; }
                     if(!isNaN(mdrT) && mdrT > _tasFlightMaxDistR) { _tasFlightMaxDistR = mdrT; }
                     try { var tmT:Number = Number(sodT.timeElapsed); if(!isNaN(tmT) && tmT > _tasFlightTimeMs) { _tasFlightTimeMs = tmT; } } catch(_eBfTrTm:Error) {}
                  }
               }
               catch(_eBfTrSod:Error) {}
            }
            if(gmT == "Classic Mode")
            {
               try
               {
                  var cgT:Number = Number(Global.classicModeGoal);
                  if(_tasFlightMaxDistR >= cgT || (Global.originalBalance && _tasFlightMaxDistL <= -cgT)) { _tasFlightFinish = true; }
               }
               catch(_eBfTrCg:Error) {}
            }
            else if(!isNaN(fhT) && fhT > 0 && _tasFlightMaxAlt >= fhT) { _tasFlightFinish = true; }
            if(_tasSpaceSeen) { _tasFlightFinish = true; }
            if(_tasResultSeen && isNaN(_tasFlightResultCash))
            {
               try
               {
                  var rsT:* = tasFindResultScreen();
                  if(rsT != null && rsT.resultScreen != null)
                  {
                     var tcT:Number = Number(rsT.resultScreen.getTotalCash());
                     if(!isNaN(tcT)) { _tasFlightResultCash = tcT; }
                  }
               }
               catch(_eBfTrRc:Error) {}
            }
         }
         catch(_eBfTrack:Error) {}
      }

      private static function tasDayCleanup() : void
      {
         try { Slingshot.tasHoldLimit = 0; } catch(_eSlLim0:Error) {}
         tasDayReleaseKeys();
         tasDayAngleReleaseKeys();
         tasPilotResetFlight();
         tasAbortResetState();
         _tasFlightDone = false;
         _tasFlightMaxAlt = 0;
         _tasFlightMaxSpeed = 0;
         _tasFlightMaxDistL = 0;
         _tasFlightMaxDistR = 0;
         _tasFlightFinishAlt = NaN;
         _tasFlightFinish = false;
         _tasFlightResultCash = NaN;
         _tasFlightTimeMs = 0;
         _tasDayActive = false;
         _tasDayReady = false;
         _tasDayPhase = "idle";
         _tasDayClock = 0;
         _tasDayLauncher = "";
         _tasDayActualLauncher = "";
         _tasDayMode = "none";
         _tasDayFrame = -1;
         _tasDayReadyFrame = -1;
         _tasDayReadyTick = -1;
         _tasDayReadySwfFrame = -1;
         _tasDayReadyMs = -1;
         _tasDayDoneTick = -1;
         _tasDayDoneSwfFrame = -1;
         _tasDayDoneMs = -1;
         _tasDayClicks = 1;
         _tasDayOffset = 0;
         _tasDayHold = 1;
         _tasDayGap = 2;
         _tasDayKeyCode = 90;
         _tasDayEvents = [];
         _tasDayEventIndex = 0;
         _tasDayApplied = 0;
         _tasDayError = "";
         _tasDayAngleEnabled = false;
         _tasDayAngleTarget = NaN;
         _tasDayAngleActual = NaN;
         _tasDayAngleError = NaN;
         _tasDayAngleVel = NaN;
         _tasDayAngleSettled = false;
      }
      
      private static function tasParseDayEvents(param1:String) : Array
      {
         var out:Array = [];
         if(param1 == null || param1 == "") { return out; }
         var items:Array = String(param1).split(",");
         var i:int = 0;
         while(i < items.length)
         {
            var it:String = String(items[i]);
            var p:Array = it.split(":");
            if(p.length >= 2)
            {
               var fr:int = int(Number(p[0]));
               if(fr < 0) { fr = 0; }
               var ty:String = String(p[1]).toLowerCase();
               var ky:int = p.length >= 3 ? int(Number(p[2])) : 90;
               if(ty == "down" || ty == "up")
               {
                  out.push({frame:fr,type:ty,key:ky});
               }
            }
            i++;
         }
         // Stable bubble sort by frame (same as legacy normalizeDayEvents).
         i = 0;
         while(i < out.length)
         {
            var j:int = i + 1;
            while(j < out.length)
            {
               if(int(out[j].frame) < int(out[i].frame))
               {
                  var tmp:* = out[i];
                  out[i] = out[j];
                  out[j] = tmp;
               }
               j++;
            }
            i++;
         }
         return out;
      }
      
      private static function tasDayStateString() : String
      {
         try { tasBfTrackTick(); } catch(_eBfTrCall:Error) {}
         var actual:String = _tasDayActualLauncher;
         if(actual == "")
         {
            try { actual = String(ProfileState.instance.currentGameState.launcher.id); }
            catch(_tasActE:Error) { actual = ""; }
         }
         var scr:String = tasScreenState();
         var ge:* = tasActiveEngine();
         var pl:* = null;
         try { pl = ge != null ? ge.player : null; } catch(_eStPl:Error) { pl = null; }
         var ticking:String = "0";
         try { if(pl != null && Boolean(pl.enableTicking)) { ticking = "1"; } } catch(_eStTk:Error) {}
         var gearCount:int = -1;
         try
         {
            var gl:* = tasPlayerGearList(pl);
            if(gl != null) { gearCount = int(gl.length); }
         }
         catch(_eStGear:Error)
         {
         }
         return "ok|phase=" + _tasDayPhase + "|active=" + (_tasDayActive ? "1" : "0") + "|ready=" + (_tasDayReady ? "1" : "0") + "|want=" + _tasDayLauncher + "|actual=" + actual + "|mode=" + _tasDayMode + "|frame=" + _tasDayFrame + "|clicks=" + _tasDayClicks + "|offset=" + _tasDayOffset + "|hold=" + _tasDayHold + "|gap=" + _tasDayGap + "|key=" + _tasDayKeyCode + "|applied=" + _tasDayApplied + "|events=" + _tasDayEvents.length + "|readyFrame=" + _tasDayReadyFrame + "|dayReadyTick=" + _tasDayReadyTick + "|dayReadyMs=" + String(_tasDayReadyMs) + "|dayDoneTick=" + _tasDayDoneTick + "|dayDoneMs=" + String(_tasDayDoneMs) + "|pullTicks=" + Slingshot.tasLastPullTicks + "|pullNorm=" + tasFmt6(Slingshot.tasLastPullNorm) + "|pullStep=" + tasFmt6(Slingshot.tasLastPullStep) + "|powerMult=" + tasFmt6(Slingshot.tasLastPowerMult) + "|angle=" + (_tasDayAngleEnabled ? tasNum(_tasDayAngleTarget) : "off") + "|angleActual=" + (isNaN(_tasDayAngleActual) ? "nan" : tasNum(_tasDayAngleActual)) + "|angleError=" + (isNaN(_tasDayAngleError) ? "nan" : tasNum(_tasDayAngleError)) + "|settled=" + (_tasDayAngleSettled ? "1" : "0") + "|pilotCfg=" + (_tasPilotConfigured ? "1" : "0") + "|pilotDis=" + (_tasPilotDisabled ? "1" : "0") + "|pilotEn=" + (_tasPilotEnabled ? "1" : "0") + "|pilotAir=" + (_tasPilotAirborne ? "1" : "0") + "|pilotStart=" + _tasPilotFlightStartFrame + "|pilotElapsed=" + _tasPilotElapsed + "|tiltTarget=" + tasNum(_tasPilotTiltTarget) + "|tiltDeadband=" + tasNum(_tasPilotTiltDeadband) + "|pilotRot=" + (isNaN(_tasPilotRotation) ? "nan" : tasNum(_tasPilotRotation)) + "|pilotErr=" + (isNaN(_tasPilotError) ? "nan" : tasNum(_tasPilotError)) + "|pilotVel=" + (isNaN(_tasPilotRotVel) ? "nan" : tasNum(_tasPilotRotVel)) + "|pilotSteer=" + _tasPilotSteer + "|boostMask=" + _tasPilotBoostMask + "|boostMode=" + _tasPilotBoostMode + "|boostDur=" + _tasPilotBoostDuration + "|boostActive=" + _tasPilotBoostActiveUntil + "|boostStart=" + (_tasPilotBoostOnStart ? "1" : "0") + "|boostFired=" + _tasPilotConditionsFired + "|ticking=" + ticking + "|gearCount=" + gearCount + "|takeoff=" + _tasTakeoffFrame + "|takeoffMs=" + String(_tasTakeoffMs) + "|clock=" + _tasTickClock + "|swfNow=" + String(getTimer()) + "|abortEn=" + (_tasAbortEnabled ? "1" : "0") + "|abortAfter=" + _tasAbortAfter + "|abortTrig=" + (_tasAbortTriggered ? "1" : "0") + "|abortTrigFrame=" + _tasAbortTriggeredFrame + "|abortTrigMs=" + String(_tasAbortTriggeredMs) + "|abortReg=" + (_tasAbortRegistered ? "1" : "0") + "|abortRegFrame=" + _tasAbortRegisteredFrame + "|abortRegMs=" + String(_tasAbortRegisteredMs) + "|abortPressFrame=" + _tasAbortPressFrame + "|abortPressMs=" + String(_tasAbortPressMs) + "|abortHold=" + (_tasAbortHolding ? "1" : "0") + "|abortPhase=" + _tasAbortPhase + "|resultSeen=" + (_tasResultSeen ? "1" : "0") + "|resultFrame=" + _tasResultSeenFrame + "|resultMs=" + String(_tasResultSeenMs) + "|flightDone=" + (_tasFlightDone ? "1" : "0") + "|maxAlt=" + tasTraceNum(_tasFlightMaxAlt) + "|maxSpeed=" + tasTraceNum(_tasFlightMaxSpeed) + "|maxDistLeft=" + tasTraceNum(_tasFlightMaxDistL) + "|maxDistRight=" + tasTraceNum(_tasFlightMaxDistR) + "|finishAlt=" + tasTraceNum(_tasFlightFinishAlt) + "|finishReached=" + (_tasFlightFinish ? "1" : "0") + "|resultCash=" + (isNaN(_tasFlightResultCash) ? "nan" : tasNum(_tasFlightResultCash)) + "|flightTimeMs=" + tasTraceNum(_tasFlightTimeMs) + "|acceptedF=" + _tasAcceptedFrame + "|plannerFrame=" + tasSwfPlannerFrame() + "|dayReadyF=" + _tasDayReadySwfFrame + "|dayDoneF=" + _tasDayDoneSwfFrame + "|takeoffF=" + _tasTakeoffSwfFrame + "|abortTrigF=" + _tasAbortTriggeredSwfFrame + "|abortRegF=" + _tasAbortRegisteredSwfFrame + "|abortPressF=" + _tasAbortPressSwfFrame + "|resultF=" + _tasResultSeenSwfFrame + "|screen=" + scr + "|error=" + _tasDayError;
      }
      
      private static function tasDayBegin(param1:String, param2:String, param3:String) : String
      {
         var prevAngleOn:Boolean = _tasDayAngleEnabled;
         var prevAngleTarget:Number = _tasDayAngleTarget;
         tasDayCleanup();
         if(prevAngleOn && !isNaN(prevAngleTarget))
         {
            _tasDayAngleEnabled = true;
            _tasDayAngleTarget = prevAngleTarget;
         }
         _tasDayLauncher = tasDayNorm(param1);
         _tasDayMode = tasTrim2(param2).toLowerCase();
         if(_tasDayMode == "") { _tasDayMode = "none"; }
         if(_tasDayMode != "none" && _tasDayMode != "click" && _tasDayMode != "special")
         {
            _tasDayPhase = "error";
            _tasDayError = "DAY unknown mode: " + _tasDayMode;
            return "err|msg=" + _tasDayError;
         }
         var pstr:String = String(param3 == null ? "" : param3);
         var parts:Array = pstr.split(";");
         var i:int = 0;
         var sawPilot:Boolean = false;
         while(i < parts.length)
         {
            var kv:String = String(parts[i]);
            var eq:int = kv.indexOf("=");
            if(eq > 0)
            {
               var k:String = kv.substring(0,eq).toLowerCase();
               var v:String = kv.substring(eq + 1);
               var vl:String = v.toLowerCase();
               var vb:Boolean = vl == "1" || vl == "true" || vl == "yes" || vl == "on";
               if(k == "clicks") { _tasDayClicks = int(Number(v)); }
               else if(k == "offset") { _tasDayOffset = int(Number(v)); }
               else if(k == "hold") { _tasDayHold = int(Number(v)); }
               else if(k == "gap") { _tasDayGap = int(Number(v)); }
               else if(k == "key") { _tasDayKeyCode = int(Number(v)); }
               else if(k == "events") { _tasDayEvents = tasParseDayEvents(v); }
               else if(k == "angle")
               {
                  var al:String = vl;
                  if(al == "" || al == "off" || al == "none" || al == "clear" || al == "false")
                  {
                     tasDayAngleReleaseKeys();
                     _tasDayAngleEnabled = false;
                     _tasDayAngleTarget = NaN;
                  }
                  else
                  {
                     var an:Number = Number(v);
                     if(!isNaN(an))
                     {
                        _tasDayAngleTarget = an;
                        _tasDayAngleEnabled = true;
                     }
                  }
               }
               else if(k == "pilot")
               {
                  sawPilot = true;
                  _tasPilotConfigured = true;
                  _tasPilotDisabled = !vb;
                  _tasPilotEnabled = vb;
                  if(vb) { tasPilotBindKeys(); }
                  else { tasPilotReleaseKeys(); }
               }
               else if(k == "ptilt")
               {
                  if(vl == "" || vl == "off" || vl == "none" || vl == "up")
                  {
                     _tasPilotTiltTarget = 0;
                  }
                  else
                  {
                     var tn:Number = Number(v);
                     _tasPilotTiltTarget = isNaN(tn) ? 0 : tn;
                  }
               }
               else if(k == "pdeadband")
               {
                  var db:Number = Number(v);
                  if(!isNaN(db)) { _tasPilotTiltDeadband = db; }
               }
               else if(k == "pbooststart") { _tasPilotBoostOnStart = vb; }
               else if(k == "pboostmask")
               {
                  var bm:int = int(Number(v));
                  _tasPilotBoostMask = bm < 0 ? 15 : bm;
               }
               else if(k == "pboostmode") { _tasPilotBoostMode = vl == "hold" ? "hold" : "tap"; }
               else if(k == "pboostdur")
               {
                  var bdur:int = int(Number(v));
                  if(bdur < 1) { bdur = 1; }
                  if(bdur > 3600) { bdur = 3600; }
                  _tasPilotBoostDuration = bdur;
               }
               else if(k == "pheightk")
               {
                  if(vl == "" || vl == "off" || vl == "nan" || vl == "none")
                  {
                     _tasPilotBoostOnHeightK = NaN;
                  }
                  else
                  {
                     var hk:Number = Number(v);
                     _tasPilotBoostOnHeightK = isNaN(hk) ? NaN : hk;
                  }
               }
               else if(k == "ptime")
               {
                  if(vl == "" || vl == "off" || vl == "nan" || vl == "none")
                  {
                     _tasPilotBoostOnTime = -1;
                  }
                  else
                  {
                     var ptn:Number = Number(v);
                     _tasPilotBoostOnTime = isNaN(ptn) ? -1 : int(ptn);
                  }
               }
               else if(k == "pfuel") { _tasPilotBoostOnFuel = vb; }
               else if(k == "pspeed")
               {
                  if(vl == "" || vl == "off" || vl == "nan" || vl == "none")
                  {
                     _tasPilotBoostOnSpeed = NaN;
                  }
                  else
                  {
                     var psn:Number = Number(v);
                     _tasPilotBoostOnSpeed = isNaN(psn) ? NaN : psn;
                  }
               }
               else if(k == "abort")
               {
                  _tasAbortEnabled = vb;
                  if(vb && _tasAbortAfter < 0) { _tasAbortAfter = 50; }
                  if(!vb) { _tasAbortAfter = -1; }
               }
               else if(k == "abortafter")
               {
                  _tasAbortAfter = int(Number(v));
                  if(_tasAbortAfter < -1) { _tasAbortAfter = -1; }
                  _tasAbortEnabled = _tasAbortAfter >= 0;
               }
            }
            i++;
         }
         if(!sawPilot && _tasPilotConfigured && !_tasPilotDisabled) { _tasPilotEnabled = true; }
         if(_tasPilotEnabled) { tasPilotBindKeys(); }
         if(_tasAbortAfter < 0) { _tasAbortEnabled = false; }
         _tasFlightDone = false;
         if(_tasDayClicks < 0) { _tasDayClicks = 0; }
         if(_tasDayOffset < 0) { _tasDayOffset = 0; }
         if(_tasDayHold < 1) { _tasDayHold = 1; }
         if(_tasDayGap <= _tasDayHold) { _tasDayGap = _tasDayHold + 1; }
         if(_tasDayKeyCode == 0 || _tasDayKeyCode < -3 || _tasDayKeyCode > 255) { _tasDayKeyCode = 90; }
         if(_tasDayMode == "special" && _tasDayEvents.length == 0)
         {
            _tasDayPhase = "error";
            _tasDayError = "DAY special mode needs events";
            return "err|msg=" + _tasDayError;
         }
         if(_tasDayAngleEnabled)
         {
            try
            {
               var im:* = Input.instance;
               if(im != null && Input.metaLeft != null)
               {
                  im.changeCommandTriggers(Input.metaLeft,[65,37,81]);
               }
               if(im != null && Input.metaRight != null)
               {
                  im.changeCommandTriggers(Input.metaRight,[68,39]);
               }
            }
            catch(_tasBindE:Error)
            {
            }
         }
         _tasDayActive = true;
         _tasDayReady = false;
         _tasDayPhase = "waiting";
         _tasDayFrame = -1;
         _tasDayClock = 0;
         _tasDayReadyFrame = -1;
         _tasDayApplied = 0;
         _tasDayEventIndex = 0;
         _tasDayError = "";
         tasEnsureDayTick();
         return tasDayStateString();
      }
      
      private static function tasDayComplete(param1:int, param2:String) : void
      {
         _tasDayDoneTick = _tasTickClock;
         _tasDayDoneSwfFrame = tasSwfPlannerFrame();
         _tasDayDoneMs = getTimer();
         try { Slingshot.tasHoldLimit = 0; } catch(_eSlLim:Error) {}
         _tasDayFrame = param1;
         _tasDayPhase = "complete";
         _tasDayActive = false;
      }
      
      private static function tasDayTick(param1:Number) : void
      {
         try
         {
            _tasTickClock++;
            if(_tasUnlockDirty) { tasApplyUnlockConfigNow(); }
            tasBfTrackTick();
            var activePl:* = tasActivePlayer();
            if(_tasTraceOn && activePl != null)
            {
               tasTraceSample(activePl,param1);
            }
            if(_tasDayAngleEnabled)
            {
               if(activePl != null && Boolean(activePl.enableTicking))
               {
                  tasDayAngleReleaseKeys();
                  _tasDayAngleEnabled = false;
                  _tasDayAngleTarget = NaN;
                  _tasDayReady = false;
               }
            }
            if(activePl != null)
            {
               tasPilotTick(activePl);
            }
            else
            {
               if(_tasPilotSteer != 0 || _tasPilotBoostActiveUntil >= 0)
               {
                  tasPilotReleaseKeys();
                  _tasPilotSteer = 0;
                  _tasPilotBoostActiveUntil = -1;
               }
               if(_tasAbortHolding)
               {
                  _tasAbortHolding = false;
                  try { Input.instance.releaseVirtualKey(13); } catch(_eTickRel13:Error) {}
               }
            }
            if(!_tasFlightDone && (_tasAbortEnabled || _tasPilotEnabled || _tasAbortTriggered || _tasResultSeen))
            {
               tasAbortTick();
            }
            if(!_tasDayActive) { return; }
            _tasDayClock++;
            if(_tasDayPhase == "waiting")
            {
               var player:* = tasActivePlayer();
               if(player == null) { return; }
               if(tasCutsceneVisible()) { return; }
               if(Boolean(player.enableTicking)) { return; }
               var actualId:String = "";
               try { actualId = String(ProfileState.instance.currentGameState.launcher.id); }
               catch(_tasIdE:Error) { return; }
               var actNorm:String = tasDayNorm(actualId);
               if(_tasDayMode == "none" && (_tasDayLauncher == "emptylauncher" || _tasDayLauncher == ""))
               {
                  // Generic emptyLauncher + mode none template: accept the
                  // equipped launcher and auto-launch it (no JS shop-slot
                  // lookup needed for the native pre-arm).
                  _tasDayLauncher = actNorm;
               }
               if(_tasDayLauncher != "" && actNorm != _tasDayLauncher)
               {
                  _tasDayError = "Active launcher is " + actualId + ", expected " + _tasDayLauncher;
                  _tasDayPhase = "error";
                  _tasDayActive = false;
                  _tasDayReady = false;
                  tasDayReleaseKeys();
                  tasDayAngleReleaseKeys();
                  _tasDayAngleEnabled = false;
                  return;
               }
               _tasDayActualLauncher = actualId;
               _tasDayReadyFrame = _tasDayClock;
               _tasDayReadyTick = _tasTickClock;
               _tasDayReadySwfFrame = tasSwfPlannerFrame();
               _tasDayReadyMs = getTimer();
               _tasDayFrame = -1;
               _tasDayReady = true;
               _tasDayPhase = "running";
               // Give the patched Slingshot the exact DAY hold limit (single
               // click) so it releases at the target pull tick even inside a
               // fast-forward GUI tick that runs two fixed steps.
               var tasSlingLimitOn:Boolean = _tasDayMode == "click" && _tasDayClicks == 1 && (_tasDayLauncher == "slingshot" || actualId.toLowerCase().indexOf("slingshot") >= 0);
               Slingshot.tasHoldLimit = tasSlingLimitOn ? _tasDayHold : 0;
               if(_tasDayMode == "none")
               {
                  tasDayComplete(0,"none");
                  return;
               }
               if(_tasDayMode == "click" && _tasDayClicks <= 0)
               {
                  tasDayComplete(0,"zero-click");
                  return;
               }
               return;
            }
            if(_tasDayPhase == "running")
            {
               _tasDayFrame++;
               var rel:int = _tasDayFrame;
               if(_tasDayMode == "click")
               {
                  // Slingshot hold is measured in actual launcher pull ticks
                  // (Slingshot.stepTick -> tickPull increments _pullNorm once
                  // per fixed game step). In fast-forward the fixed-step
                  // accumulator runs ~1.45 steps per GUI tick and in slow-mo
                  // ~0.33, so releasing on the raw GUI frame count made
                  // hold=35 pull ~51 frames at fast / ~12 at slow instead of
                  // 35. For single-click Slingshot holds, release when
                  // Slingshot.tasCurrentPullTicks reaches _tasDayHold (or the
                  // launcher auto-releases at full pull), so the DAY hold
                  // value always matches the number of game frames held.
                  var tasSlingDirect:Boolean = _tasDayClicks == 1 && (_tasDayLauncher == "slingshot" || _tasDayActualLauncher.toLowerCase().indexOf("slingshot") >= 0);
                  if(tasSlingDirect)
                  {
                     var slingDownF:int = _tasDayOffset;
                     if(rel < slingDownF)
                     {
                        return;
                     }
                     if(rel == slingDownF)
                     {
                        tasDayKey(_tasDayKeyCode,true);
                        _tasDayApplied++;
                        return;
                     }
                     if(Slingshot.tasPulling)
                     {
                        if(Slingshot.tasCurrentPullTicks >= _tasDayHold)
                        {
                           tasDayKey(_tasDayKeyCode,false);
                           _tasDayApplied++;
                           tasDayReleaseKeys();
                           tasDayComplete(rel,"click");
                        }
                        return;
                     }
                     if(Slingshot.tasLastPullTicks > 0)
                     {
                        // Launcher already auto-released at its hold limit or
                        // full pull; still send the matching key-up action.
                        tasDayKey(_tasDayKeyCode,false);
                        _tasDayApplied++;
                        tasDayReleaseKeys();
                        tasDayComplete(rel,"click");
                        return;
                     }
                     if(rel >= slingDownF + _tasDayHold)
                     {
                        tasDayKey(_tasDayKeyCode,false);
                        _tasDayApplied++;
                        tasDayReleaseKeys();
                        tasDayComplete(rel,"click");
                     }
                     return;
                  }
                  var i:int = 0;
                  while(i < _tasDayClicks)
                  {
                     var downF:int = _tasDayOffset + i * _tasDayGap;
                     var upF:int = downF + _tasDayHold;
                     if(rel == downF)
                     {
                        tasDayKey(_tasDayKeyCode,true);
                        _tasDayApplied++;
                     }
                     if(rel == upF)
                     {
                        tasDayKey(_tasDayKeyCode,false);
                        _tasDayApplied++;
                     }
                     i++;
                  }
                  var lastUp:int = _tasDayOffset + (_tasDayClicks - 1) * _tasDayGap + _tasDayHold;
                  if(rel >= lastUp)
                  {
                     tasDayReleaseKeys();
                     tasDayComplete(rel,"click");
                  }
                  return;
               }
               if(_tasDayMode == "special")
               {
                  while(_tasDayEventIndex < _tasDayEvents.length)
                  {
                     var ev:* = _tasDayEvents[_tasDayEventIndex];
                     if(ev == null || int(ev.frame) > rel) { break; }
                     tasDayKey(int(ev.key),String(ev.type) == "down");
                     _tasDayApplied++;
                     _tasDayEventIndex++;
                  }
                  if(_tasDayEventIndex >= _tasDayEvents.length)
                  {
                     tasDayReleaseKeys();
                     tasDayComplete(rel,"special");
                  }
                  return;
               }
            }
         }
         catch(e:Error)
         {
            _tasDayError = "DAY tick exception: " + String(e.message);
            _tasDayPhase = "error";
            _tasDayActive = false;
            _tasDayReady = false;
            tasDayReleaseKeys();
            tasDayAngleReleaseKeys();
         }
      }
      
      private static function tasRngDeriveSeed(param1:uint, param2:String) : uint
      {
         var h:uint = param1 == 0 ? 1 : param1;
         var s:String = param2 == null ? "" : param2;
         var i:int = 0;
         while(i < s.length)
         {
            h = (h * 33) ^ uint(s.charCodeAt(i));
            h = (h << 7) | (h >>> 25);
            h = h * 2654435761;
            i++;
         }
         return h == 0 ? 1 : h;
      }
      
      private static function tasRngGet(param1:String) : Object
      {
         if(_tasRngStreams == null) { _tasRngStreams = {}; }
         var key:String = (param1 == null || param1 == "") ? "default" : param1;
         var st:* = _tasRngStreams[key];
         if(st == null)
         {
            st = {enabled:_tasRngSeedAll, seed:tasRngDeriveSeed(_tasRngBaseSeed,key), calls:0, queue:[]};
            _tasRngStreams[key] = st;
         }
         return st;
      }
      
      // Patched game classes call MainMenu.tasRandom("<stream>") instead of
      // Math.random(): without a configured seed/queue this returns native
      // Math.random() unchanged; a queue forces exact values in order; a seed
      // gives a deterministic xorshift32 sequence per stream.
      public static function tasRandom(stream:String = "default") : Number
      {
         var st:Object = tasRngGet(stream);
         st.calls = int(st.calls) + 1;
         var q:Array = st.queue as Array;
         if(q != null && q.length > 0)
         {
            var forced:* = q.shift();
            if(forced is Number) { return Number(forced); }
         }
         if(!Boolean(st.enabled)) { return Math.random(); }
         var x:uint = uint(st.seed);
         x ^= x << 13;
         x ^= x >>> 17;
         x ^= x << 5;
         if(x == 0) { x = 1; }
         st.seed = x;
         return Number(x) / 4294967296;
      }
      
      public static function tasRandRange(stream:String, param1:Number, param2:Number, param3:Boolean = false) : Number
      {
         var v:Number = param1 + tasRandom(stream) * (param2 - param1);
         if(param3) { return Math.round(v); }
         return v;
      }
      
      public static function tasRandBoth(stream:String, param1:Number) : Number
      {
         return (tasRandom(stream) - 0.5) * param1;
      }
      
      private static function tasRngArmDayRandom(param1:String, param2:String, param3:String) : String
      {
         var rl:String = tasDayNorm(param1);
         var st:Object = null;
         if(rl == "russianroulette")
         {
            var item:* = null;
            var great:int = 1;
            var bad:int = 1;
            var good:int = 0;
            try
            {
               item = ProfileState.instance.currentGameState.launcher;
               great = int(item.statStageSlots);
               bad = int(item.statSpecial);
            }
            catch(_eRr0:Error)
            {
               great = 1;
               bad = 1;
            }
            if(great < 0) { great = 0; }
            if(bad < 0) { bad = 0; }
            if(great + bad > 6) { great = 1; bad = 1; }
            good = 6 - great - bad;
            if(good < 0) { good = 0; }
            var labels:Array = [];
            var i:int = 0;
            while(i < great) { labels.push("great"); i++; }
            i = 0;
            while(i < bad) { labels.push("bad"); i++; }
            i = 0;
            while(i < good) { labels.push("good"); i++; }
            if(labels.length == 0) { labels.push("good"); }
            var want:String = tasTrim2(String(param2 == null ? "" : param2)).toLowerCase();
            if(want == "dud" || want == "bad") { want = "bad"; }
            else if(want == "hit" || want == "good") { want = "good"; }
            else { want = "great"; }
            var idx:int = -1;
            i = 0;
            while(i < labels.length)
            {
               if(String(labels[i]) == want) { idx = i; break; }
               i++;
            }
            if(idx < 0)
            {
               i = 0;
               while(i < labels.length)
               {
                  if(String(labels[i]) == "good") { idx = i; break; }
                  i++;
               }
            }
            if(idx < 0) { idx = 0; }
            st = tasRngGet("roulette");
            st.queue = [];
            st.enabled = false;
            i = 0;
            while(i < 6)
            {
               st.queue.push((Number(i) + 0.5) / 5.999);
               i++;
            }
            st.queue.push((Number(idx) + 0.5) / 5.999);
            return "ok|stream=roulette|outcome=" + want + "|index=" + idx + "|bullets=" + great + "/" + bad + "/" + good + "|queue=7";
         }
         if(rl == "explosive")
         {
            var cut:int = int(Number(param3));
            if(isNaN(Number(param3)) || cut < 0 || cut > 2) { cut = 0; }
            var forcedE:Number = cut == 1 ? 0.85 : (cut == 2 ? 0.95 : 0.1);
            st = tasRngGet("cutscene");
            st.queue = [forcedE];
            st.enabled = false;
            return "ok|stream=cutscene|launcher=explosive|cutscene=" + cut + "|value=" + forcedE + "|queue=1";
         }
         if(rl == "nuclearreactor")
         {
            var cutN:int = int(Number(param3));
            if(isNaN(Number(param3)) || cutN < 0 || cutN > 3) { cutN = 2; }
            var forcedN:Number = cutN == 0 ? 0.15 : (cutN == 1 ? 0.45 : (cutN == 3 ? 0.95 : 0.75));
            st = tasRngGet("cutscene");
            st.queue = [forcedN];
            st.enabled = false;
            return "ok|stream=cutscene|launcher=nuclearReactor|cutscene=" + cutN + "|value=" + forcedN + "|queue=1";
         }
         return "err|msg=Unknown random launcher: " + String(param1);
      }
      
      public static function tasRngCommand(action:String, a:String, b:String, c:String) : String
      {
         var act:String = tasTrim2(String(action == null ? "" : action)).toLowerCase();
         try
         {
            if(act == "seed")
            {
               var seedStream:String = tasTrim2(String(b == null ? "" : b));
               var seedVal:uint = uint(Number(a));
               if(isNaN(Number(a)) || seedVal == 0) { seedVal = 1; }
               if(seedStream == "")
               {
                  _tasRngBaseSeed = seedVal;
                  _tasRngSeedAll = true;
                  _tasRngStreams = {};
                  return "ok|seed=" + seedVal + "|streams=all";
               }
               _tasRngStreams = _tasRngStreams == null ? {} : _tasRngStreams;
               var stS:* = tasRngGet(seedStream);
               stS.enabled = true;
               stS.seed = seedVal;
               stS.calls = 0;
               stS.queue = [];
               return "ok|seed=" + seedVal + "|stream=" + seedStream;
            }
            if(act == "queue")
            {
               var qStream:String = tasTrim2(String(a == null ? "" : a));
               if(qStream == "") { qStream = "default"; }
               var vals:String = String(b == null ? "" : b);
               var toks:Array = vals.split(",");
               var stQ:* = tasRngGet(qStream);
               stQ.enabled = false;
               var i:int = 0;
               while(i < toks.length)
               {
                  var tok:String = tasTrim2(String(toks[i]));
                  if(tok != "")
                  {
                     var num:Number = Number(tok);
                     if(!isNaN(num)) { stQ.queue.push(num); }
                  }
                  i++;
               }
               return "ok|stream=" + qStream + "|queue=" + stQ.queue.length;
            }
            if(act == "clear")
            {
               var cStream:String = tasTrim2(String(a == null ? "" : a));
               if(cStream == "")
               {
                  _tasRngStreams = {};
                  _tasRngSeedAll = false;
                  return "ok|cleared=all";
               }
               var stC:* = tasRngGet(cStream);
               stC.queue = [];
               stC.enabled = false;
               stC.calls = 0;
               return "ok|cleared=" + cStream;
            }
            if(act == "off")
            {
               _tasRngSeedAll = false;
               _tasRngStreams = {};
               try { ObstaclesController.tasSetCleanPath(false,true); } catch(_eCleanOff:Error) {}
               try { TheDIY.tasSetFullPower(false,false); } catch(_eDiyOff:Error) {}
               return "ok|rng=off";
            }
            if(act == "diyfull" || act == "diy" || act == "fullpower")
            {
               var dfSub:String = tasTrim2(String(a == null ? "" : a)).toLowerCase();
               if(dfSub == "on" || dfSub == "enable" || dfSub == "1")
               {
                  return TheDIY.tasSetFullPower(true,true);
               }
               if(dfSub == "off" || dfSub == "disable" || dfSub == "0" || dfSub == "clear")
               {
                  return TheDIY.tasSetFullPower(false,false);
               }
               if(dfSub == "state" || dfSub == "" || dfSub == "status")
               {
                  return "ok|" + TheDIY.tasFullPowerStateString();
               }
               return "err|msg=Unknown diyfull action: " + dfSub;
            }
            if(act == "arm")
            {
               return tasRngArmDayRandom(a,b,c);
            }
            if(act == "state")
            {
               var sName:String = tasTrim2(String(a == null ? "" : a));
               var names:Array = sName == "" ? ["roulette","cutscene","obstacleType","obstacleSpawn","obstacleFlip","obstacleAI","diy","wind","num","particles","windVisual","clouds"] : [sName];
               var out:String = "ok";
               var j:int = 0;
               while(j < names.length)
               {
                  var nm:String = String(names[j]);
                  var st:* = _tasRngStreams == null ? null : _tasRngStreams[nm];
                  if(st == null)
                  {
                     out += "|" + nm + "=none";
                  }
                  else
                  {
                     out += "|" + nm + "=calls:" + int(st.calls) + ",queue:" + (st.queue as Array).length + ",seed:" + uint(st.seed) + ",enabled:" + (Boolean(st.enabled) ? 1 : 0);
                  }
                  j++;
               }
               out += "|seedAll=" + (_tasRngSeedAll ? 1 : 0) + "|baseSeed=" + _tasRngBaseSeed;
               return out;
            }
            if(act == "sample")
            {
               var smStream:String = tasTrim2(String(a == null ? "" : a));
               if(smStream == "") { smStream = "default"; }
               var count:int = int(Number(b));
               if(isNaN(Number(b)) || count < 1) { count = 1; }
               if(count > 32) { count = 32; }
               var so:String = "ok|stream=" + smStream;
               var k:int = 0;
               while(k < count)
               {
                  so += "|v" + k + "=" + String(tasRandom(smStream));
                  k++;
               }
               return so;
            }
            if(act == "probe")
            {
               var pc:int = int(Number(a));
               if(isNaN(Number(a)) || pc < 1) { pc = 1; }
               if(pc > 32) { pc = 32; }
               var po:String = "ok|raw";
               var q:int = 0;
               while(q < pc)
               {
                  po += "|v" + q + "=" + String(Math.random());
                  q++;
               }
               return po;
            }
            return "err|msg=Unknown rng action: " + act;
         }
         catch(_eRng:Error)
         {
            return "err|msg=RNG command exception: " + String(_eRng.message);
         }
      }
      
      private static function tasTraceNum(param1:Number) : String
      {
         if(isNaN(param1)) { return "nan"; }
         return String(Math.round(param1 * 1000) / 1000);
      }
      
      private static function tasTraceSample(param1:*, param2:Number) : void
      {
         try
         {
            if(_tasTraceLines.length > 12000) { return; }
            var b:* = null;
            try { b = param1.getBody(); } catch(_eB:Error) {}
            var vx:Number = NaN;
            var vy:Number = NaN;
            var rot:Number = NaN;
            var pbx:Number = NaN;
            var pby:Number = NaN;
            var pw:Number = NaN;
            var ph:Number = NaN;
            try
            {
               if(b != null)
               {
                  vx = Number(b.velocity.x);
                  vy = Number(b.velocity.y);
                  rot = Number(b.rotation);
                  pbx = Number(b.bounds.x) + Number(b.bounds.width) * 0.5;
                  pby = Number(b.bounds.y) + Number(b.bounds.height) * 0.5;
                  pw = Number(b.bounds.width);
                  ph = Number(b.bounds.height);
               }
            }
            catch(_eV:Error) {}
            var camS:Number = NaN;
            try { camS = Number(GameCamera.instance.getMovingLayer(0).scaleX); } catch(_eC:Error) {}
            var ground:Number = 1000;
            var alt:Number = NaN;
            try { ground = Number(GameEngine.instance.ground.groundLevel); alt = ground - Number(param1.getPositionY()); } catch(_eA:Error) {}
            _tasTraceLines.push(_tasTickClock + "," + tasTraceNum(param1.getPositionX()) + "," + tasTraceNum(param1.getPositionY()) + "," + tasTraceNum(param1.speed) + "," + tasTraceNum(param1.speedX) + "," + tasTraceNum(param1.speedY) + "," + tasTraceNum(vx) + "," + tasTraceNum(vy) + "," + tasTraceNum(rot) + "," + tasTraceNum(param1.dayEndTicks) + "," + (Boolean(param1.enableTicking) ? "1" : "0") + "," + tasTraceNum(param2) + "," + tasTraceNum(camS) + "," + tasTraceNum(alt) + "," + tasTraceNum(pbx) + "," + tasTraceNum(pby) + "," + tasTraceNum(pw) + "," + tasTraceNum(ph));
         }
         catch(_eT:Error) {}
      }
      
      public static function tasObsHitNotify(param1:*) : void
      {
         try
         {
            if(_tasObsHitLines.length > 2000) { return; }
            var cn:String = String(getQualifiedClassName(param1));
            var ix:int = cn.lastIndexOf("::");
            if(ix >= 0) { cn = cn.substr(ix + 2); }
            var pl:* = tasActivePlayer();
            var om:Number = NaN;
            var ovx:Number = NaN;
            var ovy:Number = NaN;
            var ox:Number = NaN;
            var oy:Number = NaN;
            try
            {
               var ob:* = param1.getBody();
               om = Number(ob.mass);
               ovx = Number(ob.velocity.x);
               ovy = Number(ob.velocity.y);
               ox = Number(ob.position.x);
               oy = Number(ob.position.y);
            }
            catch(_eOb:Error) {}
            var line:String = _tasTickClock + "," + cn + "," + tasTraceNum(om);
            if(pl != null)
            {
               line += "," + tasTraceNum(pl.getPositionX()) + "," + tasTraceNum(pl.getPositionY()) + "," + tasTraceNum(pl.speed) + "," + tasTraceNum(pl.speedX) + "," + tasTraceNum(pl.speedY);
            }
            else
            {
               line += ",nan,nan,nan,nan,nan";
            }
            line += "," + tasTraceNum(ovx) + "," + tasTraceNum(ovy) + "," + tasTraceNum(ox) + "," + tasTraceNum(oy);
            _tasObsHitLines.push(line);
         }
         catch(_eH:Error) {}
      }
      
      public static function tasObstaclesCommand(action:String, a:String, b:String, c:String, d:String, e:String) : String
      {
         var act:String = tasTrim2(String(action == null ? "" : action)).toLowerCase();
         try
         {
            if(act == "off" || act == "disable")
            {
               return ObstaclesController.tasSetSpawning(false);
            }
            if(act == "on" || act == "enable")
            {
               return ObstaclesController.tasSetSpawning(true);
            }
            if(act == "testoff" || act == "disableall")
            {
               var testOffObs:String = ObstaclesController.tasSetSpawning(false);
               WindEngine.tasSetWindDisabled(true);
               return testOffObs + "|windOff=1|wind=0|obstaclesOff=1|testMode=obstacles_wind_off";
            }
            if(act == "teston" || act == "enableall")
            {
               var testOnObs:String = ObstaclesController.tasSetSpawning(true);
               WindEngine.tasSetWindDisabled(false);
               return testOnObs + "|windOff=0|wind=" + tasTraceNum(WindEngine.wind) + "|obstaclesOff=0|testMode=stock";
            }
            if(act == "windoff" || act == "winddisable")
            {
               return WindEngine.tasSetWindDisabled(true);
            }
            if(act == "windon" || act == "windenable")
            {
               return WindEngine.tasSetWindDisabled(false);
            }
            if(act == "clear")
            {
               return ObstaclesController.tasClearAll();
            }
            if(act == "clean" || act == "cleanpath" || act == "realisticclean")
            {
               var cleanSub:String = tasTrim2(String(a == null ? "" : a)).toLowerCase();
               if(cleanSub == "on" || cleanSub == "enable" || cleanSub == "1")
               {
                  return ObstaclesController.tasSetCleanPath(true,true);
               }
               if(cleanSub == "off" || cleanSub == "disable" || cleanSub == "0" || cleanSub == "clear")
               {
                  return ObstaclesController.tasSetCleanPath(false,false);
               }
               if(cleanSub == "state" || cleanSub == "" || cleanSub == "status")
               {
                  return "ok|" + ObstaclesController.tasCleanStateString();
               }
               return "err|msg=Unknown clean action: " + cleanSub;
            }
            if(act == "spawn")
            {
               var clsName:String = tasTrim2(String(a == null ? "" : a));
               var dx:Number = Number(b);
               var dy:Number = Number(c);
               if(isNaN(dx)) { dx = 0; }
               if(isNaN(dy)) { dy = 0; }
               var freeze:Boolean = !(String(d) == "0" || String(d).toLowerCase() == "false");
               return ObstaclesController.tasSpawnTest(clsName,dx,dy,freeze);
            }
            if(act == "setplayer")
            {
               var spl:* = tasActivePlayer();
               if(spl == null) { return "err|msg=No active player"; }
               var sbody:* = spl.getBody();
               var sx:Number = Number(a);
               var sy:Number = Number(b);
               var svx:Number = Number(c);
               var svy:Number = Number(d);
               var srot:Number = Number(e);
               if(isNaN(sx)) { sx = 0; }
               if(isNaN(sy)) { sy = -10000; }
               if(isNaN(svx)) { svx = 0; }
               if(isNaN(svy)) { svy = -2400; }
               if(isNaN(srot)) { srot = 0; }
               sbody.position.x = sx;
               sbody.position.y = sy;
               sbody.velocity.x = svx;
               sbody.velocity.y = svy;
               sbody.rotation = srot;
               sbody.angularVel = 0;
               return "ok|setplayer=" + tasTraceNum(sx) + "," + tasTraceNum(sy) + "," + tasTraceNum(svx) + "," + tasTraceNum(svy) + "," + tasTraceNum(srot);
            }
            if(act == "state")
            {
               var pl:* = tasActivePlayer();
               if(pl == null) { return "err|msg=No active player"; }
               var body:* = null;
               try { body = pl.getBody(); } catch(_eStB:Error) {}
               var st:String = "ok|clock=" + _tasTickClock + "|x=" + tasTraceNum(pl.getPositionX()) + "|y=" + tasTraceNum(pl.getPositionY()) + "|speed=" + tasTraceNum(pl.speed) + "|speedX=" + tasTraceNum(pl.speedX) + "|speedY=" + tasTraceNum(pl.speedY) + "|topSpeed=" + tasTraceNum(pl.topSpeed) + "|rotation=" + tasTraceNum(pl.rotation) + "|dayEnd=" + tasTraceNum(pl.dayEndTicks) + "|ticking=" + (Boolean(pl.enableTicking) ? "1" : "0");
               if(body != null)
               {
                  st += "|vx=" + tasTraceNum(Number(body.velocity.x)) + "|vy=" + tasTraceNum(Number(body.velocity.y)) + "|mass=" + tasTraceNum(Number(body.mass));
               }
               st += "|obs=" + ObstaclesController.tasCount() + "|spawning=" + (ObstaclesController.tasSpawningEnabled ? "1" : "0") + "|hits=" + _tasObsHitLines.length + "|traceOn=" + (_tasTraceOn ? "1" : "0") + "|traceLines=" + _tasTraceLines.length + "|windOff=" + (WindEngine.tasWindDisabled ? "1" : "0") + "|wind=" + tasTraceNum(WindEngine.wind) + "|" + ObstaclesController.tasCleanStateString();
               return st;
            }
            if(act == "traceclear")
            {
               _tasTraceLines = [];
               _tasObsHitLines = [];
               return "ok|cleared=1";
            }
            if(act == "tracestart")
            {
               _tasTraceLines = [];
               _tasObsHitLines = [];
               _tasTraceOn = true;
               tasEnsureDayTick();
               return "ok|trace=1";
            }
            if(act == "tracestop")
            {
               _tasTraceOn = false;
               return "ok|trace=0|lines=" + _tasTraceLines.length + "|hits=" + _tasObsHitLines.length;
            }
            if(act == "tracedump")
            {
               return "ok|lines=" + _tasTraceLines.length + "|hits=" + _tasObsHitLines.length + "|trace=" + _tasTraceLines.join(";");
            }
            if(act == "hits")
            {
               return "ok|hits=" + _tasObsHitLines.length + "|log=" + _tasObsHitLines.join(";");
            }
            if(act == "meta")
            {
               var modeStr:String = "";
               var spaceAlt:Number = NaN;
               var groundLv:Number = 1000;
               var sizeMult:Number = 1;
               var obsMult:Number = 1;
               var oMassMult:Number = NaN;
               var pMass:Number = NaN;
               var power4:int = 0;
               try { modeStr = String(ProfileState.instance.currentGameState.gameMode); } catch(_eM:Error) {}
               try { spaceAlt = Number(Global.spaceAltitude); } catch(_eSa:Error) {}
               try { groundLv = Number(GameEngine.instance.ground.groundLevel); } catch(_eGl:Error) {}
               try { sizeMult = Number(ProfileState.instance.obstacleSizeMult); } catch(_eSm:Error) {}
               try { obsMult = Number(StatHooks.obstaclesMult.value); } catch(_eOm:Error) {}
               try { oMassMult = Number(StatHooks.obstacleMassMult.value); } catch(_eOmm:Error) {}
               try { if(Global.power4OnNextFlight) { power4 = 1; } } catch(_eP4:Error) {}
               try { var mpl:* = tasActivePlayer(); if(mpl != null) { pMass = Number(mpl.getBody().mass); } } catch(_ePm:Error) {}
               return "ok|mode=" + modeStr + "|spaceAlt=" + tasTraceNum(spaceAlt) + "|ground=" + tasTraceNum(groundLv) + "|obstacleSizeMult=" + tasTraceNum(sizeMult) + "|obstaclesMult=" + tasTraceNum(obsMult) + "|obstacleMassMult=" + tasTraceNum(oMassMult) + "|playerMass=" + tasTraceNum(pMass) + "|power4=" + power4 + "|spawning=" + (ObstaclesController.tasSpawningEnabled ? "1" : "0") + "|clock=" + _tasTickClock + "|obs=" + ObstaclesController.tasCount() + "|windOff=" + (WindEngine.tasWindDisabled ? "1" : "0") + "|wind=" + tasTraceNum(WindEngine.wind) + "|" + ObstaclesController.tasCleanStateString();
            }
            if(act == "hitclear")
            {
               _tasObsHitLines = [];
               return "ok|hits=0";
            }
            return "err|msg=Unknown obstacles action: " + act;
         }
         catch(_eOc:Error)
         {
            return "err|msg=Obstacles command exception: " + String(_eOc.message);
         }
      }
      
      // TAS_saves(action, a, b, c): save-slot inspection/deletion + main-menu return.
      // state/info -> ok|currentSlot=N|slots=6|used=1,3|day=..|screen=..
      // delete/deleteSlot [slot 1..6 | current|recent|empty] -> empties that save
      //   slot via GameState.getEmptyInstance() + Main.saveGame() (same as the
      //   game's LoadGameMenu eraseSaveSlot), cleans TAS day/trace state, and
      //   returns to the main menu via Main.returnToMainMenu().
      // returnMainMenu/menu -> returns to the main menu without deleting.
      public static function tasSavesCommand(action:String, a:String, b:String, c:String) : String
      {
         var act:String = tasTrim2(String(action == null ? "" : action)).toLowerCase();
         try
         {
            var ps:* = ProfileState.instance;
            if(ps == null) { return "err|msg=ProfileState unavailable"; }
            var slots:* = ps.saveSlots;
            var curIdx:int = -1;
            try
            {
               var curGs:* = ps.currentGameState;
               if(curGs != null && slots != null) { curIdx = slots.indexOf(curGs); }
            }
            catch(_eCur:Error) { curIdx = -1; }
            if(act == "state" || act == "info" || act == "")
            {
               var usedStr:String = "";
               var n:int = slots == null ? 0 : int(slots.length);
               var i:int = 0;
               while(i < n)
               {
                  try
                  {
                     if(slots[i] != null && String(slots[i].gameMode) != "Empty")
                     {
                        if(usedStr != "") { usedStr += ","; }
                        usedStr += String(i + 1);
                     }
                  }
                  catch(_eU:Error) { }
                  i++;
               }
               var dayStr:String = "";
               try { dayStr = String(ps.currentGameState.day.value); } catch(_eD0:Error) { }
               return "ok|currentSlot=" + String(curIdx + 1) + "|slots=" + String(n) + "|used=" + usedStr + "|day=" + dayStr + "|screen=" + tasScreenState();
            }
            if(act == "delete" || act == "deleteslot" || act == "deletesave" || act == "erase")
            {
               var idx:int = -1;
               var target:String = tasTrim2(String(a == null ? "" : a)).toLowerCase();
               var num:int = 0;
               if(target == "" || target == "current" || target == "recent" || target == "last" || target == "auto" || target == "0")
               {
                  idx = curIdx;
               }
               else
               {
                  num = int(Number(target));
                  if(num >= 1 && num <= 6) { idx = num - 1; }
               }
               if(slots == null || idx < 0 || idx >= int(slots.length))
               {
                  return "err|msg=No valid save slot to delete (currentSlot=" + String(curIdx + 1) + " target=" + target + ")";
               }
               var oldMode:String = "";
               var oldDay:String = "";
               try { oldMode = String(slots[idx].gameMode); } catch(_eOm:Error) { }
               try { oldDay = String(slots[idx].day.value); } catch(_eOd:Error) { }
               slots[idx] = GameState.getEmptyInstance();
               Main.saveGame();
               try
               {
                  tasDayCleanup();
                  _tasPilotConfigured = false;
                  _tasPilotDisabled = false;
                  _tasPilotEnabled = false;
                  _tasAbortEnabled = false;
                  _tasAbortAfter = -1;
                  _tasAbortTriggered = false;
                  _tasFlightDone = false;
               }
               catch(_eCl:Error) { }
               try { _tasTraceOn = false; } catch(_eTr:Error) { }
               try { Main.returnToMainMenu(); } catch(_eRm:Error) { }
               var usedAfter:String = "";
               var j:int = 0;
               var nj:int = int(slots.length);
               while(j < nj)
               {
                  try
                  {
                     if(slots[j] != null && String(slots[j].gameMode) != "Empty")
                     {
                        if(usedAfter != "") { usedAfter += ","; }
                        usedAfter += String(j + 1);
                     }
                  }
                  catch(_eU2:Error) { }
                  j++;
               }
               return "ok|action=delete|deletedSlot=" + String(idx + 1) + "|oldMode=" + oldMode + "|oldDay=" + oldDay + "|used=" + usedAfter + "|screen=" + tasScreenState();
            }
            if(act == "returnmainmenu" || act == "menu" || act == "mainmenu")
            {
               try { Main.returnToMainMenu(); } catch(_eRm2:Error) { }
               return "ok|action=returnMainMenu|screen=" + tasScreenState();
            }
            return "err|msg=Unknown saves action: " + act;
         }
         catch(e:Error)
         {
            return "err|msg=Saves command exception: " + String(e.message);
         }
      }

      // TAS_cutsceneFinish(): run the pending cutscene finish callback stored
      // by the Cutscene fast-skip path (when screen transitions are off).
      // JS calls this from a macrotask right after addFrame() has observed
      // the cutscene removed, so the cutscene record closes before the next
      // screen (e.g. the shop) is constructed.
      public static function tasCutsceneFinishCommand(action:String, a:String, b:String, c:String) : String
      {
         try
         {
            var ran:Boolean = Cutscene.tasRunPendingFinish();
            return "ok|ran=" + (ran ? "1" : "0");
         }
         catch(e:Error)
         {
            return "err|msg=Cutscene finish exception: " + String(e.message);
         }
      }

      // TAS_profile(action, key, value): inspect/change visual profile options.
      // Used by RNG/effects measurements and deterministic visual setups; it
      // touches only ProfileState.optionSmoke / optionFallingObjects /
      // optionClouds (no gameplay physics or RNG state).
      private static function tasCompareCost(a:RegistryEntry, b:RegistryEntry) : Number
      {
         var ca:Number = Number(a.statCost.valueAt(0));
         var cb:Number = Number(b.statCost.valueAt(0));
         if(ca < cb) { return -1; }
         if(ca > cb) { return 1; }
         return 0;
      }
      
      private static function tasEntryHasHiddenKey(e:RegistryEntry) : Boolean
      {
         if(e == null || e.unlockKeys == null) { return false; }
         var i:int = 0;
         while(i < e.unlockKeys.length)
         {
            if(String(e.unlockKeys[i]) == "hidden") { return true; }
            i++;
         }
         return false;
      }
      
      private static function tasEntryIsUnlockable(e:RegistryEntry) : Boolean
      {
         return e != null && e.unlockKeys != null && e.unlockKeys.length > 0 && !tasEntryHasHiddenKey(e);
      }
      
      private static function tasUnlockKeyForEntry(e:RegistryEntry) : String
      {
         if(e == null || e.unlockKeys == null) { return ""; }
         var i:int = 0;
         while(i < e.unlockKeys.length)
         {
            var k:String = String(e.unlockKeys[i]);
            if(k != "masterUnlock" && k != "hidden") { return k; }
            i++;
         }
         return "";
      }
      
      private static function tasPatchRegistryUnlockKeys() : void
      {
         if(_tasUnlockRegistryPatched) { return; }
         _tasUnlockRegistryPatched = true;
         try
         {
            Registry.init();
            var types:Array = ["body","launcher","stage","boost","misc","bonus"];
            var t:int = 0;
            while(t < types.length)
            {
               var vec:Vector.<RegistryEntry> = Registry.getEntriesOfType(String(types[t]));
               if(vec != null)
               {
                  var i:int = 0;
                  while(i < vec.length)
                  {
                     var e:RegistryEntry = vec[i];
                     if(e != null && e.unlockKeys != null && e.unlockKeys.length > 0)
                     {
                        var eidOrig:String = String(e.id);
                        if(_tasOrigUnlockKeys[eidOrig] == null)
                        {
                           var origKeys:Array = [];
                           var ok0:int = 0;
                           while(ok0 < e.unlockKeys.length)
                           {
                              origKeys.push(String(e.unlockKeys[ok0]));
                              ok0++;
                           }
                           _tasOrigUnlockKeys[eidOrig] = origKeys;
                        }
                        if(tasEntryHasHiddenKey(e))
                        {
                           e.setUnlockKeys("hidden");
                        }
                        else
                        {
                           // Preserve original keys for entries with unique keys
                           // (item id / dodoBody etc) so natural unlocks (packs)
                           // and CardOdds ownership checks use the real item keys.
                           // Shared-key groups (extraItems, ltf2) get per-item tokens.
                           var shared:Boolean = false;
                           var k:int = 0;
                           while(k < e.unlockKeys.length)
                           {
                              var kk:String = String(e.unlockKeys[k]);
                              if(kk == "extraItems" || kk == "ltf2") { shared = true; break; }
                              k++;
                           }
                           if(shared)
                           {
                              e.setUnlockKeys("masterUnlock","tasitem:" + String(e.id));
                           }
                        }
                     }
                     i++;
                  }
               }
               t++;
            }
         }
         catch(_eUR:Error) {}
      }
      
      // Restore the stock RegistryEntry.unlockKeys saved before
      // tasPatchRegistryUnlockKeys() republished shared keys as per-item TAS
      // tokens. Used by the Max bonus preset fresh-stock reset so natural
      // game unlock keys (extraItems / ltf2 / reward codes) unlock their items.
      private static function tasRestoreRegistryUnlockKeys() : void
      {
         try
         {
            Registry.init();
            var types:Array = ["body","launcher","stage","boost","misc","bonus"];
            var t:int = 0;
            while(t < types.length)
            {
               var vec:Vector.<RegistryEntry> = Registry.getEntriesOfType(String(types[t]));
               if(vec != null)
               {
                  var i:int = 0;
                  while(i < vec.length)
                  {
                     var e:RegistryEntry = vec[i];
                     if(e != null)
                     {
                        var orig:* = _tasOrigUnlockKeys[String(e.id)];
                        if(orig is Array)
                        {
                           var restored:Vector.<String> = new Vector.<String>();
                           var k:int = 0;
                           while(k < (orig as Array).length)
                           {
                              restored.push(String((orig as Array)[k]));
                              k++;
                           }
                           e.unlockKeys = restored;
                        }
                     }
                     i++;
                  }
               }
               t++;
            }
         }
         catch(_eRestoreU:Error) {}
         _tasOrigUnlockKeys = {};
         _tasUnlockRegistryPatched = false;
         _tasUnlockDirty = false;
         _tasUnlockIdsCsv = "";
      }

      private static function tasApplyUnlockConfigNow() : String
      {
         try
         {
            tasPatchRegistryUnlockKeys();
            Registry.init();
            var ps:ProfileState = ProfileState.instance;
            if(ps == null) { return "pending"; }
            if(ps.itemUnlockKeys != null)
            {
               var oldN:int = ps.itemUnlockKeys.length;
               var oi:int = 0;
               while(oi < oldN)
               {
                  try { ps.itemUnlockKeys[oi].destroy(); } catch(_eUS:Error) {}
                  oi++;
               }
               ps.itemUnlockKeys.length = 0;
            }
            var raw:String = _tasUnlockIdsCsv;
            var low:String = tasLower2(raw);
            var count:int = 0;
            if(low == "*" || low == "all")
            {
               var allTypes:Array = ["body","launcher","stage","boost"];
               var at:int = 0;
               while(at < allTypes.length)
               {
                  var avec:Vector.<RegistryEntry> = Registry.getEntriesOfType(String(allTypes[at]));
                  if(avec != null)
                  {
                     var ai:int = 0;
                     while(ai < avec.length)
                     {
                        var ae:RegistryEntry = avec[ai];
                        if(tasEntryIsUnlockable(ae))
                        {
                           var akey:String = tasUnlockKeyForEntry(ae);
                           if(akey != "" && ps.addUnlockKey(akey)) { count++; }
                        }
                        ai++;
                     }
                  }
                  at++;
               }
            }
            else if(raw != "")
            {
               var parts:Array = raw.split(",");
               var pi:int = 0;
               while(pi < parts.length)
               {
                  var id:String = tasTrim2(String(parts[pi]));
                  if(id != "" && id != "hidden")
                  {
                     var ie:RegistryEntry = Registry.getEntry(id);
                     var ikey:String = ie != null ? tasUnlockKeyForEntry(ie) : "";
                     if(ikey == "") { ikey = "tasitem:" + id; }
                     if(ps.addUnlockKey(ikey)) { count++; }
                  }
                  pi++;
               }
            }
            _tasUnlockDirty = false;
            return "ok|count=" + count + "|all=" + ((low == "*" || low == "all") ? "1" : "0");
         }
         catch(eU:Error)
         {
            return "err|msg=unlock config exception: " + String(eU.message);
         }
      }
      
      // TAS bonus-shop over-level controls (added by TAS patch). The stock
      // Bonus shop upgrades "Off" option disables bonus buffs too; these
      // helpers instead keep optionBonusUpgradesMode="On" (full completed
      // bonus shop/buffs active) and set the four over-level bonus shop items
      // (Golden Wrench/Hammer/Pliers/Scope) to chosen levels: level 0 disables
      // over-levels for that category; levels 1-10 give 10-100 over-levels.
      private static function tasOverLevelAvail(param1:uint) : uint
      {
         if(param1 >= 10) { return 100; }
         return param1 * 10;
      }
      
      private static function tasSetBonusItemLevel(bi:*, itemName:String, lv:uint) : void
      {
         try
         {
            var it:* = bi[itemName];
            if(it != null)
            {
               it.level = uint(lv);
               try { it.bonusUnlockedLevel = uint(lv); } catch(eBL:Error) {}
            }
         }
         catch(eSL:Error) {}
      }
      
      private static function tasCompleteNonOverlevelBonusItems(bi:*) : void
      {
         if(bi == null) { return; }
         var names:Array = ["bonusMoney","bonusInterest","bonusStagePower","bonusBoostPower","bonusStageFuel","bonusBoostFuel","bonusImpact","bonusBpPerDay","bonusLaunchPower","bonusWind","bonusDrag","bonusLessObstacles","bonusBetterStart","bonusSpeed","bonusGravity","bonusVCR","bonusPowerEarninator","bonusPowerFloatifier","bonusPowerSpeedifier","bonusPowerSmashifier"];
         var i:int = 0;
         while(i < names.length)
         {
            tasSetBonusItemLevel(bi,String(names[i]),uint(103));
            i++;
         }
      }
      
      private static function tasOverLevelStateSuffix(ps:ProfileState) : String
      {
         try
         {
            var bi:* = ps.bonusItems;
            if(bi == null)
            {
               return "|overBody=0|overStage=0|overBoost=0|overBonus=0|overBodyAvail=0|overStageAvail=0|overBoostAvail=0|overBonusAvail=0|bonusShopComplete=0";
            }
            var lb:uint = uint(bi.bonusOverBodiesAndLaunchers.level);
            var ls:uint = uint(bi.bonusOverStages.level);
            var lbo:uint = uint(bi.bonusOverBoosts.level);
            var lbn:uint = uint(bi.bonusOver.level);
            var complete:Boolean = true;
            var names:Array = ["bonusMoney","bonusInterest","bonusStagePower","bonusBoostPower","bonusStageFuel","bonusBoostFuel","bonusImpact","bonusBpPerDay","bonusLaunchPower","bonusWind","bonusDrag","bonusLessObstacles","bonusBetterStart","bonusSpeed","bonusGravity","bonusVCR","bonusPowerEarninator","bonusPowerFloatifier","bonusPowerSpeedifier","bonusPowerSmashifier"];
            var i:int = 0;
            while(i < names.length)
            {
               var it:* = bi[names[i]];
               if(it == null || uint(it.level) < 103)
               {
                  complete = false;
                  break;
               }
               i++;
            }
            return "|overBody=" + String(lb) + "|overStage=" + String(ls) + "|overBoost=" + String(lbo) + "|overBonus=" + String(lbn) + "|overBodyAvail=" + String(tasOverLevelAvail(lb)) + "|overStageAvail=" + String(tasOverLevelAvail(ls)) + "|overBoostAvail=" + String(tasOverLevelAvail(lbo)) + "|overBonusAvail=" + String(tasOverLevelAvail(lbn)) + "|bonusShopComplete=" + (complete ? "1" : "0");
         }
         catch(_eOS:Error)
         {
            return "|overBody=0|overStage=0|overBoost=0|overBonus=0|overBodyAvail=0|overStageAvail=0|overBoostAvail=0|overBonusAvail=0|bonusShopComplete=0";
         }
      }
      
      private static function tasParseOverLevelValue(param1:String) : int
      {
         var s:String = tasTrim2(String(param1 == null ? "" : param1));
         if(s == "") { return -1; }
         var n:Number = Number(s);
         if(isNaN(n)) { return -1; }
         if(n < 0) { n = 0; }
         if(n > 103) { n = 103; }
         return int(Math.floor(n + 0.0001));
      }
      
      public static function tasProfileCommand(action:String, a:String, b:String, c:String) : String
      {
         var act:String = tasTrim2(String(action == null ? "" : action)).toLowerCase();
         try
         {
            var ps:ProfileState = ProfileState.instance;
            if(act == "savestate" || act == "daystate" || act == "daystates")
            {
               return tasDayStateCommand(a, b, c);
            }
            if(act == "stockfresh" || act == "freshstockprofile" || act == "resetstockprofile" || act == "freshprofile")
            {
               // Max bonus preset support: replace the live profile with a
               // brand-new stock ProfileState (undoing PatchProfileInit2's
               // injected flags/BP/bonus levels and any previous progress),
               // write a blank premium cache, initialize the RP timers exactly
               // like a stock fresh profile (timeAtLastRpEarned = now), and
               // save. Also restore stock Registry unlock keys and clear any
               // TAS Pack Planner force config.
               try { CardOdds.tasClearForceConfig(); } catch(_eStockForce:Error) {}
               try { tasRestoreRegistryUnlockKeys(); } catch(_eStockReg:Error) {}
               ProfileState.loadDebugInstance();
               var psF:ProfileState = ProfileState.instance;
               // Max bonus fresh profile: explicitly reset the first-time purchase
               // bonus / PaidShop tutorial gift state (the stock PaidShopTutorial
               // first-free power purchase gives the chosen power set + 25
               // Sardines). A new stock ProfileState already defaults all of
               // these to false/0, but assign them explicitly so the reset is
               // guaranteed even if init/loadDebugInstance behavior changes.
               // PaidShopTutorial.skippedForNow is a separate static flag that
               // must also be cleared so the tutorial offer is available again.
               psF.receivedTutorialGift.value = false;
               psF.tutorialItemPicked = 0;
               psF.gotFreeConsumables.value = false;
               // TAS offline hosts have no Steam login for the stock day-9
               // ShopEngine consumables unlock. Enable consumables on the fresh
               // Max bonus profile so the first-time purchase bonus tutorial is
               // actually offered/usable (matching the normal TAS profile,
               // which enables consumables on its first shop visit).
               psF.consumablesEnabled = true;
               psF.tutorialPowers = false;
               psF.tutorialPowers2 = false;
               psF.tutorialBuyLauncher = false;
               psF.tutorialBuyUpgrade = false;
               psF.tutorialStages = false;
               psF.tutorialBoosts = false;
               psF.tutorialBodies = false;
               psF.tutorialBonusShop = false;
               psF.tutorialCustomization = false;
               psF.tutorialHUD = false;
               psF.tutorialMusic = false;
               psF.tutorialClassicHud = false;
               psF.tutorialSandbox = false;
               try { PaidShopTutorial.skippedForNow = false; } catch(_eStockTutSkip:Error) {}
               tasTutAutoReset("");
               try { tasDayStateResetAll(); } catch(_eStockDayStates:Error) {}
               var nowF:Number = new Date().valueOf();
               psF.timeAtLastRpEarned = nowF;
               psF.lastSardineEarnedAt = nowF;
               var freshWritten:Boolean = false;
               try
               {
                  var freshPremium:SafePremiumContentObject = SafePremiumContentObject.createNewWithInstatiateFields();
                  freshWritten = Boolean(PremiumContentManager.writeSafePremium(freshPremium));
               }
               catch(_eStockPrem:Error) { freshWritten = false; }
               try { Main.saveGame(true); } catch(_eStockSave:Error) {}
               return "ok|action=stockfresh|fresh=1|premiumWritten=" + (freshWritten ? "1" : "0")
                  + "|sardines=" + tasNum(Number(psF.sardines.value))
                  + "|bonusPoints=" + tasNum(Number(psF.bonusPoints.value))
                  + "|timeAtLastRpEarned=" + String(nowF)
                  + "|lastSardineEarnedAt=" + String(nowF)
                  + "|rewardKeys=" + String(int(psF.rewardKeys.length))
                  + "|unlockKeys=" + String(int(psF.itemUnlockKeys.length))
                  + "|boughtBundle=" + (psF.boughtBundle.value ? "1" : "0")
                  + "|boughtItems=" + (psF.boughtItems.value ? "1" : "0")
                  + "|boughtUpgrades=" + (psF.boughtUpgrades.value ? "1" : "0")
                  + "|boughtCheats=" + (psF.boughtCheats.value ? "1" : "0")
                  + "|boughtTimeWarp=" + (psF.boughtTimeWarp.value ? "1" : "0")
                  + "|boughtAutopilot=" + (psF.boughtAutopilot.value ? "1" : "0")
                  + "|receivedTutorialGift=" + (psF.receivedTutorialGift.value ? "1" : "0")
                  + "|tutorialItemPicked=" + String(int(psF.tutorialItemPicked))
                  + "|gotFreeConsumables=" + (psF.gotFreeConsumables.value ? "1" : "0")
                  + "|tutorialPowers=" + (psF.tutorialPowers ? "1" : "0")
                  + "|tutorialPowers2=" + (psF.tutorialPowers2 ? "1" : "0")
                  + "|consumablesEnabled=" + (psF.consumablesEnabled ? "1" : "0")
                  + "|paidTutorialSkipped=" + (PaidShopTutorial.skippedForNow ? "1" : "0")
                  + tasOverLevelStateSuffix(psF);
            }
            if(act == "tutorialstate" || act == "firstpurchase" || act == "giftstate")
            {
               var tsPs:ProfileState = ProfileState.instance;
               var tutBoxLabel:String = "";
               try
               {
                  if(ScreenManager.loadedScreens != null)
                  {
                     var tsI:int = 0;
                     while(tsI < int(ScreenManager.loadedScreens.length))
                     {
                        var tsSc:* = ScreenManager.loadedScreens[tsI];
                        if(tsSc != null && tsSc.parent != null)
                        {
                           var tsCn:String = String(getQualifiedClassName(tsSc)).toLowerCase();
                           if(tsCn.indexOf("progressscreen") >= 0)
                           {
                              try
                              {
                                 var tsTb:* = tsSc.tutorial;
                                 if(tsTb != null && tsTb.parent != null)
                                 {
                                    tutBoxLabel = String(tsTb.currentLabel);
                                 }
                              }
                              catch(_eTsTb:Error) {}
                           }
                        }
                        tsI++;
                     }
                  }
               }
               catch(_eTsBox:Error) {}
               return "ok|action=tutorialstate"
                  + "|receivedTutorialGift=" + (tsPs.receivedTutorialGift.value ? "1" : "0")
                  + "|tutorialItemPicked=" + String(int(tsPs.tutorialItemPicked))
                  + "|gotFreeConsumables=" + (tsPs.gotFreeConsumables.value ? "1" : "0")
                  + "|consumablesEnabled=" + (tsPs.consumablesEnabled ? "1" : "0")
                  + "|tutorialPowers=" + (tsPs.tutorialPowers ? "1" : "0")
                  + "|tutorialPowers2=" + (tsPs.tutorialPowers2 ? "1" : "0")
                  + "|tutorialBuyLauncher=" + (tsPs.tutorialBuyLauncher ? "1" : "0")
                  + "|tutorialBuyUpgrade=" + (tsPs.tutorialBuyUpgrade ? "1" : "0")
                  + "|tutorialStages=" + (tsPs.tutorialStages ? "1" : "0")
                  + "|tutorialBoosts=" + (tsPs.tutorialBoosts ? "1" : "0")
                  + "|tutorialBodies=" + (tsPs.tutorialBodies ? "1" : "0")
                  + "|tutorialBonusShop=" + (tsPs.tutorialBonusShop ? "1" : "0")
                  + "|tutorialCustomization=" + (tsPs.tutorialCustomization ? "1" : "0")
                  + "|tutorialHUD=" + (tsPs.tutorialHUD ? "1" : "0")
                  + "|tutorialMusic=" + (tsPs.tutorialMusic ? "1" : "0")
                  + "|tutorialClassicHud=" + (tsPs.tutorialClassicHud ? "1" : "0")
                  + "|tutorialSandbox=" + (tsPs.tutorialSandbox ? "1" : "0")
                  + "|tutorialBox=" + encodeURIComponent(tutBoxLabel)
                  + "|tutorialShop=" + (tasTutFindShop() != null ? "1" : "0")
                  + "|tutorialAuto=" + encodeURIComponent(_tasTutAutoPhase)
                  + "|tutorialAutoBusy=" + (tasTutAutoBusy() ? "1" : "0")
                  + "|tutorialAutoDone=" + (_tasTutAutoDone ? "1" : "0")
                  + "|tutorialAutoChosen=" + String(int(_tasTutAutoChosen))
                  + "|tutorialAutoResult=" + encodeURIComponent(_tasTutAutoResult)
                  + "|tutorialAutoTrace=" + encodeURIComponent(_tasTutAutoTrace)
                  + "|consumableEarninator=" + tasNum(Number(tsPs.consumableEarninator.value))
                  + "|consumableFloatifier=" + tasNum(Number(tsPs.consumableFloatifier.value))
                  + "|consumableSpeedifier=" + tasNum(Number(tsPs.consumableSpeedifier.value))
                  + "|consumableSmashifier=" + tasNum(Number(tsPs.consumableSmashifier.value))
                  + "|paidTutorialSkipped=" + (PaidShopTutorial.skippedForNow ? "1" : "0");
            }
            if(act == "applyall" || act == "setall")
            {
               // Combined profile setup for fresh starts: one bridge
               // round-trip applies over-levels, bonus-shop mode and custom
               // unlocks in the same order as the three separate calls.
               // Sub-results are escaped so their "|" fields survive the
               // outer key=value response parser in JS.
               var aaOv:String = tasProfileCommand("overlevelset", a, "", "");
               var aaBu:String = tasProfileCommand("bonusupgrades", b, "", "");
               var aaUn:String = tasProfileCommand("unlocks", c, "", "");
               return "ok|action=applyall|ov=" + escape(aaOv) + "|bu=" + escape(aaBu) + "|un=" + escape(aaUn);
            }
            if(act == "originalbalance" || act == "legacyphysics" || act == "balance")
            {
               var obVal:String = tasTrim2(String(a == null ? "" : a)).toLowerCase();
               if(obVal == "on" || obVal == "1" || obVal == "true" || obVal == "yes" || obVal == "enable" || obVal == "enabled" || obVal == "original")
               {
                  Global.originalBalance = true;
               }
               else if(obVal == "off" || obVal == "0" || obVal == "false" || obVal == "no" || obVal == "disable" || obVal == "disabled")
               {
                  Global.originalBalance = false;
               }
               return "ok|originalBalance=" + (Global.originalBalance ? "1" : "0");
            }
            if(act == "unlocks" || act == "unlockitems" || act == "setunlocks")
            {
               _tasUnlockIdsCsv = tasTrim2(String(a == null ? "" : a));
               _tasUnlockDirty = true;
               var ur:String = tasApplyUnlockConfigNow();
               if(ur.indexOf("err|") == 0) { return ur; }
               return "ok|action=unlocks|ids=" + _tasUnlockIdsCsv + "|" + ur;
            }
            if(act == "shoplist")
            {
               if(_tasUnlockDirty) { tasApplyUnlockConfigNow(); }
               Registry.init();
               var stype:String = tasTrim2(String(a == null ? "" : a)).toLowerCase();
               var includeAll:Boolean = tasTrim2(String(b == null ? "" : b)).toLowerCase() == "all";
               var svec:Vector.<RegistryEntry> = Registry.getEntriesOfType(stype);
               if(includeAll)
               {
                  var allVec:Vector.<RegistryEntry> = new Vector.<RegistryEntry>();
                  var xi:int = 0;
                  while(xi < svec.length)
                  {
                     var xe:RegistryEntry = svec[xi];
                     if(xe != null && !tasEntryHasHiddenKey(xe)) { allVec.push(xe); }
                     xi++;
                  }
                  svec = allVec;
               }
               else
               {
                  svec = ContentUnlocking.filterLockedItemsOut(svec);
               }
               svec.sort(tasCompareCost);
               var ids:Array = [];
               var si:int = 0;
               while(si < svec.length)
               {
                  ids.push(String(svec[si].id));
                  si++;
               }
               return "ok|type=" + stype + "|count=" + svec.length + "|ids=" + ids.join(",");
            }
            if(act == "shoplistall" || act == "shoplists")
            {
               // One round-trip for all four unlocked (or includeAll) BuyBar
               // lists: used by native/general table refresh to avoid 4-8
               // separate HTTP TAS_profile calls.
               if(_tasUnlockDirty) { tasApplyUnlockConfigNow(); }
               Registry.init();
               var componentAll:Boolean = tasTrim2(String(a == null ? "" : a)).toLowerCase() == "all";
               var compTypes:Array = ["body","launcher","stage","boost"];
               var compOut:String = "ok|action=shoplistall|all=" + (componentAll ? "1" : "0");
               var cti:int = 0;
               while(cti < compTypes.length)
               {
                  var ctype:String = String(compTypes[cti]);
                  var cvec:Vector.<RegistryEntry> = Registry.getEntriesOfType(ctype);
                  if(componentAll)
                  {
                     var callVec:Vector.<RegistryEntry> = new Vector.<RegistryEntry>();
                     var cxi:int = 0;
                     while(cxi < cvec.length)
                     {
                        var cxe:RegistryEntry = cvec[cxi];
                        if(cxe != null && !tasEntryHasHiddenKey(cxe)) { callVec.push(cxe); }
                        cxi++;
                     }
                     cvec = callVec;
                  }
                  else
                  {
                     cvec = ContentUnlocking.filterLockedItemsOut(cvec);
                  }
                  cvec.sort(tasCompareCost);
                  var cids:Array = [];
                  var csi:int = 0;
                  while(csi < cvec.length)
                  {
                     cids.push(String(cvec[csi].id));
                     csi++;
                  }
                  compOut += "|" + ctype + "=" + cids.join(",");
                  cti++;
               }
               return compOut;
            }
            if(act == "unlocked")
            {
               if(_tasUnlockDirty) { tasApplyUnlockConfigNow(); }
               Registry.init();
               var uids:Array = [];
               var utypes:Array = ["body","launcher","stage","boost"];
               var ut:int = 0;
               while(ut < utypes.length)
               {
                  var uvec:Vector.<RegistryEntry> = Registry.getEntriesOfType(String(utypes[ut]));
                  if(uvec != null)
                  {
                     var ui:int = 0;
                     while(ui < uvec.length)
                     {
                        var ue:RegistryEntry = uvec[ui];
                        if(tasEntryIsUnlockable(ue) && ContentUnlocking.IdIsUnlocked(ue.id))
                        {
                           uids.push(String(ue.id));
                        }
                        ui++;
                     }
                  }
                  ut++;
               }
               return "ok|count=" + uids.length + "|ids=" + uids.join(",");
            }
            if(act == "bonusupgrades" || act == "bonusupgrade" || act == "overlevels")
            {
               var bvAct:String = tasTrim2(String(a == null ? "" : a)).toLowerCase();
               var bActCompact:String = bvAct.replace(/[\s_-]+/g,"");
               if(bvAct != "" && bvAct != "state" && bvAct != "get")
               {
                  if(bvAct == "off" || bActCompact == "off" || bvAct == "false" || bvAct == "0" || bvAct == "no" || bvAct == "disabled")
                  {
                     ps.optionBonusUpgradesMode = "Off";
                  }
                  else if(bActCompact == "overlevelsonly" || bActCompact == "only")
                  {
                     ps.optionBonusUpgradesMode = "Over-levels only";
                  }
                  else
                  {
                     ps.optionBonusUpgradesMode = "On";
                  }
               }
               return "ok|bonusUpgrades=" + ps.optionBonusUpgradesMode + "|overLevels=" + (ps.overLevelsOn ? "1" : "0") + "|bonusBuffs=" + (ps.bonusBuffsOn ? "1" : "0") + tasOverLevelStateSuffix(ps);
            }
            if(act == "overlevelset" || act == "overlevelstate" || act == "bonusoverlevels")
            {
               var ovSpec:String = tasTrim2(String(a == null ? "" : a));
               var ovLow:String = ovSpec.toLowerCase();
               var ovModify:Boolean = act != "overlevelstate" && ovSpec != "" && ovLow != "state" && ovLow != "get";
               var biOL:* = ps.bonusItems;
               if(biOL == null)
               {
                  return "err|msg=bonusItems unavailable";
               }
               if(ovModify)
               {
                  ps.optionBonusUpgradesMode = "On";
                  tasCompleteNonOverlevelBonusItems(biOL);
                  var lvBody:int = int(uint(biOL.bonusOverBodiesAndLaunchers.level));
                  var lvStage:int = int(uint(biOL.bonusOverStages.level));
                  var lvBoost:int = int(uint(biOL.bonusOverBoosts.level));
                  var lvBonus:int = int(uint(biOL.bonusOver.level));
                  if(lvBody < 0) { lvBody = 0; } else if(lvBody > 103) { lvBody = 103; }
                  if(lvStage < 0) { lvStage = 0; } else if(lvStage > 103) { lvStage = 103; }
                  if(lvBoost < 0) { lvBoost = 0; } else if(lvBoost > 103) { lvBoost = 103; }
                  if(lvBonus < 0) { lvBonus = 0; } else if(lvBonus > 103) { lvBonus = 103; }
                  if(ovLow == "off" || ovLow == "none" || ovLow == "disabled" || ovLow == "0")
                  {
                     lvBody = 0; lvStage = 0; lvBoost = 0; lvBonus = 0;
                  }
                  else if(ovLow == "max" || ovLow == "on" || ovLow == "default" || ovLow == "stock" || ovLow == "complete")
                  {
                     lvBody = 10; lvStage = 10; lvBoost = 10; lvBonus = 10;
                  }
                  else if(ovSpec.indexOf("=") >= 0)
                  {
                     var ovPairs:Array = ovSpec.split(/[;,]/);
                     var opi:int = 0;
                     while(opi < ovPairs.length)
                     {
                        var ovPair:String = tasTrim2(String(ovPairs[opi]));
                        if(ovPair != "")
                        {
                           var ovEq:int = ovPair.indexOf("=");
                           if(ovEq <= 0) { return "err|msg=Bad overlevelset pair: " + ovPair; }
                           var ovCat:String = tasTrim2(ovPair.substring(0,ovEq)).toLowerCase().replace(/[\s_-]+/g,"");
                           var ovValRaw:String = ovPair.substring(ovEq + 1);
                           var ovVal:int = tasParseOverLevelValue(ovValRaw);
                           if(ovVal < 0) { return "err|msg=Bad overlevelset level: " + ovValRaw; }
                           if(ovCat == "body" || ovCat == "launcher" || ovCat == "bodies" || ovCat == "bodylauncher" || ovCat == "bodiesandlaunchers") { lvBody = ovVal; }
                           else if(ovCat == "stage" || ovCat == "stages") { lvStage = ovVal; }
                           else if(ovCat == "boost" || ovCat == "boosts") { lvBoost = ovVal; }
                           else if(ovCat == "bonus" || ovCat == "bonuses" || ovCat == "bonusitems") { lvBonus = ovVal; }
                           else if(ovCat == "all") { lvBody = ovVal; lvStage = ovVal; lvBoost = ovVal; lvBonus = ovVal; }
                           else { return "err|msg=Unknown overlevel category: " + ovCat; }
                        }
                        opi++;
                     }
                  }
                  else
                  {
                     var ovAll:int = tasParseOverLevelValue(ovSpec);
                     if(ovAll < 0) { return "err|msg=Bad overlevelset level: " + ovSpec; }
                     lvBody = ovAll; lvStage = ovAll; lvBoost = ovAll; lvBonus = ovAll;
                  }
                  tasSetBonusItemLevel(biOL,"bonusOverBodiesAndLaunchers",uint(lvBody));
                  tasSetBonusItemLevel(biOL,"bonusOverStages",uint(lvStage));
                  tasSetBonusItemLevel(biOL,"bonusOverBoosts",uint(lvBoost));
                  tasSetBonusItemLevel(biOL,"bonusOver",uint(lvBonus));
               }
               return "ok|bonusUpgrades=" + ps.optionBonusUpgradesMode + "|overLevels=" + (ps.overLevelsOn ? "1" : "0") + "|bonusBuffs=" + (ps.bonusBuffsOn ? "1" : "0") + tasOverLevelStateSuffix(ps);
            }
            if(act == "set" || act == "option")
            {
               var key:String = tasTrim2(String(a == null ? "" : a)).toLowerCase().replace(/\s+/g,"");
               var val:String = tasTrim2(String(b == null ? "" : b));
               if(key == "effects" || key == "smoke") { ps.optionSmoke = val == "Off" ? "Off" : "On"; }
               else if(key == "debris" || key == "fallingobjects") { ps.optionFallingObjects = val == "Off" ? "Off" : "On"; }
               else if(key == "clouds")
               {
                  var cl:String = val.toLowerCase();
                  if(cl == "off") { ps.optionClouds = "Off"; }
                  else if(cl == "low") { ps.optionClouds = "Low"; }
                  else if(cl == "medium" || cl == "med") { ps.optionClouds = "Medium"; }
                  else { ps.optionClouds = "High (blur)"; }
               }
               else if(key == "bonusupgrades" || key == "bonusupgrade" || key == "overlevels" || key == "overlevel")
               {
                  var bv:String = val.toLowerCase();
                  var bCompact:String = bv.replace(/[\s_-]+/g,"");
                  if(bv == "off" || bCompact == "off" || bv == "false" || bv == "0" || bv == "no" || bv == "disabled") { ps.optionBonusUpgradesMode = "Off"; }
                  else if(bCompact == "overlevelsonly" || bCompact == "only") { ps.optionBonusUpgradesMode = "Over-levels only"; }
                  else { ps.optionBonusUpgradesMode = "On"; }
               }
               else { return "err|msg=Unknown profile option: " + key; }
            }
            else if(act != "state" && act != "options" && act != "get")
            {
               return "err|msg=Unknown profile action: " + act;
            }
            return "ok|smoke=" + ps.optionSmoke + "|fallingObjects=" + ps.optionFallingObjects + "|clouds=" + ps.optionClouds + "|quality=" + ps.optionQuality + "|transition=" + ps.optionEnableTransition + "|shopAnim=" + ps.optionEnableShopAnim + "|res=" + ps.optionResolution + "|aa=" + ps.optionAntialiasing + "|bonusUpgrades=" + ps.optionBonusUpgradesMode + "|overLevels=" + (ps.overLevelsOn ? "1" : "0") + "|bonusBuffs=" + (ps.bonusBuffsOn ? "1" : "0") + tasOverLevelStateSuffix(ps) + "|originalBalance=" + (Global.originalBalance ? "1" : "0");
         }
         catch(_eProf:Error)
         {
            return "err|msg=Profile command exception: " + String(_eProf.message);
         }
      }
      
      public static function tasPackCommand(action:String, a:String, b:String, c:String) : String
      {
         var act:String = tasTrim2(String(action == null ? "" : action)).toLowerCase();
         try
         {
            if(act == "state") { return EndGameScreen.tasPackState(); }
            if(act == "armopen" || act == "armnext")
            {
               // Pre-arm an immediateContinue open for the next End Game screen
               // (called by JS before a potential winning DAY). EndGameScreen
               // runs it as soon as the screen is created so the pack selection
               // screen does not wait for a JS bridge round-trip.
               var armSlotStr:String = tasTrim2(String(a == null ? "" : a));
               var armSlotNum:Number = Number(armSlotStr);
               if(isNaN(armSlotNum) || armSlotNum < 1 || armSlotNum > 4) { return "err|msg=Pack slot must be 1-4"; }
               var armImpRaw:String = tasTrim2(String(b == null ? "" : b)).toLowerCase();
               var armImpFlag:Boolean = !(armImpRaw == "0" || armImpRaw == "false" || armImpRaw == "no");
               return EndGameScreen.tasArmPendingOpen(int(armSlotNum), armImpFlag);
            }
            if(act == "cancelarm" || act == "cancelopen") { return EndGameScreen.tasCancelPendingOpen(); }
            if(act == "autoresult" || act == "lastauto") { return EndGameScreen.tasTakeAutoOpenResult(); }
            if(act == "open")
            {
               EndGameScreen.tasCancelPendingOpen();
               var slotStr:String = tasTrim2(String(a == null ? "" : a));
               var slotNum:Number = Number(slotStr);
               if(isNaN(slotNum) || slotNum < 1 || slotNum > 4) { return "err|msg=Pack slot must be 1-4"; }
               var impRaw:String = tasTrim2(String(b == null ? "" : b)).toLowerCase().replace(/[\s_-]+/g,"");
               var impFlag:Boolean = impRaw == "1" || impRaw == "true" || impRaw == "immediate" || impRaw == "immediatecontinue";
               return EndGameScreen.tasPackOpen(int(slotNum), impFlag);
            }
            if(act == "opencontinue" || act == "opencont")
            {
               EndGameScreen.tasCancelPendingOpen();
               var ocSlotNum:Number = Number(tasTrim2(String(a == null ? "" : a)));
               if(isNaN(ocSlotNum) || ocSlotNum < 1 || ocSlotNum > 4) { return "err|msg=Pack slot must be 1-4"; }
               return EndGameScreen.tasPackOpenContinue(int(ocSlotNum));
            }
            if(act == "continue" || act == "final" || act == "next") { EndGameScreen.tasCancelPendingOpen(); return EndGameScreen.tasPackContinue(); }
            if(act == "speed") { return EndGameScreen.tasPackSpeedUp(); }
            if(act == "force" || act == "config") { return CardOdds.tasSetForceConfigFromString(String(a == null ? "" : a)); }
            if(act == "clearforce") { CardOdds.tasClearForceConfig(); return "ok|force=0"; }
            return "err|msg=Unknown pack action: " + act;
         }
         catch(eP:Error)
         {
            return "err|msg=Pack command exception: " + String(eP.message);
         }
      }
      
      // Combined mid-plan START preparation in one native round-trip: empty the
      // target save slot in memory (no menu reload / no duplicate save; the new
      // game immediately overwrites it), clean TAS day state, clear the TAS_space
      // record and apply the combined profile settings (applyall). Returns the
      // same ok|action=applyall|ov=..|bu=..|un=.. fields as TAS_profile applyall
      // plus prep=1|slot=<n>|slotDeleted=1|spaceCleared=1.
      public static function tasPlannerPrepStart(slotTxt:String, ovSpec:String, bonusMode:String, unlockCsv:String) : String
      {
         var slotNum:int = int(Number(tasTrim2(String(slotTxt == null ? "" : slotTxt))));
         var out:String = "ok|action=applyall|prep=1";
         try
         {
            var ps:* = ProfileState.instance;
            if(ps != null)
            {
               var slots:* = ps.saveSlots;
               var idx:int = slotNum - 1;
               if(slots != null && idx >= 0 && idx < int(slots.length))
               {
                  slots[idx] = GameState.getEmptyInstance();
                  out += "|slot=" + String(slotNum) + "|slotDeleted=1";
               }
               else { out += "|slotErr=invalid"; }
            }
            else { out += "|slotErr=noProfile"; }
         }
         catch(_ePpsSlot:Error) { out += "|slotErr=" + String(_ePpsSlot.message); }
         try
         {
            tasDayCleanup();
            _tasPilotConfigured = false;
            _tasPilotDisabled = false;
            _tasPilotEnabled = false;
            _tasAbortEnabled = false;
            _tasAbortAfter = -1;
            _tasAbortTriggered = false;
            _tasFlightDone = false;
         }
         catch(_ePpsClean:Error) {}
         try { tasSpaceCommand("clear", "", "", ""); out += "|spaceCleared=1"; } catch(_ePpsSpace:Error) { out += "|spaceClearErr=" + String(_ePpsSpace.message); }
         var pApp:String = tasProfileCommand("applyall", ovSpec, bonusMode, unlockCsv);
         if(pApp.substr(0,2) == "ok")
         {
            var tail:String = pApp.substr(3);
            if(tail.indexOf("action=applyall|") == 0) { tail = tail.substr("action=applyall|".length); }
            out += "|" + tail;
            return out;
         }
         return "err|msg=Prep profile failed: " + pApp;
      }

      // TAS_exit(action, a, b, c): fast return to main menu / Save & Exit
      // automation + Options menu availability diagnostics.
      //   state -> ok|screen=..|gameEngine=0/1|canSaveExit=0/1|inShop=0/1|
      //            optionsOpen=0/1|optionsSaveExit=0/1|paused=0/1|arm=0/1|
      //            exitCount=N|last=..
      //   openoptions -> Main.showOptionsMenu() then same state fields
      //   arm|armspace [save|nosave] -> arm auto exit on next space entry
      //   cancelarm|cancel -> clear pending/armed fast exit
      //   saveexit|exit [nosave] -> run fast exit now
      public static function tasExitCommand(action:String, a:String, b:String, c:String) : String
      {
         var act:String = tasTrim2(String(action == null ? "" : action)).toLowerCase();
         try
         {
            if(act == "state" || act == "")
            {
               var eng:* = null;
               try { eng = GameEngine.instance; } catch(_eExGe:Error) { eng = null; }
               var gs:String = tasScreenState();
               var canSE:Boolean = false;
               try { if(eng != null) { canSE = Boolean(eng.canSaveAndExit); } } catch(_eExCse:Error) { canSE = false; }
               var inShopNow:Boolean = false;
               try { inShopNow = !ShopEngine.instanceIsNull && ShopEngine.instance.stage != null; } catch(_eExSh:Error) { inShopNow = false; }
               var optOpen:Boolean = false;
               var optSE:Boolean = false;
               try
               {
                  var dl:* = Main.dialogLayer;
                  var di:int = int(dl.numChildren) - 1;
                  while(di >= 0)
                  {
                     var ch:* = dl.getChildAt(di);
                     var cn:String = String(getQualifiedClassName(ch));
                     if(cn.indexOf("OptionsMenu") >= 0 && cn.indexOf("OptionsMenu2") < 0)
                     {
                        optOpen = true;
                        try { optSE = (ch["btnSaveExit"] != null); } catch(_eExBse:Error) { optSE = false; }
                        break;
                     }
                     di--;
                  }
               }
               catch(_eExDl:Error) {}
               var pausedNow:Boolean = false;
               try { pausedNow = Boolean(Main.instance.gamePaused); } catch(_eExP:Error) {}
               return "ok|screen=" + gs + "|gameEngine=" + (eng != null ? "1" : "0") + "|canSaveExit=" + (canSE ? "1" : "0")
                  + "|inShop=" + (inShopNow ? "1" : "0") + "|optionsOpen=" + (optOpen ? "1" : "0")
                  + "|optionsSaveExit=" + (optSE ? "1" : "0") + "|paused=" + (pausedNow ? "1" : "0")
                  + "|arm=" + ((_tasFastExitArmed || _tasFastExitPending) ? "1" : "0")
                  + "|exitCount=" + String(_tasFastExitCount) + "|last=" + _tasFastExitLast;
            }
            if(act == "openoptions" || act == "showoptions")
            {
               Main.showOptionsMenu();
               return tasExitCommand("state", "", "", "");
            }
            if(act == "arm" || act == "armspace")
            {
               var modeRaw:String = tasTrim2(String(a == null ? "" : a)).toLowerCase();
               _tasFastExitMode = (modeRaw == "nosave" || modeRaw == "0" || modeRaw == "false") ? "nosave" : "save";
               _tasFastExitArmed = true;
               _tasFastExitPending = false;
               return "ok|armed=1|mode=" + _tasFastExitMode;
            }
            if(act == "cancelarm" || act == "cancel" || act == "disarm")
            {
               _tasFastExitArmed = false;
               _tasFastExitPending = false;
               return "ok|cancelled=1";
            }
            if(act == "saveexit" || act == "exit" || act == "menuexit" || act == "quitmenu")
            {
               var noSaveArg:String = tasTrim2(String(a == null ? "" : a)).toLowerCase();
               return tasPerformFastExit(noSaveArg != "nosave" && noSaveArg != "0" && noSaveArg != "false", "command");
            }
            return "err|msg=Unknown exit action: " + act;
         }
         catch(eEx:Error)
         {
            return "err|msg=Exit command exception: " + String(eEx.message);
         }
      }

      // Fast return to main menu (stock Save & Exit semantics, also cleaned up
      // from SpaceStage / ending / credits / EndGameScreen when called right
      // after a space entry). Reports the screen transitioned from.
      public static function tasPerformFastExit(paramSave:Boolean = true, paramSource:String = "") : String
      {
         var out:String = "ok|exit=1|source=" + paramSource;
         try
         {
            _tasFastExitArmed = false;
            _tasFastExitPending = false;
            var scr:String = tasScreenState();
            out += "|from=" + scr;
            if(scr == "menu")
            {
               if(paramSave) { try { Main.saveGame(); } catch(_eFm0:Error) {} }
               try { Main.instance.gamePaused = false; } catch(_eFm1:Error) {}
               _tasFastExitCount++;
               _tasFastExitLast = out;
               return out;
            }
            var inShopNow:Boolean = false;
            try { inShopNow = !ShopEngine.instanceIsNull && ShopEngine.instance.stage != null; } catch(_eFsh:Error) { inShopNow = false; }
            if(inShopNow)
            {
               if(paramSave) { Main.saveGame(); }
               try { ShopEngine.instance.menuScreen.leaveToMainMenu(); } catch(_eFsh2:Error) { Main.returnToMainMenu(); }
               _tasFastExitCount++;
               _tasFastExitLast = out;
               return out;
            }
            try { Main.instance.gamePaused = true; } catch(_eFp0:Error) {}
            try { if(EndGameScreen.tasHasPendingOpen()) { EndGameScreen.tasCancelPendingOpen(); } } catch(_eFpk:Error) {}
            var eng:* = null;
            try { eng = GameEngine.instance; } catch(_eFge:Error) { eng = null; }
            if(eng != null)
            {
               try { eng.disableEscKey(); } catch(_eFde:Error) {}
               try { eng.payFlight(); } catch(_eFpf:Error) {}
            }
            try { tasDayCleanup(); } catch(_eFdc:Error) {}
            if(paramSave) { try { Main.saveGame(); } catch(_eFsg:Error) { out += "|saveErr=" + String(_eFsg.message); } }
            try { Audio.fadeAllAudio(); } catch(_eFa:Error) {}
            try { ScreenManager.unloadAllScreens(); } catch(_eFus:Error) { out += "|unloadErr=" + String(_eFus.message); }
            try { ScreenManager.loadMainMenu(); } catch(_eFlm:Error) { out += "|menuErr=" + String(_eFlm.message); }
            try { Main.instance.gamePaused = false; } catch(_eFp1:Error) {}
            _tasNativeStartActive = false;
            _tasNativeAutoEnter = false;
            _tasFastExitCount++;
            _tasFastExitLast = out;
            return out;
         }
         catch(eFx:Error)
         {
            _tasFastExitArmed = false;
            _tasFastExitPending = false;
            return "err|msg=Fast exit failed: " + String(eFx.message);
         }
      }

      // TAS_space recorder (added by TAS patch): SpaceIndicator.onAltChange
      // calls tasNoteSpaceEntry() synchronously in the same SWF tick right
      // after GameEngine.instance.toSpaceMiniGame() starts the stock
      // SpaceStage. MainMenu records its own tick/timer/alt/speed fields and
      // calls JS window.tasNoteSpaceEntry(...) so JS can stamp the exact
      // accepted SWF frame (csStats.frame); JS returns that frame and it is
      // stored back here for TAS_space state. No polling/heuristic.
      private static function tasSpaceStageActive() : Boolean
      {
         try
         {
            var i:int = 0;
            var ls:* = ScreenManager.loadedScreens;
            if(ls == null) { return false; }
            while(i < ls.length)
            {
               var sc:* = ls[i];
               if(sc != null && sc.parent != null)
               {
                  var cn:String = String(getQualifiedClassName(sc));
                  if(cn.indexOf("SpaceStage") >= 0) { return true; }
               }
               i++;
            }
         }
         catch(_eTasSpSt:Error) {}
         return false;
      }

      public static function tasNoteSpaceEntry(alt:Number, threshold:Number) : void
      {
         try
         {
            _tasSpaceSeen = true;
            _tasSpaceCount++;
            _tasSpaceTick = int(_tasTickClock);
            _tasSpaceMs = Number(getTimer());
            _tasSpaceAlt = Number(alt);
            _tasSpaceThreshold = Number(threshold);
            try { _tasSpaceSpeed = Number(GameEngine.instance.player.speed); } catch(_eTasSp0:Error) { _tasSpaceSpeed = NaN; }
            try { _tasSpaceAngle = Number(GameEngine.instance.player.speedAngle); } catch(_eTasSp1:Error) { _tasSpaceAngle = NaN; }
            try { _tasSpaceMode = String(ProfileState.instance.currentGameState.gameMode); } catch(_eTasSp2:Error) { _tasSpaceMode = ""; }
            var jf:Number = NaN;
            try
            {
               // Native Steam Ruffle has no browser ExternalInterface target;
               // the exact accepted frame is MainMenu's native per-frame
               // counter (which JS mirrors as csStats.frame), so skip the
               // ExternalInterface call in native mode (it could return 0 and
               // stamp every native space entry as frame #0, freezing the
               // TAS overlay timer at Frame: 0).
               if(!_tasNativeEnabled && ExternalInterface.available)
               {
                  jf = Number(ExternalInterface.call("tasNoteSpaceEntry", _tasSpaceAlt, _tasSpaceThreshold, _tasSpaceTick, _tasSpaceMs, _tasSpaceSpeed, _tasSpaceAngle, _tasSpaceMode));
               }
            }
            catch(_eTasSp3:Error) { jf = NaN; }
            if(!isNaN(jf) && jf >= 0) { _tasSpaceFrame = int(jf); }
            else { _tasSpaceFrame = -1; }
            if(_tasNativeEnabled)
            {
               _tasSpaceFrame = _tasNativeFrame;
               tasNativeQueueEvent("space~" + String(_tasSpaceFrame) + "~" + String(_tasSpaceTick) + "~" + String(_tasSpaceMs) + "~" + String(_tasSpaceAlt) + "~" + String(_tasSpaceThreshold) + "~" + String(_tasSpaceSpeed) + "~" + String(_tasSpaceAngle) + "~" + encodeURIComponent(String(_tasSpaceMode)));
               if(_tasFastExitArmed)
               {
                  _tasFastExitArmed = false;
                  _tasFastExitPending = true;
               }
            }
         }
         catch(_eTasSp:Error) {}
      }

      private static function tasSpaceStateString() : String
      {
         var thr:Number = _tasSpaceThreshold;
         try { if(!_tasSpaceSeen) { thr = Number(Global.spaceAltitude); } } catch(_eTasSpThr:Error) {}
         return "ok|seen=" + (_tasSpaceSeen ? "1" : "0")
            + "|count=" + String(_tasSpaceCount)
            + "|frame=" + String(_tasSpaceFrame)
            + "|tick=" + String(_tasSpaceTick)
            + "|ms=" + String(_tasSpaceMs)
            + "|alt=" + tasTraceNum(_tasSpaceAlt)
            + "|threshold=" + tasTraceNum(thr)
            + "|speed=" + tasTraceNum(_tasSpaceSpeed)
            + "|angle=" + tasTraceNum(_tasSpaceAngle)
            + "|mode=" + _tasSpaceMode
            + "|stage=" + (tasSpaceStageActive() ? "1" : "0")
            + "|screen=" + tasScreenState();
      }

      public static function tasSpaceCommand(action:String, a:String, b:String, c:String) : String
      {
         var act:String = tasTrim2(String(action == null ? "" : action)).toLowerCase();
         try
         {
            if(act == "state" || act == "status") { return tasSpaceStateString(); }
            if(act == "clear" || act == "reset")
            {
               _tasSpaceSeen = false;
               _tasSpaceCount = 0;
               _tasSpaceFrame = -1;
               _tasSpaceTick = -1;
               _tasSpaceMs = -1;
               _tasSpaceAlt = NaN;
               _tasSpaceThreshold = NaN;
               _tasSpaceSpeed = NaN;
               _tasSpaceAngle = NaN;
               _tasSpaceMode = "";
               return tasSpaceStateString();
            }
            return "err|msg=Unknown space action: " + act;
         }
         catch(eS:Error)
         {
            return "err|msg=Space command exception: " + String(eS.message);
         }
      }

      public static function tasDayCommand(action:String, a:String, b:String, c:String) : String
      {
         var act:String = tasTrim2(String(action == null ? "" : action)).toLowerCase();
         try
         {
            if(act == "begin")
            {
               return tasDayBegin(a,b,c);
            }
            if(act == "state")
            {
               return tasDayStateString();
            }
            if(act == "cancel" || act == "stop")
            {
               tasDayCleanup();
               _tasPilotConfigured = false;
               _tasPilotDisabled = false;
               _tasPilotEnabled = false;
               _tasAbortEnabled = false;
               return tasDayStateString();
            }
            if(act == "angle")
            {
               var txt:String = tasTrim2(String(a == null ? "" : a)).toLowerCase();
               if(txt == "" || txt == "off" || txt == "none" || txt == "clear" || txt == "false" || txt == "no")
               {
                  tasDayAngleReleaseKeys();
                  _tasDayAngleEnabled = false;
                  _tasDayAngleTarget = NaN;
                  _tasDayAngleActual = NaN;
                  _tasDayAngleError = NaN;
                  _tasDayAngleVel = NaN;
                  _tasDayAngleSettled = false;
                  return "ok|angle=off";
               }
               var val:Number = Number(a);
               if(isNaN(val))
               {
                  return "err|msg=Bad day angle: " + String(a);
               }
               tasDayAngleReleaseKeys();
               _tasDayAngleTarget = val;
               _tasDayAngleEnabled = true;
               _tasDayAngleActual = NaN;
               _tasDayAngleError = NaN;
               _tasDayAngleVel = NaN;
               _tasDayAngleSettled = false;
               tasEnsureDayTick();
               return "ok|angle=" + tasNum(val);
            }
            if(act == "release")
            {
               tasDayReleaseKeys();
               return "ok|released=1";
            }
            return "err|msg=Unknown day action: " + act;
         }
         catch(e:Error)
         {
            return "err|msg=DAY command exception: " + String(e.message);
         }
      }
      
      // Called at the top of patched TiltCannon.stepTick (also covers BigBertha
      // via super.stepTick). Same model-predictive bang-bang search as the
      // legacy TAS planner: steer with the real left/right virtual keys
      // (metaLeft/metaRight keyCodes 65/68) and read the actual cannon angle.
      public static function tasDriveLauncherAngle(cannon:flash.display.MovieClip, localRotation:Number, localVel:Number, torqueTime:Number, balance:Number, torqueAmt:Number, friction:Number, accel:Number, torqueDuration:Number, minRotation:Number, maxRotation:Number) : void
      {
         if(cannon == null || !_tasDayAngleEnabled || isNaN(_tasDayAngleTarget))
         {
            return;
         }
         if(_tasDayActive && !_tasDayReady)
         {
            tasDayAngleReleaseKeys();
            return;
         }
         var actual:Number = DisplayObjectUtil.globalRotationOf(cannon);
         var parentRotation:Number = actual - localRotation;
         var targetLocal:Number = _tasDayAngleTarget - parentRotation;
         _tasDayAngleActual = actual;
         _tasDayAngleVel = localVel;
         _tasDayAngleError = _tasDayAngleTarget - actual;
         var horizon:int = 7;
         var total:int = 2187;
         var bestCost:Number = 1e30;
         var bestFirst:int = 1;
         var code:int = 0;
         var tmp:int = 0;
         var i:int = 0;
         var r:Number = 0;
         var v:Number = 0;
         var tt:Number = 0;
         var tv:Number = 0;
         var g:Number = 0;
         var err:Number = 0;
         var stopLead:Number = 0;
         var predErr:Number = 0;
         var cost:Number = 0;
         var prevAct:int = 1;
         var act:int = 1;
         var lo:Number = balance + minRotation;
         var hi:Number = balance + maxRotation;
         var curAct:int = _tasDayAngleLeftDown ? 0 : (_tasDayAngleRightDown ? 2 : 1);
         while(code < total)
         {
            r = localRotation;
            v = localVel;
            tt = torqueTime;
            cost = 0;
            prevAct = curAct;
            tmp = code;
            i = 0;
            while(i < horizon)
            {
               act = int(tmp % 3);
               tmp = int(tmp / 3);
               if(act == 0)
               {
                  tt = Math.min(tt + 1,torqueDuration);
                  tv = -(torqueAmt * tt / torqueDuration);
               }
               else if(act == 2)
               {
                  tt = Math.min(tt + 1,torqueDuration);
                  tv = torqueAmt * tt / torqueDuration;
               }
               else
               {
                  tt = 0;
                  tv = 0;
               }
               v += tv;
               g = (r - balance) / 90;
               if(g > 1) { g = 1; }
               else if(g < -1) { g = -1; }
               v += g * accel;
               v *= friction;
               r += v;
               if(r >= hi) { r = hi; v = 0; }
               else if(r <= lo) { r = lo; v = 0; }
               err = r - targetLocal;
               cost += err * err;
               cost += v * v * 0.25;
               if(act != 1) { cost += 0.01; }
               if(prevAct != 1 && act != prevAct) { cost += 0.2; }
               prevAct = act;
               i++;
            }
            err = r - targetLocal;
            stopLead = v * 18;
            predErr = err + stopLead;
            cost += predErr * predErr * 2;
            cost += err * err * 4;
            cost += v * v * 2;
            if(cost < bestCost)
            {
               bestCost = cost;
               bestFirst = int(code % 3);
            }
            code++;
         }
         _tasDayAngleSettled = Math.abs(_tasDayAngleError) <= 1 && Math.abs(localVel) <= 0.4;
         tasDayAngleSetKey(true,bestFirst == 0);
         tasDayAngleSetKey(false,bestFirst == 2);
      }
      
      public function closeMenu() : void
      {
         var _loc1_:MouseBounce2 = null;
         for each(_loc1_ in this._deco)
         {
            _loc1_.destroy();
         }
         this._controller.title.hide();
         TweenPos.tweenFromCurrentPosition(this.btnPlay,new Point(-BUTTONS_SLIDE,0),20,0,TweenPos.EASE_IN);
         TweenPos.tweenFromCurrentPosition(this.btnExtras,new Point(-BUTTONS_SLIDE,0),20,3,TweenPos.EASE_IN);
         TweenPos.tweenFromCurrentPosition(this.btnBonusShop,new Point(-BUTTONS_SLIDE,0),20,6,TweenPos.EASE_IN);
         TweenPos.tweenFromCurrentPosition(this.btnBlackMarket,new Point(-BUTTONS_SLIDE,0),20,9,TweenPos.EASE_IN);
         TweenPos.tweenFromCurrentPosition(this.btnMoreGames,new Point(-BUTTONS_SLIDE,0),20,12,TweenPos.EASE_IN).finishedSignal.addOnce(this.menuFinished);
         TweenPos.tweenFromCurrentPosition(this.btnL2F,new Point(0,360),20,14,TweenPos.EASE_IN);
         TweenPos.tweenFromCurrentPosition(this.btnTipDev,new Point(0,360),20,14,TweenPos.EASE_IN);
         TweenPos.tweenFromCurrentPosition(this.btnBlackMarketPopup,new Point(0,460),20,14,TweenPos.EASE_IN);
         TweenPos.tweenFromCurrentPosition(this.fpBar,new Point(-409,0),20,14,TweenPos.EASE_IN);
         TweenPos.tweenFromCurrentPosition(this._socialLinks,new Point(-409,0),20,14,TweenPos.EASE_IN);
         this._socialLinks.mouseChildren = false;
         this.btnPlay.removeEventListener(MouseEvent.CLICK,this.onMainMenuClick);
         this.btnMoreGames.removeEventListener(MouseEvent.CLICK,this.onQuitGameClick);
         this.btnBonusShop.removeEventListener(MouseEvent.CLICK,this.onMainMenuClick);
         this.btnExtras.removeEventListener(MouseEvent.CLICK,this.onMainMenuClick);
         this.btnL2F.removeEventListener(MouseEvent.CLICK,this.onL2fClick);
         this.btnBlackMarketPopup.removeEventListener(MouseEvent.CLICK,this.onBlackMarketClick);
         this.btnPlay.enabled = false;
         this.btnBlackMarket.enabled = false;
         this.btnMoreGames.enabled = false;
         this.btnBonusShop.enabled = false;
         this.btnExtras.enabled = false;
         this.btnL2F.enabled = false;
         this.btnTipDev.enabled = false;
         this.btnBlackMarketPopup.enabled = false;
      }
      
      protected function menuFinished() : void
      {
         switch(this._buttonClicked)
         {
            case this.btnPlay:
               this._controller.gotoLoadGameMenu();
               break;
            case this.btnMoreGames:
               Main.quitGame();
               return;
            case this.btnExtras:
               this._controller.gotoExtras();
               break;
            case this.btnBonusShop:
               BonusShopEngine.playerCameFromMainMenu = true;
               Transition.transitionTo(this.destroy,ScreenManager.unloadAllScreens,ScreenManager.loadBonusShop);
               break;
            default:
               throw new Error("Main menu error - unknown button clicked...");
         }
         this.destroy();
      }
      
      public function destroy() : void
      {
         var _loc1_:MouseBounce2 = null;
         if(stage && this._tasKeyHandler != null)
         {
            stage.removeEventListener(KeyboardEvent.KEY_DOWN,this._tasKeyHandler);
            this._tasKeyHandler = null;
         }
         if(this._deco)
         {
            for each(_loc1_ in this._deco)
            {
               _loc1_.destroy();
            }
            this._deco.length = 0;
         }
         this._deco = null;
         MainMenuTitle.cheatUsedSignal.remove(this.unlockCheatUsed);
         SardinePacks.changedSignal.remove(this.showSale);
         this._saleLine = null;
         GuiSettings.guiTickSignal.remove(this.showCheckingPurchases);
         if(this._checkingPurchases)
         {
            this._checkingPurchases.destroy();
         }
         this._checkingPurchases = null;
         if(this.fpBar)
         {
            this.fpBar.destroy();
         }
         this.fpBar = null;
         if(this._socialLinks)
         {
            this._socialLinks.destroy();
         }
         this._socialLinks = null;
         this.loginProgress = null;
         if(this.btnL2F)
         {
            this.btnL2F.removeEventListener(MouseEvent.CLICK,this.onL2fClick);
         }
         this.btnPlay = null;
         this.btnBlackMarket = null;
         this.btnMoreGames = null;
         this.btnBonusShop = null;
         this.btnExtras = null;
         this.btnL2F = null;
         this.btnTipDev = null;
         this.btnBlackMarketPopup = null;
         this._buttonClicked = null;
         while(numChildren)
         {
            removeChildAt(0);
         }
         if(stage)
         {
            parent.removeChild(this);
         }
         this.releaseRetainedBakeCaches();
         this._retainedBakeCaches = null;
      }
   }
}


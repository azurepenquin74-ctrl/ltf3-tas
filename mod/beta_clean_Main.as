package src
{
   import flash.display.DisplayObject;
   import flash.display.DisplayObjectContainer;
   import flash.display.MovieClip;
   import flash.display.Sprite;
   import flash.display.Stage;
   import flash.display.StageAlign;
   import flash.display.StageDisplayState;
   import flash.display.StageScaleMode;
   import flash.events.Event;
   import flash.events.KeyboardEvent;
   import flash.events.MouseEvent;
   import flash.events.TimerEvent;
   import flash.events.UncaughtErrorEvent;
   import flash.external.ExternalInterface;
   import flash.filters.GlowFilter;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.system.Capabilities;
   import flash.system.fscommand;
   import flash.text.AntiAliasType;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFieldType;
   import flash.text.TextFormat;
   import flash.text.TextFormatAlign;
   import flash.utils.Timer;
   import flash.utils.getDefinitionByName;
   import flash.utils.getTimer;
   import lbg.anticheatengine.CheatDetector;
   import lbg.compositetick.DeltaTimer;
   import lbg.debug.Log;
   import lbg.utils.DisplayObjectUtil;
   import lbg.utils.Tools;
   import net.hires.debug.Stats;
   import org.osflash.signals.Signal;
   import src.audio.Sfx;
   import src.game.GameMediator;
   import src.game.PhysicsEngine;
   import src.game.StatHooks;
   import src.game.particles.AbstractParticle;
   import src.gui.ControlsMenu;
   import src.gui.Cutscene;
   import src.gui.EscapeBack;
   import src.gui.FFWD;
   import src.gui.FullscreenButton;
   import src.gui.GuiSettings;
   import src.gui.IconPicture;
   import src.gui.InputBox;
   import src.gui.MedalMessageBar;
   import src.gui.MessageBar;
   import src.gui.MessageBox;
   import src.gui.MuteButton;
   import src.gui.OptionsButton;
   import src.gui.OptionsMenu;
   import src.gui.PadNavigator;
   import src.gui.PadWording;
   import src.gui.PauseScreen;
   import src.gui.PayloadMilestoneBar;
   import src.gui.ScreenBlurEffect;
   import src.gui.SmashifierArt;
   import src.gui.StageBorder;
   import src.gui.VideoCutscene;
   import src.gui.decorators.PixelatedView;
   import src.gui.menus.CutsceneReplay;
   import src.reg.Registry;
   import src.reg.RegistryCompressionDictionary;
   import src.reg.RegistryEntry;
   import src.shop.ShopTooltip;
   import src.steamapi.LtF3FRESteamWorks;
   import src.steamapi.SteamStatsAndAchievements;
   import src.system.FreshStart;
   import src.system.Gamepad;
   import src.system.Global;
   import src.system.Input;
   import src.system.Links;
   import src.system.Metrics;
   import src.system.Mission;
   import src.system.ProfileState;
   import src.system.SaveLoadModule;
   
   public class Main extends Sprite
   {
      
      public static const VERSION:String = "1.3.0-beta5.6";
      
      public static const SAVE_VERSION:String = "1.2.13-" + VERSION;
      
      public static const VERSION_SAFE_STRING:String = "1.2.";
      
      public static var gameLaunchedSignal:Signal = new Signal();
      
      public static var unsafeTickSignal:Signal = new Signal(Number);
      
      public static var gameEngineTickSignal:Signal = new Signal(Number);
      
      public static var guiTickSignal:Signal = new Signal(Number);
      
      public static var eachSecondSignal:Signal = new Signal();
      
      public static var visibleStageHeight:Number = 0;
      
      public static var visibleStageWidth:Number = 0;
      
      protected static var _lastStageWidth:Number = 0;
      
      protected static var _lastStageHeight:Number = 0;
      
      public static var destroyGameSignal:Signal = new Signal();
      
      public static var destroyShopSignal:Signal = new Signal();
      
      public static var startGameMuted:Boolean = false;
      
      public static var cheatDetectionEnabled:Boolean = false;
      
      protected static var _timerOfLastMedal:Number = 0;
      
      protected static var _minimumTimeBetweenMedals:Number = 2000;
      
      protected static var _instance:Main;
      
      public static const ANTIALIASING:Array = ["Off","2x","4x","8x","16x"];
      
      public static const RESOLUTIONS:Array = ["100%","75%","50%"];
      
      public static const VSYNC_MODES:Array = ["On","Adaptive","Off"];
      
      public static const GRAPHICS_BACKENDS:Array = ["vulkan","dx12","gl"];
      
      public static const GRAPHICS_BACKEND_NAMES:Array = ["Vulkan","DirectX 12","OpenGL"];
      
      protected static var _graphicsStartConfirmed:Boolean = false;
      
      public static const FRAME_RATES:Array = ["Display","60","120","144","240","Unlimited"];
      
      public static const TIMELINE_RATE:int = 65;
      
      public static var gameFrameRate:Number = Global.defaultFramerate;
      
      protected static var _sentVsync = null;
      
      protected static var _sentTimelineRate:Boolean = false;
      
      protected static var _screenOwnRate:Boolean = false;
       
      
      public var txtVersion:TextField;
      
      public var secondsTimer:Timer;
      
      public var gamePaused:Boolean = false;
      
      public var enableFocusLostPausing:Boolean = false;
      
      protected const DELTA_BASE_FRAMRERATE:uint = 60;
      
      protected var _deltaTimer:DeltaTimer;
      
      protected var _lastDelta:Number = 1;
      
      protected var _frameDelta:Number = 1;
      
      protected var _deltaTurboMult:Number = 1;
      
      protected var _suspendedTurboMult:Number = 1;
      
      protected var _stageBorder:StageBorder;
      
      protected var _parentLayer:Sprite;
      
      protected var _layerTransition:Sprite;
      
      protected var _layerMessage:Sprite;
      
      protected var _layerDialogs:Sprite;
      
      protected var _layerBabies:Sprite;
      
      protected var _layerMain:Sprite;
      
      protected var _layerDebug:Sprite;
      
      protected var _layerSteamOverlay:Sprite;
      
      protected var _pauseScreen:PauseScreen;
      
      protected var _optionsButton:OptionsButton;
      
      protected var _muteButton:MuteButton;
      
      protected var _fullscreenButton:FullscreenButton;
      
      protected var _systemButtonsLabels:TextField;
      
      protected var _systemButtonsLabelsLastCaller:DisplayObject;
      
      protected var _ffwdIcon:MovieClip;
      
      protected var _debugStats:Stats;
      
      protected var _lastFullscrenForceTimer:Number = 0;
      
      public function Main(param1:Boolean = false)
      {
         this._stageBorder = new StageBorder();
         this._parentLayer = new Sprite();
         this._layerTransition = new Sprite();
         this._layerMessage = new Sprite();
         this._layerDialogs = new Sprite();
         this._layerBabies = new Sprite();
         this._layerMain = new Sprite();
         this._layerDebug = new Sprite();
         this._layerSteamOverlay = new Sprite();
         super();
         startGameMuted = param1;
         addEventListener(Event.ADDED_TO_STAGE,this.initSystem);
      }
      
      public static function returnToMainMenu() : void
      {
         ScreenManager.unloadAllScreens();
         ScreenManager.loadMainMenu();
         _instance.gamePaused = false;
      }
      
      public static function applyRenderQuality(param1:ProfileState = null) : void
      {
         var _loc2_:Object = null;
         if(param1 == null)
         {
            param1 = ProfileState.instance;
         }
         if(_instance == null || _instance.stage == null || param1 == null)
         {
            return;
         }
         if(Capabilities.playerType == "Desktop")
         {
            _instance.stage.quality = param1.optionQuality;
            return;
         }
         if(ANTIALIASING.indexOf(param1.optionAntialiasing) == -1)
         {
            _loc2_ = displayInfo();
            param1.optionAntialiasing = defaultAntialiasing(_loc2_ != null && Boolean(_loc2_.integrated));
         }
         switch(param1.optionAntialiasing)
         {
            case "Off":
               _instance.stage.quality = "low";
               break;
            case "2x":
               _instance.stage.quality = "medium";
               break;
            case "8x":
               _instance.stage.quality = "8x8";
               break;
            case "16x":
               _instance.stage.quality = "16x16";
               break;
            default:
               _instance.stage.quality = "high";
         }
      }
      
      public static function defaultAntialiasing(param1:Boolean) : String
      {
         return param1 ? "4x" : "16x";
      }
      
      public static function displayInfo() : Object
      {
         if(!ExternalInterface.available)
         {
            return null;
         }
         var _loc1_:Array = ExternalInterface.call("ltf3Display","displayInfo") as Array;
         if(_loc1_ == null)
         {
            return null;
         }
         return {
            "width":_loc1_[0],
            "height":_loc1_[1],
            "integrated":_loc1_[2],
            "scale":_loc1_[3],
            "screenWidth":_loc1_[4],
            "screenHeight":_loc1_[5],
            "refreshRate":_loc1_[6],
            "adaptiveVsync":_loc1_[7] == true,
            "graphicsBackend":_loc1_[8]
         };
      }
      
      public static function defaultResolution(param1:int, param2:int, param3:Boolean) : String
      {
         return param3 && param1 * param2 > 1920 * 1080 ? "75%" : "100%";
      }
      
      public static function applyResolution(param1:ProfileState = null) : void
      {
         if(param1 == null)
         {
            param1 = ProfileState.instance;
         }
         if(param1 == null)
         {
            return;
         }
         var _loc2_:Object = displayInfo();
         if(_loc2_ == null)
         {
            return;
         }
         if(RESOLUTIONS.indexOf(param1.optionResolution) == -1)
         {
            param1.optionResolution = defaultResolution(_loc2_.screenWidth,_loc2_.screenHeight,_loc2_.integrated);
         }
         ExternalInterface.call("ltf3Display","renderScale",parseInt(param1.optionResolution) / 100);
      }
      
      public static function graphicsBackend() : Object
      {
         if(!ExternalInterface.available)
         {
            return null;
         }
         var _loc1_:Array = ExternalInterface.call("ltf3Display","graphics") as Array;
         if(_loc1_ == null)
         {
            return null;
         }
         var _loc2_:Object = displayInfo();
         var _loc3_:String = _loc2_ != null && GRAPHICS_BACKENDS.indexOf(_loc2_.graphicsBackend) != -1 ? String(_loc2_.graphicsBackend) : String(_loc1_[1]);
         return {
            "next":_loc1_[0],
            "now":_loc1_[1],
            "running":_loc3_
         };
      }
      
      public static function setGraphicsBackend(param1:String) : void
      {
         ExternalInterface.call("ltf3Display","graphics",param1);
      }
      
      public static function confirmGraphicsOnFirstInput() : void
      {
         var stage:Stage = null;
         var confirm:Function = null;
         if(_graphicsStartConfirmed || !ExternalInterface.available || _instance == null || _instance.stage == null)
         {
            return;
         }
         stage = _instance.stage;
         confirm = function(param1:Event):void
         {
            stage.removeEventListener(MouseEvent.MOUSE_DOWN,confirm,true);
            stage.removeEventListener(MouseEvent.CLICK,confirm,true);
            stage.removeEventListener(KeyboardEvent.KEY_DOWN,confirm,true);
            if(_graphicsStartConfirmed)
            {
               return;
            }
            _graphicsStartConfirmed = true;
            ExternalInterface.call("ltf3Display","graphicsStarted");
         };
         stage.addEventListener(MouseEvent.MOUSE_DOWN,confirm,true);
         stage.addEventListener(MouseEvent.CLICK,confirm,true);
         stage.addEventListener(KeyboardEvent.KEY_DOWN,confirm,true);
      }
      
      public static function refreshRate(param1:Object = null) : Number
      {
         if(param1 == null)
         {
            param1 = displayInfo();
         }
         return param1 == null || param1.refreshRate < 30 ? 0 : Number(param1.refreshRate);
      }
      
      public static function get hasFrameRateSetting() : Boolean
      {
         var _loc1_:Object = displayInfo();
         return _loc1_ != null && _loc1_.refreshRate !== undefined;
      }
      
      protected static function wantedFrameRate(param1:ProfileState, param2:Object) : Number
      {
         if(FRAME_RATES.indexOf(param1.optionFrameRate) == -1)
         {
            param1.optionFrameRate = "Display";
         }
         if(param1.optionFrameRate == "Unlimited")
         {
            return 1000;
         }
         if(param1.optionFrameRate != "Display")
         {
            return parseInt(param1.optionFrameRate);
         }
         var _loc3_:Number = refreshRate(param2);
         if(_loc3_ <= 0)
         {
            return 60;
         }
         return param1.optionVsync != "Off" ? Math.ceil(_loc3_) + 1 : Math.round(_loc3_);
      }
      
      public static function applyFrameRate(param1:ProfileState = null) : void
      {
         var _loc5_:String = null;
         if(param1 == null)
         {
            param1 = ProfileState.instance;
         }
         var _loc2_:Number = Global.defaultFramerate;
         var _loc3_:Object = param1 != null ? displayInfo() : null;
         if(param1 != null && _loc3_ != null && _loc3_.refreshRate !== undefined)
         {
            _loc2_ = wantedFrameRate(param1,_loc3_);
            if(VSYNC_MODES.indexOf(param1.optionVsync) == -1)
            {
               param1.optionVsync = "On";
            }
            _loc5_ = param1.optionVsync;
            if(_sentVsync !== _loc5_)
            {
               ExternalInterface.call("ltf3Display","vsync",_loc5_);
            }
            _sentVsync = _loc5_;
            if(!_sentTimelineRate)
            {
               ExternalInterface.call("ltf3Display","timelineRate",TIMELINE_RATE);
            }
            _sentTimelineRate = true;
         }
         var _loc4_:Boolean = _screenOwnRate;
         gameFrameRate = _loc2_;
         if(_instance == null || _instance.stage == null || _loc4_)
         {
            return;
         }
         if(_instance.stage.frameRate != _loc2_)
         {
            _instance.stage.frameRate = _loc2_;
            if(_instance._deltaTimer)
            {
               _instance._deltaTimer.restart(_loc2_);
            }
         }
      }
      
      public static function setScreenFrameRate(param1:Number) : void
      {
         if(_instance == null || _instance.stage == null)
         {
            return;
         }
         _screenOwnRate = Math.abs(param1 - gameFrameRate) > 0.5;
         if(_instance.stage.frameRate == param1)
         {
            return;
         }
         _instance.stage.frameRate = param1;
         if(_instance._deltaTimer)
         {
            _instance._deltaTimer.restart(param1);
         }
      }
      
      public static function endScreenFrameRate() : void
      {
         setScreenFrameRate(gameFrameRate);
      }
      
      public static function get screenSetsOwnRate() : Boolean
      {
         return _screenOwnRate;
      }
      
      public static function frames(param1:Number) : Number
      {
         return screenSetsOwnRate ? 1 : param1 / Global.FRAME_DELTA;
      }
      
      public static function showOptionsMenu() : void
      {
         var _loc1_:OptionsMenu = new OptionsMenu();
         dialogLayer.addChild(_loc1_);
      }
      
      public static function showControlsMenu() : void
      {
         var _loc1_:ControlsMenu = new ControlsMenu();
         dialogLayer.addChild(_loc1_);
      }
      
      public static function gameToShop() : void
      {
         Log.log("gameToShop()");
         ScreenManager.unloadGame();
         if(ProfileState.instance.currentGameState.gameMode == "Payload Mode" && ProfileState.instance.currentGameState.payloadTopAltitude1.value >= 200000 && ProfileState.instance.currentGameState.payloadTopAltitude2.value >= 200000 && ProfileState.instance.currentGameState.payloadTopAltitude3.value >= 200000 && ProfileState.instance.currentGameState.payloadTopAltitude4.value >= 200000 && ProfileState.instance.currentGameState.gameCompleted.value == false)
         {
            MedalCheck.getMedal(Registry.getEntry("medalFreeMode"),1);
            MedalCheck.checkChallengePayload();
            ScreenManager.loadEndGameScreen();
            return;
         }
         if(ProfileState.instance.currentGameState.gameCompleted.value && Boolean(Mission.of(ProfileState.instance.currentGameState)))
         {
            ScreenManager.loadEndGameScreen();
            return;
         }
         saveGame();
         ScreenManager.loadShop();
      }
      
      public static function get inBrowser() : Boolean
      {
         return Capabilities.playerType == "PlugIn";
      }
      
      public static function quitGame() : void
      {
         var _loc1_:Object = null;
         try
         {
            _loc1_ = getDefinitionByName("flash.desktop.NativeApplication");
         }
         catch(error:ReferenceError)
         {
         }
         if(_loc1_)
         {
            _loc1_.nativeApplication.exit();
         }
         else
         {
            fscommand("quit");
         }
      }
      
      public static function saveGame(param1:Boolean = false) : void
      {
         Log.log("Main.saveGame()");
         if(ProfileState.instance.lastTimePlayed != Tools.getTimeString(false,true,true,true,false,false,false))
         {
            ProfileState.instance.realLifeDaysPlayed += 1;
            ProfileState.instance.lastTimePlayed = Tools.getTimeString(false,true,true,true,false,false,false);
            Log.log("First time playing today, added to profile.");
         }
         else
         {
            Log.log("Already played today, no bonus.");
         }
         ProfileState.instance.lastTimePlayed = Tools.getTimeString(false,true,true,true,false,false,false);
         ProfileState.instance.currentGameState.timeDateString = Tools.getTimeString(false,true,true,true,false,false,false);
         ProfileState.instance.currentGameState.timeHourString = Tools.getTimeString(false,false,false,false,true,true,true);
         ProfileState.instance.saveVersionCheck = Main.SAVE_VERSION;
         SaveLoadModule.performSaveBackup();
         SaveLoadModule.saveProfileToFile(ProfileState.instance);
      }
      
      public static function get parentLayer() : Sprite
      {
         return _instance._parentLayer;
      }
      
      public static function get steamOverlayLayer() : Sprite
      {
         return _instance._layerSteamOverlay;
      }
      
      public static function get debugLayer() : Sprite
      {
         return _instance._layerDebug;
      }
      
      public static function get mainLayer() : Sprite
      {
         return _instance._layerMain;
      }
      
      public static function get messageLayer() : Sprite
      {
         return _instance._layerMessage;
      }
      
      public static function get dialogLayer() : Sprite
      {
         return _instance._layerDialogs;
      }
      
      public static function get babiesLayer() : Sprite
      {
         return _instance._layerBabies;
      }
      
      public static function get transitionLayer() : Sprite
      {
         return _instance._layerTransition;
      }
      
      public static function get instance() : Main
      {
         return _instance;
      }
      
      public static function displayMessage(param1:String, param2:Number = 0) : void
      {
         messageLayer.addChild(new MessageBar(param1,param2));
      }
      
      public static function displayMessageBox(param1:String, param2:String, param3:Function = null, param4:Boolean = true) : void
      {
         var _loc5_:ScreenBlurEffect = null;
         var _loc6_:MessageBox = null;
         if(param4)
         {
            _loc5_ = new ScreenBlurEffect();
            _loc6_ = new MessageBox(param1,param2,param3,_loc5_.deblurAndDestroy);
            dialogLayer.addChild(_loc5_);
         }
         else
         {
            _loc6_ = new MessageBox(param1,param2,param3);
         }
         dialogLayer.addChild(_loc6_);
      }
      
      public static function displayMedalGet(param1:RegistryEntry, param2:uint) : void
      {
         Log.log("Medal earned:",param1.name,param2 + 1);
         ProfileState.earnBonusPoints(param1.statSpecial.valueAt(param2));
         var _loc3_:Number = getTimer() - _timerOfLastMedal;
         var _loc4_:Number = Math.max(_minimumTimeBetweenMedals - _loc3_,0);
         _timerOfLastMedal = getTimer() + _loc4_;
         var _loc5_:MedalMessageBar = new MedalMessageBar(param1,25,param2 + 1,_loc4_ + 1);
         _loc5_.mouseChildren = false;
         _loc5_.mouseEnabled = false;
         var _loc6_:int = 0;
         while(_loc6_ < _loc5_.numChildren)
         {
            if(_loc5_.getChildAt(_loc6_) is DisplayObjectContainer)
            {
               (_loc5_.getChildAt(_loc6_) as DisplayObjectContainer).mouseEnabled = false;
               (_loc5_.getChildAt(_loc6_) as DisplayObjectContainer).mouseChildren = false;
            }
            _loc6_++;
         }
         messageLayer.addChild(_loc5_);
         messageLayer.mouseEnabled = false;
         messageLayer.mouseChildren = false;
         SteamStatsAndAchievements.uploadStatsToSteam();
      }
      
      public static function displayMedalGet2(param1:RegistryEntry, param2:uint) : void
      {
         Sfx.playMedalSound2();
         ProfileState.earnBonusPoints(param1.statSpecial.valueAt(param2));
         var _loc3_:MedalMessageBar = new MedalMessageBar(param1,25,param2 + 1);
         _loc3_.mouseChildren = false;
         _loc3_.mouseEnabled = false;
         var _loc4_:int = 0;
         while(_loc4_ < _loc3_.numChildren)
         {
            if(_loc3_.getChildAt(_loc4_) is DisplayObjectContainer)
            {
               (_loc3_.getChildAt(_loc4_) as DisplayObjectContainer).mouseEnabled = false;
               (_loc3_.getChildAt(_loc4_) as DisplayObjectContainer).mouseChildren = false;
            }
            _loc4_++;
         }
         messageLayer.addChild(_loc3_);
         messageLayer.mouseEnabled = false;
         messageLayer.mouseChildren = false;
      }
      
      public static function displayPayloadProgress(param1:RegistryEntry, param2:uint) : void
      {
         Log.log("Payload Milestone:",param1.name,param1.statCost.valueAt(param2));
         ProfileState.earnBonusPoints(param1.statSpecial.valueAt(param2));
         mainLayer.addChild(new PayloadMilestoneBar(param1,25,param2));
      }
      
      private function initSteamWorks() : void
      {
         LtF3FRESteamWorks.signalFresIsReady.addOnce(this.initSystem2);
         LtF3FRESteamWorks.init(this._layerSteamOverlay);
      }
      
      public function gameStart() : void
      {
         Log.log("gameStart()");
         Input.instance.basicCommands.enter.signalCommandDown.add(this.onEnterDown);
         cheatDetectionEnabled = true;
         gameLaunchedSignal.dispatch();
         Cutscene.playLBGIntro();
      }
      
      private function onEnterDown() : void
      {
         if(Input.instance.basicCommands.alt.isDown)
         {
            this.toggleFullScreen();
         }
      }
      
      public function toggleFullScreen(param1:Boolean = false) : void
      {
         var _loc2_:Number = NaN;
         var _loc3_:Number = NaN;
         var _loc4_:Number = NaN;
         if(param1 == false && (stage.displayState == StageDisplayState.FULL_SCREEN || stage.displayState == StageDisplayState.FULL_SCREEN_INTERACTIVE))
         {
            ProfileState.instance.fullscreenAtLaunch = false;
            stage.displayState = StageDisplayState.NORMAL;
            stage.fullScreenSourceRect = null;
            this.onStageResize(null);
            return;
         }
         switch(ProfileState.instance.fullscreenMode)
         {
            case "0.7x":
               _loc4_ = stage.fullScreenWidth / stage.fullScreenHeight;
               _loc4_ = Math.min(_loc4_,UiScaler.MAX_ASPECT_RATIO);
               _loc4_ = Math.max(_loc4_,UiScaler.MIN_ASPECT_RATIO);
               _loc2_ = UiScaler.UNSCALED_STAGE_HEIGHT * _loc4_ * 0.7;
               _loc3_ = UiScaler.UNSCALED_STAGE_HEIGHT * 0.7;
               break;
            case "1.5x":
               _loc4_ = stage.fullScreenWidth / stage.fullScreenHeight;
               _loc4_ = Math.min(_loc4_,UiScaler.MAX_ASPECT_RATIO);
               _loc4_ = Math.max(_loc4_,UiScaler.MIN_ASPECT_RATIO);
               _loc2_ = UiScaler.UNSCALED_STAGE_HEIGHT * _loc4_ * 1.66;
               _loc3_ = UiScaler.UNSCALED_STAGE_HEIGHT * 1.66;
               break;
            case "FULL":
               _loc2_ = stage.fullScreenWidth;
               _loc3_ = stage.fullScreenHeight;
               break;
            case "1.0x":
            default:
               _loc4_ = stage.fullScreenWidth / stage.fullScreenHeight;
               _loc4_ = Math.min(_loc4_,UiScaler.MAX_ASPECT_RATIO);
               _loc4_ = Math.max(_loc4_,UiScaler.MIN_ASPECT_RATIO);
               _loc2_ = UiScaler.UNSCALED_STAGE_HEIGHT * _loc4_;
               _loc3_ = UiScaler.UNSCALED_STAGE_HEIGHT;
         }
         _loc2_ = Math.min(_loc2_,stage.fullScreenWidth);
         _loc3_ = Math.min(_loc3_,stage.fullScreenHeight);
         _loc2_ = Math.round(_loc2_);
         _loc3_ = Math.round(_loc3_);
         stage.fullScreenSourceRect = Capabilities.playerType == "Desktop" ? new Rectangle(0,0,_loc2_,_loc3_) : null;
         stage.displayState = StageDisplayState.FULL_SCREEN_INTERACTIVE;
         ProfileState.instance.fullscreenAtLaunch = true;
         this.onStageResize(null);
      }
      
      public function refreshFullscreenMode() : void
      {
         if(stage.displayState == StageDisplayState.FULL_SCREEN || stage.displayState == StageDisplayState.FULL_SCREEN_INTERACTIVE)
         {
            this.toggleFullScreen();
            this.toggleFullScreen();
         }
      }
      
      public function initSystem(param1:Event = null) : void
      {
         removeEventListener(Event.ADDED_TO_STAGE,this.initSystem);
         if(_instance != null)
         {
            Log.log("initSystem() failed, _instance already exists...");
            return;
         }
         Log.log("Learn to Fly 3",VERSION + ",",Capabilities.playerType,Capabilities.version);
         _instance = this;
         if(!stage)
         {
            Log.log("initSystem() failed, no stage property...");
            return;
         }
         stage.addEventListener(Event.DEACTIVATE,this.onFocusOut);
         GuiSettings.setGuiTickSignal(guiTickSignal);
         loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR,this.uncaughtErrorHandler);
         addChild(this._parentLayer);
         this._parentLayer.addChild(this._layerMain);
         this._parentLayer.addChild(this._layerBabies);
         this._parentLayer.addChild(this._layerDialogs);
         this._parentLayer.addChild(this._layerMessage);
         this._parentLayer.addChild(this._layerTransition);
         this._parentLayer.addChild(this._layerDebug);
         this._layerTransition.addChild(this._stageBorder);
         this._parentLayer.addChild(this._layerSteamOverlay);
         Log.initiate(stage);
         Input.initInputInstance(stage);
         EscapeBack.init();
         Gamepad.init(stage);
         PadNavigator.init(stage);
         Registry.init();
         RegistryCompressionDictionary.buildDictionary(Registry.dic);
         stage.addEventListener(MouseEvent.RIGHT_CLICK,this.doNothing);
         addEventListener(MouseEvent.RIGHT_CLICK,this.doNothing);
         stage.frameRate = Global.defaultFramerate;
         stage.addEventListener(KeyboardEvent.KEY_DOWN,this.onStageKeyDown,true,1000);
         stage.addEventListener(KeyboardEvent.KEY_DOWN,this.onStageKeyDown,false,1000);
         stage.addEventListener(KeyboardEvent.KEY_UP,this.onStageKeyDown);
         this.initSteamWorks();
      }
      
      private function onStageKeyDown(param1:KeyboardEvent) : void
      {
         if(param1.keyCode == 27)
         {
            param1.preventDefault();
            if(param1.type == KeyboardEvent.KEY_DOWN && Log.isVisible)
            {
               this.closeLog();
               param1.stopImmediatePropagation();
            }
         }
      }
      
      private function doNothing(param1:MouseEvent) : void
      {
         param1.stopPropagation();
         param1.stopImmediatePropagation();
      }
      
      public function initSystem2() : void
      {
         var _loc3_:Object = null;
         var _loc4_:TextField = null;
         var _loc5_:Sprite = null;
         Log.log("Initiating Profile...");
         ProfileState.initProfileState();
         CheatDetector.cheatDetectedSignal.add(this.cheatingDetected);
         this.secondsTimer = new Timer(1000,0);
         this.secondsTimer.addEventListener(TimerEvent.TIMER,this.onEachSecond);
         this.secondsTimer.start();
         Input.F7.signalCommandDown.add(this.toggleStats);
         Input.F8.signalCommandDown.add(this.toggleLog);
         Input.fastForward.signalCommandDown.add(this.toggleTurbo);
         Input.slowMotion.signalCommandDown.add(this.toggleSloMo);
         Input.updateDebugControls();
         Links.rebuildRightClickMenu(this);
         var _loc1_:Array = [];
         if(Global.originalBalance)
         {
            _loc1_.push({
               "text":"Original balance",
               "color":16777215,
               "alpha":0.8
            });
         }
         if(FreshStart.isOn)
         {
            _loc1_.push({
               "text":FreshStart.tagText,
               "color":FreshStart.COLOR,
               "alpha":1
            });
         }
         var _loc2_:Number = 2;
         for each(_loc3_ in _loc1_)
         {
            _loc4_ = new TextField();
            _loc4_.defaultTextFormat = new TextFormat("Damn Noisy Kids",14,_loc3_.color);
            _loc4_.embedFonts = true;
            _loc4_.antiAliasType = AntiAliasType.ADVANCED;
            _loc4_.autoSize = TextFieldAutoSize.LEFT;
            _loc4_.selectable = false;
            _loc4_.mouseEnabled = false;
            _loc4_.filters = [new GlowFilter(1710618,1,3,3,8,2)];
            _loc4_.alpha = _loc3_.alpha;
            _loc4_.text = _loc3_.text;
            _loc5_ = new Sprite();
            _loc5_.mouseChildren = false;
            _loc5_.mouseEnabled = false;
            _loc5_.addChild(_loc4_);
            _loc5_.y = _loc2_;
            _loc2_ += _loc4_.height - 2;
            this._parentLayer.addChild(_loc5_);
            UiScaler.addAbsoluteManually(_loc5_,UiScaler.SCREEN_WIDTH_AT_MIN_RATIO,-_loc4_.width - 6);
         }
         Log.log("initSystem() complete.");
         this.onStageResize(null);
         this.init();
      }
      
      private function onStageResize(param1:Event) : void
      {
         var _loc4_:Number = NaN;
         var _loc5_:Number = NaN;
         if(param1 != null)
         {
            Log.log("onStageResize from event!",param1,param1.type);
            return;
         }
         var _loc2_:Number = stage.stageWidth / stage.stageHeight;
         if(_loc2_ < UiScaler.MIN_ASPECT_RATIO)
         {
            this._parentLayer.scaleX = this._parentLayer.scaleY = stage.stageWidth / UiScaler.UNSCALED_STAGE_WIDTH;
            _loc2_ = UiScaler.MIN_ASPECT_RATIO;
            _loc4_ = stage.stageHeight - this._parentLayer.scaleX * UiScaler.UNSCALED_STAGE_HEIGHT;
            this._parentLayer.y = _loc4_ / 2;
            this._parentLayer.x = 0;
         }
         else if(_loc2_ > UiScaler.MAX_ASPECT_RATIO)
         {
            this._parentLayer.scaleX = this._parentLayer.scaleY = stage.stageHeight / UiScaler.UNSCALED_STAGE_HEIGHT;
            _loc2_ = UiScaler.MAX_ASPECT_RATIO;
            _loc5_ = stage.stageWidth - this._parentLayer.scaleX * UiScaler.SCREEN_WIDTH_AT_MAX_RATIO;
            this._parentLayer.x = _loc5_ / 2;
            this._parentLayer.y = 0;
         }
         else
         {
            this._parentLayer.scaleX = this._parentLayer.scaleY = stage.stageHeight / UiScaler.UNSCALED_STAGE_HEIGHT;
            this._parentLayer.x = this._parentLayer.y = 0;
         }
         this._layerDebug.scaleX = this._layerDebug.scaleY = 1 / this._parentLayer.scaleX;
         this._stageBorder.update(stage.stageHeight,stage.stageWidth,_loc2_);
         UiScaler.updateScale(_loc2_);
         var _loc3_:Point = new Point(UiScaler.maxWidthAtCurrentRatio,540);
         _loc3_ = DisplayObjectUtil.localToLocal(_loc3_,this._stageBorder,this._parentLayer);
         visibleStageHeight = _loc3_.y;
         visibleStageWidth = _loc3_.x;
         Log.refreshSizeManually(stage.stageHeight,stage.stageWidth);
         if(this.txtVersion != null && this.txtVersion.visible)
         {
            this.txtVersion.x = stage.stageWidth - (this.txtVersion.textWidth + 25);
            this.txtVersion.y = 0;
         }
      }
      
      public function init() : void
      {
         if(!stage)
         {
            Log.log("init() failed, no stage property...");
            return;
         }
         if(_instance == null)
         {
            this.initSystem(null);
         }
         stage.stageFocusRect = false;
         stage.tabChildren = false;
         applyFrameRate();
         stage.scaleMode = StageScaleMode.NO_SCALE;
         stage.align = StageAlign.TOP_LEFT;
         this._deltaTimer = new DeltaTimer(this.DELTA_BASE_FRAMRERATE,Global.defaultFramerate);
         addEventListener(Event.ENTER_FRAME,this.enterFrameTick);
         addEventListener(Event.RENDER,this.enterFrameTick);
         this.txtVersion = new TextField();
         this.txtVersion.text = "v. " + VERSION;
         this.txtVersion.y = 0;
         this.txtVersion.x = stage.stageWidth - (this.txtVersion.textWidth + 25);
         this.txtVersion.selectable = false;
         this.txtVersion.mouseEnabled = false;
         this.txtVersion.mouseWheelEnabled = false;
         this.txtVersion.tabEnabled = false;
         this.txtVersion.height = this.txtVersion.textHeight + 5;
         this.txtVersion.visible = false;
         this._optionsButton = new OptionsButton();
         this._muteButton = new MuteButton();
         this._fullscreenButton = new FullscreenButton();
         this._systemButtonsLabels = new TextField();
         this._systemButtonsLabels.x = 0;
         this._systemButtonsLabels.y = 42;
         var _loc1_:TextFormat = new TextFormat("Damn Noisy Kids",18,16777215,null,null,null,null,null,TextFormatAlign.CENTER);
         var _loc2_:GlowFilter = new GlowFilter(0,1,6,6,100,1);
         this._systemButtonsLabels.filters = [_loc2_];
         this._systemButtonsLabels.embedFonts = true;
         this._systemButtonsLabels.antiAliasType = AntiAliasType.ADVANCED;
         this._systemButtonsLabels.width = 120;
         this._systemButtonsLabels.setTextFormat(_loc1_);
         this._systemButtonsLabels.defaultTextFormat = _loc1_;
         this._systemButtonsLabels.mouseEnabled = false;
         this.sysButtonsToTop();
         var _loc3_:Number = IconPicture.SYSTEM_SIZE + 8;
         this._optionsButton.x = 22;
         this._optionsButton.y = 22;
         this._muteButton.x = 22 + _loc3_;
         this._muteButton.y = 22;
         this._fullscreenButton.x = 22 + _loc3_ * 2;
         this._fullscreenButton.y = 22;
         this._fullscreenButton.visible = true;
         Log.log("LtF3NAPE has been fully initiated.");
         this.launchGame();
      }
      
      private function onEachSecond(param1:TimerEvent) : void
      {
         if(this.gamePaused == false)
         {
            ProfileState.instance.stats.totalPlayTime += 1;
         }
         eachSecondSignal.dispatch();
      }
      
      private function uncaughtErrorHandler(param1:UncaughtErrorEvent) : void
      {
         param1.preventDefault();
         var _loc2_:Error = param1.error as Error;
         var _loc3_:String = !!_loc2_ ? _loc2_.getStackTrace() : null;
         Log.log("UNCAUGHT ERROR",_loc3_ || (!!_loc2_ ? _loc2_.name + " #" + _loc2_.errorID + ": " + _loc2_.message : String(param1.error)));
      }
      
      public function recursiveDestroy() : void
      {
         var _loc1_:Number = 0;
         _loc1_ += this.recursiveDestroy2(this._layerDebug,0,0);
         _loc1_ += this.recursiveDestroy2(this._layerMain,0,0);
         _loc1_ += this.recursiveDestroy2(this._layerDialogs,0,0);
         _loc1_ += this.recursiveDestroy2(this._layerMessage,0,0);
         _loc1_ += this.recursiveDestroy2(this._layerBabies,0,0);
         UiScaler.forgetGone();
         PadNavigator.forgetGone();
         PadWording.forgetGone();
         SmashifierArt.forgetGone();
      }
      
      protected function recursiveDestroy2(param1:DisplayObjectContainer, param2:Number, param3:Number = 0) : Number
      {
         var _loc8_:DisplayObjectContainer = null;
         if(param2 >= 20)
         {
            return param3;
         }
         var _loc5_:Array = [this._optionsButton,this._muteButton,this._fullscreenButton,this._systemButtonsLabels,this._pauseScreen];
         var _loc6_:Array = new Array();
         var _loc7_:int = 0;
         while(_loc7_ < param1.numChildren)
         {
            if(param1.getChildAt(_loc7_) is DisplayObjectContainer)
            {
               _loc6_.push(param1.getChildAt(_loc7_));
            }
            _loc7_++;
         }
         for each(_loc8_ in _loc6_)
         {
            if(_loc8_ != param1)
            {
               if(_loc5_.indexOf(_loc8_) < 0)
               {
                  param3 = this.recursiveDestroy2(_loc8_,param2 + 1,param3);
                  if("destroy" in _loc8_)
                  {
                     try
                     {
                        param3 += 1;
                        _loc8_["destroy"]();
                     }
                     catch(e:Error)
                     {
                     }
                     while(_loc8_.numChildren >= 1)
                     {
                        _loc8_.removeChildAt(0);
                     }
                     if(_loc8_.parent)
                     {
                        _loc8_.parent.removeChild(_loc8_);
                     }
                  }
               }
            }
         }
         return param3;
      }
      
      public function openLog() : void
      {
         ShopTooltip.hideAll();
         Log.show();
         if(this.txtVersion != null && stage != null)
         {
            this.txtVersion.x = stage.stageWidth - (this.txtVersion.textWidth + 25);
            this.txtVersion.y = 0;
            stage.addChild(this.txtVersion);
            this.txtVersion.visible = true;
         }
      }
      
      public function closeLog() : void
      {
         Log.hide();
         if(this.txtVersion != null)
         {
            this.txtVersion.visible = false;
            if(this.txtVersion.parent != null)
            {
               this.txtVersion.parent.removeChild(this.txtVersion);
            }
         }
      }
      
      protected function toggleLog() : void
      {
         if(Log.isVisible)
         {
            this.closeLog();
         }
         else
         {
            this.openLog();
         }
      }
      
      protected function get speedChangeAllowed() : Boolean
      {
         var _loc1_:Sprite = null;
         var _loc2_:int = 0;
         var _loc3_:DisplayObject = null;
         for each(_loc1_ in [this._layerMain,this._layerDialogs])
         {
            _loc2_ = 0;
            while(_loc2_ < _loc1_.numChildren)
            {
               _loc3_ = _loc1_.getChildAt(_loc2_);
               if(_loc3_ is Cutscene || _loc3_ is VideoCutscene || _loc3_ is CutsceneReplay || _loc3_ is InputBox)
               {
                  return false;
               }
               _loc2_++;
            }
         }
         return true;
      }
      
      public function get speedMultiplier() : Number
      {
         return this._deltaTurboMult;
      }
      
      public function setNormalSpeed() : void
      {
         this._deltaTurboMult = 1;
         this._suspendedTurboMult = 1;
         if(this._ffwdIcon != null)
         {
            this._ffwdIcon.visible = false;
         }
      }
      
      protected function toggleTurbo() : void
      {
         if(!this.speedChangeAllowed)
         {
            return;
         }
         var _loc1_:TextField = stage.focus as TextField;
         if(_loc1_ != null && _loc1_.type == TextFieldType.INPUT && _loc1_.stage != null)
         {
            return;
         }
         if(ProfileState.instance.boughtTimeWarp.value == true)
         {
            this._suspendedTurboMult = 1;
            if(this._deltaTurboMult <= 1)
            {
               this._deltaTurboMult = 1.45;
               this.showSpeedSign(1);
            }
            else
            {
               this._ffwdIcon.visible = false;
               this._deltaTurboMult = 1;
            }
            Log.log("Game speed x" + this._deltaTurboMult);
         }
      }
      
      protected function showSpeedSign(param1:int) : void
      {
         var _loc2_:* = this._ffwdIcon == null;
         if(_loc2_)
         {
            this._ffwdIcon = new FFWD();
         }
         this._layerTransition.addChild(this._ffwdIcon);
         var _loc3_:int = 0;
         while(_loc3_ < this._layerTransition.numChildren)
         {
            if(this._layerTransition.getChildAt(_loc3_) is PixelatedView)
            {
               this._layerTransition.addChild(this._layerTransition.getChildAt(_loc3_));
               break;
            }
            _loc3_++;
         }
         if(_loc2_)
         {
            UiScaler.addAbsolute(this._ffwdIcon,true);
         }
         this._ffwdIcon.visible = true;
         this._ffwdIcon.gotoAndStop(param1);
      }
      
      protected function toggleSloMo() : void
      {
         if(!this.speedChangeAllowed)
         {
            return;
         }
         var _loc1_:TextField = stage.focus as TextField;
         if(_loc1_ != null && _loc1_.type == TextFieldType.INPUT && _loc1_.stage != null)
         {
            return;
         }
         if(ProfileState.instance.boughtTimeWarp.value == true)
         {
            this._suspendedTurboMult = 1;
            if(this._deltaTurboMult >= 1)
            {
               this._deltaTurboMult = 0.33;
               this.showSpeedSign(2);
            }
            else
            {
               this._ffwdIcon.visible = false;
               this._deltaTurboMult = 1;
            }
            Log.log("Game speed x" + this._deltaTurboMult);
         }
      }
      
      private function toggleStats() : void
      {
         if(this._debugStats == null)
         {
            this._debugStats = new Stats();
            this._debugStats.scaleY = 1.5;
            this._debugStats.scaleX = 1.5;
            this._debugStats.gameLines = this.debugStatsLines;
         }
         if(this._debugStats.parent)
         {
            this._layerDebug.removeChild(this._debugStats);
         }
         else
         {
            this._layerDebug.addChild(this._debugStats);
         }
      }
      
      private function debugStatsLines() : Array
      {
         var lines:Array;
         var objects:int = 0;
         var particles:int = 0;
         var count:Function = function(param1:DisplayObjectContainer):void
         {
            var _loc3_:DisplayObject = null;
            var _loc2_:int = 0;
            while(_loc2_ < param1.numChildren)
            {
               _loc3_ = param1.getChildAt(_loc2_);
               if(_loc3_.visible)
               {
                  ++objects;
                  if(_loc3_ is AbstractParticle)
                  {
                     ++particles;
                  }
                  if(_loc3_ is DisplayObjectContainer)
                  {
                     count(_loc3_ as DisplayObjectContainer);
                  }
               }
               _loc2_++;
            }
         };
         count(stage);
         lines = ["GRAPHICS: " + (Metrics.graphics || "AIR"),"OBJECTS: " + objects];
         if(PhysicsEngine.instance != null && PhysicsEngine.instance.space != null)
         {
            lines.push("PARTICLES: " + particles);
            lines.push("BODIES: " + PhysicsEngine.instance.space.bodies.length);
         }
         return lines;
      }
      
      public function sysButtonsToTop() : void
      {
         this._layerMain.addChild(this._optionsButton);
         this._layerMain.addChild(this._muteButton);
         this._layerMain.addChild(this._fullscreenButton);
         this._layerMain.addChild(this._systemButtonsLabels);
      }
      
      public function muteButtonToTop() : void
      {
         this._layerMain.addChild(this._muteButton);
         this._layerMain.addChild(this._fullscreenButton);
         this._layerMain.addChild(this._systemButtonsLabels);
      }
      
      public function setSysButtonLabel(param1:String, param2:DisplayObject) : void
      {
         if(param1 == "" && param2 == this._systemButtonsLabelsLastCaller)
         {
            this._systemButtonsLabels.visible = false;
            this._systemButtonsLabels.text = param1;
         }
         else if(param1 != "")
         {
            this._systemButtonsLabels.x = Math.max(-8,param2.x - this._systemButtonsLabels.width / 2);
            this._systemButtonsLabelsLastCaller = param2;
            this._systemButtonsLabels.visible = true;
            this._systemButtonsLabels.text = param1;
         }
      }
      
      public function sysButtonsShow() : void
      {
         if(this._optionsButton)
         {
            this._optionsButton.visible = true;
         }
         if(this._muteButton)
         {
            this._muteButton.visible = true;
         }
         if(this._fullscreenButton)
         {
            this._fullscreenButton.visible = true;
         }
         this.sysButtonsToTop();
      }
      
      public function sysButtonsHide() : void
      {
         this._optionsButton.visible = false;
         this._muteButton.visible = false;
         this._fullscreenButton.visible = false;
      }
      
      public function isMouseOverSysButtons() : Boolean
      {
         var _loc1_:DisplayObject = null;
         if(stage == null)
         {
            return false;
         }
         for each(_loc1_ in [this._optionsButton,this._muteButton,this._fullscreenButton])
         {
            if(_loc1_ != null && _loc1_.visible && _loc1_.stage != null && _loc1_.hitTestPoint(stage.mouseX,stage.mouseY,true))
            {
               return true;
            }
         }
         return false;
      }
      
      public function resumeGame() : void
      {
         Log.log("resumeGame()");
         if(this.enableFocusLostPausing)
         {
            this._deltaTimer.skipPause();
         }
         if(this._pauseScreen)
         {
            this._pauseScreen.destroy();
         }
         this._pauseScreen = null;
         addEventListener(Event.ENTER_FRAME,this.enterFrameTick);
         this.gamePaused = false;
      }
      
      public function pauseGame() : void
      {
         Log.log("resumeGame()");
         if(this._pauseScreen)
         {
            this._pauseScreen.destroy();
         }
         this._pauseScreen = new PauseScreen();
         this._layerTransition.addChild(this._pauseScreen);
         removeEventListener(Event.ENTER_FRAME,this.enterFrameTick);
         this.gamePaused = true;
         GameMediator.gamePaused.dispatch();
      }
      
      protected function onFocusOut(param1:Event) : void
      {
         Input.instance.resetEveryCommand();
         Input.instance.forgetKeysDown();
         if(this.enableFocusLostPausing && ProfileState.instance.optionPauseOnFocusLost == "On")
         {
            this.pauseGame();
         }
      }
      
      private function cheatingDetected() : void
      {
         if(cheatDetectionEnabled)
         {
            Log.log("Data tampering detected...");
            ProfileState.instance.playerCheated.value = true;
         }
         else
         {
            Log.log("Data tampering detected during save import...");
         }
      }
      
      public function enterFrameTick(param1:Event) : void
      {
         var _loc3_:Number = NaN;
         var _loc4_:int = 0;
         if(getTimer() - this._lastFullscrenForceTimer >= 300 && stage.displayState != StageDisplayState.FULL_SCREEN_INTERACTIVE)
         {
            this._lastFullscrenForceTimer = getTimer();
         }
         if(_lastStageWidth != stage.stageWidth || _lastStageHeight != stage.stageHeight)
         {
            this.onStageResize(null);
            _lastStageWidth = stage.stageWidth;
            _lastStageHeight = stage.stageHeight;
         }
         if(!this.speedChangeAllowed)
         {
            if(this._deltaTurboMult != 1)
            {
               this._suspendedTurboMult = this._deltaTurboMult;
               this._deltaTurboMult = 1;
               if(this._ffwdIcon != null)
               {
                  this._ffwdIcon.visible = false;
               }
            }
         }
         else if(this._suspendedTurboMult != 1)
         {
            _loc3_ = this._suspendedTurboMult;
            this._suspendedTurboMult = 1;
            if(ProfileState.instance.boughtTimeWarp.value == true)
            {
               this._deltaTurboMult = _loc3_;
               this.showSpeedSign(_loc3_ > 1 ? 1 : 2);
            }
         }
         this._frameDelta = this._deltaTimer.tickTimer();
         var _loc2_:Number = this._frameDelta * this._deltaTurboMult;
         if(StatHooks.deltaTimeMult)
         {
            _loc2_ *= StatHooks.deltaTimeMult.value;
         }
         if(stage.scaleMode != StageScaleMode.NO_SCALE)
         {
            stage.scaleMode = StageScaleMode.NO_SCALE;
            stage.align = StageAlign.TOP_LEFT;
         }
         if(Boolean(this._debugStats) && Boolean(this._debugStats.parent))
         {
            this._debugStats.stepSize = _loc2_;
         }
         this._lastDelta = _loc2_;
         Metrics.frame(this.gamePaused);
         if(!this.gamePaused)
         {
            gameEngineTickSignal.dispatch(_loc2_);
            unsafeTickSignal.dispatch(_loc2_);
         }
         guiTickSignal.dispatch(this._deltaTurboMult < 1 ? _loc2_ / this._deltaTurboMult : _loc2_);
         if(this._deltaTurboMult > 1)
         {
            _loc4_ = 0;
            while(_loc4_ < 2)
            {
               if(!this.gamePaused)
               {
                  gameEngineTickSignal.dispatch(_loc2_);
                  unsafeTickSignal.dispatch(_loc2_);
               }
               guiTickSignal.dispatch(_loc2_);
               _loc4_++;
            }
         }
      }
      
      public function get lastDelta() : Number
      {
         return this._lastDelta;
      }
      
      public function get frameDelta() : Number
      {
         return this._frameDelta;
      }
      
      public function set lastDelta(param1:Number) : void
      {
         this._lastDelta = param1;
         this._frameDelta = param1;
      }
      
      public function launchGame() : void
      {
         Log.log("launchGame()");
         this.gameStart();
      }
   }
}

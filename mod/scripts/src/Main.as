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
         try { var _obp:Object = loaderInfo.parameters; if(_obp && (String(_obp.PoriginalBalance) == "1" || String(_obp.originalBalance) == "1")) { src.system.Global.originalBalance = true; } } catch(_eob:Error) { }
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
         if(Main.tasUseFixedDelta) { _loc2_ = Number(Main.tasFixedDelta) * this._deltaTurboMult; }
         try { Main.tasOnTick(); } catch(eTasTick:Error) { }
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
   
      // ---- TAS PORT BEGIN ----
      public static var tasRngSeed:uint = 1;

      public static var tasRngEnabled:Boolean = false;

      public static var tasRngCallCount:uint = 0;

      public static var tasPaused:Boolean = false;

      public static var tasStepFrames:int = 0;

      public static var tasFixedDelta:Number = 1;

      public static var tasUseFixedDelta:Boolean = false;

      public static var tasExtraTicksPerFrame:int = 0;

      public static var tasFrameCount:uint = 0;

      public static var tasInstalled:Boolean = false;

      public static var tasClientId:String = "default";

      public static var tasPollTick:uint = 0;

      public static var tasPollBusy:Boolean = false;

      public static var tasStateBusy:Boolean = false;

      public static var tasPollBusyFrame:uint = 0;

      public static var tasStateBusyFrame:uint = 0;

      public static var tasPollLoader:* = null;

      public static var tasStateLoader:* = null;

      public static var tasFrameSync:Boolean = false;

      public static var tasScheduledInputs:Array = [];

      public static var tasScheduledCursor:int = 0;

      public static var tasDayScheduledInputs:Array = [];

      public static var tasInputAnchorFrame:int = -1;

      public static var tasAppliedInputLog:Array = [];

      public static var tasSequenceId:uint = 0;

      public static var tasJp:String = "";

      public static var tasJi:int = 0;

      public static var tasJl:int = 0;

      public static var tasLauncherAngleEnabled:Boolean = false;

      public static var tasLauncherAngleTarget:Number = NaN;

      public static var tasLauncherAngleActual:Number = NaN;

      public static var tasLauncherAngleLocal:Number = NaN;

      public static var tasLauncherAngleLauncher:String = "";

      public static var tasLauncherAngleActive:Boolean = false;

      public static var tasLauncherAnglePrev:Number = NaN;

      public static var tasLauncherAngleVel:Number = NaN;

      public static var tasLauncherAngleError:Number = NaN;

      public static var tasLauncherAngleSettled:Boolean = false;

      public static var tasLauncherAnglePhase:String = "";

      public static var tasLauncherAngleFireIn:int = -1;

      public static var tasLauncherAngleLeftDown:Boolean = false;

      public static var tasLauncherAngleRightDown:Boolean = false;

      public static var tasLauncherAngleKeyLeft:int = 65;

      public static var tasLauncherAngleKeyRight:int = 68;

      public static var tasLauncherAngleKeysBound:Boolean = false;

      public static var tasLauncherAngleInputs:Array = [];

      public static var tasTiltDayNoiseOff:Boolean = false;

      public static var tasPilotEnabled:Boolean = false;

      public static var tasPilotConfigured:Boolean = false;

      public static var tasPilotDisabled:Boolean = false;

      public static var tasPilotTiltTarget:Number = 0;

      public static var tasPilotTiltDeadband:Number = 4;

      public static var tasPilotBoostOnStart:Boolean = false;

      public static var tasPilotBoostMask:int = 0;

      public static var tasPilotBoostMode:String = "tap";

      public static var tasPilotBoostDuration:int = 20;

      public static var tasPilotBoostOnHeightK:Number = NaN;

      public static var tasPilotBoostOnTime:int = -1;

      public static var tasPilotBoostOnFuel:Boolean = false;

      public static var tasPilotBoostOnSpeed:Number = NaN;

      public static var tasPilotFlightStartFrame:int = -1;

      public static var tasPilotBoostFiredOnStart:Boolean = false;

      public static var tasPilotBoostActiveUntil:int = -1;

      public static var tasPilotLastTriggerFrame:int = -1;

      public static var tasPilotConditionsFired:String = "";

      public static var tasPilotKeysBound:Boolean = false;

      public static var tasPilotLastError:String = "";

      public static var tasPilotTickCount:uint = 0;

      public static var tasPilotApplyCount:uint = 0;

      public static var tasPilotLastConfig:String = "";

      public static var tasPilotAirborne:Boolean = false;

      public static var tasPilotElapsed:int = -1;

      public static var tasPilotRotation:Number = NaN;

      public static var tasPilotError:Number = NaN;

      public static var tasPilotRotVel:Number = NaN;

      public static var tasPilotSteer:int = 0;

      protected static var tasPilotRotLast:Number = NaN;

      protected static var tasPilotRotLastFrame:int = -1;

      public static var tasAbortEnabled:Boolean = false;

      public static var tasAbortAfter:int = -1;

      public static var tasAbortTriggered:Boolean = false;

      public static var tasAbortRegistered:Boolean = false;

      public static var tasAbortHolding:Boolean = false;

      public static var tasAbortRetryDown:Boolean = false;

      public static var tasAbortPressFrame:int = -1;

      public static var tasTakeoffFrame:int = -1;

      public static var tasAbortRegisteredFrame:int = -1;

      public static var tasAbortLastError:String = "";

      public static var tasAbortPhase:String = "";

      public static var tasResultSeen:Boolean = false;

      public static var tasResultSeenFrame:int = -1;

      public static var tasShopAdvanced:Boolean = false;

      public static var tasDayStatsLogged:Boolean = false;

      public static var tasDayStats:Object = null;

      public static var tasDayStatsLog:Array = [];

      public static var tasInterestOverrideEnabled:Boolean = false;

      public static var tasInterestBaseCash:Number = 0;

      public static function tasRandom() : Number
      {
         if(tasDayRngQueue != null && tasDayRngQueue.length > 0)
         {
            var forced:* = tasDayRngQueue.shift();
            if(forced is Number)
            {
               tasRngCallCount++;
               return Number(forced);
            }
         }
         if(!tasRngEnabled)
         {
            return Math.random();
         }
         var _loc1_:uint = tasRngSeed;
         _loc1_ ^= _loc1_ << 13;
         _loc1_ ^= _loc1_ >>> 17;
         _loc1_ ^= _loc1_ << 5;
         tasRngSeed = _loc1_;
         tasRngCallCount++;
         return Number(_loc1_) / 4294967296;
      }

      public static function tasSetLauncherAngle(value:*) : void
      {
         if(value == null || value === false)
         {
            tasLauncherAngleEnabled = false;
            tasLauncherAngleTarget = NaN;
            tasResetLauncherAngleDrive();
            return;
         }
         var txt:String = tasLower(tasTrimStr(String(value)));
         if(txt == "" || txt == "off" || txt == "none" || txt == "clear" || txt == "false" || txt == "no")
         {
            tasLauncherAngleEnabled = false;
            tasLauncherAngleTarget = NaN;
            tasResetLauncherAngleDrive();
            return;
         }
         var n:Number = Number(value);
         if(isNaN(n))
         {
            tasLauncherAngleEnabled = false;
            tasLauncherAngleTarget = NaN;
            tasResetLauncherAngleDrive();
            return;
         }
         tasLauncherAngleTarget = n;
         tasLauncherAngleEnabled = true;
         tasResetLauncherAngleDrive();
      }

      public static function tasResetLauncherAngleDrive() : void
      {
         tasLauncherAngleReleaseKeys();
         tasLauncherAnglePrev = NaN;
         tasLauncherAngleVel = NaN;
         tasLauncherAngleError = NaN;
         tasLauncherAngleSettled = false;
         tasLauncherAnglePhase = "";
         tasLauncherAngleFireIn = -1;
         tasLauncherAngleInputs = [];
      }

      public static function tasBindLauncherAngleKeys() : void
      {
         try
         {
            var im:* = src.system.Input.instance;
            if(im == null || src.system.Input.metaLeft == null || src.system.Input.metaRight == null) { return; }
            im.changeCommandTriggers(src.system.Input.metaLeft,[tasLauncherAngleKeyLeft,37,81]);
            im.changeCommandTriggers(src.system.Input.metaRight,[tasLauncherAngleKeyRight,39]);
            tasLauncherAngleKeysBound = true;
         }
         catch(e:Error) { }
      }

      public static function tasLauncherAngleSetKey(left:Boolean, down:Boolean) : void
      {
         var code:int = left ? tasLauncherAngleKeyLeft : tasLauncherAngleKeyRight;
         var was:Boolean = left ? tasLauncherAngleLeftDown : tasLauncherAngleRightDown;
         if(was == down) { return; }
         if(left) { tasLauncherAngleLeftDown = down; }
         else { tasLauncherAngleRightDown = down; }
         try
         {
            if(down) { src.system.Input.instance.pressVirtualKey(code); }
            else { src.system.Input.instance.releaseVirtualKey(code); }
         }
         catch(e:Error) { }
         var frame:int = int(tasFrameCount);
         var rel:int = tasInputAnchorFrame >= 0 ? frame - tasInputAnchorFrame : -1;
         tasLauncherAngleInputs.push({frame:frame,rel:rel,code:code,down:down,source:"angle",key:(left ? "left" : "right")});
         if(tasLauncherAngleInputs.length > 512) { tasLauncherAngleInputs.shift(); }
         tasLogAppliedInput(frame,code,down,"angle");
      }

      public static function tasLauncherAngleReleaseKeys() : void
      {
         tasLauncherAngleSetKey(true,false);
         tasLauncherAngleSetKey(false,false);
      }

      public static function tasDriveLauncherAngle(cannon:flash.display.MovieClip, localRotation:Number, localVel:Number, torqueTime:Number, balance:Number, torqueAmt:Number, friction:Number, accel:Number, torqueDuration:Number, minRotation:Number, maxRotation:Number) : void
      {
         if(cannon == null || !tasLauncherAngleEnabled || isNaN(tasLauncherAngleTarget))
         {
            return;
         }
         if(tasDayActive)
         {
            if(!tasDayReady || (tasDayReadyFrame >= 0 && int(tasFrameCount) < tasDayReadyFrame))
            {
               tasLauncherAngleReleaseKeys();
               return;
            }
         }
         if(!tasLauncherAngleKeysBound)
         {
            tasBindLauncherAngleKeys();
         }
         var actual:Number = lbg.utils.DisplayObjectUtil.globalRotationOf(cannon);
         var parentRotation:Number = actual - localRotation;
         var targetLocal:Number = tasLauncherAngleTarget - parentRotation;
         tasLauncherAnglePrev = actual;
         tasLauncherAngleActual = actual;
         tasLauncherAngleLocal = localRotation;
         tasLauncherAngleVel = localVel;
         tasLauncherAngleError = tasLauncherAngleTarget - actual;

         // Model-predictive bang-bang steering. The real launcher applies torque
         // with a 20 frame ramp, friction, and an inverted-pendulum term, so a
         // plain deadband overshoots. Simulate the actual tick equation for a
         // short horizon and pick the first key action with the lowest cost.
         // Weights below were tuned in a standalone model of this exact tick
         // equation: a 7 frame horizon settles most targets in under a second.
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
         var curAct:int = tasLauncherAngleLeftDown ? 0 : (tasLauncherAngleRightDown ? 2 : 1);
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
         tasLauncherAngleSettled = Math.abs(tasLauncherAngleError) <= 1 && Math.abs(localVel) <= 0.4;
         tasLauncherAngleSetKey(true,bestFirst == 0);
         tasLauncherAngleSetKey(false,bestFirst == 2);
      }

      public static function tasBindPilotBoostKeys() : void
      {
         try
         {
            var im:* = src.system.Input.instance;
            if(im == null) { return; }
            if(src.system.Input.boost1 != null) { im.changeCommandTriggers(src.system.Input.boost1,[49]); }
            if(src.system.Input.boost2 != null) { im.changeCommandTriggers(src.system.Input.boost2,[50]); }
            if(src.system.Input.boost3 != null) { im.changeCommandTriggers(src.system.Input.boost3,[51]); }
            if(src.system.Input.boost4 != null) { im.changeCommandTriggers(src.system.Input.boost4,[52]); }
            if(src.system.Input.metaBoost != null) { im.changeCommandTriggers(src.system.Input.metaBoost,[87,38,90]); }
            if(src.system.Input.metaLeft != null) { im.changeCommandTriggers(src.system.Input.metaLeft,[65,37,81]); }
            if(src.system.Input.metaRight != null) { im.changeCommandTriggers(src.system.Input.metaRight,[68,39]); }
            tasPilotKeysBound = true;
         }
         catch(e:Error) { tasPilotLastError = "bind: " + e.message; }
      }

      public static function tasPilotReleaseBoosts() : void
      {
         try { src.system.Input.instance.releaseVirtualKey(49); } catch(ePK2:Error) { }
         try { src.system.Input.instance.releaseVirtualKey(50); } catch(ePK3:Error) { }
         try { src.system.Input.instance.releaseVirtualKey(51); } catch(ePK4:Error) { }
         try { src.system.Input.instance.releaseVirtualKey(52); } catch(ePK5:Error) { }
         try { src.system.Input.instance.releaseVirtualKey(87); } catch(ePK6:Error) { }
         try { src.system.Input.instance.releaseVirtualKey(38); } catch(ePK7:Error) { }
         try { src.system.Input.instance.releaseVirtualKey(90); } catch(ePK8:Error) { }
      }

      public static function tasPilotReleaseKeys() : void
      {
         try { src.system.Input.instance.releaseVirtualKey(65); } catch(ePK0:Error) { }
         try { src.system.Input.instance.releaseVirtualKey(68); } catch(ePK1:Error) { }
         tasPilotReleaseBoosts();
      }

      public static function tasPilotResetFlight() : void
      {
         tasPilotFlightStartFrame = -1;
         tasPilotBoostFiredOnStart = false;
         tasPilotBoostActiveUntil = -1;
         tasPilotConditionsFired = "";
      }

      public static function tasPilotReset() : void
      {
         tasPilotEnabled = false;
         tasPilotResetFlight();
         tasPilotReleaseKeys();
      }

      public static function tasPilotFireBoosts(mask:int, mode:String, duration:int) : void
      {
         var i:int = 0;
         var code:int = 0;
         var keys:Array = [49,50,51,52];
         i = 0;
         while(i < 4)
         {
            if((mask & (1 << i)) != 0)
            {
               code = keys[i];
               try { src.system.Input.instance.pressVirtualKey(code); } catch(eB:Error) { }
            }
            i++;
         }
         if(mode == "tap")
         {
            tasPilotBoostActiveUntil = int(tasFrameCount) + 3;
         }
         else
         {
            if(duration < 1) { duration = 1; }
            tasPilotBoostActiveUntil = int(tasFrameCount) + duration;
         }
      }

      public static function tasResetAbortState() : void
      {
         tasAbortTriggered = false;
         tasAbortRegistered = false;
         tasAbortHolding = false;
         tasAbortRetryDown = false;
         tasAbortPressFrame = -1;
         tasAbortRegisteredFrame = -1;
         tasAbortLastError = "";
         tasAbortPhase = "";
         tasTakeoffFrame = -1;
         tasResultSeen = false;
         tasResultSeenFrame = -1;
         tasShopAdvanced = false;
         tasDayStatsLogged = false;
         try { src.system.Input.instance.releaseVirtualKey(13); } catch(eRA:Error) { }
      }

      public static function tasFindDisplayObjectByProps(root:*, names:Array, depth:int) : *
      {
         var i:int = 0;
         var c:* = null;
         var child:* = null;
         var found:* = null;
         var ok:Boolean = true;
         if(root == null || depth < 0) { return null; }
         try
         {
            ok = true;
            i = 0;
            while(i < names.length)
            {
               if(!root.hasOwnProperty(String(names[i]))) { ok = false; break; }
               i++;
            }
            if(ok) { return root; }
         }
         catch(e0:Error) { }
         try
         {
            c = root.numChildren;
         }
         catch(e1:Error) { return null; }
         i = 0;
         while(i < c)
         {
            try { child = root.getChildAt(i); } catch(e2:Error) { child = null; }
            if(child != null)
            {
               found = tasFindDisplayObjectByProps(child, names, depth - 1);
               if(found != null) { return found; }
            }
            i++;
         }
         return null;
      }

      public static function tasFindAbortButton() : *
      {
         var root:* = null;
         try { root = Main.mainLayer; } catch(e0:Error) { root = null; }
         var found:* = tasFindDisplayObjectByProps(root, ["circleTimer","abortWarning","stopAbortSequence","button"], 10);
         if(found != null) { return found; }
         try { root = Main.mainLayer.stage; } catch(e1:Error) { root = null; }
         return tasFindDisplayObjectByProps(root, ["circleTimer","abortWarning","stopAbortSequence","button"], 12);
      }

      public static function tasAbortButtonRegistered(btn:*) : Boolean
      {
         if(btn == null) { return false; }
         try { if(btn.abortWarning != null && Boolean(btn.abortWarning.visible)) { return true; } } catch(e0:Error) { }
         try { if(btn.circleTimer != null && Boolean(btn.circleTimer.visible)) { return true; } } catch(e1:Error) { }
         return false;
      }

      public static function tasFindResultScreen() : *
      {
         var root:* = null;
         try { root = Main.mainLayer; } catch(e0:Error) { root = null; }
         var found:* = tasFindDisplayObjectByProps(root, ["resultScreen","dim","applyDailyRewards"], 10);
         if(found != null) { return found; }
         try { root = Main.mainLayer.stage; } catch(e1:Error) { root = null; }
         return tasFindDisplayObjectByProps(root, ["resultScreen","dim","applyDailyRewards"], 12);
      }

      public static function tasResultAdvanceTap() : void
      {
         try { src.system.Input.instance.pressVirtualKey(13); } catch(eP:Error) { }
         try { src.system.Input.instance.releaseVirtualKey(13); } catch(eR:Error) { }
         tasLogAppliedInput(int(tasFrameCount) + 1, 13, true, "abort");
         tasLogAppliedInput(int(tasFrameCount) + 1, 13, false, "abort");
      }

      public static function tasCaptureDayStats(reason:String) : void
      {
         var st:Object = {};
         var ge:* = null;
         var rs:* = null;
         var sod:* = null;
         var total:Number = NaN;
         var readyFrame:int = tasDayReadyFrame >= 0 ? tasDayReadyFrame : tasInputAnchorFrame;
         if(readyFrame < 0 && tasTakeoffFrame >= 0) { readyFrame = tasTakeoffFrame; }
         st.reason = reason;
         st.frame = int(tasFrameCount);
         st.readyFrame = readyFrame;
         st.framesFromReady = readyFrame >= 0 ? int(tasFrameCount) - readyFrame : -1;
         st.abortEnabled = tasAbortEnabled;
         st.abortAfter = tasAbortAfter;
         st.abortTriggered = tasAbortTriggered;
         st.abortRegistered = tasAbortRegistered;
         st.abortRegisteredFrame = tasAbortRegisteredFrame;
         st.launcher = tasDayLauncher;
         st.dayMode = tasDayMode;
         try { ge = src.game.GameEngine.instance; } catch(eG:Error) { ge = null; }
         try { sod = src.game.StatsOfTheDay.instance; } catch(eS:Error) { sod = null; }
         if(sod != null)
         {
            try { st.maxAltitude = Number(sod.maxAltitude); } catch(e1:Error) { }
            try { st.maxSpeed = Number(sod.maxSpeed); } catch(e2:Error) { }
            try { st.maxDistanceLeft = Number(sod.maxDistanceLeft); } catch(e3:Error) { }
            try { st.maxDistanceRight = Number(sod.maxDistanceRight); } catch(e4:Error) { }
            try { st.flightTimeMs = Number(sod.timeElapsed); } catch(e5:Error) { }
            try { st.obstaclesHit = Number(sod.obstaclesHit); } catch(e6:Error) { }
            try { st.currentPayload = String(sod.currentPayload); } catch(e7:Error) { }
         }
         rs = tasFindResultScreen();
         if(rs != null)
         {
            try { total = Number(rs.resultScreen.getTotalCash()); st.totalCash = total; } catch(e8:Error) { }
            try { st.resultAnimationCompleted = Boolean(rs.resultScreen.animationCompleted); } catch(e9:Error) { }
         }
         tasDayStats = st;
         tasDayStatsLogged = true;
         if(tasDayStatsLog == null) { tasDayStatsLog = []; }
         tasDayStatsLog.push(st);
         if(tasDayStatsLog.length > 50) { tasDayStatsLog.shift(); }
         tasPlannerLogMsg("DAYSTATS: " + tasToJson(st));
      }

      public static function tasAbortTick() : void
      {
         var ge:* = null;
         var btn:* = null;
         var rs:* = null;
         var rel:int = 0;
         var takeoffFrame:int = -1;
         try { ge = src.game.GameEngine.instance; } catch(eG:Error) { ge = null; }
         rs = tasFindResultScreen();
         if(rs != null)
         {
            tasAbortPhase = "result";
            if(!tasResultSeen)
            {
               tasResultSeen = true;
               tasResultSeenFrame = int(tasFrameCount);
               if(!tasDayStatsLogged) { tasCaptureDayStats("result"); }
            }
            // Release abort hold; result screen uses any-key input.
            if(tasAbortHolding)
            {
               tasAbortHolding = false;
               try { src.system.Input.instance.releaseVirtualKey(13); } catch(eR0:Error) { }
            }
            // Advance as soon as possible with real input: first tap skips animation,
            // subsequent tap exits to shop when animation is completed.
            try
            {
               if(rs.resultScreen != null)
               {
                  if(Boolean(rs.resultScreen.animationCompleted))
                  {
                     tasResultAdvanceTap();
                     tasAbortPhase = "result-exit";
                  }
                  else
                  {
                     tasResultAdvanceTap();
                     tasAbortPhase = "result-skip";
                  }
               }
            }
            catch(eRS:Error) { tasAbortLastError = "result: " + eRS.message; }
            return;
         }
         if(tasResultSeen && ge == null)
         {
            // Flight ended and we already saw result; we may be in shop/menu transition.
            tasAbortPhase = "post-result";
            return;
         }
         if(!tasAbortEnabled || tasAbortAfter < 0) { return; }
         if(ge == null || ge.player == null) { return; }
         // Abort timing is anchored to actual launcher takeoff (player.enableTicking becomes true).
         try
         {
            if(ge != null && ge.player != null && Boolean(ge.player.enableTicking))
            {
               if(tasTakeoffFrame < 0) { tasTakeoffFrame = int(tasFrameCount); tasPlannerLogMsg("ABORT: takeoff frame=" + tasTakeoffFrame); }
            }
         }
         catch(eTO:Error) { }
         takeoffFrame = tasTakeoffFrame;
         rel = takeoffFrame >= 0 ? int(tasFrameCount) - takeoffFrame : -1;
         if(rel < 0) { return; }
         if(!tasAbortTriggered && rel >= tasAbortAfter)
         {
            tasAbortTriggered = true;
            tasAbortPhase = "triggered";
            tasPlannerLogMsg("ABORT: trigger at rel=" + rel + " after=" + tasAbortAfter);
         }
         if(!tasAbortTriggered) { return; }

         btn = tasFindAbortButton();
         if(btn == null)
         {
            tasAbortPhase = "waiting-button";
            // Before the button exists we can still attempt a press; harmless.
            try { src.system.Input.instance.pressVirtualKey(13); } catch(eP0:Error) { }
            try { src.system.Input.instance.releaseVirtualKey(13); } catch(eR1:Error) { }
            return;
         }

         if(tasAbortHolding)
         {
            // Keep holding real abort key. Also make sure it stays down.
            try { src.system.Input.instance.pressVirtualKey(13); } catch(ePH:Error) { }
            tasAbortPhase = "holding";
            if(tasAbortButtonRegistered(btn)) { tasAbortRegistered = true; }
            return;
         }

         if(tasAbortButtonRegistered(btn))
         {
            tasAbortRegistered = true;
            tasAbortRegisteredFrame = int(tasFrameCount);
            tasAbortHolding = true;
            tasAbortPhase = "holding";
            try { src.system.Input.instance.pressVirtualKey(13); } catch(ePH2:Error) { }
            tasPlannerLogMsg("ABORT: registered at rel=" + rel);
            return;
         }

         // Not registered yet: repeat attempt every frame until game registers it.
         // Release+press in the same tick so InputCommand emits commandDown each frame.
         tasAbortPhase = "retry";
         tasAbortPressFrame = int(tasFrameCount);
         try { src.system.Input.instance.releaseVirtualKey(13); } catch(eRR0:Error) { }
         try { src.system.Input.instance.pressVirtualKey(13); } catch(eRP0:Error) { }
         tasAbortRetryDown = true;
         if(tasAbortButtonRegistered(btn))
         {
            tasAbortRegistered = true;
            tasAbortRegisteredFrame = int(tasFrameCount);
            tasAbortHolding = true;
            tasAbortPhase = "holding";
            try { src.system.Input.instance.pressVirtualKey(13); } catch(eRP1:Error) { }
            tasPlannerLogMsg("ABORT: registered at rel=" + rel);
         }
      }

      public static function tasPilotTick(player:*) : void
      {
         var ge:* = null;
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
         tasPilotTickCount++;
         if(player == null) { return; }
         try { ge = src.game.GameEngine.instance; } catch(eG0:Error) { ge = null; }
         try
         {
            // The player only starts ticking after the launcher's
            // finalizeTakeoff(), so this is the exact "in flight" gate. Without
            // it the pilot would run while still attached to the aiming
            // launcher and fight its auto-aim with the same keys.
            var _tick:Boolean = true;
            try { _tick = Boolean(player.enableTicking); } catch(eET:Error) { _tick = true; }
            var _alt:Number = NaN;
            try { if(ge != null) { _alt = Number(ge.ground.groundLevel - player.getPositionY()); } } catch(eAlt2:Error) { _alt = NaN; }
            if(_tick)
            {
               if(!isNaN(_alt) && _alt > 50) { airborne = true; }
               if(!airborne) { try { airborne = !Boolean(player.isTouchingGround); } catch(eT:Error) { airborne = true; } }
            }
         }
         catch(eA:Error) { tasPilotLastError = "airborne: " + eA.message; airborne = true; }
         tasPilotAirborne = airborne;
         if(!airborne)
         {
            tasPilotFlightStartFrame = -1;
            tasPilotElapsed = -1;
            tasPilotBoostFiredOnStart = false;
            tasTakeoffFrame = -1;
            // Only release keys the pilot itself is holding. Releasing the
            // steer keys unconditionally would fight launcher auto-aim, which
            // uses the same metaLeft/metaRight commands while aiming.
            if(tasPilotBoostActiveUntil >= 0)
            {
               tasPilotBoostActiveUntil = -1;
               tasPilotReleaseBoosts();
            }
            if(tasPilotSteer != 0)
            {
               try { src.system.Input.instance.releaseVirtualKey(65); } catch(eR0:Error) { }
               try { src.system.Input.instance.releaseVirtualKey(68); } catch(eR1:Error) { }
            }
            tasPilotRotLast = NaN;
            tasPilotRotLastFrame = -1;
            tasPilotRotVel = NaN;
            tasPilotRotation = NaN;
            tasPilotError = NaN;
            tasPilotSteer = 0;
            return;
         }
         if(tasPilotFlightStartFrame < 0)
         {
            tasPilotFlightStartFrame = int(tasFrameCount);
            tasTakeoffFrame = int(tasFrameCount);
            tasPilotBoostFiredOnStart = false;
            tasPilotConditionsFired = "";
            // Apply the stored pilot config at takeoff even if it was configured
            // before launch (or via the default UI state) without a manual apply.
            if(tasPilotConfigured && !tasPilotDisabled && !tasPilotEnabled)
            {
               tasPilotEnabled = true;
               tasPilotApplyCount++;
               tasPilotLastConfig = "enabled=" + tasPilotEnabled + " tilt=" + tasPilotTiltTarget + " boostMode=" + tasPilotBoostMode + " boosts=" + tasPilotBoostMask;
            }
         }
         if(!tasPilotEnabled) { return; }
         elapsed = int(tasFrameCount) - tasPilotFlightStartFrame;
         tasPilotElapsed = elapsed;

         // steering
         try { rot = Number(player.getMovieClip().rotation); } catch(eR:Error) { rot = NaN; }
         if(isNaN(rot)) { try { rot = Number(lbg.utils.Trig.toDegrees(player.rotation)); } catch(eR2:Error) { rot = NaN; } }
         tasPilotRotation = rot;
         if(!isNaN(rot))
         {
            err = rot - tasPilotTiltTarget;
            // Shortest-path error so a rotation near +/-180 does not steer the
            // long way around to reach the target.
            while(err > 180) { err -= 360; }
            while(err < -180) { err += 360; }
            tasPilotError = err;
            // Estimate rotation speed from the previous frame so the controller
            // releases the rudder before overshooting the target.
            var dRot:Number = 0;
            var frameNow:int = int(tasFrameCount);
            if(!isNaN(tasPilotRotLast) && tasPilotRotLastFrame >= 0 && frameNow - tasPilotRotLastFrame <= 2)
            {
               dRot = rot - tasPilotRotLast;
               while(dRot > 180) { dRot -= 360; }
               while(dRot < -180) { dRot += 360; }
               if(dRot > 40) { dRot = 40; }
               if(dRot < -40) { dRot = -40; }
               tasPilotRotVel = dRot;
            }
            else
            {
               tasPilotRotVel = NaN;
            }
            tasPilotRotLast = rot;
            tasPilotRotLastFrame = frameNow;
            var predErr:Number = err + dRot * 2;
            while(predErr > 180) { predErr -= 360; }
            while(predErr < -180) { predErr += 360; }
            if(predErr > tasPilotTiltDeadband)
            {
               try { src.system.Input.instance.pressVirtualKey(65); } catch(eL:Error) { }
               try { src.system.Input.instance.releaseVirtualKey(68); } catch(eL2:Error) { }
               tasPilotSteer = -1;
            }
            else if(predErr < -tasPilotTiltDeadband)
            {
               try { src.system.Input.instance.pressVirtualKey(68); } catch(eRr:Error) { }
               try { src.system.Input.instance.releaseVirtualKey(65); } catch(eRr2:Error) { }
               tasPilotSteer = 1;
            }
            else
            {
               try { src.system.Input.instance.releaseVirtualKey(65); } catch(eX:Error) { }
               try { src.system.Input.instance.releaseVirtualKey(68); } catch(eX2:Error) { }
               tasPilotSteer = 0;
            }
         }

         // boost active window release
         if(tasPilotBoostActiveUntil >= 0 && int(tasFrameCount) >= tasPilotBoostActiveUntil)
         {
            tasPilotReleaseBoosts();
            tasPilotBoostActiveUntil = -1;
         }

         // boost on start (only right at takeoff; enabling piloting later in
         // the flight must not trigger this one-shot action)
         if(tasPilotBoostOnStart && !tasPilotBoostFiredOnStart && elapsed <= 3)
         {
            tasPilotBoostFiredOnStart = true;
            mask = tasPilotBoostMask;
            if(mask == 0) { mask = 15; }
            tasPilotFireBoosts(mask, tasPilotBoostMode, tasPilotBoostDuration);
         }

         // state
         try { ge = src.game.GameEngine.instance; } catch(eG:Error) { ge = null; }
         if(ge != null)
         {
            try { altitude = Number(ge.ground.groundLevel - player.getPositionY()); } catch(eAlt:Error) { altitude = NaN; }
            try { speed = Number(player.speed); } catch(eSp:Error) { speed = NaN; }
         }

         // height condition
         if(!isNaN(tasPilotBoostOnHeightK) && !isNaN(altitude))
         {
            if(tasPilotConditionsFired.indexOf("height") < 0 && altitude >= tasPilotBoostOnHeightK * 1000)
            {
               tasPilotConditionsFired += "height,";
               mask = tasPilotBoostMask; if(mask == 0) { mask = 15; }
               tasPilotFireBoosts(mask, tasPilotBoostMode, tasPilotBoostDuration);
            }
         }
         // time condition
         if(tasPilotBoostOnTime >= 0)
         {
            if(tasPilotConditionsFired.indexOf("time") < 0 && elapsed >= tasPilotBoostOnTime)
            {
               tasPilotConditionsFired += "time,";
               mask = tasPilotBoostMask; if(mask == 0) { mask = 15; }
               tasPilotFireBoosts(mask, tasPilotBoostMode, tasPilotBoostDuration);
            }
         }
         // speed condition
         if(!isNaN(tasPilotBoostOnSpeed) && !isNaN(speed))
         {
            if(tasPilotConditionsFired.indexOf("speed") < 0 && speed < tasPilotBoostOnSpeed)
            {
               tasPilotConditionsFired += "speed,";
               mask = tasPilotBoostMask; if(mask == 0) { mask = 15; }
               tasPilotFireBoosts(mask, tasPilotBoostMode, tasPilotBoostDuration);
            }
         }
         // fuel condition
         if(tasPilotBoostOnFuel)
         {
            fired = false;
            try
            {
               if(player._gearList != null)
               {
                  i = 0;
                  while(i < player._gearList.length)
                  {
                     bc = player._gearList[i];
                     if(bc != null && bc.boosts != null)
                     {
                        boostIdx = 0;
                        while(boostIdx < bc.boosts.length)
                        {
                           boostObj = bc.boosts[boostIdx];
                           if(boostObj != null)
                           {
                              try
                              {
                                 if(Boolean(boostObj.isOutOfFuel()))
                                 {
                                    fired = true;
                                 }
                              }
                              catch(eF:Error) { }
                           }
                           boostIdx++;
                        }
                     }
                     i++;
                  }
               }
            }
            catch(eG2:Error) { }
            if(fired && tasPilotConditionsFired.indexOf("fuel") < 0)
            {
               tasPilotConditionsFired += "fuel,";
               mask = tasPilotBoostMask; if(mask == 0) { mask = 15; }
               tasPilotFireBoosts(mask, tasPilotBoostMode, tasPilotBoostDuration);
            }
         }
      }

      public static function tasApplyPilotConfig(cmd:Object) : void
      {
         var cfg:Object = cmd;
         var v:* = null;
         var mask:int = 0;
         var wantEnabled:Boolean = true;
         if(cfg == null) { return; }
         if(cfg.hasOwnProperty("pilot")) { cfg = cfg.pilot; }
         if(cfg == null) { return; }
         if(cfg.hasOwnProperty("enabled"))
         {
            var et:String = tasLower(String(cfg.enabled));
            wantEnabled = et == "true" || et == "1" || et == "yes" || et == "on";
         }
         if(cfg.hasOwnProperty("tilt") || cfg.hasOwnProperty("target"))
         {
            v = cfg.hasOwnProperty("tilt") ? cfg.tilt : cfg.target;
            var tt:String = tasLower(tasTrimStr(String(v)));
            if(tt == "" || tt == "off" || tt == "none" || tt == "up") { tasPilotTiltTarget = 0; }
            else
            {
               var tn:Number = Number(v);
               if(isNaN(tn)) { tasPilotTiltTarget = 0; }
               else { tasPilotTiltTarget = tn; }
            }
         }
         if(cfg.hasOwnProperty("deadband"))
         {
            var db:Number = Number(cfg.deadband);
            if(!isNaN(db)) { tasPilotTiltDeadband = db; }
         }
         if(cfg.hasOwnProperty("boostOnStart") || cfg.hasOwnProperty("boostStart"))
         {
            v = cfg.hasOwnProperty("boostOnStart") ? cfg.boostOnStart : cfg.boostStart;
            var bs:String = tasLower(String(v));
            tasPilotBoostOnStart = bs == "true" || bs == "1" || bs == "yes" || bs == "on" || bs == "all";
         }
         if(cfg.hasOwnProperty("boosts") || cfg.hasOwnProperty("boostMask"))
         {
            v = cfg.hasOwnProperty("boosts") ? cfg.boosts : cfg.boostMask;
            var bm:String = tasLower(tasTrimStr(String(v)));
            if(bm == "" || bm == "all") { mask = 15; }
            else
            {
               mask = 0;
               if(bm.indexOf("1") >= 0) { mask |= 1; }
               if(bm.indexOf("2") >= 0) { mask |= 2; }
               if(bm.indexOf("3") >= 0) { mask |= 4; }
               if(bm.indexOf("4") >= 0) { mask |= 8; }
               if(mask == 0)
               {
                  var nmask:int = int(v);
                  if(nmask > 0) { mask = nmask; }
                  else { mask = 15; }
               }
            }
            tasPilotBoostMask = mask;
         }
         if(cfg.hasOwnProperty("boostMode"))
         {
            tasPilotBoostMode = tasLower(tasTrimStr(String(cfg.boostMode)));
            if(tasPilotBoostMode != "hold") { tasPilotBoostMode = "tap"; }
         }
         if(cfg.hasOwnProperty("boostDuration"))
         {
            tasPilotBoostDuration = int(cfg.boostDuration);
            if(tasPilotBoostDuration < 1) { tasPilotBoostDuration = 1; }
            if(tasPilotBoostDuration > 3600) { tasPilotBoostDuration = 3600; }
         }
         if(cfg.hasOwnProperty("heightK") || cfg.hasOwnProperty("height"))
         {
            v = cfg.hasOwnProperty("heightK") ? cfg.heightK : cfg.height;
            var hk:Number = Number(v);
            if(isNaN(hk)) { tasPilotBoostOnHeightK = NaN; }
            else { tasPilotBoostOnHeightK = hk; }
         }
         if(cfg.hasOwnProperty("time") || cfg.hasOwnProperty("boostTime"))
         {
            v = cfg.hasOwnProperty("time") ? cfg.time : cfg.boostTime;
            tasPilotBoostOnTime = int(v);
         }
         if(cfg.hasOwnProperty("fuel") || cfg.hasOwnProperty("boostFuel"))
         {
            v = cfg.hasOwnProperty("fuel") ? cfg.fuel : cfg.boostFuel;
            var fs2:String = tasLower(String(v));
            tasPilotBoostOnFuel = fs2 == "true" || fs2 == "1" || fs2 == "yes" || fs2 == "on";
         }
         if(cfg.hasOwnProperty("speed") || cfg.hasOwnProperty("speedThreshold"))
         {
            v = cfg.hasOwnProperty("speed") ? cfg.speed : cfg.speedThreshold;
            var sp:Number = Number(v);
            if(isNaN(sp)) { tasPilotBoostOnSpeed = NaN; }
            else { tasPilotBoostOnSpeed = sp; }
         }
         tasBindPilotBoostKeys();
         tasPilotConfigured = true;
         tasPilotDisabled = !wantEnabled;
         tasPilotEnabled = wantEnabled;
         if(!wantEnabled) { tasPilotReleaseKeys(); }
         // Deliberately do NOT reset flight tracking here. Re-applying config
         // mid-flight (e.g. changing tilt) must not re-fire boost-on-start or
         // restart the flight timer.
         tasPilotApplyCount++;
         tasPilotLastConfig = "enabled=" + tasPilotEnabled + " tilt=" + tasPilotTiltTarget + " boostMode=" + tasPilotBoostMode + " boosts=" + tasPilotBoostMask;
      }

      public static function tasParsePilotConfig(txt:String) : Object
      {
         var obj:Object = {};
         var s:String = tasTrimStr(txt);
         if(s == "") { return obj; }
         // support JSON
         if(s.charAt(0) == "{" || s.charAt(0) == "[")
         {
            try { var jo:Object = tasParseJson(s); if(jo != null) { return jo; } } catch(eJ:Error) { }
         }
         var toks:Array = s.split(/[s,]+/);
         var i:int = 0;
         var eq:int = 0;
         var k:String = "";
         var v:String = "";
         while(i < toks.length)
         {
            eq = String(toks[i]).indexOf("=");
            if(eq >= 1)
            {
               k = tasLower(tasTrimStr(String(toks[i]).substring(0,eq)));
               v = tasTrimStr(String(toks[i]).substring(eq+1));
               obj[k] = v;
            }
            else if(String(toks[i]) != "")
            {
               // bare token => enable
               obj[String(toks[i])] = "true";
            }
            i++;
         }
         return obj;
      }

      public static function tasEiCall(name:String, arg:* = null) : *
      {
         try
         {
            if(name == "TAS_getState") { return tasBuildState(); }
            if(name == "TAS_getInfo") { return {"name":"LTF3 TAS Bridge","version":1,"transport":"http","cid":tasClientId}; }
            if(name == "TAS_setClientId")
            {
               if(arg != null && String(arg) != "") { tasClientId = String(arg); }
               return tasClientId;
            }
            if(name == "TAS_resetBridge")
            {
               tasPollBusy = false;
               tasStateBusy = false;
               tasPollBusyFrame = tasFrameCount;
               tasStateBusyFrame = tasFrameCount;
               return true;
            }
            if(name == "TAS_startTasAttempt")
            {
               tasAttemptActive = true;
               tasAttemptStartFrame = -1;
               tasAttemptEndFrame = -1;
               tasAttemptStartMs = -1;
               tasAttemptEndMs = -1;
               tasAttemptLog = [];
               return true;
            }
            if(name == "TAS_stopTasAttempt")
            {
               if(tasAttemptActive && tasAttemptEndFrame < 0)
               {
                  tasAttemptEndFrame = int(tasFrameCount);
                  tasAttemptEndMs = Number(getTimer());
                  tasAttemptLog.push({frame:int(tasFrameCount), rel:(tasAttemptStartFrame>=0?int(tasFrameCount)-int(tasAttemptStartFrame):-1), ms:(tasAttemptStartMs>=0?Number(tasAttemptEndMs)-Number(tasAttemptStartMs):-1), text:"stopped"});
               }
               tasAttemptActive = false;
               return true;
            }
            if(name == "TAS_clearTasAttempt")
            {
               tasAttemptActive = false;
               tasAttemptStartFrame = -1;
               tasAttemptEndFrame = -1;
               tasAttemptStartMs = -1;
               tasAttemptEndMs = -1;
               tasAttemptLog = [];
               return true;
            }
            var cmd:Object = {"name":String(name), "args":[]};
            if(arg != null) { cmd.args = [arg]; }
            tasApplyCmd(cmd);
            return true;
         }
         catch(e:Error)
         {
            return {"error":String(e)};
         }
      }

      public static function tasInstall() : void
      {
         if(tasInstalled)
         {
            return;
         }
         tasInstalled = true;
         tasPollBusy = false;
         tasStateBusy = false;
         tasPollBusyFrame = 0;
         tasStateBusyFrame = 0;
         try
         {
            var p:Object = _instance != null ? _instance.loaderInfo.parameters : null;
            if(p != null && p.hasOwnProperty("cid") && String(p.cid) != "") { tasClientId = String(p.cid); }
         }
         catch(eCid:Error) { }
         try
         {
            if(flash.external.ExternalInterface.available)
            {
               flash.external.ExternalInterface.addCallback("TAS_call", tasEiCall);
               flash.external.ExternalInterface.addCallback("TAS_getState", function():Object { return tasBuildState(); });
               flash.external.ExternalInterface.addCallback("TAS_getInfo", function():Object { return {"name":"LTF3 TAS Bridge","version":1,"transport":"http+ei","cid":tasClientId}; });
               flash.external.ExternalInterface.addCallback("TAS_setClientId", function(cid:String):String { if(cid != null && cid != "") { tasClientId = cid; } return tasClientId; });
               flash.external.ExternalInterface.addCallback("TAS_resetBridge", function():Boolean { tasPollBusy = false; tasStateBusy = false; tasPollBusyFrame = tasFrameCount; tasStateBusyFrame = tasFrameCount; return true; });
            }
         }
         catch(eEi:Error) { }
         Log.log("[TAS] HTTP bridge installed cid=" + tasClientId);
      }

      public static function tasJsonEscape(param1:String) : String
      {
         if(param1 == null)
         {
            return "";
         }
         var s:String = param1.split("\\").join("\\\\");
         s = s.split("\"").join("\\\"");
         s = s.split("\n").join("\\n");
         s = s.split("\r").join("\\r");
         s = s.split("\t").join("\\t");
         return s;
      }

      public static function tasToJson(v:*) : String
      {
         var i:int = 0;
         var k:String = null;
         var arr:Array = null;
         var parts:Array = null;
         if(v == null)
         {
            return "null";
         }
         if(v is String)
         {
            return "\"" + tasJsonEscape(String(v)) + "\"";
         }
         if(v is Boolean)
         {
            return v ? "true" : "false";
         }
         if(v is Number || v is int || v is uint)
         {
            if(isNaN(Number(v)))
            {
               return "null";
            }
            return String(v);
         }
         if(v is Array)
         {
            arr = v as Array;
            parts = [];
            i = 0;
            while(i < arr.length)
            {
               parts.push(tasToJson(arr[i]));
               i++;
            }
            return "[" + parts.join(",") + "]";
         }
         if(v is Object)
         {
            parts = [];
            for(k in v)
            {
               parts.push("\"" + tasJsonEscape(k) + "\":" + tasToJson(v[k]));
            }
            return "{" + parts.join(",") + "}";
         }
         return "\"" + tasJsonEscape(String(v)) + "\"";
      }

      public static function tasParseWs() : void
      {
         var c:String = null;
         while(tasJi < tasJl)
         {
            c = tasJp.charAt(tasJi);
            if(c == " " || c == "\n" || c == "\r" || c == "\t")
            {
               tasJi++;
            }
            else
            {
               break;
            }
         }
      }

      public static function tasParseStr() : String
      {
         tasJi++;
         var out:String = "";
         var c:String = null;
         var e:String = null;
         while(tasJi < tasJl)
         {
            c = tasJp.charAt(tasJi++);
            if(c == "\"")
            {
               return out;
            }
            if(c == "\\")
            {
               e = tasJp.charAt(tasJi++);
               if(e == "n")
               {
                  out += "\n";
               }
               else if(e == "r")
               {
                  out += "\r";
               }
               else if(e == "t")
               {
                  out += "\t";
               }
               else
               {
                  out += e;
               }
            }
            else
            {
               out += c;
            }
         }
         return out;
      }

      public static function tasParseNum() : Number
      {
         var start:int = tasJi;
         if(tasJp.charAt(tasJi) == "-")
         {
            tasJi++;
         }
         while(tasJi < tasJl && tasJp.charCodeAt(tasJi) >= 48 && tasJp.charCodeAt(tasJi) <= 57)
         {
            tasJi++;
         }
         if(tasJi < tasJl && tasJp.charAt(tasJi) == ".")
         {
            tasJi++;
            while(tasJi < tasJl && tasJp.charCodeAt(tasJi) >= 48 && tasJp.charCodeAt(tasJi) <= 57)
            {
               tasJi++;
            }
         }
         return Number(tasJp.substring(start,tasJi));
      }

      public static function tasParseArr() : Array
      {
         tasJi++;
         var a:Array = [];
         tasParseWs();
         if(tasJi < tasJl && tasJp.charAt(tasJi) == "]")
         {
            tasJi++;
            return a;
         }
         var c:String = null;
         while(tasJi < tasJl)
         {
            a.push(tasParseVal());
            tasParseWs();
            c = tasJp.charAt(tasJi);
            if(c == ",")
            {
               tasJi++;
               continue;
            }
            if(c == "]")
            {
               tasJi++;
               break;
            }
            break;
         }
         return a;
      }

      public static function tasParseObj() : Object
      {
         tasJi++;
         var o:Object = {};
         tasParseWs();
         if(tasJi < tasJl && tasJp.charAt(tasJi) == "}")
         {
            tasJi++;
            return o;
         }
         var k:String = null;
         var v:* = undefined;
         var c:String = null;
         while(tasJi < tasJl)
         {
            tasParseWs();
            k = tasParseStr();
            tasParseWs();
            if(tasJi < tasJl && tasJp.charAt(tasJi) == ":")
            {
               tasJi++;
            }
            v = tasParseVal();
            o[k] = v;
            tasParseWs();
            c = tasJp.charAt(tasJi);
            if(c == ",")
            {
               tasJi++;
               continue;
            }
            if(c == "}")
            {
               tasJi++;
               break;
            }
            break;
         }
         return o;
      }

      public static function tasParseVal() : *
      {
         tasParseWs();
         if(tasJi >= tasJl)
         {
            return null;
         }
         var c:String = tasJp.charAt(tasJi);
         if(c == "\"")
         {
            return tasParseStr();
         }
         if(c == "{")
         {
            return tasParseObj();
         }
         if(c == "[")
         {
            return tasParseArr();
         }
         if(c == "t")
         {
            tasJi += 4;
            return true;
         }
         if(c == "f")
         {
            tasJi += 5;
            return false;
         }
         if(c == "n")
         {
            tasJi += 4;
            return null;
         }
         return tasParseNum();
      }

      public static function tasParseJson(s:String) : Object
      {
         tasJp = s;
         tasJi = 0;
         tasJl = s.length;
         return tasParseVal();
      }

      public static function tasAttemptLogEvent(text:String) : void
      {
         if(!tasAttemptActive || tasAttemptStartFrame < 0) { return; }
         var nowMs:Number = Number(getTimer());
         tasAttemptLog.push({
            frame:int(tasFrameCount),
            rel:int(tasFrameCount) - int(tasAttemptStartFrame),
            ms:nowMs - Number(tasAttemptStartMs),
            text:String(text)
         });
         if(tasAttemptLog.length > 2000) { tasAttemptLog.shift(); }
      }

      public static function tasAttemptTick() : void
      {
         if(!tasAttemptActive) { return; }
         // Start is marked by START command when the run's starting cutscene begins.
         // (Do not auto-mark on any cutscene here; that can trigger on boot/menu cutscenes.)
         // Direct space-entry trigger (ASL): altitude >= Global.spaceAltitude.
         if(tasAttemptStartFrame >= 0 && tasAttemptEndFrame < 0)
         {
            try
            {
               var _relSE:int = int(tasFrameCount) - int(tasAttemptStartFrame);
               if(_relSE > 30)
               {
                  var _geSE:* = src.game.GameEngine.instance;
                  if(_geSE != null && _geSE.player != null && _geSE.ground != null)
                  {
                     var _altSE:Number = Number(_geSE.ground.groundLevel - _geSE.player.getPositionY());
                     var _spSE:Number = Number(src.system.Global.spaceAltitude);
                     if(_altSE >= _spSE && _spSE > 100)
                     {
                        tasAttemptEndFrame = int(tasFrameCount);
                        tasAttemptEndMs = Number(getTimer());
                        tasAttemptLog.push({frame:int(tasFrameCount), rel:_relSE, ms:Number(tasAttemptEndMs)-Number(tasAttemptStartMs), text:"space entry (altitude >= spaceAltitude)"});
                        tasAttemptActive = false;
                     }
                  }
               }
            }
            catch(eSE:Error) { }
         }
         // fallback: end when a finish cutscene begins (any cutscene after the intro/start window)
         if(tasAttemptStartFrame >= 0 && tasAttemptEndFrame < 0)
         {
            try
            {
               var relNow:int = int(tasFrameCount) - int(tasAttemptStartFrame);
               if(relNow > 300)
               {
                  var pl2:* = Main.mainLayer;
                  if(pl2 != null)
                  {
                     var ci2:int = 0;
                     while(ci2 < pl2.numChildren)
                     {
                        var cc2:* = pl2.getChildAt(ci2);
                        if(cc2 is src.gui.Cutscene)
                        {
                           tasAttemptEndFrame = int(tasFrameCount);
                           tasAttemptEndMs = Number(getTimer());
                           tasAttemptLog.push({frame:int(tasFrameCount), rel:relNow, ms:Number(tasAttemptEndMs)-Number(tasAttemptStartMs), text:"finish cutscene begins"});
                           tasAttemptActive = false;
                           break;
                        }
                        ci2++;
                     }
                  }
               }
            }
            catch(eE:Error) { }
         }
      }

      public static function tasBuildState() : Object
      {
         try { tasAttemptTick(); } catch(eAT:Error) { }
         var o:Object = {};
         o.frame = tasFrameCount;
         o.tasPaused = tasPaused;
         o.stepFrames = tasStepFrames;
         o.fixedDelta = tasFixedDelta;
         o.useFixedDelta = tasUseFixedDelta;
         o.rngEnabled = tasRngEnabled;
         o.rngSeed = tasRngSeed;
         o.rngState = tasRngSeed;
         o.rngCalls = tasRngCallCount;
         o.frameSync = tasFrameSync;
         o.scheduledInputs = tasScheduledInputs.length;
         o.scheduledCursor = tasScheduledCursor;
         o.bridgeInfo = {"name":"LTF3 TAS Bridge","version":1,"transport":"http","cid":tasClientId};
         o.unlockAllItems = tasUnlockAllItems;
         o.unlockAllUpgrades = tasUnlockAllUpgrades;
         o.profileDefaultsApplied = tasProfileDefaultsApplied;
         o.lowLagDefaultsApplied = tasLowLagDefaultsApplied;
         try
         {
            var psLag:* = src.system.ProfileState.instance;
            if(psLag != null)
            {
               o.lagSettings = {"quality":psLag.optionQuality,"antialiasing":psLag.optionAntialiasing,"fallingObjects":psLag.optionFallingObjects,"effects":psLag.optionSmoke,"clouds":psLag.optionClouds,"deltaTime":psLag.optionDeltaTime,"shopAnimations":psLag.optionShopAnimation,"screenTransitions":psLag.optionEnableTransition,"fullscreenMode":psLag.fullscreenMode};
            }
         }
         catch(eLagState:Error)
         {
         }
         o.plannerActive = tasPlannerActive;
         o.plannerIndex = tasPlannerIndex;
         o.plannerCount = tasPlannerLines != null ? tasPlannerLines.length : 0;
         o.plannerWait = tasPlannerWait;
         o.plannerError = tasPlannerError;
         o.plannerLog = tasPlannerLog;
         o.requestedSpeed = tasRequestedSpeedMode;
         o.tasAttemptActive = tasAttemptActive;
         o.tasAttemptStartFrame = tasAttemptStartFrame;
         o.tasAttemptEndFrame = tasAttemptEndFrame;
         o.tasAttemptStartMs = tasAttemptStartMs;
         o.tasAttemptEndMs = tasAttemptEndMs;
         o.tasAttemptLog = tasAttemptLog;
         o.dayActive = tasDayActive;
         o.dayFrame = tasDayFrame;
         o.dayReadyFrame = tasDayReadyFrame;
         o.dayLauncher = tasDayLauncher;
         o.dayMode = tasDayMode;
         o.dayReady = tasDayReady;
         o.dayEventIndex = tasDayEventIndex;
         o.dayScheduledInputs = tasDayScheduledInputs.length;
         o.inputAnchorFrame = tasInputAnchorFrame;
         o.sequenceId = tasSequenceId;
         o.inputLog = tasAppliedInputLog;
         o.dayRngQueue = tasDayRngQueue;
         o.launcherAngleEnabled = tasLauncherAngleEnabled;
         o.launcherAngleTarget = tasLauncherAngleTarget;
         o.launcherAngleActual = tasLauncherAngleActual;
         o.launcherAngleLocal = tasLauncherAngleLocal;
         o.launcherAngleLauncher = tasLauncherAngleLauncher;
         o.launcherAngleActive = tasLauncherAngleActive;
         o.launcherAngleError = tasLauncherAngleError;
         o.launcherAngleVel = tasLauncherAngleVel;
         o.launcherAngleSettled = tasLauncherAngleSettled;
         o.launcherAnglePhase = tasLauncherAnglePhase;
         o.launcherAngleFireIn = tasLauncherAngleFireIn;
         o.launcherAngleKeyLeft = tasLauncherAngleKeyLeft;
         o.launcherAngleKeyRight = tasLauncherAngleKeyRight;
         o.launcherAngleInputs = tasLauncherAngleInputs;
          o.pilotEnabled = tasPilotEnabled;
          o.pilotConfigured = tasPilotConfigured;
          o.pilotDisabled = tasPilotDisabled;
          o.pilotBoostFiredOnStart = tasPilotBoostFiredOnStart;
          o.pilotBoostActiveUntil = tasPilotBoostActiveUntil;
          o.pilotTiltTarget = tasPilotTiltTarget;
          o.pilotBoostOnStart = tasPilotBoostOnStart;
          o.pilotBoostMask = tasPilotBoostMask;
          o.pilotBoostMode = tasPilotBoostMode;
          o.pilotBoostDuration = tasPilotBoostDuration;
          o.pilotBoostOnHeightK = tasPilotBoostOnHeightK;
          o.pilotBoostOnTime = tasPilotBoostOnTime;
          o.pilotBoostOnFuel = tasPilotBoostOnFuel;
          o.pilotBoostOnSpeed = tasPilotBoostOnSpeed;
          o.pilotFlightStartFrame = tasPilotFlightStartFrame;
          o.pilotConditionsFired = tasPilotConditionsFired;
          o.pilotLastError = tasPilotLastError;
          o.pilotKeysBound = tasPilotKeysBound;
          o.pilotTickCount = tasPilotTickCount;
          o.pilotApplyCount = tasPilotApplyCount;
          o.pilotLastConfig = tasPilotLastConfig;
          o.pilotAirborne = tasPilotAirborne;
          o.pilotElapsed = tasPilotElapsed;
          o.pilotRotation = tasPilotRotation;
          o.pilotError = tasPilotError;
          o.pilotRotVel = tasPilotRotVel;
          o.pilotSteer = tasPilotSteer;
          o.abortEnabled = tasAbortEnabled;
          o.abortAfter = tasAbortAfter;
          o.abortTriggered = tasAbortTriggered;
          o.abortRegistered = tasAbortRegistered;
          o.abortHolding = tasAbortHolding;
          o.abortPressFrame = tasAbortPressFrame;
          o.abortRegisteredFrame = tasAbortRegisteredFrame;
          o.abortLastError = tasAbortLastError;
          o.abortPhase = tasAbortPhase;
          o.takeoffFrame = tasTakeoffFrame;
          o.resultSeen = tasResultSeen;
          o.resultSeenFrame = tasResultSeenFrame;
          o.dayStatsLogged = tasDayStatsLogged;
          o.dayStats = tasDayStats;
          o.dayStatsLog = tasDayStatsLog;
          o.interestOverrideEnabled = tasInterestOverrideEnabled;
          o.interestBaseCash = tasInterestBaseCash;
         try
         {
            var ps:* = src.system.ProfileState.instance;
            if(ps != null && ps.currentGameState != null)
            {
               o.gameMode = String(ps.currentGameState.gameMode);
               o.inSave = true;
               try { o.finishHeight = Number(src.system.Global.spaceAltitude); } catch(eFH:Error) { }
               try { if(String(ps.currentGameState.gameMode) == "Classic Mode") { o.finishHeight = Number(src.system.Global.classicModeGoal); } } catch(eFC:Error) { }
               try { if(String(ps.currentGameState.gameMode) == "Payload Mode") { o.finishHeight = 200000; } } catch(eFP:Error) { }
            }
            else { o.inSave = false; }
         }
         catch(eGS:Error) { o.inSave = false; }
         try
         {
            o.inShop = (!src.shop.ShopEngine.instanceIsNull && src.shop.ShopEngine.instance != null);
         }
         catch(eShop:Error) { o.inShop = false; }
         try
         {
            if(_instance != null)
            {
               o.gamePaused = _instance.gamePaused;
            }
         }
         catch(e:Error)
         {
         }
         try
         {
            var ge:* = src.game.GameEngine.instance;
            o.inGame = ge != null;
            if(ge != null)
            {
               try { o.playerX = ge.player.getPositionX(); } catch(e1:Error) { }
               try { o.playerY = ge.player.getPositionY(); } catch(e2:Error) { }
               try { o.velX = ge.player.getBody().velocity.x; } catch(e3:Error) { }
               try { o.velY = ge.player.getBody().velocity.y; } catch(e4:Error) { }
               try { o.rotation = ge.player.rotation; } catch(e5:Error) { }
               try { o.speed = ge.player.speed; } catch(e6:Error) { }
               try { o.isTouchingGround = ge.player.isTouchingGround; } catch(e7:Error) { }
               try { o.altitude = ge.ground.groundLevel - ge.player.getPositionY(); } catch(e8:Error) { }
               try { o.groundLevel = ge.ground.groundLevel; } catch(e9:Error) { }
            }
         }
         catch(e0:Error)
         {
            o.inGame = false;
         }
         return o;
      }

      public static var tasUnlockAllItems:Boolean = false;

      public static var tasUnlockAllUpgrades:Boolean = false;

      public static var tasProfileDefaultsApplied:Boolean = false;

      public static var tasLowLagDefaultsApplied:Boolean = false;

      public static var tasProfileDirty:Boolean = false;

      public static var tasPlannerActive:Boolean = false;

      public static var tasPlannerLines:Array = [];

      public static var tasPlannerIndex:int = 0;

      public static var tasPlannerWait:int = 0;

      public static var tasPlannerError:String = "";

      public static var tasPlannerLog:Array = [];

      public static var tasAttemptActive:Boolean = false;

      public static var tasAttemptStartFrame:int = -1;

      public static var tasAttemptEndFrame:int = -1;

      public static var tasAttemptStartMs:Number = -1;

      public static var tasAttemptEndMs:Number = -1;

      public static var tasAttemptLog:Array = [];

      public static var tasRequestedSpeedMode:String = "";

      public static var tasPlannerQuietFrames:int = 0;

      public static var tasGameStartLogged:Boolean = false;

      public static var tasDayActive:Boolean = false;

      public static var tasDayFrame:int = 0;

      public static var tasDayReadyFrame:int = -1;

      public static var tasDayLauncher:String = "";

      public static var tasDayMode:String = "";

      public static var tasDayReady:Boolean = false;

      public static var tasDayEventIndex:int = 0;

      public static var tasDayRngQueue:Array = [];

      public static function tasPlannerLogMsg(msg:String) : void
      {
         if(tasPlannerLog == null) { tasPlannerLog = []; }
         tasPlannerLog.push(msg);
         if(tasPlannerLog.length > 200) { tasPlannerLog.shift(); }
         if(tasAttemptActive)
         {
            var _now:Number = Number(getTimer());
            var _rel:int = tasAttemptStartFrame >= 0 ? (int(tasFrameCount) - int(tasAttemptStartFrame)) : -1;
            var _ms:Number = tasAttemptStartMs >= 0 ? (_now - Number(tasAttemptStartMs)) : -1;
            tasAttemptLog.push({frame:int(tasFrameCount), rel:_rel, ms:_ms, text:String(msg)});
            if(tasAttemptLog.length > 2000) { tasAttemptLog.shift(); }
         }
      }

      public static function tasTrimStr(s:String) : String
      {
         if(s == null) { return ""; }
         var a:int = 0;
         var b:int = s.length - 1;
         while(a <= b && (s.charCodeAt(a) <= 32)) { a++; }
         while(b >= a && (s.charCodeAt(b) <= 32)) { b--; }
         return s.substring(a, b + 1);
      }

      public static function tasLower(s:String) : String
      {
         return s == null ? "" : s.toLowerCase();
      }

      public static function tasSplitWs(s:String) : Array
      {
         var out:Array = [];
         var cur:String = "";
         var i:int = 0;
         var cc:int = 0;
         if(s == null) { return out; }
         while(i < s.length)
         {
            cc = s.charCodeAt(i);
            if(cc == 32 || cc == 9)
            {
               if(cur != "") { out.push(cur); cur = ""; }
            }
            else
            {
               cur += s.charAt(i);
            }
            i++;
         }
         if(cur != "") { out.push(cur); }
         return out;
      }

      public static function tasDayNormalize(name:String) : String
      {
         var n:String = tasLower(tasTrimStr(name));
         if(n == "") { return ""; }
         if(n == "omega coil" || n == "omegacoil") { return "coil"; }
         if(n == "launch pad" || n == "launchpad") { return "launchPad"; }
         if(n == "empty" || n == "emptylauncher") { return "emptyLauncher"; }
         if(n == "kick starter" || n == "kickstarter" || n == "kick") { return "catapult"; }
         if(n == "tilt" || n == "tilt cannon" || n == "tiltcannon") { return "tiltCannon"; }
         if(n == "big bertha" || n == "bigbertha") { return "bigBertha"; }
         if(n == "powder cannon" || n == "cannonpowder" || n == "powder") { return "cannonPowder"; }
         if(n == "steamshot" || n == "steam launcher" || n == "steamlauncher") { return "steamLauncher"; }
         if(n == "alien bait" || n == "ufo") { return "ufo"; }
         if(n == "orbital cannon" || n == "orbitalcannon" || n == "orbital") { return "orbital"; }
         if(n == "russian roulette" || n == "russianroulette" || n == "roulette") { return "russianRoulette"; }
         if(n == "explosives" || n == "explosive") { return "explosive"; }
         if(n == "nuclear reactor" || n == "nuclearreactor" || n == "nuclear") { return "nuclearReactor"; }
         return n;
      }

      public static function tasDayIsTiltName(name:String) : Boolean
      {
         var n:String = tasLower(tasDayNormalize(name));
         if(n == "") { return false; }
         if(n.indexOf("tiltcannon") == 0 || n.indexOf("bigbertha") == 0) { return true; }
         return n == "tilt" || n == "big bertha";
      }

      public static function tasDayCmdIsTilt(cmd:Object) : Boolean
      {
         if(cmd == null) { return false; }
         if(tasDayIsTiltName(String(cmd.dayLauncher))) { return true; }
         return tasDayIsTiltName(String(cmd.dayRandomLauncher));
      }

      public static function tasDayCodeFromBrowser(code:String) : int
      {
         var c:String = code;
         if(c == "KeyW" || c == "ArrowUp" || c == "KeyZ") { return c == "ArrowUp" ? 38 : (c == "KeyZ" ? 90 : 87); }
         if(c == "KeyS" || c == "ArrowDown") { return c == "ArrowDown" ? 40 : 83; }
         if(c == "KeyA" || c == "ArrowLeft" || c == "KeyQ") { return c == "ArrowLeft" ? 37 : (c == "KeyQ" ? 81 : 65); }
         if(c == "KeyD" || c == "ArrowRight") { return c == "ArrowRight" ? 39 : 68; }
         if(c == "Digit1" || c == "Numpad1") { return 49; }
         if(c == "Digit2" || c == "Numpad2") { return 50; }
         if(c == "Digit3" || c == "Numpad3") { return 51; }
         if(c == "Digit4" || c == "Numpad4") { return 52; }
         if(c == "Enter" || c == "NumpadEnter") { return 13; }
         if(c == "KeyF") { return 70; }
         if(c == "KeyG") { return 71; }
         if(c == "Escape") { return 27; }
         if(c == "F7") { return 118; }
         if(c == "F8") { return 119; }
         if(c == "Space") { return 32; }
         if(c == "MouseLeft") { return -3; }
         return 90;
      }

      public static function tasDayVirtualKey(ev:Object) : int
      {
         var k:int = 0;
         var kc:int = 0;
         if(ev == null) { return 90; }
         if(ev.hasOwnProperty("key"))
         {
            k = int(ev.key);
            if(k != 0 || String(ev.key) == "0")
            {
               if(k < -3 || k > 255) { return 90; }
               return k;
            }
         }
         if(ev.hasOwnProperty("code")) { return tasDayCodeFromBrowser(String(ev.code)); }
         if(ev.hasOwnProperty("keyCode"))
         {
            kc = int(ev.keyCode);
            if(kc > 0 && kc <= 255) { return kc; }
         }
         return 90;
      }

      public static function tasNormalizeDayEvents(arr:Array) : Array
      {
         var out:Array = [];
         var i:int = 0;
         var j:int = 0;
         var frames:int = 1;
         var ev:Object = null;
         var type:String = "";
         var key:int = 90;
         var frame:int = 0;
         var tmp:* = null;
         if(arr == null) { return out; }
         while(i < arr.length)
         {
            ev = arr[i] as Object;
            if(ev != null)
            {
               frame = int(ev.frame);
               if(frame < 0) { frame = 0; }
               key = tasDayVirtualKey(ev);
               type = tasLower(String(ev.type));
               if(type == "click")
               {
                  out.push({frame:frame,type:"down",key:key});
                  out.push({frame:frame + 1,type:"up",key:key});
               }
               else if(type == "hold")
               {
                  frames = int(ev.frames);
                  if(frames < 1) { frames = 1; }
                  out.push({frame:frame,type:"down",key:key});
                  out.push({frame:frame + frames,type:"up",key:key});
               }
               else if(type == "up")
               {
                  out.push({frame:frame,type:"up",key:key});
               }
               else
               {
                  out.push({frame:frame,type:"down",key:key});
               }
            }
            i++;
         }
         i = 0;
         while(i < out.length)
         {
            j = i + 1;
            while(j < out.length)
            {
               if(int(out[j].frame) < int(out[i].frame))
               {
                  tmp = out[i];
                  out[i] = out[j];
                  out[j] = tmp;
               }
               j++;
            }
            i++;
         }
         return out;
      }

      public static function tasDayActiveLauncher() : String
      {
         try { return String(src.system.ProfileState.instance.currentGameState.launcher.id); }
         catch(e:Error) { }
         return "";
      }

      public static function tasDayReadyCondition() : Boolean
      {
         try
         {
            // Do not start day inputs during cutscene/transition.
            try
            {
               var pl:* = Main.mainLayer;
               if(pl != null)
               {
                  var ci:int = 0;
                  while(ci < pl.numChildren)
                  {
                     if(pl.getChildAt(ci) is src.gui.Cutscene) { return false; }
                     ci++;
                  }
               }
            }
            catch(eCS:Error) { }
            var ge:* = src.game.GameEngine.instance;
            if(ge == null || ge.player == null) { return false; }
            if(Boolean(ge.player.enableTicking)) { return false; }
            var actual:String = tasDayNormalize(tasDayActiveLauncher());
            var want:String = tasDayNormalize(tasDayLauncher);
            if(actual == "" || want == "") { return true; }
            return actual == want;
         }
         catch(e:Error) { }
         return false;
      }

      public static function tasDayArmRng(cmd:Object) : void
      {
         var randomLauncher:String = "";
         var want:String = "";
         var labels:Array = [];
         var great:int = 1;
         var bad:int = 1;
         var good:int = 1;
         var idx:int = -1;
         var i:int = 0;
         var cut:int = 0;
         var forced:Number = 0.1;
         var item:* = null;
         if(cmd == null || cmd._dayRngArmed) { return; }
         cmd._dayRngArmed = true;
         tasDayRngQueue = [];
         randomLauncher = tasDayNormalize(String(cmd.dayRandomLauncher));
         if(randomLauncher == "") { randomLauncher = tasDayNormalize(String(cmd.dayLauncher)); }
         if(randomLauncher == "russianRoulette")
         {
            try
            {
               item = src.system.ProfileState.instance.currentGameState.launcher;
               great = int(item.statStageSlots);
               bad = int(item.statSpecial);
            }
            catch(e1:Error) { great = 1; bad = 1; }
            if(great < 0) { great = 0; }
            if(bad < 0) { bad = 0; }
            if(great + bad > 6) { great = 1; bad = 1; }
            good = 6 - great - bad;
            if(good < 0) { good = 0; }
            i = 0;
            while(i < great) { labels.push("great"); i++; }
            i = 0;
            while(i < bad) { labels.push("bad"); i++; }
            i = 0;
            while(i < good) { labels.push("good"); i++; }
            if(labels.length == 0) { labels.push("good"); }
            want = tasLower(String(cmd.dayOutcome));
            if(want == "dud" || want == "bad") { want = "bad"; }
            else if(want == "hit" || want == "good") { want = "good"; }
            else { want = "great"; }
            idx = -1;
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
            i = 0;
            while(i < 6)
            {
               tasDayRngQueue.push((Number(i) + 0.5) / 5.999);
               i++;
            }
            tasDayRngQueue.push((Number(idx) + 0.5) / 5.999);
            tasPlannerLogMsg("DAY: RNG armed roulette=" + want + " index=" + idx + " bullets=" + great + "/" + bad + "/" + good);
            return;
         }
         if(randomLauncher == "explosive")
         {
            cut = int(cmd.dayCutscene);
            if(cut < 0 || cut > 2) { cut = 0; }
            forced = cut == 1 ? 0.85 : (cut == 2 ? 0.95 : 0.1);
            tasDayRngQueue.push(forced);
            tasPlannerLogMsg("DAY: RNG armed explosive cutscene=" + cut);
            return;
         }
         if(randomLauncher == "nuclearReactor")
         {
            cut = int(cmd.dayCutscene);
            if(cut < 0 || cut > 3) { cut = 2; }
            forced = cut == 0 ? 0.15 : (cut == 1 ? 0.45 : (cut == 3 ? 0.95 : 0.75));
            tasDayRngQueue.push(forced);
            tasPlannerLogMsg("DAY: RNG armed nuclear cutscene=" + cut + " (2=Anim3 fastest)");
         }
      }

      public static function tasApplyDayConfig(obj:Object, cfg:Object) : void
      {
         var v:* = null;
         var hold:int = 1;
         var gap:int = 0;
         var atxt:String = "";
         obj.dayLauncher = "";
         obj.dayMode = "none";
         obj.dayClicks = 1;
         obj.dayOffset = 0;
         obj.dayHold = 1;
         obj.dayGap = 2;
         obj.dayKey = 0;
         obj.dayEvents = [];
         obj.dayRandom = false;
         obj.dayRandomLauncher = "";
         obj.dayOutcome = "";
         obj.daySeed = 0;
         obj.dayTrigger = "";
         obj.dayCutscene = -1;
         obj.dayAngle = NaN;
         obj.dayPilot = null;
         obj.dayAbortEnabled = false;
         obj.dayAbortAfter = -1;
         if(cfg == null) { return; }
         if(cfg.hasOwnProperty("pilot") && cfg.pilot != null) { obj.dayPilot = cfg.pilot; }
         else if(cfg.hasOwnProperty("dayPilot") && cfg.dayPilot != null) { obj.dayPilot = cfg.dayPilot; }
         if(cfg.hasOwnProperty("launcher")) { obj.dayLauncher = String(cfg.launcher); }
         else if(cfg.hasOwnProperty("name")) { obj.dayLauncher = String(cfg.name); }
         if(cfg.hasOwnProperty("mode")) { obj.dayMode = tasLower(String(cfg.mode)); }
         if(cfg.hasOwnProperty("clicks")) { obj.dayClicks = int(cfg.clicks); }
         if(cfg.hasOwnProperty("offset")) { obj.dayOffset = int(cfg.offset); }
         if(cfg.hasOwnProperty("hold")) { obj.dayHold = int(cfg.hold); }
         if(cfg.hasOwnProperty("gap")) { obj.dayGap = int(cfg.gap); }
         if(cfg.hasOwnProperty("key")) { obj.dayKey = int(cfg.key); }
         if(cfg.hasOwnProperty("events") && cfg.events is Array) { obj.dayEvents = tasNormalizeDayEvents(cfg.events as Array); }
         if(cfg.hasOwnProperty("random"))
         {
            if(cfg.random is Boolean) { obj.dayRandom = Boolean(cfg.random); }
            else
            {
               var rv:String = tasLower(String(cfg.random));
               obj.dayRandom = rv == "true" || rv == "1" || rv == "yes";
            }
         }
         if(cfg.hasOwnProperty("randomLauncher")) { obj.dayRandomLauncher = tasDayNormalize(String(cfg.randomLauncher)); }
         if(cfg.hasOwnProperty("launcher")) { obj.dayLauncher = tasDayNormalize(obj.dayLauncher); }
         else if(cfg.hasOwnProperty("name")) { obj.dayLauncher = tasDayNormalize(obj.dayLauncher); }
         if(cfg.hasOwnProperty("outcome")) { obj.dayOutcome = tasLower(String(cfg.outcome)); }
         if(cfg.hasOwnProperty("seed")) { obj.daySeed = uint(cfg.seed); }
         if(cfg.hasOwnProperty("trigger")) { obj.dayTrigger = String(cfg.trigger); }
         if(cfg.hasOwnProperty("angle"))
         {
            atxt = tasLower(tasTrimStr(String(cfg.angle)));
            if(atxt == "" || atxt == "off" || atxt == "none" || atxt == "clear" || atxt == "false")
            {
               obj.dayAngle = NaN;
            }
            else
            {
               obj.dayAngle = Number(cfg.angle);
               if(isNaN(obj.dayAngle)) { obj.dayAngle = NaN; }
            }
         }
         if(cfg.hasOwnProperty("abort"))
         {
            var ab:* = cfg.abort;
            if(ab is Boolean) { obj.dayAbortEnabled = Boolean(ab); }
            else if(ab is Number || ab is int || ab is uint || ab is String)
            {
               var abn:Number = Number(ab);
               if(!isNaN(abn)) { obj.dayAbortEnabled = true; obj.dayAbortAfter = int(abn); }
               else { var abs:String = tasLower(tasTrimStr(String(ab))); obj.dayAbortEnabled = abs == "true" || abs == "1" || abs == "yes" || abs == "on"; }
            }
            else if(ab is Object)
            {
               if(ab.hasOwnProperty("enabled"))
               {
                  var abe:String = tasLower(String(ab.enabled));
                  obj.dayAbortEnabled = abe == "true" || abe == "1" || abe == "yes" || abe == "on";
               }
               else { obj.dayAbortEnabled = true; }
               if(ab.hasOwnProperty("after")) { obj.dayAbortAfter = int(ab.after); }
               else if(ab.hasOwnProperty("frame")) { obj.dayAbortAfter = int(ab.frame); }
               else if(ab.hasOwnProperty("frames")) { obj.dayAbortAfter = int(ab.frames); }
            }
         }
         if(cfg.hasOwnProperty("abortAfter")) { obj.dayAbortEnabled = true; obj.dayAbortAfter = int(cfg.abortAfter); }
         if(cfg.hasOwnProperty("abortEnabled"))
         {
            var abes:String = tasLower(String(cfg.abortEnabled));
            obj.dayAbortEnabled = abes == "true" || abes == "1" || abes == "yes" || abes == "on";
         }
         if(obj.dayAbortAfter < -1) { obj.dayAbortAfter = -1; }
         if(obj.dayMode == "random") { obj.dayRandom = true; }
         if(obj.dayClicks < 0) { obj.dayClicks = 0; }
         if(obj.dayOffset < 0) { obj.dayOffset = 0; }
         hold = int(obj.dayHold);
         if(hold < 1) { hold = 1; }
         obj.dayHold = hold;
         gap = int(obj.dayGap);
         if(gap < 1) { gap = hold + 1; }
         obj.dayGap = gap;
         v = cfg.hasOwnProperty("cutscene") ? cfg.cutscene : null;
         if(v != null)
         {
            var cs:String = tasLower(String(v));
            if(cs == "fastest" || cs == "fast" || cs == "") { obj.dayCutscene = -1; }
            else { obj.dayCutscene = int(v); }
         }
         else { obj.dayCutscene = -1; }
      }

      public static function tasResolveSlot(name:String) : Object
      {
         try
         {
            if(src.shop.ShopEngine.instanceIsNull) { return null; }
            var ms:* = src.shop.ShopEngine.instance.mainScreen;
            if(ms == null) { return null; }
            var n:String = tasLower(tasTrimStr(name));
            if(n == "body") { return ms.bodySlot; }
            if(n == "launcher") { return ms.launcherSlot; }
            if(n == "stage 1" || n == "stage1") { return ms.stageSlot0; }
            if(n == "stage 2" || n == "stage2") { return ms.stageSlot1; }
            if(n == "stage 3" || n == "stage3") { return ms.stageSlot2; }
            if(n == "stage 4" || n == "stage4") { return ms.stageSlot3; }
            if(n == "boost 1" || n == "boost1") { return ms.boostSlot0; }
            if(n == "boost 2" || n == "boost2") { return ms.boostSlot1; }
            if(n == "boost 3" || n == "boost3") { return ms.boostSlot2; }
            if(n == "boost 4" || n == "boost4") { return ms.boostSlot3; }
         }
         catch(e:Error) { }
         return null;
      }

      public static function tasFindEntry(type:String, name:String) : Object
      {
         try
         {
            var want:String = tasLower(tasTrimStr(name));
            if(want == "" || want == "nothing" || want == "none" || want == "empty") { return null; }
            var entries:* = src.reg.Registry.getEntriesOfType(type);
            if(entries == null) { return null; }
            var i:int = 0;
            var best:Object = null;
            while(i < entries.length)
            {
               var e:* = entries[i];
               var en:String = tasLower(String(e.name));
               var eid:String = tasLower(String(e.id));
               if(en == want || eid == want) { return e; }
               if(best == null && (en.indexOf(want) >= 0 || eid.indexOf(want) >= 0)) { best = e; }
               i++;
            }
            return best;
         }
         catch(e:Error) { }
         return null;
      }

      public static function tasParsePlannerText(text:String) : Array
      {
         var out:Array = [];
         var raw:String = "";
         var nl:String = String.fromCharCode(10);
         var cr:String = String.fromCharCode(13);
         var lines:Array = null;
         var i:int = 0;
         var line:String = "";
         var cmd:Object = null;
         if(text == null) { return out; }
         raw = String(text);
         raw = raw.split(cr + nl).join(nl);
         raw = raw.split(cr).join(nl);
         lines = raw.split(nl);
         while(i < lines.length)
         {
            line = tasTrimStr(String(lines[i]));
            if(line != "" && line.charAt(0) != "#")
            {
               cmd = tasParsePlannerLine(line);
               if(cmd != null) { out.push(cmd); }
            }
            i++;
         }
         return out;
      }

      public static function tasParsePlannerLine(line:String) : Object
      {
         var s:String = "";
         var sl:String = "";
         var arrow:int = -1;
         var left:String = "";
         var replace:String = "";
         var tokens:Array = [];
         var cur:String = "";
         var j:int = 0;
         var cc:int = 0;
         var slot:String = "";
         var actionIdx:int = 1;
         var t0:String = "";
         var action:String = "";
         var arg:String = "";
         var k:int = 0;
         var obj:Object = null;
         var dayRest:String = "";
         var dayCfg:Object = null;
         var dayTokens:Array = null;
         var dayToken:String = "";
         var eq:int = -1;
         var di:int = 0;
         var diStart:int = 0;
         var evIdx:int = -1;
         var angleStr:String = "";
         s = tasTrimStr(line);
         if(s == "") { return null; }
         s = s.split("=>").join("->");
         sl = tasLower(s);
         if(sl == "end" || sl == "ready" || sl == "next day" || sl == "nextday" || sl == "end shop" || sl == "done" || sl == "start day")
         {
            obj = {};
            obj.slot = "";
            obj.action = "end";
            obj.item = "";
            obj.replace = "";
            obj.raw = line;
            obj.amount = -1;
            return obj;
         }
         if(sl == "day" || sl.indexOf("day ") == 0)
         {
            obj = {};
            obj.slot = "day";
            obj.action = "day";
            obj.item = "";
            obj.replace = "";
            obj.raw = line;
            obj.amount = -1;
            dayRest = tasTrimStr(s.substring(3));
            if(dayRest != "" && dayRest.charAt(0) == "{")
            {
               dayCfg = tasParseJson(dayRest) as Object;
               if(dayCfg != null)
               {
                  tasApplyDayConfig(obj, dayCfg);
                  return obj;
               }
               obj.error = "bad day json";
               return obj;
            }
            dayCfg = {};
            dayTokens = tasSplitWs(dayRest);
            diStart = 0;
            if(dayTokens.length > 0)
            {
               dayCfg.launcher = dayTokens[0];
               diStart = 1;
               if(dayTokens.length > 1 && String(dayTokens[1]).indexOf("=") < 0)
               {
                  dayCfg.mode = dayTokens[1];
                  diStart = 2;
               }
            }
            di = diStart;
            while(di < dayTokens.length)
            {
               dayToken = String(dayTokens[di]);
               eq = dayToken.indexOf("=");
               if(eq >= 1)
               {
                  if(tasLower(dayToken.substring(0,eq)) == "events")
                  {
                     evIdx = dayRest.indexOf("events=");
                     if(evIdx >= 0)
                     {
                        dayCfg.events = tasParseJson(dayRest.substring(evIdx + 7));
                     }
                  }
                  else
                  {
                     dayCfg[tasLower(dayToken.substring(0,eq))] = dayToken.substring(eq + 1);
                  }
               }
               else if(dayToken == "=" && di > diStart && di + 1 < dayTokens.length)
               {
                  dayCfg[tasLower(String(dayTokens[di - 1]))] = String(dayTokens[di + 1]);
                  di++;
               }
               else if(dayToken.length > 1 && dayToken.charAt(dayToken.length - 1) == "=" && di + 1 < dayTokens.length)
               {
                  dayCfg[tasLower(dayToken.substring(0, dayToken.length - 1))] = String(dayTokens[di + 1]);
                  di++;
               }
               else if(dayToken.charAt(0) == "=" && dayToken.length > 1 && di > diStart)
               {
                  dayCfg[tasLower(String(dayTokens[di - 1]))] = dayToken.substring(1);
               }
               di++;
            }
            tasApplyDayConfig(obj, dayCfg);
            return obj;
         }
         if(sl == "start" || sl.indexOf("start ") == 0)
         {
            obj = {};
            obj.slot = "";
            obj.action = "start";
            obj.item = "";
            obj.replace = "";
            obj.raw = line;
            obj.amount = -1;
            var startRest:String = tasTrimStr(s.substring(5));
            var startTokens:Array = tasSplitWs(startRest);
            obj.startTarget = startTokens.length > 0 ? String(startTokens[0]) : "";
            obj.startSpeed = startTokens.length > 1 ? String(startTokens[startTokens.length - 1]) : "norm";
            obj.startArg = "";
            if(startTokens.length > 2)
            {
               obj.startTarget = String(startTokens[0]);
               obj.startArg = String(startTokens[1]);
               obj.startSpeed = String(startTokens[2]);
            }
            return obj;
         }
         if(sl == "angle" || sl.indexOf("angle ") == 0 || sl == "launch angle" || sl.indexOf("launch angle ") == 0)
         {
            obj = {};
            obj.slot = "launcher";
            obj.action = "angle";
            obj.item = "";
            obj.replace = "";
            obj.raw = line;
            obj.amount = -1;
            if(sl.indexOf("launch angle") == 0)
            {
               angleStr = tasTrimStr(s.substring(12));
            }
            else
            {
               angleStr = tasTrimStr(s.substring(5));
            }
            obj.angle = angleStr;
            return obj;
         }
         if(sl == "start" || sl.indexOf("start ") == 0)
         {
            obj = {};
            obj.slot = "";
            obj.action = "start";
            obj.item = "";
            obj.replace = "";
            obj.raw = line;
            obj.amount = -1;
            var startRest:String = tasTrimStr(s.substring(5));
            var startTokens:Array = tasSplitWs(startRest);
            obj.startTarget = startTokens.length > 0 ? String(startTokens[0]) : "";
            obj.startSpeed = startTokens.length > 1 ? String(startTokens[startTokens.length - 1]) : "norm";
            obj.startArg = "";
            if(startTokens.length > 2)
            {
               obj.startTarget = String(startTokens[0]);
               obj.startArg = String(startTokens[1]);
               obj.startSpeed = String(startTokens[2]);
            }
            return obj;
         }
         arrow = s.indexOf("->");
         left = s;
         if(arrow >= 0)
         {
            left = tasTrimStr(s.substring(0, arrow));
            replace = tasTrimStr(s.substring(arrow + 2, s.length));
         }
         while(j < left.length)
         {
            cc = left.charCodeAt(j);
            if(cc == 32 || cc == 9)
            {
               if(cur != "") { tokens.push(cur); cur = ""; }
            }
            else
            {
               cur += left.charAt(j);
            }
            j++;
         }
         if(cur != "") { tokens.push(cur); }
         if(tokens.length < 2)
         {
            obj = {};
            obj.raw = line;
            obj.error = "bad format";
            return obj;
         }
         slot = String(tokens[0]);
         t0 = tasLower(String(tokens[0]));
         if((t0 == "stage" || t0 == "boost") && tokens.length >= 3)
         {
            slot = String(tokens[0]) + " " + String(tokens[1]);
            actionIdx = 2;
         }
         if(actionIdx >= tokens.length)
         {
            obj = {};
            obj.raw = line;
            obj.error = "missing action";
            return obj;
         }
         action = tasLower(String(tokens[actionIdx]));
         k = actionIdx + 1;
         while(k < tokens.length)
         {
            if(arg != "") { arg += " "; }
            arg += String(tokens[k]);
            k++;
         }
         obj = {};
         obj.slot = slot;
         obj.action = action;
         obj.item = tasTrimStr(arg);
         obj.replace = tasTrimStr(replace);
         obj.raw = line;
         obj.amount = -1;
         return obj;
      }

      public static function tasLoadDayPlanner(data:Object) : Object
      {
         var cmds:Array = [];
         var src:* = data;
         if(src is Object && !(src is Array) && !(src is String))
         {
            var d:Object = src as Object;
            if(d.hasOwnProperty("text")) { src = d.text; }
            else if(d.hasOwnProperty("commands")) { src = d.commands; }
            else if(d.hasOwnProperty("lines")) { src = d.lines; }
            else if(d.hasOwnProperty("planner")) { src = d.planner; }
         }
         if(src is String)
         {
            cmds = tasParsePlannerText(String(src));
         }
         else if(src is Array)
         {
            var arr:Array = src as Array;
            var i2:int = 0;
            while(i2 < arr.length)
            {
               var it:* = arr[i2];
               if(it is String)
               {
                  var pc:Object = tasParsePlannerLine(String(it));
                  if(pc != null) { cmds.push(pc); }
               }
               else if(it is Object)
               {
                  if(it.hasOwnProperty("raw") || it.hasOwnProperty("action") || it.hasOwnProperty("slot"))
                  {
                     if(tasLower(String(it.action)) == "day")
                     {
                        tasApplyDayConfig(it as Object, it as Object);
                     }
                     cmds.push(it);
                  }
                  else if(it.hasOwnProperty("text"))
                  {
                     var pc2:Array = tasParsePlannerText(String(it.text));
                     var j2:int = 0;
                     while(j2 < pc2.length) { cmds.push(pc2[j2]); j2++; }
                  }
               }
               i2++;
            }
         }
         tasPlannerLines = cmds;
         tasPlannerIndex = 0;
         tasPlannerWait = 0;
         tasPlannerError = "";
         tasPlannerLog = [];
         tasPlannerActive = false;
         tasDayActive = false;
         tasTiltDayNoiseOff = false;
         tasPilotReset();
         tasDayFrame = 0;
         tasDayReadyFrame = -1;
         tasDayReady = false;
         tasInputAnchorFrame = -1;
         tasDayEventIndex = 0;
         tasDayRngQueue = [];
         tasPlannerLogMsg("Loaded " + cmds.length + " command(s)");
         var res:Object = {};
         res.ok = true;
         res.count = cmds.length;
         return res;
      }

      public static function tasStartDayPlanner() : void
      {
         tasPlannerIndex = 0;
         tasPlannerWait = 0;
         tasPlannerError = "";
         tasGameStartLogged = false;
         tasDayActive = false;
         tasTiltDayNoiseOff = false;
         tasPilotReset();
         tasDayFrame = 0;
         tasDayReadyFrame = -1;
         tasDayReady = false;
         tasInputAnchorFrame = -1;
         tasDayEventIndex = 0;
         tasDayRngQueue = [];
         tasPlannerActive = tasPlannerLines != null && tasPlannerLines.length > 0;
         tasPlannerLogMsg(tasPlannerActive ? "Started planner" : "Planner empty");
      }

      public static function tasStopDayPlanner() : void
      {
         tasPlannerActive = false;
         tasTiltDayNoiseOff = false;
         tasPilotReset();
         tasPlannerLogMsg("Stopped planner");
      }

      public static function tasStepDayPlanner() : void
      {
         if(!tasDayActive) { tasDayFrame = 0; }
         if(!tasPlannerActive) { return; }
         if(tasPlannerWait > 0) { tasPlannerWait--; return; }
         if(tasPlannerLines == null || tasPlannerIndex >= tasPlannerLines.length)
         {
            tasPlannerActive = false;
            tasTiltDayNoiseOff = false;
         tasPilotReset();
            tasPlannerLogMsg("Planner complete");
            return;
         }
         var cmd:Object = tasPlannerLines[tasPlannerIndex] as Object;
         if(cmd == null) { tasPlannerIndex++; return; }
         if(cmd.hasOwnProperty("error") && String(cmd.error) != "")
         {
            tasPlannerError = String(cmd.error);
            tasPlannerLogMsg("ERROR: " + tasPlannerError);
            tasPlannerActive = false;
            return;
         }
         var ok:Boolean = tasExecPlannerCmd(cmd);
         if(ok)
         {
            tasPlannerLogMsg("OK: " + String(cmd.raw));
            tasPlannerIndex++;
            tasPlannerWait = 1;
         }
         else
         {
            if(tasPlannerWait > 0) { return; }
            var err:String = String(tasPlannerError);
            var el:String = tasLower(err);
            var fatal:Boolean = el.indexOf("unknown") >= 0 || el.indexOf("bad format") >= 0 || el.indexOf("missing") >= 0 || el.indexOf("cannot") >= 0 || el.indexOf("bad slot") >= 0 || el.indexOf("empty slot") >= 0;
            if(fatal)
            {
               tasPlannerError = "Failed: " + String(cmd.raw) + " (" + err + ")";
               tasPlannerLogMsg("ERROR: " + tasPlannerError);
               tasPlannerActive = false;
            }
            else
            {
               // transient failure (transition/shop not ready/exception) - retry seamlessly
               tasPlannerLogMsg("WAIT: " + String(cmd.raw) + (err != "" ? " (" + err + ")" : ""));
               tasPlannerError = "";
               tasPlannerWait = 10;
            }
         }
      }

      public static function tasLogAppliedInput(frame:int, code:int, down:Boolean, source:String) : void
      {
         var rel:int = -1;
         if(tasInputAnchorFrame >= 0) { rel = frame - tasInputAnchorFrame; }
         tasAppliedInputLog.push({frame:frame,rel:rel,code:code,down:down,source:source});
         if(tasAppliedInputLog.length > 256) { tasAppliedInputLog.shift(); }
      }

      public static function tasDayInput(code:int, down:Boolean) : void
      {
         try
         {
            if(down) { src.system.Input.instance.pressVirtualKey(code); }
            else { src.system.Input.instance.releaseVirtualKey(code); }
            tasLogAppliedInput(int(tasFrameCount) + 1, code, down, "day");
         }
         catch(e:Error) { }
      }

      public static function tasPlannerDay(cmd:Object) : Boolean
      {
         var phase:int = 0;
         var rel:int = 0;
         var clicks:int = 0;
         var idx:int = 0;
         var startF:int = 0;
         var hold:int = 1;
         var gap:int = 2;
         var key:int = 90;
         var events:Array = null;
         var ev:Object = null;
         var actual:String = "";
         try
         {
            phase = int(cmd._dayPhase);

            // Phase 0: arm this DAY command (reset per-command state; no stale carryover).
            if(phase == 0)
            {
               cmd._dayPhase = 1;
               cmd._dayClickIndex = 0;
               cmd._dayClickDown = false;
               cmd._dayEventIndex = 0;
               cmd._dayLocalFrame = -1;
               cmd._dayHoldRemaining = 0;
               cmd._dayCompleteFrame = -1;

               tasDayActive = true;
               tasDayFrame = 0;
               tasDayReadyFrame = -1;
               tasDayReady = false;
               tasDayEventIndex = 0;
               tasScheduledInputs = [];
               tasScheduledCursor = 0;
               tasDayScheduledInputs = [];
               tasInputAnchorFrame = -1;

               tasDayLauncher = tasDayNormalize(String(cmd.dayLauncher));
               if(tasDayLauncher == "") { tasDayLauncher = tasDayNormalize(String(cmd.dayRandomLauncher)); }
               tasTiltDayNoiseOff = tasDayIsTiltName(tasDayLauncher);
               tasDayMode = tasLower(String(cmd.dayMode));

               try { src.system.Input.instance.resetEveryCommand(); src.system.Input.instance.forgetKeysDown(); } catch(eR:Error) { }
               if(!cmd._dayRngArmed) { tasDayArmRng(cmd); }
               tasResetLauncherAngleDrive();
               if(cmd.hasOwnProperty("dayAngle") && !isNaN(Number(cmd.dayAngle)))
               {
                  tasSetLauncherAngle(Number(cmd.dayAngle));
                  tasPlannerLogMsg("DAY: launcher angle=" + Number(cmd.dayAngle));
               }
               tasBindLauncherAngleKeys();

               tasPilotResetFlight();
               if(cmd.hasOwnProperty("dayPilot") && cmd.dayPilot != null)
               {
                  try
                  {
                     var _dp:* = cmd.dayPilot;
                     if(_dp is Object) { tasApplyPilotConfig(_dp as Object); }
                     else { tasApplyPilotConfig(tasParsePilotConfig(String(_dp))); }
                  }
                  catch(eP:Error) { }
                  tasPlannerLogMsg("DAY: pilot tilt=" + tasPilotTiltTarget + " enabled=" + tasPilotEnabled + " boostStart=" + tasPilotBoostOnStart + " mask=" + tasPilotBoostMask + " mode=" + tasPilotBoostMode);
               }
               else if(tasPilotConfigured && !tasPilotDisabled)
               {
                  tasPilotEnabled = true;
                  tasPlannerLogMsg("DAY: pilot using stored config tilt=" + tasPilotTiltTarget + " enabled=" + tasPilotEnabled);
               }

               // Apply abort config for this DAY only.
               tasAbortTriggered = false;
               tasAbortRegistered = false;
               tasAbortHolding = false;
               tasAbortRetryDown = false;
               tasAbortPressFrame = -1;
               tasTakeoffFrame = -1;
               tasAbortRegisteredFrame = -1;
               tasAbortLastError = "";
               tasAbortPhase = "";
               tasResultSeen = false;
               tasResultSeenFrame = -1;
               tasDayStatsLogged = false;
               tasDayStats = null;
               tasAbortEnabled = false;
               tasAbortAfter = -1;
               try { src.system.Input.instance.releaseVirtualKey(13); } catch(eRA:Error) { }
               if(cmd.hasOwnProperty("dayAbortEnabled") || cmd.hasOwnProperty("dayAbortAfter"))
               {
                  tasAbortAfter = int(cmd.dayAbortAfter);
                  if(tasAbortAfter < -1) { tasAbortAfter = -1; }
                  tasAbortEnabled = Boolean(cmd.dayAbortEnabled) || (tasAbortAfter >= 0);
                  if(tasAbortAfter < 0) { tasAbortEnabled = false; }
                  tasPlannerLogMsg("DAY: abort enabled=" + tasAbortEnabled + " after=" + tasAbortAfter);
               }

               tasPlannerLogMsg("DAY: armed launcher=" + tasDayLauncher + " mode=" + tasDayMode + " rng=" + tasDayRngQueue.length + " clicks=" + int(cmd.dayClicks) + " hold=" + int(cmd.dayHold) + " gap=" + int(cmd.dayGap) + " offset=" + int(cmd.dayOffset) + " key=" + int(cmd.dayKey));
               tasPlannerWait = 1;
               return false;
            }

            // Phase 1: wait until launcher is ready and controllable.
            if(phase == 1)
            {
               if(!tasDayReadyCondition())
               {
                  tasDayFrame = 0;
                  tasPlannerWait = 1;
                  return false;
               }
               actual = tasDayActiveLauncher();
               cmd._dayLocalFrame = 0;
               cmd._dayClickIndex = 0;
               cmd._dayClickDown = false;
               cmd._dayHoldRemaining = 0;
               tasDayReady = true;
               tasDayReadyFrame = int(tasFrameCount);
               tasInputAnchorFrame = tasDayReadyFrame;
               tasDayFrame = 0;
               tasResetLauncherAngleDrive();
               tasBindLauncherAngleKeys();
               // Clear stray inputs before scripted launch.
               try { src.system.Input.instance.resetEveryCommand(); src.system.Input.instance.forgetKeysDown(); } catch(eRC:Error) { }
               tasPlannerLogMsg("DAY: ready=" + actual + " launcher=" + tasDayLauncher + " frame=" + tasDayReadyFrame);
               cmd._dayPhase = 2;
               tasPlannerWait = 1;
               return false;
            }

            if(phase != 2) { return false; }

            // Local frame counter for this DAY command only. 0 = first active launcher frame.
            rel = int(cmd._dayLocalFrame);
            if(rel < 0) { rel = 0; cmd._dayLocalFrame = 0; }
            tasDayFrame = rel;

            if(tasDayMode == "none")
            {
               tasDayActive = false; tasDayReady = false; tasDayFrame = 0; tasDayReadyFrame = -1; tasInputAnchorFrame = -1;
               tasPlannerLogMsg("DAY: complete no-input launcher=" + tasDayLauncher + " frame=" + rel);
               return true;
            }

            if(tasDayMode == "click")
            {
               clicks = int(cmd.dayClicks);
               if(clicks <= 0)
               {
                  tasDayActive = false; tasDayReady = false; tasDayFrame = 0; tasDayReadyFrame = -1; tasInputAnchorFrame = -1;
                  tasPlannerLogMsg("DAY: complete zero-click launcher=" + tasDayLauncher + " frame=" + rel);
                  return true;
               }
               hold = int(cmd.dayHold); if(hold < 1) { hold = 1; }
               gap = int(cmd.dayGap); if(gap < hold + 1) { gap = hold + 1; }
               key = int(cmd.dayKey); if(key < -3 || key > 255) { key = 90; }
               idx = int(cmd._dayClickIndex);

               // If currently holding, keep holding until holdRemaining hits 0, then release.
               if(Boolean(cmd._dayClickDown))
               {
                  if(int(cmd._dayHoldRemaining) > 1)
                  {
                     cmd._dayHoldRemaining = int(cmd._dayHoldRemaining) - 1;
                     // keep key down (real input state)
                     try { src.system.Input.instance.pressVirtualKey(key); } catch(eKH:Error) { }
                     cmd._dayLocalFrame = rel + 1;
                     tasPlannerWait = 1;
                     return false;
                  }
                  // release on this frame
                  tasDayInput(key,false);
                  cmd._dayClickDown = false;
                  cmd._dayHoldRemaining = 0;
                  idx++;
                  cmd._dayClickIndex = idx;
                  tasPlannerLogMsg("DAY: click up " + idx + "/" + clicks + " frame=" + rel + " key=" + key);
                  if(idx >= clicks)
                  {
                     try { src.system.Input.instance.resetEveryCommand(); src.system.Input.instance.forgetKeysDown(); } catch(eC:Error) { }
                     tasDayActive = false; tasDayReady = false; tasDayFrame = 0; tasDayReadyFrame = -1; tasInputAnchorFrame = -1;
                     tasPlannerLogMsg("DAY: complete clicks=" + clicks + " launcher=" + tasDayLauncher + " frame=" + rel);
                     return true;
                  }
                  cmd._dayLocalFrame = rel + 1;
                  tasPlannerWait = 1;
                  return false;
               }

               // Not currently holding: start next click when we reach its offset.
               if(idx < clicks)
               {
                  startF = int(cmd.dayOffset) + idx * gap;
                  if(rel < startF)
                  {
                     // wait for offset
                     cmd._dayLocalFrame = rel + 1;
                     tasPlannerWait = 1;
                     return false;
                  }
                  // press now (start of hold)
                  tasDayInput(key,true);
                  cmd._dayClickDown = true;
                  cmd._dayHoldRemaining = hold;
                  tasPlannerLogMsg("DAY: click down " + (idx + 1) + "/" + clicks + " frame=" + rel + " key=" + key + " hold=" + hold);
                  cmd._dayLocalFrame = rel + 1;
                  tasPlannerWait = 1;
                  return false;
               }

               try { src.system.Input.instance.resetEveryCommand(); src.system.Input.instance.forgetKeysDown(); } catch(eC3:Error) { }
               tasDayActive = false; tasDayReady = false; tasDayFrame = 0; tasDayReadyFrame = -1; tasInputAnchorFrame = -1;
               return true;
            }

            if(tasDayMode == "special")
            {
               events = cmd.dayEvents as Array;
               if(events == null) { tasPlannerError = "DAY missing events"; return false; }
               while(tasDayEventIndex < events.length)
               {
                  ev = events[tasDayEventIndex] as Object;
                  if(ev == null || int(ev.frame) > rel) { break; }
                  key = tasDayVirtualKey(ev);
                  if(tasLower(String(ev.type)) == "up")
                  {
                     tasDayInput(key,false);
                     tasPlannerLogMsg("DAY: event up frame=" + rel + " key=" + key);
                  }
                  else
                  {
                     tasDayInput(key,true);
                     tasPlannerLogMsg("DAY: event down frame=" + rel + " key=" + key);
                  }
                  tasDayEventIndex++;
               }
               if(tasDayEventIndex >= events.length)
               {
                  try { src.system.Input.instance.resetEveryCommand(); src.system.Input.instance.forgetKeysDown(); } catch(eS:Error) { }
                  tasDayActive = false; tasDayReady = false; tasDayFrame = 0; tasDayReadyFrame = -1; tasInputAnchorFrame = -1;
                  tasPlannerLogMsg("DAY: complete events=" + events.length + " launcher=" + tasDayLauncher + " frame=" + rel);
                  return true;
               }
               cmd._dayLocalFrame = rel + 1;
               tasPlannerWait = 1;
               return false;
            }

            tasPlannerError = "DAY unknown mode: " + tasDayMode;
            return false;
         }
         catch(e:Error)
         {
            tasPlannerError = "DAY exception: " + String(e.message);
            return false;
         }
      }

      public static function tasPlannerStart(cmd:Object) : Boolean
      {
         var target:String = tasLower(tasTrimStr(String(cmd.startTarget)));
         var speed:String = tasLower(tasTrimStr(String(cmd.startSpeed)));
         var arg:String = tasLower(tasTrimStr(String(cmd.startArg)));
         var slotIdx:int = -1;
         var mode:String = "";
         var goal:int = 200000;
         var i:int = 0;
         var phase:int = int(cmd._startPhase);
         var cs:* = null;
         var pl:* = null;
         var ci:int = 0;
         if(target == "") { tasPlannerError = "START missing target"; return false; }
         if(target == "slot") { target = arg; }
         if(target.indexOf("slot") == 0 && target.length > 4) { slotIdx = int(target.substring(4)) - 1; }
         else if(target.length == 1 && target.charCodeAt(0) >= 49 && target.charCodeAt(0) <= 54) { slotIdx = int(target) - 1; }
         if(speed != "" && phase == 0)
         {
            var sm:String = tasLower(tasTrimStr(speed));
            if(sm == "fast" || sm == "ff" || sm == "fastforward" || sm == "turbo") { tasRequestedSpeedMode = "fast"; }
            else if(sm == "slow" || sm == "slowmo" || sm == "slomo") { tasRequestedSpeedMode = "slow"; }
            else { tasRequestedSpeedMode = "normal"; }
            tasPlannerLogMsg("START: speed=" + tasRequestedSpeedMode);
            // Apply using the game's real fast-forward/slow-motion toggle (F/G) for identical behavior.
            try {
               if(_instance != null) {
                  if(tasRequestedSpeedMode == "fast") {
                     if(_instance._deltaTurboMult < 1) { try { src.system.Input.slowMotion.signalCommandDown.dispatch(); } catch(eSmOff:Error) { } }
                     if(_instance._deltaTurboMult <= 1) { try { src.system.Input.fastForward.signalCommandDown.dispatch(); } catch(eFf:Error) { } }
                  } else if(tasRequestedSpeedMode == "slow") {
                     if(_instance._deltaTurboMult > 1) { try { src.system.Input.fastForward.signalCommandDown.dispatch(); } catch(eFfOff:Error) { } }
                     if(_instance._deltaTurboMult >= 1) { try { src.system.Input.slowMotion.signalCommandDown.dispatch(); } catch(eSm:Error) { } }
                  } else {
                     if(_instance._deltaTurboMult > 1) { try { src.system.Input.fastForward.signalCommandDown.dispatch(); } catch(eFfN:Error) { } }
                     if(_instance._deltaTurboMult < 1) { try { src.system.Input.slowMotion.signalCommandDown.dispatch(); } catch(eSmN:Error) { } }
                  }
               }
            } catch(eSpd:Error) { tasPlannerLogMsg("START: speed apply failed " + eSpd.message); }
         }
         if(target == "story" || target == "200k" || target == "200000") { mode = "Story Mode"; goal = 200000; }
         else if(target == "1m" || target == "1000000") { mode = "Story Mode"; goal = 1000000; }
         else if(target == "4m" || target == "4000000") { mode = "Story Mode"; goal = 4000000; }
         else if(target == "40m" || target == "40000000") { mode = "Story Mode"; goal = 40000000; }
         else if(target == "classic" || target == "classicmode") { mode = "Classic Mode"; }
         else if(target == "payload" || target == "payloadmode") { mode = "Payload Mode"; }
         else if(target == "sandbox") { mode = "Sandbox"; }
         else if(slotIdx >= 0) { mode = "Story Mode"; goal = 200000; }
         else { var goalNum:int = int(target); if(goalNum > 6) { mode = "Story Mode"; goal = goalNum; } else { tasPlannerError = "START unknown target: " + String(cmd.startTarget); return false; } }
         try
         {
            if(phase == 0)
            {
               if(ProfileState.instance == null) { tasPlannerWait = 1; return false; }
               if(slotIdx < 0)
               {
                  slotIdx = 0; i = 0;
                  while(i < ProfileState.instance.saveSlots.length) { var sl:* = ProfileState.instance.saveSlots[i]; if(sl != null && String(sl.gameMode) == "Empty") { slotIdx = i; break; } i++; }
               }
               if(slotIdx < 0 || slotIdx >= ProfileState.instance.saveSlots.length) { tasPlannerError = "START bad slot"; return false; }
               tasDayActive = false; tasDayReady = false; tasDayReadyFrame = -1; tasDayFrame = 0; tasInputAnchorFrame = -1; tasDayEventIndex = 0;
               tasScheduledInputs = []; tasScheduledCursor = 0; tasDayScheduledInputs = []; tasAppliedInputLog = [];
               try { src.system.Input.instance.resetEveryCommand(); src.system.Input.instance.forgetKeysDown(); } catch(eRI:Error) { }
               // Set up new save (harness auto-reloads SWF for repeat-safe START runs).
               // Speedrun order: go directly to intro/shop without loadState() menu bounce.
               ProfileState.instance.saveSlots[slotIdx] = src.system.GameState.getDebugInstance();
               ProfileState.instance.saveSlots[slotIdx].gameMode = mode;
               ProfileState.instance.saveSlots[slotIdx].storyModeSpaceLevel = goal;
               try { ProfileState.instance.currentSaveSlotIndex = slotIdx; } catch(eSS0:Error) { }
               try { ProfileState.instance.currentGameState = ProfileState.instance.saveSlots[slotIdx]; } catch(eSS1:Error) { }
               try { ProfileState.instance.stats.totalGamesStarted += 1; } catch(eS:Error) { }
               if(mode == "Story Mode")
               {
                  try { src.gui.Cutscene.playNewGameIntro(); } catch(eC:Error) {
                     try { ProfileState.instance.loadState(ProfileState.instance.saveSlots[slotIdx]); src.gui.Cutscene.playNewGameIntro(); } catch(eC2:Error) { }
                  }
               }
               else
               {
                  try { ProfileState.instance.loadState(ProfileState.instance.saveSlots[slotIdx]); } catch(eLS0:Error) { }
                  try { src.ScreenManager.loadShop(); } catch(eLS:Error) { }
               }
               cmd._startPhase = 1; cmd._startCutsceneSeen = false; cmd._startCutsceneFrame = -1; cmd._startSkipSent = false; cmd._startSkipFrame = -1; cmd._startSettle = 0; cmd._startForcedShop = false;
               tasPlannerLogMsg("START: new save mode=" + mode + " goal=" + goal + " slot=" + (slotIdx + 1));
               tasPlannerWait = 1; return false;
            }
            cs = null;
            try { pl = Main.mainLayer; if(pl != null) { ci = 0; while(ci < pl.numChildren) { var child:* = pl.getChildAt(ci); if(child is src.gui.Cutscene) { cs = child; break; } ci++; } } } catch(eScan:Error) { cs = null; }
            if(cs == null)
            {
               try { pl = Main.parentLayer; if(pl != null) { ci = 0; while(ci < pl.numChildren) { var child2:* = pl.getChildAt(ci); if(child2 is src.gui.Cutscene) { cs = child2; break; } ci++; } } } catch(eScan2:Error) { cs = null; }
            }
            if(cs != null && cs.stage != null)
            {
               if(!Boolean(cmd._startCutsceneSeen)) {
                  cmd._startCutsceneSeen = true; cmd._startCutsceneFrame = int(tasFrameCount);
                  if(tasAttemptActive && tasAttemptStartFrame < 0) { tasAttemptStartFrame = int(tasFrameCount); tasAttemptStartMs = Number(getTimer()); tasAttemptLog.push({frame:int(tasFrameCount), rel:0, ms:0, text:"first cutscene begins"}); }
                  tasPlannerLogMsg("START: cutscene began frame=" + tasFrameCount);
               }
               if(!Boolean(cmd._startSkipSent) && int(tasFrameCount) >= int(cmd._startCutsceneFrame))
               {
                  var escSent:Boolean = false;
                  try { src.system.Input.instance.onKeyPressed(27); src.system.Input.instance.onKeyReleased(27); escSent = true; } catch(eK1:Error) { }
                  if(!escSent) { try { src.system.Input.instance.pressVirtualKey(27); src.system.Input.instance.releaseVirtualKey(27); escSent = true; } catch(eK1b:Error) { } }
                  try {
                     if(Main.mainStage != null) {
                        Main.mainStage.dispatchEvent(new flash.events.KeyboardEvent(flash.events.KeyboardEvent.KEY_DOWN, true, true, 0, 27));
                        Main.mainStage.dispatchEvent(new flash.events.KeyboardEvent(flash.events.KeyboardEvent.KEY_UP, true, true, 0, 27));
                        escSent = true;
                     }
                  } catch(eK3:Error) { }
                  try { if(src.system.Input.esc != null) { src.system.Input.esc.signalCommandDown.dispatch(); escSent = true; } } catch(eK4:Error) { }
                  tasLogAppliedInput(int(tasFrameCount) + 1, 27, true, "start_cutscene");
                  tasLogAppliedInput(int(tasFrameCount) + 1, 27, false, "start_cutscene");
                  cmd._startSkipSent = true;
                  cmd._startSkipFrame = int(tasFrameCount);
                  cmd._startSettle = 0;
                  tasPlannerLogMsg("START: sent cutscene skip input (Esc) frame=" + tasFrameCount + " ok=" + escSent);
               }
               // Fallback if skip input didn't take (should be rare).
               if(Boolean(cmd._startSkipSent) && int(tasFrameCount) > int(cmd._startSkipFrame) + 60)
               {
                  try { cs.endCutscene(); tasPlannerLogMsg("START: fallback endCutscene frame=" + tasFrameCount); } catch(eEnd:Error) { }
                  cmd._startSkipFrame = int(tasFrameCount); // avoid spamming
               }
               // If shop is already ready (even if cutscene object lingers), continue.
               if(Boolean(cmd._startSkipSent) && !src.shop.ShopEngine.instanceIsNull)
               {
                  cmd._startSettle = int(cmd._startSettle) + 1;
                  if(int(cmd._startSettle) >= 2)
                  {
                     tasInputAnchorFrame = -1; tasDayFrame = 0; tasDayReadyFrame = -1; tasDayReady = false;
                     tasPlannerLogMsg("START: ready (shop loaded)");
                     return true;
                  }
                  tasPlannerWait = 1; return false;
               }
               tasPlannerWait = 1; return false;
            }
            // cutscene gone (skipped or ended). Wait for shop to be ready.
            if(Boolean(cmd._startSkipSent) || Boolean(cmd._startCutsceneSeen))
            {
               if(!src.shop.ShopEngine.instanceIsNull)
               {
                  cmd._startSettle = int(cmd._startSettle) + 1;
                  if(int(cmd._startSettle) < 2) { tasPlannerWait = 1; return false; }
                  tasInputAnchorFrame = -1; tasDayFrame = 0; tasDayReadyFrame = -1; tasDayReady = false;
                  tasPlannerLogMsg("START: ready");
                  return true;
               }
               // cutscene gone but shop not ready yet (transition/loading) - keep waiting
               cmd._startSettle = int(cmd._startSettle) + 1;
               if(int(cmd._startSettle) % 120 == 1)
               {
                  tasPlannerLogMsg("START: waiting shop settle=" + int(cmd._startSettle));
               }
               // If we somehow ended up back at title/menu with no shop, force load shop.
               if(int(cmd._startSettle) > 60 && src.shop.ShopEngine.instanceIsNull)
               {
                  var hasMenu:Boolean = false;
                  try {
                     var ml2:* = Main.mainLayer;
                     if(ml2 != null) {
                        var mi:int = 0;
                        while(mi < ml2.numChildren) {
                           var mc:* = ml2.getChildAt(mi);
                           if(mc is src.gui.MainMenuController || mc is src.gui.MainMenu) { hasMenu = true; break; }
                           mi++;
                        }
                     }
                  } catch(eMM:Error) { }
                  if(hasMenu && !Boolean(cmd._startForcedShop))
                  {
                     cmd._startForcedShop = true;
                     try { src.ScreenManager.loadShop(); tasPlannerLogMsg("START: forced loadShop (menu detected)"); } catch(eFS:Error) { tasPlannerLogMsg("START: forced loadShop failed " + eFS.message); }
                  }
               }
               tasPlannerWait = 1;
               return false;
            }
            // No cutscene seen (non-story mode or missed). Wait for shop, recover if stuck on menu.
            if(!src.shop.ShopEngine.instanceIsNull)
            {
               tasInputAnchorFrame = -1; tasDayFrame = 0; tasDayReadyFrame = -1; tasDayReady = false;
               tasPlannerLogMsg("START: ready");
               return true;
            }
            cmd._startSettle = int(cmd._startSettle) + 1;
            if(int(cmd._startSettle) % 120 == 1) { tasPlannerLogMsg("START: waiting shop (fallback) settle=" + int(cmd._startSettle)); }
            if(int(cmd._startSettle) > 60)
            {
               var hasMenu2:Boolean = false;
               try {
                  var ml3:* = Main.mainLayer;
                  if(ml3 != null) {
                     var mi2:int = 0;
                     while(mi2 < ml3.numChildren) {
                        var mc2:* = ml3.getChildAt(mi2);
                        if(mc2 is src.gui.MainMenuController || mc2 is src.gui.MainMenu) { hasMenu2 = true; break; }
                        mi2++;
                     }
                  }
               } catch(eMM2:Error) { }
               if(hasMenu2 && !Boolean(cmd._startForcedShop2))
               {
                  cmd._startForcedShop2 = true;
                  try { src.ScreenManager.loadShop(); tasPlannerLogMsg("START: forced loadShop (fallback menu detected)"); } catch(eFS2:Error) { tasPlannerLogMsg("START: forced loadShop failed " + eFS2.message); }
               }
            }
            tasPlannerWait = 1;
            return false;
         }
         catch(eNew:Error) { tasPlannerError = "START failed: " + String(eNew.message); return false; }
      }

      public static function tasExecPlannerCmd(cmd:Object) : Boolean
      {
         var se:* = null;
         var slot:Object = null;
         var action:String = "";
         try
         {
            action = tasLower(String(cmd.action));
            if(action == "end" || action == "ready" || action == "nextday" || action == "next day" || action == "done")
            {
               return tasPlannerEndShop(null, cmd);
            }
            if(action == "angle" || action == "setangle" || action == "launchangle")
            {
               tasSetLauncherAngle(cmd.angle);
               tasPlannerLogMsg("ANGLE: " + String(cmd.angle));
               return true;
            }
             if(action == "pilot" || action == "piloting")
             {
                tasApplyPilotConfig(cmd);
                tasPlannerLogMsg("PILOT: " + String(cmd.raw));
                return true;
             }
            if(action == "day") { return tasPlannerDay(cmd); }
            if(action == "start") { return tasPlannerStart(cmd); }
            if(src.shop.ShopEngine.instanceIsNull) { tasPlannerWait = 1; return false; }
            se = src.shop.ShopEngine.instance;
            if(se == null || se.mainScreen == null || se.mainScreen.stage == null) { tasPlannerWait = 1; return false; }
            slot = tasResolveSlot(String(cmd.slot));
            if(slot == null) { tasPlannerError = "Unknown slot: " + String(cmd.slot); return false; }
            if(action == "buy") { return tasPlannerBuy(se, slot, cmd); }
            if(action == "sell") { return tasPlannerSell(se, slot, cmd); }
            if(action == "upgrade") { return tasPlannerUpgrade(se, slot, cmd); }
            if(action == "downgrade") { return tasPlannerDowngrade(se, slot, cmd); }
            tasPlannerError = "Unknown action: " + action;
            return false;
         }
         catch(e:Error)
         {
            tasPlannerError = "Exception: " + String(e.message);
            return false;
         }
      }

      public static function tasPlannerEndShop(se:*, cmd:Object) : Boolean
      {
         var phase:int = 0;
         var mode:String = "";
         var sps:* = null;
         var transitionChildren:int = -1;
         var callStart:int = 0;
         var nextDayCmd:* = null;
         try
         {
            phase = int(cmd._endPhase);
            if(phase == 0)
            {
               try { src.audio.Sfx.playMediumClick(); } catch(eS:Error) { }
               try { mode = String(src.system.ProfileState.instance.currentGameState.gameMode); } catch(eM:Error) { mode = ""; }
               cmd._endMode = mode;
               if(mode == "Sandbox")
               {
                  src.gui.Transition.transitionTo(src.ScreenManager.unloadShop,src.ScreenManager.loadGameSandboxMode);
               }
               else if(mode == "Payload Mode")
               {
                  src.gui.Transition.transitionTo(src.ScreenManager.unloadShop,src.ScreenManager.loadPayloadScreen);
               }
               else if(mode == "Classic Mode")
               {
                  src.gui.Transition.transitionTo(src.ScreenManager.unloadShop,src.ScreenManager.loadClassicScreen);
               }
               else
               {
                  src.gui.Transition.transitionTo(src.ScreenManager.unloadShop,src.ScreenManager.loadStoryProgressScreen);
               }
               cmd._endStartMs = getTimer();
               cmd._endPhase = 1;
               tasPlannerWait = 2;
               tasPlannerQuietFrames = 12;
               if(tasPlannerIndex + 1 < tasPlannerLines.length)
               {
                  nextDayCmd = tasPlannerLines[tasPlannerIndex + 1];
                  tasTiltDayNoiseOff = false;
                  if(nextDayCmd != null && String(nextDayCmd.action) == "day")
                  {
                     tasDayArmRng(nextDayCmd as Object);
                     tasTiltDayNoiseOff = tasDayCmdIsTilt(nextDayCmd as Object);
                     if(nextDayCmd.hasOwnProperty("dayAngle") && !isNaN(Number(nextDayCmd.dayAngle)))
                     {
                        tasSetLauncherAngle(Number(nextDayCmd.dayAngle));
                     }
                  }
               }
               tasPlannerLogMsg("END: shop ready -> " + mode + " ms=" + getTimer());
               return false;
            }
            if(phase == 1)
            {
               mode = String(cmd._endMode);
               if(mode == "Sandbox")
               {
                  cmd._endPhase = 2;
                  tasPlannerWait = 2;
                  return false;
               }
               transitionChildren = -1;
               try { transitionChildren = transitionLayer.numChildren; } catch(eTL:Error) { transitionChildren = -1; }
               if(transitionLayer.contains(src.gui.Transition.instance))
               {
                  if(!cmd.hasOwnProperty("_endWaitLogged"))
                  {
                     cmd._endWaitLogged = true;
                     tasPlannerLogMsg("END: waiting transition children=" + transitionChildren + " ms=" + getTimer());
                  }
                  tasPlannerWait = 1;
                  return false;
               }
               if(cmd.hasOwnProperty("_endWaitLogged"))
               {
                  cmd._endWaitLogged = false;
                  tasPlannerLogMsg("END: transition idle ms=" + getTimer() + " elapsed=" + (getTimer() - int(cmd._endStartMs)));
               }
               try { sps = src.gui.progress.StoryProgressScreen.instance; } catch(eI:Error) { sps = null; }
               if(sps == null || sps.btnScreen == null || sps.stage == null || sps.parent == null)
               {
                  tasPlannerWait = 2;
                  return false;
               }
               if(!cmd.hasOwnProperty("_endSettleFrames")) { cmd._endSettleFrames = 3; }
               if(int(cmd._endSettleFrames) > 0)
               {
                  cmd._endSettleFrames = int(cmd._endSettleFrames) - 1;
                  tasPlannerWait = 1;
                  return false;
               }
               callStart = getTimer();
               tasPlannerLogMsg("END: takeoff call start ms=" + callStart);
               sps.btnScreen.onTakeoff2();
               tasPlannerLogMsg("END: takeoff call end ms=" + getTimer() + " delta=" + (getTimer() - callStart));
               cmd._endPhase = 2;
               tasPlannerWait = 2;
               tasPlannerQuietFrames = 12;
               tasPlannerLogMsg("END: takeoff");
               return false;
            }
            return true;
         }
         catch(e:Error)
         {
            tasPlannerError = "END failed: " + String(e.message);
            return false;
         }
      }

      public static function tasPlannerBuy(se:*, slot:Object, cmd:Object) : Boolean
      {
         var itemName:String = "";
         var type:String = "";
         var entry:Object = null;
         var curId:String = "";
         var wantId:String = "";
         var cost:Number = 0;
         var cash:Number = 0;
         se.mainScreen.selectedSlot = slot;
         itemName = tasTrimStr(String(cmd.item));
         try { type = String(slot.getItem().type); } catch(e0:Error) { type = ""; }
         entry = tasFindEntry(type, itemName);
         if(entry == null) { tasPlannerError = "Item not found: " + itemName; return false; }
         try { curId = tasLower(String(slot.getItem().id)); } catch(eCid:Error) { curId = ""; }
         try { wantId = tasLower(String(entry.id)); } catch(eWid:Error) { wantId = ""; }
         if(wantId != "" && curId == wantId)
         {
            if(!cmd.hasOwnProperty("_buyConfirmed")) { cmd._buyConfirmed = true; tasPlannerWait = 1; return false; }
            return true;
         }
         if(!cmd.hasOwnProperty("_buyReady"))
         {
            try { src.shop.ShopEngine.gotoBuyBar(slot.getItem()); } catch(e1:Error) { }
            cmd._buyReady = true;
            cmd._buyWaitFrames = 0;
            tasPlannerWait = 1;
            return false;
         }
         if(!se.buyBar.shown)
         {
            try { src.shop.ShopEngine.gotoBuyBar(slot.getItem()); } catch(e1:Error) { }
            tasPlannerWait = 1;
            return false;
         }
         try { cost = Number(entry.statCost.valueAt(0)) - Number(slot.getItem().totalCostAtCurrentLevel); } catch(eCost:Error) { cost = 0; }
         try { cash = Number(ProfileState.instance.currentGameState.cash.value); } catch(eCash:Error) { cash = 0; }
         if(cash < cost)
         {
            cmd._buyWaitFrames = int(cmd._buyWaitFrames) + 1;
            if(int(cmd._buyWaitFrames) > 120)
            {
               tasPlannerError = "Cannot buy (not affordable): " + itemName + " cost=" + cost + " cash=" + cash;
               return false;
            }
            tasPlannerWait = 1;
            return false;
         }
         cmd._buyAttempts = int(cmd._buyAttempts) + 1;
         se.buyItem(entry, false);
         if(int(cmd._buyAttempts) > 30)
         {
            tasPlannerError = "Cannot buy (failed to apply): " + itemName;
            return false;
         }
         // Confirm on next tick (cash/UI may settle).
         tasPlannerWait = 1;
         return false;
      }

      public static function tasPlannerSell(se:*, slot:Object, cmd:Object) : Boolean
      {
         var replace:String = "";
         var rl:String = "";
         se.mainScreen.selectedSlot = slot;
         replace = tasTrimStr(String(cmd.replace));
         rl = tasLower(replace);
         if(replace == "" || rl == "nothing" || rl == "none" || rl == "empty")
         {
            if(!cmd.hasOwnProperty("_sellDone"))
            {
               src.shop.ShopEngine.directlySellItemInSlot(slot);
               cmd._sellDone = true;
               tasPlannerWait = 1;
               return false;
            }
            return true;
         }
         if(!se.upgradeBar.shown)
         {
            try { src.shop.ShopEngine.gotoUpgradeBar(slot.getItem()); } catch(e1:Error) { }
            tasPlannerWait = 1;
            return false;
         }
         se.startItemSale();
         cmd.action = "buy";
         cmd.item = replace;
         cmd.replace = "";
         tasPlannerIndex--;
         return true;
      }

      public static function tasPlannerUpgrade(se:*, slot:Object, cmd:Object) : Boolean
      {
         var amtStr:String = "";
         var amount:int = -1;
         var i:int = 0;
         se.mainScreen.selectedSlot = slot;
         if(slot.isEmpty) { tasPlannerError = "Cannot upgrade empty"; return false; }
         if(!se.upgradeBar.shown)
         {
            try { src.shop.ShopEngine.gotoUpgradeBar(slot.getItem()); } catch(e1:Error) { }
            tasPlannerWait = 1;
            return false;
         }
         amtStr = tasLower(tasTrimStr(String(cmd.item)));
         amount = int(cmd.amount);
         if(amount < 0)
         {
            if(amtStr == "" || amtStr == "max" || amtStr == "full" || amtStr == "all") { amount = 999; }
            else { amount = int(amtStr); if(amount <= 0) { amount = 1; } }
         }
         if(amount >= 999)
         {
            try { src.system.Input.instance.onKeyPressed(16); } catch(eS1:Error) { }
            try { src.shop.ShopEngine.upgradeItem(slot); } catch(eU:Error) { }
            try { src.system.Input.instance.onKeyReleased(16); } catch(eS2:Error) { }
            if(!slot.getItem().isMaxed)
            {
               var k:int = 0;
               while(k < 200 && !slot.getItem().isMaxed)
               {
                  src.shop.ShopEngine.upgradeItem(slot);
                  k++;
               }
            }
            return true;
         }
         while(i < amount && !slot.getItem().isMaxed)
         {
            src.shop.ShopEngine.upgradeItem(slot);
            i++;
            if(i >= 50) { break; }
         }
         if(!slot.getItem().isMaxed && i < amount)
         {
            cmd.amount = amount - i;
            tasPlannerIndex--;
            tasPlannerWait = 1;
            return true;
         }
         return true;
      }

      public static function tasPlannerDowngrade(se:*, slot:Object, cmd:Object) : Boolean
      {
         var amtStr:String = "";
         var amount:int = -1;
         var i:int = 0;
         se.mainScreen.selectedSlot = slot;
         if(slot.isEmpty) { tasPlannerError = "Cannot downgrade empty"; return false; }
         if(!se.upgradeBar.shown)
         {
            try { src.shop.ShopEngine.gotoUpgradeBar(slot.getItem()); } catch(e1:Error) { }
            tasPlannerWait = 1;
            return false;
         }
         amtStr = tasLower(tasTrimStr(String(cmd.item)));
         amount = int(cmd.amount);
         if(amount < 0)
         {
            if(amtStr == "" || amtStr == "max" || amtStr == "full" || amtStr == "all" || amtStr == "0") { amount = 999; }
            else { amount = int(amtStr); if(amount <= 0) { amount = 1; } }
         }
         while(i < amount && slot.getItem().level > 0)
         {
            src.shop.ShopEngine.downgradeItem(slot);
            i++;
            if(i >= 50) { break; }
         }
         if(slot.getItem().level > 0 && i < amount)
         {
            cmd.amount = amount - i;
            tasPlannerIndex--;
            tasPlannerWait = 1;
            return true;
         }
         return true;
      }

public static function tasApplyProfileDefaults() : void
      {
         try
         {
            var ps:* = src.system.ProfileState.instance;
            if(ps == null)
            {
               return;
            }
            ps.tutorialBuyLauncher = true;
            ps.tutorialBuyUpgrade = true;
            ps.tutorialStages = true;
            ps.tutorialBoosts = true;
            ps.tutorialBodies = true;
            ps.tutorialBonusShop = true;
            ps.tutorialCustomization = true;
            ps.tutorialHUD = true;
            ps.tutorialMusic = true;
            ps.tutorialClassicHud = true;
            ps.tutorialSandbox = true;
            ps.tutorialPowers = true;
            ps.tutorialPowers2 = true;
            ps.modeUnlockedPayload = true;
            ps.modeUnlockedClassic = true;
            ps.modeUnlockedSandbox = true;
            var lowLagOk:Boolean = true;
            try
            {
               ps.optionQuality = "low";
               ps.optionAntialiasing = "Off";
               ps.optionFallingObjects = "Off";
               ps.optionSmoke = "Off";
               ps.optionClouds = "Off";
               ps.optionPauseOnFocusLost = "Off";
               ps.optionDeltaTime = "Off";
               ps.optionShopAnimation = "Off";
               ps.optionEnableShopAnim = false;
               ps.optionEnableTransition = false;
               ps.fullscreenMode = "0.7x";
               ps.fullscreenAtLaunch = false;
               ps.ultraLowQuality = true;
               lowLagOk = true;
            }
            catch(eLag:Error)
            {
               lowLagOk = false;
            }
            try { applyRenderQuality(ps); } catch(eRender:Error) { }
            try { src.system.Metrics.enabled = false; } catch(eMetrics:Error) { }
            if(lowLagOk) { tasLowLagDefaultsApplied = true; }
            try
            {
               var prevCheater:int = int(ps.medals.cheater);
               ps.medals.haveAllMedalsUnlocked();
               ps.medals.cheater = prevCheater;
            }
            catch(eM:Error)
            {
               try { if(int(ps.medals.cashTotal) < 4) { ps.medals.cashTotal = 4; } } catch(eM2:Error) { }
            }
            tasProfileDefaultsApplied = true;
         }
         catch(e:Error)
         {
         }
      }

      public static function tasApplyProfileSetup() : void
      {
         tasLauncherAngleKeysBound = false;
         tasApplyProfileDefaults();
         try
         {
            var ps:* = src.system.ProfileState.instance;
            if(ps == null)
            {
               return;
            }
            if(tasUnlockAllItems)
            {
               var keys:Array = ["balloonArray","balloonBoost","bazooka","beerKeg","bigBertha","captainSupporter","cashDrive","catapult","dodoBody","dubstepDrive","elFuego","extraFuel","extraItems","hedgehog","kickstarter","ltf2","moneyTurbine","monsterTruck","multiJump","negativeMass","omegaBalloon","omegaBoosters","omegaBrick","omegaCoil","omegaPenguin","omegaRocket","omegaShuttle","orbital","potatoStage","propellerBoost","rcCopter","recurringBoost","rocketBoost","rocketeer","solar","sonicDrive","spearhead","steamBoost","steamLauncher","superman","thunderbird","torpedo","volcano"];
               var ki:int = 0;
               while(ki < keys.length)
               {
                  try { ps.addUnlockKey(String(keys[ki])); } catch(e1:Error) { }
                  ki++;
               }
            }
            if(tasUnlockAllUpgrades)
            {
               try { ps.boughtItems.value = true; } catch(e2:Error) { }
               try { ps.boughtUpgrades.value = true; } catch(e3:Error) { }
               try { ps.boughtCheats.value = true; } catch(e4:Error) { }
               try { ps.boughtTimeWarp.value = true; } catch(e5:Error) { }
               try { ps.boughtBundle.value = true; } catch(e6:Error) { }
               try { ps.overLevelsOn = true; } catch(eOL:Error) { }
               try { ps.bonusBuffsOn = true; } catch(eBB:Error) { }
               try
               {
                  var bi:* = ps.bonusItems;
                  if(bi != null)
                  {
                     var bonusNames:Array = ["bonusMoney","bonusInterest","bonusStagePower","bonusBoostPower","bonusStageFuel","bonusBoostFuel","bonusImpact","bonusBpPerDay","bonusLaunchPower","bonusWind","bonusDrag","bonusLessObstacles","bonusBetterStart","bonusSpeed","bonusGravity","bonusOverBodiesAndLaunchers","bonusOverStages","bonusOverBoosts","bonusOver","bonusVCR","bonusPowerEarninator","bonusPowerFloatifier","bonusPowerSpeedifier","bonusPowerSmashifier"];
                     var metaNames:Array = ["bonusOverBodiesAndLaunchers","bonusOverStages","bonusOverBoosts","bonusOver"];
                     var pass:int = 0;
                     while(pass < 2)
                     {
                        var names:Array = (pass == 0 ? metaNames : bonusNames);
                        var bj:int = 0;
                        while(bj < names.length)
                        {
                           try
                           {
                              var it:* = bi[names[bj]];
                              if(it != null)
                              {
                                 var ml:int = int(it.maxLevel);
                                 var ol:int = int(it.overLevelsAvailable);
                                 var target:int = ml + ol;
                                 if(target < 0) { target = 0; }
                                 it.level = uint(target);
                                 try { it.bonusUnlockedLevel = uint(target); } catch(e8:Error) { }
                              }
                           }
                           catch(e7:Error) { }
                           bj++;
                        }
                        pass++;
                     }
                  }
               }
               catch(e9:Error) { }
            }
         }
         catch(e10:Error)
         {
         }
      }

      public static function tasCompareScheduledInputs(a:Object, b:Object) : int
      {
         if(a == null) { return 1; }
         if(b == null) { return -1; }
         var af:uint = uint(a.frame);
         var bf:uint = uint(b.frame);
         if(af < bf) { return -1; }
         if(af > bf) { return 1; }
         return 0;
      }

      public static function tasPromoteDayScheduledInputs() : void
      {
         var anchor:int = tasInputAnchorFrame >= 0 ? tasInputAnchorFrame : tasDayReadyFrame;
         if(anchor < 0 || tasDayScheduledInputs.length == 0)
         {
            return;
         }
         var i:int = 0;
         var de:Object = null;
         while(i < tasDayScheduledInputs.length)
         {
            de = tasDayScheduledInputs[i] as Object;
            if(de != null && !Boolean(de.promoted))
            {
               de.promoted = true;
               de.frame = uint(anchor + int(de.frame));
               tasScheduledInputs.push(de);
            }
            i++;
         }
         tasScheduledInputs.sort(tasCompareScheduledInputs);
      }

      public static function tasProcessScheduledInputs() : void
      {
         var ev:Object = null;
         var frame:uint = 0;
         var code:int = 0;
         tasPromoteDayScheduledInputs();
         while(tasScheduledCursor < tasScheduledInputs.length)
         {
            ev = tasScheduledInputs[tasScheduledCursor] as Object;
            if(ev == null)
            {
               tasScheduledCursor++;
               continue;
            }
            frame = uint(ev.frame);
            // An event labelled frame N is applied on the enterFrame whose
            // physics dispatch is frame N. tasFrameCount is incremented just
            // before that dispatch, so the matching pre-dispatch count is N-1.
            if(frame > tasFrameCount + 1) { break; }
            code = int(ev.code);
            try
            {
               if(Boolean(ev.down)) { src.system.Input.instance.pressVirtualKey(code); }
               else { src.system.Input.instance.releaseVirtualKey(code); }
               tasLogAppliedInput(int(tasFrameCount) + 1, code, Boolean(ev.down), "sched");
            }
            catch(e:Error) { }
            tasScheduledCursor++;
         }
      }

      public static function tasApplyCmd(cmd:Object) : void
      {
         if(cmd == null)
         {
            return;
         }
         var name:String = String(cmd.name);
         var args:Array = cmd.args is Array ? (cmd.args as Array) : [];
         var a0:* = args.length > 0 ? args[0] : null;
         var a1:* = args.length > 1 ? args[1] : null;
         var a2:* = args.length > 2 ? args[2] : null;
         var sched:* = null;
         var si:int = 0;
         var prev:* = null;
         var cur:* = null;
         var seqEvents:Array = null;
         var seqEv:Object = null;
         var seqK:int = 0;
         var seqLead:int = 0;
         if(name == "TAS_setClientId")
         {
            var cidArg:* = (args && args.length > 0) ? args[0] : null;
            if(cidArg is String) { tasClientId = String(cidArg); }
            else if(cidArg != null && cidArg.hasOwnProperty("cid")) { tasClientId = String(cidArg.cid); }
            else if(cmd.hasOwnProperty("cid")) { tasClientId = String(cmd.cid); }
            return;
         }
         if(name == "TAS_resetBridge")
         {
            tasPollBusy = false;
            tasStateBusy = false;
            tasPollBusyFrame = tasFrameCount;
            tasStateBusyFrame = tasFrameCount;
            return;
         }
         if(name == "TAS_startTasAttempt")
         {
            tasAttemptActive = true;
            tasAttemptStartFrame = -1;
            tasAttemptEndFrame = -1;
            tasAttemptStartMs = -1;
            tasAttemptEndMs = -1;
            tasAttemptLog = [];
            return;
         }
         if(name == "TAS_stopTasAttempt")
         {
            if(tasAttemptActive && tasAttemptEndFrame < 0)
            {
               tasAttemptEndFrame = int(tasFrameCount);
               tasAttemptEndMs = Number(getTimer());
               tasAttemptLog.push({frame:int(tasFrameCount), rel:(tasAttemptStartFrame>=0?int(tasFrameCount)-int(tasAttemptStartFrame):-1), ms:(tasAttemptStartMs>=0?Number(tasAttemptEndMs)-Number(tasAttemptStartMs):-1), text:"stopped"});
            }
            tasAttemptActive = false;
            return;
         }
         if(name == "TAS_clearTasAttempt")
         {
            tasAttemptActive = false;
            tasAttemptStartFrame = -1;
            tasAttemptEndFrame = -1;
            tasAttemptStartMs = -1;
            tasAttemptEndMs = -1;
            tasAttemptLog = [];
            return;
         }
         if(name == "TAS_pause")
         {
            tasPaused = true;
            tasStepFrames = 0;
         }
         else if(name == "TAS_resume")
         {
            tasPaused = false;
            tasStepFrames = 0;
         }
         else if(name == "TAS_step")
         {
            var n:int = int(a0);
            if(n < 1)
            {
               n = 1;
            }
            tasPaused = true;
            tasStepFrames = tasStepFrames + n;
         }
         else if(name == "TAS_setFixedDelta")
         {
            if(a0 == null || a0 === false)
            {
               tasUseFixedDelta = false;
            }
            else
            {
               var dv:Number = Number(a0);
               if(isNaN(dv) || dv <= 0)
               {
                  tasUseFixedDelta = false;
               }
               else
               {
                  tasFixedDelta = dv;
                  tasUseFixedDelta = true;
               }
            }
         }
         else if(name == "TAS_setSpeed")
         {
            if(_instance != null)
            {
               _instance._deltaTurboMult = Number(a0);
            }
         }
         else if(name == "TAS_setTurboTicks")
         {
            var tt:int = int(a0);
            if(tt < 0) { tt = 0; }
            if(tt > 120) { tt = 120; }
            tasExtraTicksPerFrame = tt;
         }
         else if(name == "TAS_keyDown")
         {
            try { src.system.Input.instance.pressVirtualKey(int(a0)); } catch(e1:Error) { }
         }
         else if(name == "TAS_keyUp")
         {
            try { src.system.Input.instance.releaseVirtualKey(int(a0)); } catch(e2:Error) { }
         }
         else if(name == "TAS_resetInputs")
         {
            try { src.system.Input.instance.resetEveryCommand(); src.system.Input.instance.forgetKeysDown(); } catch(e3:Error) { }
         }
         else if(name == "TAS_setFrameSync")
         {
            tasFrameSync = Boolean(a0);
            if(tasFrameSync) { tasPostState(); }
         }
         else if(name == "TAS_clearScheduledInputs")
         {
            tasScheduledInputs = [];
            tasScheduledCursor = 0;
            tasDayScheduledInputs = [];
            tasInputAnchorFrame = -1;
            tasAppliedInputLog = [];
         }
         else if(name == "TAS_setInputAnchor")
         {
            tasInputAnchorFrame = int(a0);
         }
         else if(name == "TAS_scheduleInput")
         {
            sched = {frame:uint(a0),code:int(a1),down:Boolean(a2)};
            tasScheduledInputs.push(sched);
            si = tasScheduledInputs.length - 1;
            while(si > 0)
            {
               prev = tasScheduledInputs[si - 1];
               cur = tasScheduledInputs[si];
               if(prev == null || cur == null || uint(prev.frame) <= uint(cur.frame)) { break; }
               tasScheduledInputs[si - 1] = cur;
               tasScheduledInputs[si] = prev;
               si--;
            }
         }
         else if(name == "TAS_scheduleDayInput")
         {
            sched = {frame:uint(a0),code:int(a1),down:Boolean(a2),promoted:false};
            tasDayScheduledInputs.push(sched);
            si = tasDayScheduledInputs.length - 1;
            while(si > 0)
            {
               prev = tasDayScheduledInputs[si - 1];
               cur = tasDayScheduledInputs[si];
               if(prev == null || cur == null || uint(prev.frame) <= uint(cur.frame)) { break; }
               tasDayScheduledInputs[si - 1] = cur;
               tasDayScheduledInputs[si] = prev;
               si--;
            }
         }
         else if(name == "TAS_scheduleDaySequence")
         {
            seqLead = int(a0);
            seqEvents = a1 is Array ? (a1 as Array) : [];
            tasScheduledInputs = [];
            tasScheduledCursor = 0;
            tasAppliedInputLog = [];
            if(seqLead >= 0)
            {
               if(seqLead < 2) { seqLead = 2; }
               tasInputAnchorFrame = int(tasFrameCount) + seqLead;
            }
            else
            {
               tasInputAnchorFrame = -1;
            }
            tasDayScheduledInputs = [];
            seqK = 0;
            while(seqK < seqEvents.length)
            {
               seqEv = seqEvents[seqK] as Object;
               if(seqEv != null)
               {
                  sched = {frame:uint(seqEv.frame),code:int(seqEv.code),down:Boolean(seqEv.down),promoted:false};
                  tasDayScheduledInputs.push(sched);
               }
               seqK++;
            }
            seqK = tasDayScheduledInputs.length - 1;
            while(seqK > 0)
            {
               prev = tasDayScheduledInputs[seqK - 1];
               cur = tasDayScheduledInputs[seqK];
               if(prev == null || cur == null || uint(prev.frame) <= uint(cur.frame)) { break; }
               tasDayScheduledInputs[seqK - 1] = cur;
               tasDayScheduledInputs[seqK] = prev;
               seqK--;
            }
            tasSequenceId++;
         }
         else if(name == "TAS_setRngSeed")
         {
            var sv:uint = uint(a0);
            tasRngSeed = sv == 0 ? 1 : sv;
            tasRngCallCount = 0;
            tasRngEnabled = true;
         }
         else if(name == "TAS_setRngEnabled")
         {
            tasRngEnabled = Boolean(a0);
         }
         else if(name == "TAS_setRngState")
         {
            var stv:uint = uint(a0);
            tasRngSeed = stv == 0 ? 1 : stv;
         }
         else if(name == "TAS_setLauncherAngle")
         {
            tasSetLauncherAngle(a0);
         }
         else if(name == "TAS_pilot" || name == "TAS_setPilot")
         {
            if(a0 is Object) { tasApplyPilotConfig(a0 as Object); }
            else { tasApplyPilotConfig(tasParsePilotConfig(String(a0))); }
         }
         else if(name == "TAS_clearPilot")
         {
            tasPilotDisabled = true;
            tasPilotConfigured = false;
            tasPilotReset();
         }
         else if(name == "TAS_abort")
         {
            var abcmd:Object = (a0 is Object) ? (a0 as Object) : {};
            if(abcmd.hasOwnProperty("enabled"))
            {
               var aben:String = tasLower(String(abcmd.enabled));
               tasAbortEnabled = aben == "true" || aben == "1" || aben == "yes" || aben == "on";
            }
            else { tasAbortEnabled = true; }
            if(abcmd.hasOwnProperty("after")) { tasAbortAfter = int(abcmd.after); }
            else if(abcmd.hasOwnProperty("frame")) { tasAbortAfter = int(abcmd.frame); }
            else if(a0 != null && !(a0 is Object)) { tasAbortAfter = int(a0); tasAbortEnabled = tasAbortAfter >= 0; }
            if(tasAbortAfter < -1) { tasAbortAfter = -1; }
            tasResetAbortState();
            tasAbortPhase = tasAbortEnabled ? "armed" : "";
            tasPlannerLogMsg("ABORT: config enabled=" + tasAbortEnabled + " after=" + tasAbortAfter);
         }
         else if(name == "TAS_clearAbort")
         {
            tasAbortEnabled = false;
            tasAbortAfter = -1;
            tasResetAbortState();
            tasPlannerLogMsg("ABORT: cleared");
         }
         else if(name == "TAS_setInterestOverride")
         {
            var ioc:Object = (a0 is Object) ? (a0 as Object) : {};
            if(ioc.hasOwnProperty("enabled")) { tasInterestOverrideEnabled = Boolean(ioc.enabled); }
            else if(a0 is Boolean) { tasInterestOverrideEnabled = Boolean(a0); }
            if(ioc.hasOwnProperty("cash")) { tasInterestBaseCash = Number(ioc.cash); }
            else if(ioc.hasOwnProperty("baseCash")) { tasInterestBaseCash = Number(ioc.baseCash); }
            else if(a1 != null) { tasInterestBaseCash = Number(a1); }
            if(isNaN(tasInterestBaseCash)) { tasInterestBaseCash = 0; }
            if(tasInterestBaseCash < 0) { tasInterestBaseCash = 0; }
         }
         else if(name == "TAS_clearLauncherAngle")
         {
            tasSetLauncherAngle("off");
         }
         else if(name == "TAS_setupProfile")
         {
            var opts:Object = (a0 is Object) ? (a0 as Object) : {};
            if(opts.hasOwnProperty("unlockAllItems"))
            {
               tasUnlockAllItems = Boolean(opts.unlockAllItems);
            }
            if(opts.hasOwnProperty("unlockAllUpgrades"))
            {
               tasUnlockAllUpgrades = Boolean(opts.unlockAllUpgrades);
            }
            tasApplyProfileSetup();
            tasProfileDirty = false;
         }
         // Day planner commands.
         else if(name == "TAS_loadDayPlanner")
         {
            tasLoadDayPlanner(a0);
         }
         else if(name == "TAS_startDayPlanner")
         {
            tasStartDayPlanner();
         }
         else if(name == "TAS_stopDayPlanner")
         {
            tasStopDayPlanner();
         }
         else if(name == "TAS_clearDayPlanner")
         {
            tasPlannerLines = [];
            tasPlannerIndex = 0;
            tasPlannerWait = 0;
            tasPlannerError = "";
            tasPlannerLog = [];
            tasPlannerActive = false;
            tasTiltDayNoiseOff = false;
            tasPilotReset();
            tasDayActive = false;
            tasDayFrame = 0;
            tasDayReadyFrame = -1;
            tasDayReady = false;
            tasInputAnchorFrame = -1;
            tasDayEventIndex = 0;
            tasDayRngQueue = [];
            tasLauncherAngleReleaseKeys();
            tasResetAbortState();
            tasAbortEnabled = false;
            tasAbortAfter = -1;
         }
      }

      public static function tasOnPollComplete(ev:Event) : void
      {
         tasPollBusy = false;
         tasPollBusyFrame = tasFrameCount;
         try
         {
            var txt:String = String(tasPollLoader.data);
            var obj:Object = tasParseJson(txt);
            if(obj != null && obj.cmds is Array)
            {
               var cmds:Array = obj.cmds as Array;
               var i:int = 0;
               while(i < cmds.length)
               {
                  tasApplyCmd(cmds[i]);
                  i++;
               }
            }
         }
         catch(e2:Error)
         {
         }
      }

      public static function tasOnPollError(ev:Event) : void
      {
         tasPollBusy = false;
         tasPollBusyFrame = tasFrameCount;
      }

      public static function tasOnStateComplete(ev:Event) : void
      {
         tasStateBusy = false;
         tasStateBusyFrame = tasFrameCount;
      }

      public static function tasOnStateError(ev:Event) : void
      {
         tasStateBusy = false;
         tasStateBusyFrame = tasFrameCount;
      }

      public static function tasPollCommands() : void
      {
         if(tasPollBusy)
         {
            if((tasFrameCount - tasPollBusyFrame) > 60)
            {
               tasPollBusy = false;
            }
            else
            {
               return;
            }
         }
         tasPollBusy = true;
         tasPollBusyFrame = tasFrameCount;
         try
         {
            if(tasPollLoader == null)
            {
               tasPollLoader = new flash.net.URLLoader();
               tasPollLoader.addEventListener(Event.COMPLETE,tasOnPollComplete);
               tasPollLoader.addEventListener(flash.events.IOErrorEvent.IO_ERROR,tasOnPollError);
               tasPollLoader.addEventListener(flash.events.SecurityErrorEvent.SECURITY_ERROR,tasOnPollError);
            }
            var req:flash.net.URLRequest = new flash.net.URLRequest("/api/tas/poll?t=" + String(getTimer()) + "&cid=" + encodeURIComponent(tasClientId));
            req.method = flash.net.URLRequestMethod.GET;
            tasPollLoader.load(req);
         }
         catch(e:Error)
         {
            tasPollBusy = false;
         }
      }

      public static function tasPostState() : void
      {
         if(tasStateBusy)
         {
            if((tasFrameCount - tasStateBusyFrame) > 60)
            {
               tasStateBusy = false;
            }
            else
            {
               return;
            }
         }
         tasStateBusy = true;
         tasStateBusyFrame = tasFrameCount;
         try
         {
            if(tasStateLoader == null)
            {
               tasStateLoader = new flash.net.URLLoader();
               tasStateLoader.addEventListener(Event.COMPLETE,tasOnStateComplete);
               tasStateLoader.addEventListener(flash.events.IOErrorEvent.IO_ERROR,tasOnStateError);
               tasStateLoader.addEventListener(flash.events.SecurityErrorEvent.SECURITY_ERROR,tasOnStateError);
            }
            var req:flash.net.URLRequest = new flash.net.URLRequest("/api/tas/state?t=" + String(getTimer()) + "&cid=" + encodeURIComponent(tasClientId));
            req.method = flash.net.URLRequestMethod.POST;
            req.data = tasToJson(tasBuildState());
            req.contentType = "application/json";
            tasStateLoader.load(req);
         }
         catch(e:Error)
         {
            tasStateBusy = false;
         }
      }

      public static function tasOnTick() : void
      {
         tasPollTick++;
         if(!tasGameStartLogged)
         {
            try
            {
               if(src.game.GameEngine.instance != null)
               {
                  tasGameStartLogged = true;
                  tasPlannerLogMsg("END: game engine visible ms=" + getTimer());
               }
            }
            catch(eGE:Error) { }
         }
         try
         {
            if(tasProfileDirty)
            {
               tasApplyProfileSetup();
               tasProfileDirty = false;
            }
            else if(!tasProfileDefaultsApplied && tasPollTick % 30 == 1)
            {
               tasApplyProfileSetup();
            }
         }
         catch(eProf:Error) { }
         if(tasPlannerQuietFrames > 0)
         {
            tasPlannerQuietFrames--;
         }
         else
         {
            if(tasPollTick % 3 == 0)
            {
               tasPollCommands();
            }
            tasProcessScheduledInputs();
            if(tasFrameSync || tasPollTick % 15 == 0)
            {
               tasPostState();
            }
         }
         try { tasStepDayPlanner(); } catch(eDP:Error) { tasPlannerError = "tick: " + eDP.message; tasPlannerActive = false; }
         try { tasAbortTick(); } catch(eAT:Error) { tasAbortLastError = "tick: " + eAT.message; }
         if(_instance == null)
         {
            return;
         }
         if(tasPaused)
         {
            if(tasStepFrames > 0)
            {
               tasStepFrames--;
               _instance.gamePaused = false;
               tasFrameCount++;
            }
            else
            {
               _instance.gamePaused = true;
            }
         }
         else
         {
            if(!_instance.gamePaused)
            {
               tasFrameCount++;
            }
         }
      }
      // ---- TAS PORT END ----
}
}

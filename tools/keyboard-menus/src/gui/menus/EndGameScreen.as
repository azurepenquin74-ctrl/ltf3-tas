package src.gui.menus
{
   import flash.display.Bitmap;
   import flash.display.DisplayObject;
   import flash.display.Graphics;
   import flash.display.MovieClip;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.KeyboardEvent;
   import flash.events.MouseEvent;
   import flash.events.TimerEvent;
   import flash.filters.DropShadowFilter;
   import flash.filters.GlowFilter;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.text.AntiAliasType;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;
   import flash.text.TextFormatAlign;
   import flash.utils.Timer;
   import flash.utils.getTimer;
   import lbg.anticheatengine.SafeNumber;
   import lbg.debug.Log;
   import lbg.utils.DisplayObjectUtil;
   import lbg.utils.NumberUtils;
   import lbg.utils.Trig;
   import src.Main;
   import src.ScreenManager;
   import src.UiScaler;
   import src.audio.Audio;
   import src.audio.Sfx;
   import src.cards.CardOdds;
   import src.gui.MissionTile;
   import src.gui.QuestionBox;
   import src.gui.ScreenBlurEffect;
   import src.gui.Transition;
   import src.gui.decorators.MouseBounce2;
   import src.gui.decorators.TweenPos;
   import src.steamapi.PremiumContentManager;
   import src.steamapi.SafePremiumContentObject;
   import src.system.Gamepad;
   import src.system.Global;
   import src.system.Input;
   import src.system.Metrics;
   import src.system.Mission;
   import src.system.Missions;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol5513")]
   public class EndGameScreen extends MovieClip
   {
      
      protected static var _instance:EndGameScreen;
      
      // Pre-armed open pack (TAS_pack("armopen", slot), used before a potential
      // winning DAY). When the End Game screen is constructed the timer runs the
      // armed open+continue once, so the pack selection screen does not wait for
      // a JS bridge round-trip. JS later fetches the stored result with
      // TAS_pack("autoresult").
      private static var _tasPendingOpenSlot:int = -1;
      private static var _tasPendingOpenImmediate:Boolean = true;
      private static var _tasPendingOpenArmMs:Number = 0;
      private static var _tasPendingAutoResult:String = "";
      private static var _tasPendingAutoTimer:Timer = null;
      
      protected static const MissionPackImage:Class = EndGameScreen_MissionPackImage;
      
      public var light1:MovieClip;
      
      public var light2:MovieClip;
      
      public var congrats:MovieClip;
      
      public var pack1:MovieClip;
      
      public var pack2:MovieClip;
      
      public var pack3:MovieClip;
      
      public var pack4:MovieClip;
      
      public var txtDays:TextField;
      
      public var txtSelect:TextField;
      
      public var txtInfo:TextField;
      
      public var btnOk:MovieClip;
      
      protected var _packs:Vector.<MovieClip> = new Vector.<MovieClip>();
      
      protected var _packStarts:Vector.<Point> = new Vector.<Point>();
      
      protected var _packStartScales:Vector.<Number> = new Vector.<Number>();
      
      protected var _missionPack:Boolean;
      
      protected var _packTweens:Vector.<TweenPos> = new Vector.<TweenPos>();
      
      protected var _selectTween:TweenPos;
      
      protected var _selectHomeY:Number;
      
      protected var _infoPanel:Sprite;
      
      protected var _fading:Vector.<DisplayObject> = new Vector.<DisplayObject>();
      
      protected var _congratsShown:Boolean = true;
      
      protected var _titleTop:Number;
      
      protected var _titleCenterX:Number;
      
      protected var _missionTitle:Sprite;
      
      protected var _openingTweens:Vector.<TweenPos> = new Vector.<TweenPos>();
      
      protected var _openingSpeed:Number = 1;
      
      protected var _openingStart:int;
      
      protected var _boostersLeft:int = 1;
      
      protected var _mission:Mission;
      
      protected var _previousBooster:CardOdds;
      
      protected var _reopenedMissionPack:Boolean = false;
      
      protected var _bounce1:MouseBounce2;
      
      protected var _bounce2:MouseBounce2;
      
      protected var _bounce3:MouseBounce2;
      
      protected var _bounce4:MouseBounce2;
      
      protected var _bounceOk:MouseBounce2;
      
      protected var _light1Target:Number;
      
      protected var _light2Target:Number;
      
      protected var _selectedPack:MovieClip;
      
      protected var _packLabel:TextField;
      
      protected var _labelledPack:MovieClip;
      
      protected var _packBrightness:Number = 0;
      
      protected var _cards:Vector.<EndGameCard> = new Vector.<EndGameCard>();
      
      protected var _cardEffectSardines:SafeNumber = new SafeNumber(SafeNumber.SAFETY_BYTEXOR_BYTE,0);
      
      protected var _cardEffectConsumable1:SafeNumber = new SafeNumber(SafeNumber.SAFETY_BYTEXOR_BYTE,0);
      
      protected var _cardEffectConsumable2:SafeNumber = new SafeNumber(SafeNumber.SAFETY_BYTEXOR_BYTE,0);
      
      protected var _cardEffectConsumable3:SafeNumber = new SafeNumber(SafeNumber.SAFETY_BYTEXOR_BYTE,0);
      
      protected var _cardEffectConsumable4:SafeNumber = new SafeNumber(SafeNumber.SAFETY_BYTEXOR_BYTE,0);
      
      protected var _disabledLeavingScreen:Boolean = false;
      
      protected var _closeFailureMsgTimer:Number = 0;
      
      protected var _serverFailureTimer:Timer = new Timer(1000,1);
      
      protected var _failureBlur:ScreenBlurEffect;
      
      protected var _failureMsg:QuestionBox;
      
      // TAS Pack Planner / open pack automation state.
      protected var _tasPacksReady:Boolean = false;
      protected var _tasFinalArmed:Boolean = false;
      protected var _tasLeftScreen:Boolean = false;
      protected var _tasAutoOpening:Boolean = false;
      protected var _tasImmediateContinue:Boolean = false;
      public var tasLastCards:String = "";
      public var tasLastPackSlot:int = -1;
      public var tasLastCardCount:int = -1;
      public var tasLastForceApplied:int = 0;
      public var tasLastForceError:String = "";
      
      public function EndGameScreen(param1:Number = 0)
      {
         super();
         this.init();
         addEventListener(Event.ADDED_TO_STAGE,this.added);
      }
      
      public static function get instance() : EndGameScreen
      {
         if(_instance == null)
         {
            _instance = new EndGameScreen();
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
      
      private function added(param1:Event) : void
      {
         removeEventListener(Event.ADDED_TO_STAGE,this.added);
         UiScaler.addAbsoluteManually(this,360,-360);
      }
      
      protected function init() : void
      {
         var _loc1_:MovieClip = null;
         this._tasPacksReady = false;
         this._tasFinalArmed = false;
         this._tasLeftScreen = false;
         this._tasAutoOpening = false;
         this._tasImmediateContinue = false;
         this.tasLastCards = "";
         this.tasLastPackSlot = -1;
         this.tasLastCardCount = -1;
         this.tasLastForceApplied = 0;
         this.tasLastForceError = "";
         Audio.destroyAllAudio();
         Audio.playMusic(MusicCalm3,1500).volume = 0.85;
         this.light1.rotation = -37;
         this.light2.rotation = -141;
         this.pack1.gotoAndStop(1);
         this.pack2.gotoAndStop(2);
         this.pack3.gotoAndStop(3);
         this.pack4.gotoAndStop(4);
         this.pack1.myHitArea.visible = false;
         this.pack2.myHitArea.visible = false;
         this.pack3.myHitArea.visible = false;
         this.pack4.myHitArea.visible = false;
         this._packs.push(this.pack1,this.pack2,this.pack3,this.pack4);
         this.optimizePackFilters();
         this.makePackBounces();
         this.addPackLabel();
         this.pack1.y += 500;
         this.pack2.y += 500;
         this.pack3.y += 500;
         this.pack4.y += 500;
         for each(_loc1_ in this._packs)
         {
            this._packStarts.push(new Point(_loc1_.x,_loc1_.y));
            this._packStartScales.push(_loc1_.scaleX);
         }
         this._mission = Mission.of(ProfileState.instance.currentGameState);
         if(this._mission)
         {
            this._boostersLeft += 1;
         }
         var _loc2_:Number = ProfileState.instance.currentGameState.day.value - 1;
         this.txtDays.text = "You completed " + ProfileState.instance.currentGameState.gameMode + " in " + _loc2_.toFixed(0) + (_loc2_ == 1 ? " day!" : " days!");
         this.txtSelect.visible = false;
         this.shrinkSelectText();
         var _loc3_:Rectangle = this.congrats.getBounds(this);
         this._titleTop = _loc3_.top;
         this._titleCenterX = _loc3_.x + _loc3_.width / 2;
         TweenPos.tweenToCurrentPosition(this.congrats,new Point(0,-400),60,0,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.txtDays,new Point(0,-400),60,0,TweenPos.EASE_OUT_CUBIC);
         Main.unsafeTickSignal.add(this.tick);
         if(ProfileState.instance.currentGameState.gameCompleted.value && Boolean(this._mission))
         {
            this.txtInfo.visible = this.btnOk.visible = false;
            this.congrats.visible = this.txtDays.visible = false;
            this._congratsShown = false;
            this._boostersLeft = 1;
            this._reopenedMissionPack = true;
            this.txtSelect.visible = true;
            this._bounce1.destroy();
            this._bounce2.destroy();
            this._bounce3.destroy();
            this._bounce4.destroy();
            this._bounce1 = this._bounce2 = this._bounce3 = this._bounce4 = null;
            this.offerNextBooster();
            this.tasArmPendingAutoOpenIfAny();
            return;
         }
         if(ProfileState.instance.stats.totalGamesFinished > 0)
         {
            this.txtInfo.visible = this.btnOk.visible = false;
            this.showPacks();
            this.tasArmPendingAutoOpenIfAny();
            return;
         }
         this.addInfoPanel();
         TweenPos.tweenToCurrentPosition(this._infoPanel,new Point(0,-400),60,0,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.txtInfo,new Point(0,-400),60,0,TweenPos.EASE_OUT_CUBIC);
         TweenPos.tweenToCurrentPosition(this.btnOk,new Point(0,-400),60,0,TweenPos.EASE_OUT_CUBIC);
         this._bounceOk = new MouseBounce2(this.btnOk);
         this._bounceOk.signalClickTarget.add(this.showBoosters);
         Input.readyAbort.signalCommandDown.add(this.showBoosters2);
         this.tasArmPendingAutoOpenIfAny();
      }
      
      protected function addInfoPanel() : void
      {
         var _loc1_:Rectangle = this.txtInfo.getBounds(this);
         var _loc2_:Rectangle = this.btnOk.getBounds(this);
         var _loc3_:Number = Math.max(this.txtInfo.textWidth * this.txtInfo.scaleX,_loc2_.width) / 2 + 30;
         var _loc4_:Number = _loc1_.x + _loc1_.width / 2;
         var _loc5_:Number = _loc1_.top - 12;
         var _loc6_:Number = _loc2_.bottom + 18;
         this._infoPanel = new Sprite();
         this._infoPanel.mouseEnabled = false;
         var _loc7_:Graphics = this._infoPanel.graphics;
         _loc7_.lineStyle(3,16777215,0.4);
         _loc7_.beginFill(0,0.5);
         _loc7_.drawRoundRect(_loc4_ - _loc3_,_loc5_,2 * _loc3_,_loc6_ - _loc5_,30);
         _loc7_.endFill();
         addChildAt(this._infoPanel,Math.min(getChildIndex(this.txtInfo),getChildIndex(this.btnOk)));
      }
      
      protected function shrinkSelectText() : void
      {
         var _loc2_:Number = NaN;
         var _loc1_:Number = this.txtSelect.y + this.txtSelect.height;
         _loc2_ = this.txtSelect.x + this.txtSelect.width / 2;
         var _temp_1:* = this.txtSelect;
         this.txtSelect.scaleY = 0.6;
         _temp_1.scaleX = 0.6;
         this.txtSelect.x = _loc2_ - this.txtSelect.width / 2;
         this.txtSelect.y = _loc1_ - this.txtSelect.height;
         this._selectHomeY = this.txtSelect.y;
      }
      
      protected function fadeOut(param1:Array) : void
      {
         var _loc2_:DisplayObject = null;
         for each(_loc2_ in param1)
         {
            this._fading.push(_loc2_);
         }
         Main.unsafeTickSignal.add(this.tickFades);
      }
      
      protected function tickFades(param1:Number) : void
      {
         var _loc2_:* = int(this._fading.length - 1);
         while(_loc2_ >= 0)
         {
            this._fading[_loc2_].alpha -= 0.08 * param1;
            if(this._fading[_loc2_].alpha <= 0)
            {
               this._fading[_loc2_].visible = false;
               this._fading.splice(_loc2_,1);
            }
            _loc2_--;
         }
         if(this._fading.length == 0)
         {
            Main.unsafeTickSignal.remove(this.tickFades);
         }
      }
      
      protected function makePackBounces() : void
      {
         this._bounce1 = new MouseBounce2(this.pack1,false,this.pack1.myHitArea,false);
         this._bounce1.useObjectShape = false;
         if(this._missionPack)
         {
            return;
         }
         this._bounce2 = new MouseBounce2(this.pack2,false,this.pack2.myHitArea,false);
         this._bounce3 = new MouseBounce2(this.pack3,false,this.pack3.myHitArea,false);
         this._bounce4 = new MouseBounce2(this.pack4,false,this.pack4.myHitArea,false);
         this._bounce2.useObjectShape = false;
         this._bounce3.useObjectShape = false;
         this._bounce4.useObjectShape = false;
         this.labelPackOnHover(this._bounce1,this.pack1,"Higher chances of anything penguin-related!","...whatever that means...");
         this.labelPackOnHover(this._bounce2,this.pack2,"Higher chances of mechanical items!","...whatever that means...");
         this.labelPackOnHover(this._bounce3,this.pack3,"Higher chances of rockets!","...well at least this one makes sense...");
         this.labelPackOnHover(this._bounce4,this.pack4,"Higher chances of complicated stuff!","...whatever that means...");
      }
      
      protected function addPackLabel() : void
      {
         var _loc2_:MovieClip = null;
         var _loc3_:Number = NaN;
         var _loc1_:Number = 0;
         for each(_loc2_ in this._packs)
         {
            _loc1_ = Math.max(_loc1_,_loc2_.getBounds(this).bottom + 20);
         }
         _loc3_ = this.pack1.getBounds(this).left;
         this._packLabel = new TextField();
         this._packLabel.embedFonts = true;
         this._packLabel.antiAliasType = AntiAliasType.ADVANCED;
         this._packLabel.selectable = false;
         this._packLabel.mouseEnabled = false;
         this._packLabel.multiline = true;
         this._packLabel.autoSize = TextFieldAutoSize.CENTER;
         this._packLabel.x = _loc3_;
         this._packLabel.width = this.pack4.getBounds(this).right - _loc3_;
         this._packLabel.y = _loc1_ + 15;
         this._packLabel.filters = [new GlowFilter(1710618,1,4,4,16,1)];
         this._packLabel.visible = false;
         addChild(this._packLabel);
      }
      
      protected function optimizePackFilters() : void
      {
         var _loc1_:MovieClip = null;
         var _loc2_:Array = null;
         var _loc3_:Boolean = false;
         var _loc4_:int = 0;
         var _loc5_:DropShadowFilter = null;
         var _loc6_:GlowFilter = null;
         for each(_loc1_ in this._packs)
         {
            if(!(!_loc1_ || !_loc1_.filters || _loc1_.filters.length == 0))
            {
               _loc2_ = _loc1_.filters;
               _loc3_ = false;
               _loc4_ = 0;
               while(_loc4_ < _loc2_.length)
               {
                  _loc5_ = _loc2_[_loc4_] as DropShadowFilter;
                  if(_loc5_ != null && _loc5_.blurX >= 30 && _loc5_.quality > 1)
                  {
                     _loc5_.quality = 1;
                     _loc3_ = true;
                  }
                  else
                  {
                     _loc6_ = _loc2_[_loc4_] as GlowFilter;
                     if(_loc6_ != null && _loc6_.blurX >= 30 && _loc6_.quality > 1)
                     {
                        _loc6_.quality = 1;
                        _loc3_ = true;
                     }
                  }
                  _loc4_++;
               }
               if(_loc3_)
               {
                  _loc1_.filters = _loc2_;
               }
            }
         }
      }
      
      protected function labelPackOnHover(param1:MouseBounce2, param2:MovieClip, param3:String, param4:String) : void
      {
         var bounce:MouseBounce2 = param1;
         var pack:MovieClip = param2;
         var odds:String = param3;
         var joke:String = param4;
         bounce.signalOverTarget.add(function():void
         {
            _labelledPack = pack;
            _packLabel.text = odds + "\n" + joke;
            _packLabel.setTextFormat(new TextFormat("Damn Noisy Kids",30,16777215,null,null,null,null,null,TextFormatAlign.CENTER),0,odds.length);
            _packLabel.setTextFormat(new TextFormat("Damn Noisy Kids",20,12303291,null,null,null,null,null,TextFormatAlign.CENTER),odds.length,_packLabel.length);
            _packLabel.visible = true;
         });
         bounce.signalOutTarget.add(function():void
         {
            if(_labelledPack == pack)
            {
               _packLabel.visible = false;
            }
         });
      }
      
      protected function showBoosters2() : void
      {
         if(Input.instance.basicCommands.alt.isDown)
         {
            return;
         }
         this.showBoosters(this.btnOk);
      }
      
      protected function showBoosters(param1:DisplayObject) : void
      {
         this._bounceOk.signalClickTarget.remove(this.showBoosters);
         Input.readyAbort.signalCommandDown.remove(this.showBoosters2);
         var _temp_1:* = this.btnOk;
         this.btnOk.mouseChildren = false;
         _temp_1.mouseEnabled = false;
         this.fadeOut([this.txtInfo,this.btnOk,this._infoPanel]);
         this.showPacks();
      }
      
      protected function showPacks() : void
      {
         this.txtSelect.visible = true;
         this.bringPacksIn();
         this._selectTween = TweenPos.tweenToCurrentPosition(this.txtSelect,new Point(0,300),50,55,TweenPos.EASE_OUT_CUBIC);
      }
      
      protected function bringPacksIn() : void
      {
         var _loc2_:MovieClip = null;
         this._packTweens.length = 0;
         var _loc1_:Number = 25;
         for each(_loc2_ in this._packs)
         {
            if(_loc2_.visible)
            {
               this._packTweens.push(TweenPos.tweenFromCurrentPosition(_loc2_,new Point(0,-480),48,_loc1_,TweenPos.EASE_OUT_CUBIC));
               _loc1_ += 7;
            }
         }
         this.enablePackClicks();
      }
      
      protected function stopInPlace(param1:TweenPos, param2:DisplayObject) : void
      {
         if(param1 == null)
         {
            return;
         }
         var _loc3_:Number = param2.x;
         var _loc4_:Number = param2.y;
         param1.destroy();
         param2.x = _loc3_;
         param2.y = _loc4_;
      }
      
      protected function offerNextBooster() : void
      {
         var leaving:Vector.<EndGameCard> = null;
         var lastTween:TweenPos = null;
         var i:int = 0;
         leaving = this._cards;
         this._cards = new Vector.<EndGameCard>();
         i = 0;
         while(i < leaving.length)
         {
            lastTween = TweenPos.tweenFromCurrentPosition(leaving[i],new Point(0,600),40,i * 3,TweenPos.EASE_IN_OUT);
            i++;
         }
         if(lastTween)
         {
            lastTween.finishedSignal.addOnce(function():void
            {
               var _loc1_:EndGameCard = null;
               for each(_loc1_ in leaving)
               {
                  _loc1_.destroy();
                  if(_loc1_.parent)
                  {
                     _loc1_.parent.removeChild(_loc1_);
                  }
               }
            });
         }
         this._tasPacksReady = false;
         this._tasFinalArmed = false;
         this._tasLeftScreen = false;
         this._tasImmediateContinue = false;
         i = 0;
         while(i < this._packs.length)
         {
            this._packs[i].visible = true;
            DisplayObjectUtil.setObjectTint(this._packs[i],16777215,0);
            this._packs[i].x = this._packStarts[i].x;
            this._packs[i].y = this._packStarts[i].y;
            this._packs[i].scaleX = this._packs[i].scaleY = this._packStartScales[i];
            i++;
         }
         this._selectedPack = null;
         this._missionPack = Boolean(this._mission) && this._boostersLeft == 1;
         if(this._missionPack)
         {
            this.pack2.visible = this.pack3.visible = this.pack4.visible = false;
            this.pack1.x = (this._packStarts[0].x + this._packStarts[3].x) / 2;
            this.dressMissionPack(this.pack1);
            this._selectTween = TweenPos.tweenFromCurrentPosition2(this.txtSelect,new Point(0,this._selectHomeY + 300),50,0,null,false,true);
            this.showMissionTitle();
         }
         this.makePackBounces();
         this.bringPacksIn();
      }
      
      protected function dressMissionPack(param1:MovieClip) : void
      {
         var _loc2_:int = 0;
         while(_loc2_ < param1.numChildren)
         {
            param1.getChildAt(_loc2_).visible = false;
            _loc2_++;
         }
         var _loc3_:Bitmap = new MissionPackImage();
         _loc3_.smoothing = true;
         var _temp_1:* = _loc3_;
         _loc3_.scaleY = 0.25;
         _temp_1.scaleX = 0.25;
         _loc3_.x = -126.75;
         _loc3_.y = -127.9;
         param1.addChild(_loc3_);
      }
      
      protected function showMissionTitle() : void
      {
         var _loc4_:TextField = null;
         var _loc1_:Number = 0;
         if(this._congratsShown)
         {
            this._congratsShown = false;
            this.fadeOut([this.congrats,this.txtDays]);
            _loc1_ = 15;
         }
         this._missionTitle = new Sprite();
         var _temp_1:* = this._missionTitle;
         this._missionTitle.mouseChildren = false;
         _temp_1.mouseEnabled = false;
         var _loc2_:TextField = MissionTile.makeText("Mission complete!",60,16777215,700);
         var _loc3_:String = this._mission.describeMode() + " with " + this._mission.describeModifiers();
         var _loc5_:int = 26;
         while(_loc5_ >= 16)
         {
            _loc4_ = MissionTile.makeText(_loc3_,_loc5_,16777215,680);
            if(_loc4_.numLines <= 2)
            {
               break;
            }
            _loc5_ -= 2;
         }
         _loc4_.y = _loc2_.height - 6;
         this._missionTitle.addChild(_loc2_);
         this._missionTitle.addChild(_loc4_);
         this._missionTitle.x = this._titleCenterX;
         this._missionTitle.y = this._titleTop;
         addChild(this._missionTitle);
         TweenPos.tweenToCurrentPosition(this._missionTitle,new Point(0,-400),60,_loc1_,TweenPos.EASE_OUT_CUBIC);
      }
      
      protected function enablePackClicks() : void
      {
         if(Boolean(this.pack1) && Boolean(this._bounce1))
         {
            this._bounce1.signalClickTarget.add(this.clickPack1);
            this._tasPacksReady = true;
            if(this._missionPack)
            {
               return;
            }
            this._bounce2.signalClickTarget.add(this.clickPack2);
            this._bounce3.signalClickTarget.add(this.clickPack3);
            this._bounce4.signalClickTarget.add(this.clickPack4);
         }
      }
      
      private function clickPack1(param1:DisplayObject) : void
      {
         Sfx.playPickBooster();
         this.selectPack(this.pack1);
      }
      
      private function clickPack2(param1:DisplayObject) : void
      {
         Sfx.playPickBooster();
         this.selectPack(this.pack2);
      }
      
      private function clickPack3(param1:DisplayObject) : void
      {
         Sfx.playPickBooster();
         this.selectPack(this.pack3);
      }
      
      private function clickPack4(param1:DisplayObject) : void
      {
         Sfx.playPickBooster();
         this.selectPack(this.pack4);
      }
      
      protected function selectPack(param1:MovieClip) : void
      {
         var _loc3_:MovieClip = null;
         var _loc2_:int = 0;
         this._tasPacksReady = false;
         this._tasFinalArmed = false;
         this._tasLeftScreen = false;
         while(_loc2_ < this._packTweens.length)
         {
            this.stopInPlace(this._packTweens[_loc2_],this._packs[_loc2_]);
            _loc2_++;
         }
         this._packTweens.length = 0;
         this.stopInPlace(this._selectTween,this.txtSelect);
         this._selectTween = null;
         this._bounce1.signalClickTarget.remove(this.clickPack1);
         if(this._bounce2)
         {
            this._bounce2.signalClickTarget.remove(this.clickPack2);
         }
         if(this._bounce3)
         {
            this._bounce3.signalClickTarget.remove(this.clickPack3);
         }
         if(this._bounce4)
         {
            this._bounce4.signalClickTarget.remove(this.clickPack4);
         }
         this._selectedPack = param1;
         this._packLabel.visible = false;
         this._openingSpeed = 1;
         this._openingTweens.length = 0;
         this._openingStart = getTimer();
         stage.addEventListener(MouseEvent.CLICK,this.speedUpOpening);
         stage.addEventListener(KeyboardEvent.KEY_DOWN,this.speedUpOpening);
         Main.unsafeTickSignal.add(this.tickPadSpeedUp);
         for each(_loc3_ in this._packs)
         {
            if(_loc3_ != param1)
            {
               this.opening(TweenPos.tweenFromCurrentPosition(_loc3_,new Point(0,550),60,0,TweenPos.EASE_BOUNCE));
            }
            else if(!this._missionPack)
            {
               if(!this._tasImmediateContinue)
               {
                  this.opening(TweenPos.tweenFromCurrentPosition2(_loc3_,new Point(360,300),60,20,TweenPos.EASE_OUT_CUBIC)).finishedSignal.addOnce(this.selectFinished);
               }
            }
         }
         if(this._missionPack || this._tasImmediateContinue)
         {
            this.selectFinished();
         }
         if(this.txtSelect)
         {
            this.opening(TweenPos.tweenFromCurrentPosition2(this.txtSelect,new Point(0,this._selectHomeY + 300),50,0,null,false,true));
         }
         this._bounce1.destroy();
         if(this._bounce2)
         {
            this._bounce2.destroy();
         }
         if(this._bounce3)
         {
            this._bounce3.destroy();
         }
         if(this._bounce4)
         {
            this._bounce4.destroy();
         }
         this._bounce1 = null;
         this._bounce2 = null;
         this._bounce3 = null;
         this._bounce4 = null;
         if(this._tasAutoOpening)
         {
            this.tasSpeedUpNow();
         }
      }
      
      protected function opening(param1:TweenPos) : TweenPos
      {
         param1.speed = this._openingSpeed;
         this._openingTweens.push(param1);
         return param1;
      }
      
      protected function speedUpOpening(param1:Event) : void
      {
         var _loc2_:TweenPos = null;
         var _loc3_:EndGameCard = null;
         if(getTimer() - this._openingStart < 150)
         {
            return;
         }
         this._openingSpeed = 4;
         for each(_loc2_ in this._openingTweens)
         {
            _loc2_.speed = this._openingSpeed;
         }
         for each(_loc3_ in this._cards)
         {
            _loc3_.speed = this._openingSpeed;
         }
      }
      
      protected function tickPadSpeedUp(param1:Number) : void
      {
         var _loc2_:uint = uint(Gamepad.A | Gamepad.B | Gamepad.X | Gamepad.Y | Gamepad.LB | Gamepad.RB | Gamepad.LT | Gamepad.RT | Gamepad.START | Gamepad.BACK | Gamepad.DPAD_UP | Gamepad.DPAD_DOWN | Gamepad.DPAD_LEFT | Gamepad.DPAD_RIGHT);
         if(Gamepad.wasPressed(_loc2_))
         {
            this.speedUpOpening(null);
         }
      }
      
      protected function stopSpeedUpListening() : void
      {
         Main.unsafeTickSignal.remove(this.tickPadSpeedUp);
         if(stage == null)
         {
            return;
         }
         stage.removeEventListener(MouseEvent.CLICK,this.speedUpOpening);
         stage.removeEventListener(KeyboardEvent.KEY_DOWN,this.speedUpOpening);
      }
      
      protected function selectFinished() : void
      {
         var _loc1_:MovieClip = null;
         Sfx.playOpenBooster().volume = 1.15;
         this._packBrightness = 0;
         if(this._tasImmediateContinue)
         {
            this._packBrightness = 1;
         }
         for each(_loc1_ in this._packs)
         {
            if(_loc1_ != this._selectedPack)
            {
               _loc1_.visible = false;
            }
         }
         Main.unsafeTickSignal.add(this.tickBrightness);
      }
      
      protected function tickBrightness(param1:Number) : void
      {
         if(this._packBrightness < 1)
         {
            this._packBrightness += 0.04 * this._openingSpeed * Main.frames(param1);
            DisplayObjectUtil.setObjectTint(this._selectedPack,16777215,this._packBrightness);
         }
         else
         {
            Main.unsafeTickSignal.remove(this.tickBrightness);
            this._tasFinalArmed = false;
            this.opening(TweenPos.tweenFromCurrentPosition(this._selectedPack,new Point(0,500),60,0,TweenPos.EASE_OUT_CUBIC));
            this.txtSelect.text = "Click anywhere to continue";
            this.opening(TweenPos.tweenFromCurrentPosition2(this.txtSelect,new Point(0,this._selectHomeY),80,0,null,false,true));
            if(Boolean(this._mission) && this._boostersLeft == 1)
            {
               this.generateCards(this._mission.extraCards);
               return;
            }
            switch(ProfileState.instance.currentGameState.gameMode)
            {
               case "Story Mode":
                  if(ProfileState.instance.currentGameState.storyModeSpaceLevel <= Global.SPACE_ALTITUDE1)
                  {
                     this.generateCards(5);
                     break;
                  }
                  if(ProfileState.instance.currentGameState.storyModeSpaceLevel <= Global.SPACE_ALTITUDE2)
                  {
                     this.generateCards(6);
                     break;
                  }
                  if(ProfileState.instance.currentGameState.storyModeSpaceLevel <= Global.SPACE_ALTITUDE3)
                  {
                     this.generateCards(7);
                     break;
                  }
                  if(ProfileState.instance.currentGameState.storyModeSpaceLevel <= Global.SPACE_ALTITUDE4)
                  {
                     this.generateCards(12);
                     break;
                  }
                  Log.log("EndGameScreen.tickBrightness() Error: couldn\'t identify story mode level");
                  this.generateCards(5);
                  break;
               case "Payload Mode":
                  this.generateCards(6);
                  break;
               case "Classic Mode":
                  this.generateCards(5);
                  break;
               case "Sandbox":
                  this.generateCards(1);
                  break;
               default:
                  this.generateCards(5);
            }
         }
      }
      
      protected function generateCards(param1:int) : void
      {
         var _loc11_:EndGameCard = null;
         Log.log("EndGameScreen.generateCards()");
         var tasImmNow:Boolean = this._tasImmediateContinue;
         if(tasImmNow)
         {
            this._tasImmediateContinue = false;
         }
         var _loc2_:int = 0;
         if(this._missionPack)
         {
            _loc2_ = 0;
         }
         else if(this._selectedPack == this.pack1)
         {
            _loc2_ = 1;
         }
         else if(this._selectedPack == this.pack2)
         {
            _loc2_ = 2;
         }
         else if(this._selectedPack == this.pack3)
         {
            _loc2_ = 3;
         }
         else if(this._selectedPack == this.pack4)
         {
            _loc2_ = 4;
         }
         if(CardOdds.tasForceEnabled && _loc2_ == CardOdds.tasForcePack && CardOdds.tasForceCount >= 1)
         {
            param1 = CardOdds.tasForceCount;
         }
         var _loc3_:CardOdds = this.getCardOddsObject(param1,_loc2_);
         this._previousBooster = _loc3_;
         this.tasLastPackSlot = _loc2_;
         this.tasLastCardCount = param1;
         this.tasLastForceApplied = CardOdds.tasLastForceApplied;
         this.tasLastForceError = CardOdds.tasLastForceError;
         var _locTasCards:Array = [];
         var _locTasCi:int = 0;
         while(_locTasCi < param1)
         {
            _locTasCards.push(String(_loc3_.pickedCards[_locTasCi]));
            _locTasCi++;
         }
         this.tasLastCards = _locTasCards.join(",");
         this._tasFinalArmed = false;
         --this._boostersLeft;
         var _loc4_:int = param1 > 10 ? 6 : 5;
         var _loc5_:Number = param1 > 10 ? 0.72 : 0.85;
         var _loc6_:Number = param1 > 10 ? 116 : 136;
         var _loc7_:Number = 720 / 2;
         var _loc8_:Number = _loc7_ - (Math.min(_loc4_,param1) - 1) * (_loc6_ / 2);
         var _loc9_:Number = _loc7_ - (param1 - _loc4_ - 1) * (_loc6_ / 2);
         var _loc10_:int = 0;
         while(_loc10_ < param1)
         {
            _loc11_ = new EndGameCard(this._selectedPack,_loc3_.pickedCards[_loc10_]);
            _loc11_.speed = this._openingSpeed;
            this._cards.push(_loc11_);
            this.applyCardEffect(_loc11_);
            _loc11_.filters = [new GlowFilter(16777215,1,6,6,2,1),new GlowFilter(16777130,1,8,8,2,1)];
            if(!tasImmNow)
            {
               if(param1 <= 5)
               {
                  this.opening(TweenPos.tweenFromCurrentPosition2(_loc11_,new Point(_loc8_ + _loc6_ * _loc10_,this.getYPos(0)),60,30,TweenPos.EASE_OUT_CUBIC)).finishedSignal.addOnce(this.cardSpreadFinished);
               }
               else
               {
                  _loc11_.scaleX = _loc11_.scaleY = _loc5_;
                  if(_loc10_ < _loc4_)
                  {
                     this.opening(TweenPos.tweenFromCurrentPosition2(_loc11_,new Point(_loc8_ + _loc6_ * _loc10_,this.getYPos(1)),60,30,TweenPos.EASE_OUT_CUBIC)).finishedSignal.addOnce(this.cardSpreadFinished);
                  }
                  else
                  {
                     this.opening(TweenPos.tweenFromCurrentPosition2(_loc11_,new Point(_loc9_ + _loc6_ * (_loc10_ - _loc4_),this.getYPos(2)),60,30,TweenPos.EASE_OUT_CUBIC)).finishedSignal.addOnce(this.cardSpreadFinished);
                  }
               }
            }
            _loc10_++;
         }
         if(this._missionPack)
         {
            ProfileState.instance.currentGameState.missionExtraCards = 0;
         }
         ProfileState.instance.refreshOmegaItems();
         ProfileState.instance.stats.boosterPacksOpened += 1;
         this.markGameAsCompleted();
         if(this._tasAutoOpening)
         {
            // TAS pack automation can run offline (no live LBG server). The
            // stock server-side redemption for consumable / Sardine cards then
            // fails with a modal dialog or an exception inside generateCards,
            // which leaves the pack stuck in phase=dealing with finalArmed=0.
            // Card stat/unlock/BP effects were already applied above; skip the
            // server call for automated TAS opens and re-enable leaving.
            try
            {
               this.reEnableLeavingScreen();
            }
            catch(_tasSrvA:Error)
            {
            }
         }
         else
         {
            try
            {
               this.applyServerSideEffects(false);
            }
            catch(_tasSrvB:Error)
            {
               try
               {
                  this.reEnableLeavingScreen();
               }
               catch(_tasSrvC:Error)
               {
               }
            }
         }
         Main.saveGame(true);
         if(param1 >= 6 && Boolean(this._missionTitle))
         {
            TweenPos.tweenFromCurrentPosition(this._missionTitle,new Point(0,-300),60,0,TweenPos.EASE_IN_OUT);
         }
         else if(param1 >= 6 && this._congratsShown)
         {
            this._congratsShown = false;
            TweenPos.tweenFromCurrentPosition(this.congrats,new Point(0,-300),60,0,TweenPos.EASE_IN_OUT);
            TweenPos.tweenFromCurrentPosition(this.txtDays,new Point(0,-300),60,0,TweenPos.EASE_IN_OUT);
         }
         if(tasImmNow)
         {
            this._tasFinalArmed = true;
            this._closeFailureMsgTimer = -1000;
         }
      }
      
      protected function markGameAsCompleted() : void
      {
         if(ProfileState.instance.currentGameState.gameCompleted.value == false)
         {
            ProfileState.instance.stats.totalGamesFinished += 1;
            Metrics.milestone("game-completed");
            if(this._mission)
            {
               Missions.recordFinished(this._mission);
            }
         }
         ProfileState.instance.currentGameState.gameCompleted.value = true;
      }
      
      protected function getYPos(param1:int = 0) : Number
      {
         switch(param1)
         {
            case 0:
               return 285;
            case 1:
               return 150;
            case 2:
               return 390;
            default:
               return 285;
         }
      }
      
      protected function getCardOddsObject(param1:int, param2:int) : CardOdds
      {
         var _loc5_:String = null;
         var _loc3_:CardOdds = new CardOdds(param1,param2,false,this._previousBooster,this._reopenedMissionPack);
         var _loc4_:int = 0;
         for each(_loc5_ in _loc3_.pickedCards)
         {
            if(_loc5_ == "rp1" || _loc5_ == "rp2" || _loc5_ == "rp3" || _loc5_ == "rp4" || _loc5_ == "rp5")
            {
               _loc4_ += 1;
            }
         }
         CardOdds.bringCardsForward(_loc3_.pickedCards,param1);
         Log.log("getCardOddsObject() -",_loc3_.pickedCards.length,"cards,",_loc4_,"RPs in stack");
         return _loc3_;
      }
      
      protected function applyCardEffect(param1:EndGameCard) : void
      {
         var _loc2_:String = param1.id;
         if(_loc2_ == "omegaBalloon")
         {
            ProfileState.instance.stats.omegaBalloonCardsEarned += 1;
            if(ProfileState.instance.stats.omegaBalloonCardsEarned >= 3)
            {
               ProfileState.instance.addUnlockKey("omegaBalloon");
            }
         }
         else if(_loc2_ == "omegaBoosters")
         {
            ProfileState.instance.stats.omegaBoostersCardsEarned += 1;
            if(ProfileState.instance.stats.omegaBoostersCardsEarned >= 3)
            {
               ProfileState.instance.addUnlockKey("omegaBoosters");
            }
         }
         else if(_loc2_ == "omegaBrick")
         {
            ProfileState.instance.stats.omegaBrickCardsEarned += 1;
            if(ProfileState.instance.stats.omegaBrickCardsEarned >= 3)
            {
               ProfileState.instance.addUnlockKey("omegaBrick");
            }
         }
         else if(_loc2_ == "omegaCoil")
         {
            ProfileState.instance.stats.omegaCoilCardsEarned += 1;
            if(ProfileState.instance.stats.omegaCoilCardsEarned >= 3)
            {
               ProfileState.instance.addUnlockKey("omegaCoil");
            }
         }
         else if(_loc2_ == "omegaRocket")
         {
            ProfileState.instance.stats.omegaRocketCardsEarned += 1;
            if(ProfileState.instance.stats.omegaRocketCardsEarned >= 3)
            {
               ProfileState.instance.addUnlockKey("omegaRocket");
            }
         }
         else if(_loc2_ == "omegaShuttle")
         {
            ProfileState.instance.stats.omegaShuttleCardsEarned += 1;
            if(ProfileState.instance.stats.omegaShuttleCardsEarned >= 3)
            {
               ProfileState.instance.addUnlockKey("omegaShuttle");
            }
         }
         else if(_loc2_ == "bp0")
         {
            ProfileState.earnBonusPoints(10);
            ProfileState.instance.stats.bp0CardsEarned += 1;
         }
         else if(_loc2_ == "bp6")
         {
            ProfileState.earnBonusPoints(500);
            ProfileState.instance.stats.bp6CardsEarned += 1;
         }
         else if(_loc2_ == "bp1")
         {
            ProfileState.earnBonusPoints(25);
            ProfileState.instance.stats.bp1CardsEarned += 1;
         }
         else if(_loc2_ == "bp2")
         {
            ProfileState.earnBonusPoints(50);
            ProfileState.instance.stats.bp2CardsEarned += 1;
         }
         else if(_loc2_ == "bp3")
         {
            ProfileState.earnBonusPoints(100);
            ProfileState.instance.stats.bp3CardsEarned += 1;
         }
         else if(_loc2_ == "bp4")
         {
            ProfileState.earnBonusPoints(150);
            ProfileState.instance.stats.bp4CardsEarned += 1;
         }
         else if(_loc2_ == "bp5")
         {
            ProfileState.earnBonusPoints(250);
            ProfileState.instance.stats.bp5CardsEarned += 1;
         }
         else if(_loc2_ == "rp1")
         {
            this._cardEffectSardines.value += 5;
            ProfileState.instance.stats.rpCardsEarned += 1;
            ProfileState.recordSardineEarned();
         }
         else if(_loc2_ == "rp2")
         {
            this._cardEffectSardines.value += 10;
            ProfileState.instance.stats.rpCardsEarned += 1;
            ProfileState.recordSardineEarned();
         }
         else if(_loc2_ == "rp3")
         {
            this._cardEffectSardines.value += 15;
            ProfileState.instance.stats.rpCardsEarned += 1;
            ProfileState.recordSardineEarned();
         }
         else if(_loc2_ == "rp4")
         {
            this._cardEffectSardines.value += 25;
            ProfileState.instance.stats.rpCardsEarned += 1;
            ProfileState.recordSardineEarned();
         }
         else if(_loc2_ == "rp5")
         {
            this._cardEffectSardines.value += 50;
            ProfileState.instance.stats.rpCardsEarned += 1;
            ProfileState.recordSardineEarned();
         }
         else if(_loc2_ == "consumable1")
         {
            this._cardEffectConsumable1.value += 1;
            ProfileState.instance.stats.power1CardsEarned += 1;
         }
         else if(_loc2_ == "consumable2")
         {
            this._cardEffectConsumable2.value += 1;
            ProfileState.instance.stats.power2CardsEarned += 1;
         }
         else if(_loc2_ == "consumable3")
         {
            this._cardEffectConsumable3.value += 1;
            ProfileState.instance.stats.power3CardsEarned += 1;
         }
         else if(_loc2_ == "consumable4")
         {
            this._cardEffectConsumable4.value += 1;
            ProfileState.instance.stats.power4CardsEarned += 1;
         }
         else
         {
            ProfileState.instance.addUnlockKey(_loc2_);
         }
      }
      
      private function applyServerSideEffects(param1:Boolean = true) : void
      {
         Log.log("EndGameScreen.applyServerSideEffects()",param1);
         Log.log("EndGameScreen.applyServerSideEffects()",this._cardEffectConsumable1.value,this._cardEffectConsumable2.value,this._cardEffectConsumable3.value,this._cardEffectConsumable4.value,this._cardEffectSardines.value);
         if(this._cardEffectConsumable1.value <= 0 && this._cardEffectConsumable2.value <= 0 && this._cardEffectConsumable3.value <= 0 && this._cardEffectConsumable4.value <= 0 && this._cardEffectSardines.value <= 0)
         {
            Log.log("EndGameScreen.applyServerSideEffects() Nothing to send.",this._cardEffectConsumable1.value,this._cardEffectConsumable2.value,this._cardEffectConsumable3.value,this._cardEffectSardines.value);
            this.reEnableLeavingScreen();
         }
         else if(PremiumContentManager.changeSafePremium(SafePremiumContentObject.createForConsumables(this._cardEffectConsumable1,this._cardEffectConsumable2,this._cardEffectConsumable3,this._cardEffectConsumable4,this._cardEffectSardines),"card"))
         {
            this._cardEffectSardines.value = 0;
            this._cardEffectConsumable1.value = 0;
            this._cardEffectConsumable2.value = 0;
            this._cardEffectConsumable3.value = 0;
            this._cardEffectConsumable4.value = 0;
            this.onGiveSardinesSuccess();
         }
         else
         {
            this.onGiveSardinesFailure();
         }
      }
      
      private function onGiveSardinesFailure() : void
      {
         Log.log("EndGameScreen.onGiveSardinesFailure()");
         this._disabledLeavingScreen = true;
         if(this._failureBlur)
         {
            this._failureBlur.destroy();
         }
         if(this._failureMsg)
         {
            this._failureMsg.destroy();
         }
         this._failureBlur = new ScreenBlurEffect();
         Main.dialogLayer.addChild(this._failureBlur);
         this.showGiveSardinesFailureDialog();
      }
      
      private function showGiveSardinesFailureDialog() : void
      {
         if(this._failureBlur == null)
         {
            this._failureBlur = new ScreenBlurEffect();
            Main.dialogLayer.addChild(this._failureBlur);
         }
         this._failureMsg = new QuestionBox("Couldn\'t give bonuses...","We couldn\'t reach the servers and update your sardines and consumables.\nRetry?",this.applyServerSideEffects,this.reEnableLeavingScreen,this._failureBlur.deblurAndDestroy);
         this._failureMsg.padStart = this._failureMsg.btnYes;
         Main.dialogLayer.addChild(this._failureMsg);
      }
      
      private function onGiveSardinesSuccess() : void
      {
         Log.log("EndGameScreen.onGiveSardinesSuccess()");
         this.reEnableLeavingScreen();
      }
      
      protected function reEnableLeavingScreen() : void
      {
         this._disabledLeavingScreen = false;
         this._closeFailureMsgTimer = getTimer();
      }
      
      protected function cardSpreadFinished() : void
      {
         this.stopSpeedUpListening();
         this._tasFinalArmed = true;
         stage.addEventListener(MouseEvent.CLICK,this.onFinalClick);
      }
      
      protected function onFinalClick(param1:MouseEvent) : void
      {
         if(this._disabledLeavingScreen || getTimer() - this._closeFailureMsgTimer <= 250)
         {
            return;
         }
         if(stage)
         {
            stage.removeEventListener(MouseEvent.CLICK,this.onFinalClick);
         }
         Main.saveGame(true);
         if(this._boostersLeft > 0)
         {
            this._tasFinalArmed = false;
            this._tasLeftScreen = false;
            this.offerNextBooster();
            return;
         }
         this._tasLeftScreen = true;
         if(ProfileState.instance.modeUnlockedPayload == false)
         {
            ProfileState.instance.modeUnlockedPayload = true;
            Transition.transitionTo(ScreenManager.unloadEndGameScreen,ScreenManager.loadBigUnlockPayload);
         }
         else if(ProfileState.instance.modeUnlockedClassic == false)
         {
            ProfileState.instance.modeUnlockedClassic = true;
            Transition.transitionTo(ScreenManager.unloadEndGameScreen,ScreenManager.loadBigUnlockClassic);
         }
         else if(ProfileState.instance.modeUnlockedSandbox == false)
         {
            ProfileState.instance.modeUnlockedSandbox = true;
            Transition.transitionTo(ScreenManager.unloadEndGameScreen,ScreenManager.loadBigUnlockSandbox);
         }
         else
         {
            Transition.transitionTo(ScreenManager.unloadEndGameScreen,ScreenManager.loadMainMenu);
         }
      }
      
      protected function tick(param1:Number) : void
      {
         this._light1Target = Trig.angleTo(this.light1.x,this.light1.y,mouseX,mouseY);
         this._light2Target = Trig.angleTo(this.light2.x,this.light2.y,mouseX,mouseY);
         this.light1.rotation += (this._light1Target - this.light1.rotation) * NumberUtils.easeShare(0.03,Main.frames(param1));
         this.light2.rotation += (this._light2Target - this.light2.rotation) * NumberUtils.easeShare(0.03,Main.frames(param1));
      }
      
      public static function tasHasInstance() : Boolean
      {
         return _instance != null;
      }
      
      public static function tasArmPendingOpen(slot:int, immediate:Boolean = true) : String
      {
         if(slot < 1 || slot > 4) { return "err|msg=Pack slot must be 1-4"; }
         _tasPendingOpenSlot = slot;
         _tasPendingOpenImmediate = immediate;
         _tasPendingOpenArmMs = getTimer();
         _tasPendingAutoResult = "";
         return "ok|armed=1|slot=" + String(slot) + "|immediate=" + (immediate ? "1" : "0");
      }
      
      public static function tasCancelPendingOpen() : String
      {
         _tasPendingOpenSlot = -1;
         _tasPendingOpenImmediate = true;
         _tasPendingOpenArmMs = 0;
         _tasPendingAutoResult = "";
         return "ok|cancelled=1";
      }
      
      public static function tasHasPendingOpen() : Boolean
      {
         return _tasPendingOpenSlot >= 1;
      }
      
      public static function tasTakeAutoOpenResult() : String
      {
         // Called by JS (TAS_pack autoresult) after a DAY win; returns the
         // stored result of the pre-armed SWF auto-open once executed,
         // "pending" while the End Game screen has not run it yet, or err when
         // nothing is armed.
         if(_tasPendingAutoResult != "")
         {
            var r:String = _tasPendingAutoResult;
            _tasPendingAutoResult = "";
            return r;
         }
         if(_tasPendingOpenSlot >= 1)
         {
            if(_tasPendingOpenArmMs > 0 && getTimer() - _tasPendingOpenArmMs > 180000)
            {
               tasCancelPendingOpen();
               return "err|msg=Armed auto-open expired";
            }
            return "pending|msg=Auto-open pending";
         }
         return "err|msg=No armed auto-open";
      }
      
      private static function tasEnsurePendingAutoTimer() : void
      {
         if(_tasPendingAutoTimer == null)
         {
            _tasPendingAutoTimer = new Timer(1,1);
            _tasPendingAutoTimer.addEventListener(TimerEvent.TIMER,tasPendingAutoTimerTick);
         }
      }
      
      public static function tasSchedulePendingAutoOpen(delay:Number = 1) : void
      {
         if(_tasPendingOpenSlot < 1 || _tasPendingAutoResult != "") { return; }
         tasEnsurePendingAutoTimer();
         try
         {
            _tasPendingAutoTimer.stop();
            _tasPendingAutoTimer.delay = Math.max(1, delay);
            _tasPendingAutoTimer.repeatCount = 1;
            _tasPendingAutoTimer.start();
         }
         catch(_tasPTimerE:Error) {}
      }
      
      private static function tasPendingAutoTimerTick(param1:TimerEvent) : void
      {
         try { if(_tasPendingAutoTimer != null) { _tasPendingAutoTimer.stop(); } } catch(_tasPStopE:Error) {}
         try
         {
            if(_tasPendingOpenSlot >= 1 && _instance != null)
            {
               _instance.tasRunPendingAutoOpen();
            }
         }
         catch(_tasPTickE:Error) {}
      }
      
      public static function tasPackState() : String
      {
         var inst:* = _instance;
         if(inst == null) { return "ok|active=0|phase=none"; }
         return inst.tasGetStateString();
      }
      
      public static function tasPackOpen(slot:int, immediate:Boolean = false) : String
      {
         var inst:* = _instance;
         if(inst == null) { return "err|msg=End Game screen is not open"; }
         try { return inst.tasOpenSlot(slot, immediate); } catch(_ePO:Error) { return "err|msg=" + String(_ePO.message); }
      }
      
      public static function tasPackOpenContinue(slot:int) : String
      {
         var inst:* = _instance;
         if(inst == null) { return "err|msg=End Game screen is not open"; }
         try { return inst.tasOpenSlotContinue(slot); } catch(_ePOC:Error) { return "err|msg=" + String(_ePOC.message); }
      }
      
      public static function tasPackContinue() : String
      {
         var inst:* = _instance;
         if(inst == null) { return "err|msg=End Game screen is not open"; }
         try { return inst.tasContinueFinal(); } catch(_ePC:Error) { return "err|msg=" + String(_ePC.message); }
      }
      
      public static function tasPackSpeedUp() : String
      {
         var inst:* = _instance;
         if(inst == null) { return "err|msg=End Game screen is not open"; }
         try { inst.tasSpeedUpNow(); return "ok|speed=4"; } catch(_ePS:Error) { return "err|msg=" + String(_ePS.message); }
      }
      
      public function tasGetStateString() : String
      {
         var phase:String = "unknown";
         if(this._tasLeftScreen) { phase = "leaving"; }
         else if(this._selectedPack == null) { phase = this._tasPacksReady ? "select" : "info"; }
         else if(this._cards.length == 0) { phase = "opening"; }
         else if(this._tasFinalArmed) { phase = "cards"; }
         else { phase = "dealing"; }
         var slots:String = "";
         var i:int = 0;
         while(i < 4)
         {
            if(this._packs != null && i < this._packs.length && this._packs[i] != null && Boolean(this._packs[i].visible))
            {
               if(slots != "") { slots += ","; }
               slots += String(i + 1);
            }
            i++;
         }
         var selSlot:int = 0;
         if(this._selectedPack != null && this._packs != null)
         {
            i = 0;
            while(i < this._packs.length)
            {
               if(this._packs[i] == this._selectedPack) { selSlot = i + 1; break; }
               i++;
            }
         }
         var tgf:int = 0;
         var bpo:int = 0;
         try { tgf = int(ProfileState.instance.stats.totalGamesFinished); bpo = int(ProfileState.instance.stats.boosterPacksOpened); } catch(_ePSt:Error) {}
         return "ok|active=1|phase=" + phase + "|slots=" + slots + "|selectedSlot=" + selSlot + "|missionPack=" + (this._missionPack ? "1" : "0") + "|boostersLeft=" + this._boostersLeft + "|cardsGenerated=" + this._cards.length + "|finalArmed=" + (this._tasFinalArmed ? "1" : "0") + "|leftScreen=" + (this._tasLeftScreen ? "1" : "0") + "|canContinue=" + ((!this._disabledLeavingScreen && this._tasFinalArmed && !this._tasLeftScreen) ? "1" : "0") + "|lastCards=" + this.tasLastCards + "|lastCardCount=" + this.tasLastCardCount + "|lastPackSlot=" + this.tasLastPackSlot + "|forceApplied=" + this.tasLastForceApplied + "|forceError=" + this.tasLastForceError + "|totalGamesFinished=" + tgf + "|packsOpened=" + bpo;
      }
      
      public function tasEnsurePackSelection() : void
      {
         if(this._tasPacksReady) { return; }
         if(this._selectedPack != null) { return; }
         if(this._bounceOk != null)
         {
            this.showBoosters(null);
            return;
         }
         this.bringPacksIn();
      }
      
      protected function tasArmPendingAutoOpenIfAny() : void
      {
         if(EndGameScreen._tasPendingOpenSlot >= 1 && EndGameScreen._tasPendingAutoResult == "")
         {
            EndGameScreen.tasSchedulePendingAutoOpen(1);
         }
      }
      
      public function tasRunPendingAutoOpen() : void
      {
         if(EndGameScreen._tasPendingAutoResult != "") { return; }
         if(EndGameScreen._tasPendingOpenSlot < 1) { return; }
         if(EndGameScreen._tasPendingOpenArmMs > 0 && getTimer() - EndGameScreen._tasPendingOpenArmMs > 180000)
         {
            EndGameScreen._tasPendingOpenSlot = -1;
            EndGameScreen._tasPendingOpenArmMs = 0;
            return;
         }
         if(this._selectedPack != null)
         {
            EndGameScreen._tasPendingOpenSlot = -1;
            EndGameScreen._tasPendingOpenArmMs = 0;
            return;
         }
         // Wait until the screen is attached and the pack selection is ready
         // (first-game info panel is advanced by tasEnsurePackSelection).
         try
         {
            if(this.stage == null && this.parent == null)
            {
               EndGameScreen.tasSchedulePendingAutoOpen(10);
               return;
            }
            if(!this._tasPacksReady)
            {
               this.tasEnsurePackSelection();
            }
         }
         catch(_tasPReadyE:Error) {}
         if(!this._tasPacksReady)
         {
            EndGameScreen.tasSchedulePendingAutoOpen(10);
            return;
         }
         var slot:int = EndGameScreen._tasPendingOpenSlot;
         var immediate:Boolean = EndGameScreen._tasPendingOpenImmediate;
         EndGameScreen._tasPendingOpenSlot = -1;
         EndGameScreen._tasPendingOpenImmediate = true;
         EndGameScreen._tasPendingOpenArmMs = 0;
         var res:String = "";
         try
         {
            if(immediate) { res = this.tasOpenSlotContinue(slot); }
            else { res = this.tasOpenSlot(slot, false); }
         }
         catch(_tasPRunE:Error)
         {
            res = "err|msg=" + String(_tasPRunE.message);
         }
         EndGameScreen._tasPendingAutoResult = res;
      }
      
      public function tasOpenSlot(slot:int, immediate:Boolean = false) : String
      {
         if(slot < 1 || slot > 4) { return "err|msg=Pack slot must be 1-4"; }
         if(this._selectedPack != null) { return "err|msg=Pack already selected"; }
         this.tasEnsurePackSelection();
         if(this._selectedPack != null) { return "err|msg=Pack selection already started"; }
         if(!this._tasPacksReady) { return "err|msg=Pack selection is not ready"; }
         if(this._missionPack && slot != 1) { return "err|msg=Mission pack only supports slot 1"; }
         if(this._packs == null || slot - 1 >= this._packs.length || this._packs[slot - 1] == null || !this._packs[slot - 1].visible)
         {
            return "err|msg=Pack slot " + String(slot) + " is not visible";
         }
         this._tasAutoOpening = true;
         this._tasImmediateContinue = immediate;
         this._tasFinalArmed = false;
         this._tasLeftScreen = false;
         this.selectPack(this._packs[slot - 1]);
         return "ok|slot=" + String(slot) + "|immediate=" + (immediate ? "1" : "0");
      }
      
      public function tasOpenSlotContinue(slot:int) : String
      {
         // Fast path for immediateContinue open pack lines: open the slot,
         // force the brightness/generateCards tick synchronously, then continue
         // in the same SWF callback. Returns the full pack result so JS needs
         // only one round-trip (no state polling/continue calls).
         var r:String = this.tasOpenSlot(slot, true);
         if(r.substr(0,2) != "ok") { return r; }
         if(this._cards.length == 0)
         {
            try { this.tickBrightness(0); } catch(_eTasPackBright:Error) { return "err|msg=" + String(_eTasPackBright.message); }
         }
         if(!this._tasFinalArmed || this._cards.length == 0)
         {
            return "err|msg=Immediate-continue pack cards did not generate synchronously";
         }
         var selSlot:int = 0;
         if(this._selectedPack != null && this._packs != null)
         {
            var pi:int = 0;
            while(pi < this._packs.length)
            {
               if(this._packs[pi] == this._selectedPack) { selSlot = pi + 1; break; }
               pi++;
            }
         }
         var mission:String = this._missionPack ? "1" : "0";
         var cardsOut:String = this.tasLastCards;
         var lastSlotOut:String = String(this.tasLastPackSlot);
         var lastCountOut:String = String(this.tasLastCardCount);
         var forceAppliedOut:String = String(this.tasLastForceApplied);
         var forceErrorOut:String = String(this.tasLastForceError);
         var boostersOut:String = String(this._boostersLeft);
         var c:String = this.tasContinueFinal();
         if(c.substr(0,2) != "ok") { return c; }
         return "ok|slot=" + String(slot)
            + "|selectedSlot=" + String(selSlot)
            + "|missionPack=" + mission
            + "|boostersLeft=" + boostersOut
            + "|left=" + (this._tasLeftScreen ? "1" : "0")
            + "|cards=" + cardsOut
            + "|lastCards=" + cardsOut
            + "|lastPackSlot=" + lastSlotOut
            + "|lastCardCount=" + lastCountOut
            + "|forceApplied=" + forceAppliedOut
            + "|forceError=" + forceErrorOut;
      }
      
      public function tasContinueFinal() : String
      {
         if(this._tasLeftScreen) { return "err|msg=Already leaving End Game screen"; }
         if(this._selectedPack == null) { return "err|msg=No pack selected"; }
         if(this._cards.length == 0) { return "err|msg=Cards have not been generated"; }
         if(!this._tasFinalArmed) { return "err|msg=Cards are still dealing"; }
         if(this._disabledLeavingScreen) { return "pending|msg=Leaving screen temporarily disabled"; }
         this.onFinalClick(null);
         return "ok|cards=" + this.tasLastCards + "|boostersLeft=" + this._boostersLeft + "|left=" + (this._tasLeftScreen ? "1" : "0");
      }
      
      public function tasSpeedUpNow() : void
      {
         this._openingSpeed = 4;
         var i:int = 0;
         while(i < this._openingTweens.length)
         {
            var tw:TweenPos = this._openingTweens[i];
            if(tw != null) { tw.speed = this._openingSpeed; }
            i++;
         }
         i = 0;
         while(i < this._cards.length)
         {
            if(this._cards[i] != null) { this._cards[i].speed = this._openingSpeed; }
            i++;
         }
      }
      
      public function destroy() : void
      {
         var _loc1_:TweenPos = null;
         var _loc2_:EndGameCard = null;
         _instance = null;
         this._tasPacksReady = false;
         this._tasFinalArmed = false;
         this._tasLeftScreen = false;
         this._tasImmediateContinue = false;
         Audio.fadeAllAudio();
         Input.readyAbort.signalCommandDown.remove(this.showBoosters2);
         if(stage)
         {
            stage.removeEventListener(MouseEvent.CLICK,this.onFinalClick);
         }
         this.stopSpeedUpListening();
         for each(_loc1_ in this._openingTweens)
         {
            _loc1_.destroy();
         }
         Main.unsafeTickSignal.remove(this.tick);
         Main.unsafeTickSignal.remove(this.tickBrightness);
         Main.unsafeTickSignal.remove(this.tickFades);
         if(this._serverFailureTimer)
         {
            this._serverFailureTimer.stop();
            this._serverFailureTimer.reset();
            this._serverFailureTimer.removeEventListener(TimerEvent.TIMER,this.showGiveSardinesFailureDialog,false);
         }
         this._serverFailureTimer = null;
         if(this._bounce1)
         {
            this._bounce1.destroy();
         }
         if(this._bounce2)
         {
            this._bounce2.destroy();
         }
         if(this._bounce3)
         {
            this._bounce3.destroy();
         }
         if(this._bounce4)
         {
            this._bounce4.destroy();
         }
         if(this._bounceOk)
         {
            this._bounceOk.destroy();
         }
         this._bounce1 = null;
         this._bounce2 = null;
         this._bounce3 = null;
         this._bounce4 = null;
         this._bounceOk = null;
         this.light1 = null;
         this.light2 = null;
         this.congrats = null;
         this.pack1 = null;
         this.pack2 = null;
         this.pack3 = null;
         this.pack4 = null;
         this.txtDays = null;
         this.txtSelect = null;
         this.txtInfo = null;
         this.btnOk = null;
         if(this._packs)
         {
            this._packs.length = 0;
         }
         this._packs = null;
         this._packStarts = null;
         this._packStartScales = null;
         this._selectedPack = null;
         this._previousBooster = null;
         this._mission = null;
         this._packTweens = null;
         this._selectTween = null;
         this._fading = null;
         this._infoPanel = null;
         this._missionTitle = null;
         this._openingTweens = null;
         if(this._cards)
         {
            for each(_loc2_ in this._cards)
            {
               _loc2_.destroy();
            }
            this._cards.length = 0;
         }
         this._cards = null;
         DisplayObjectUtil.removeAllChildFrom(this,true);
      }
   }
}


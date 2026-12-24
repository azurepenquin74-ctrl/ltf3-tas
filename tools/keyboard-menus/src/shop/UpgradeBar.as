package src.shop
{
   import flash.display.BlendMode;
   import flash.display.MovieClip;
   import flash.display.SimpleButton;
   import flash.events.MouseEvent;
   import flash.geom.Point;
   import flash.text.TextField;
   import flash.text.TextFormat;
   import lbg.debug.Log;
   import lbg.utils.DisplayObjectUtil;
   import lbg.utils.NumberUtils;
   import org.osflash.signals.Signal;
   import src.gui.NewItemArt;
   import src.gui.PadNavigator;
   import src.gui.RepellerArt;
   import src.gui.decorators.TweenPos;
   import src.system.GameStateItem;
   import src.system.Gamepad;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol1945")]
   public class UpgradeBar extends MovieClip
   {
      
      public static var padAllLevels:Boolean = false;
      
      public static const WARNING_COLOR:uint = 16761370;
      
      protected static var _ledBakeCache:Object = {};
      
      public var signalSellItem:Signal = new Signal();
      
      public var signalCloseBar:Signal = new Signal();
      
      public var ad:MovieClip;
      
      public var scanlines:MovieClip;
      
      public var tvSweep:TvSweepEffect;
      
      public var btnSell:SimpleButton;
      
      public var btnBack:SimpleButton;
      
      public var penguinReflection:MovieClip;
      
      public var upgradeBarTarget:MovieClip;
      
      public var btnWatchCutscenes:SimpleButton;
      
      public var txtName:TextField;
      
      public var txtLevel:TextField;
      
      public var txtInfo:TextField;
      
      public var txtStat1:TextField;
      
      public var txtStat2:TextField;
      
      public var txtStat3:TextField;
      
      public var txtStat4:TextField;
      
      public var txtStat5:TextField;
      
      public var txtStatValue1:TextField;
      
      public var txtStatValue2:TextField;
      
      public var txtStatValue3:TextField;
      
      public var txtStatValue4:TextField;
      
      public var txtStatValue5:TextField;
      
      protected var _item:GameStateItem;
      
      protected var _upgradeBarUI:UpgradeBarUI;
      
      protected var _maxInfoTextHeight:Number;
      
      protected var _defaultInfoTextY:Number;
      
      protected var _defaultStat1Y:Number;
      
      protected var _defaultStat2Y:Number;
      
      protected var _defaultStat3Y:Number;
      
      protected var _defaultStat4Y:Number;
      
      protected var _defaultStat5Y:Number;
      
      protected var _defaultNameFontSize:Number;
      
      protected const TXTNAME_MAX_TEXTWIDTH:Number = 210;
      
      protected const NOTE_COLOR:uint = 11842740;
      
      protected const X_ANIMATION_OFFSET:Number = 350;
      
      protected var _tween:TweenPos;
      
      protected var _tweening:String = "hidden";
      
      protected var _lastAdKey:String = null;
      
      protected var _lastInfoKey:String = null;
      
      protected var _ledsBaked:Boolean = false;
      
      public function UpgradeBar()
      {
         super();
         this.setupUpgradeBarUI();
         this.scanlines.blendMode = BlendMode.NORMAL;
         this.scanlines.cacheAsBitmap = true;
         this.scanlines.mouseEnabled = this.scanlines.mouseChildren = false;
         this.tvSweep.blendMode = BlendMode.NORMAL;
         this.tvSweep.mouseEnabled = this.tvSweep.mouseChildren = false;
         this.penguinReflection.mouseEnabled = this.penguinReflection.mouseChildren = false;
         this._upgradeBarUI.x = this.upgradeBarTarget.x;
         this._upgradeBarUI.y = this.upgradeBarTarget.y;
         addChild(this._upgradeBarUI);
         this.btnSell.addEventListener(MouseEvent.ROLL_OVER,this.sellOver);
         this.btnSell.addEventListener(MouseEvent.CLICK,this.sellClick);
         this.btnBack.addEventListener(MouseEvent.CLICK,this.backClick);
         this._upgradeBarUI.signalMouseOut.add(this.updateStats);
         this._upgradeBarUI.signalPreviewLevel.add(this.previewStats);
         this._maxInfoTextHeight = this.txtInfo.height;
         this._defaultInfoTextY = this.txtInfo.y;
         this._defaultNameFontSize = Number(this.txtName.defaultTextFormat.size);
         this._defaultStat1Y = this.txtStat1.y;
         this._defaultStat2Y = this.txtStat2.y;
         this._defaultStat3Y = this.txtStat3.y;
         this._defaultStat4Y = this.txtStat4.y;
         this._defaultStat5Y = this.txtStat5.y;
         visible = false;
         this.btnWatchCutscenes.visible = false;
      }
      
      protected static function setField(param1:TextField, param2:String, param3:uint = 16777215) : void
      {
         if(param1.text != param2)
         {
            param1.text = param2;
         }
         if(param1.textColor != param3)
         {
            param1.textColor = param3;
         }
         param1.visible = param2 != "";
      }
      
      protected function setupUpgradeBarUI() : void
      {
         this._upgradeBarUI = new UpgradeBarUI(0.42,190);
      }
      
      protected function sellOver(param1:MouseEvent) : void
      {
         ShopTooltip.showGreen(this.btnSell,"$ " + NumberUtils.numberDelimiter(this._item.totalCostAtCurrentLevel));
      }
      
      protected function sellClick(param1:MouseEvent) : void
      {
         this.signalSellItem.dispatch();
      }
      
      protected function backClick(param1:MouseEvent) : void
      {
         this.signalCloseBar.dispatch();
      }
      
      public function show(param1:GameStateItem) : void
      {
         if(param1.name == "Empty")
         {
            return;
         }
         if(!this._ledsBaked)
         {
            this._ledsBaked = true;
            BuyBar.bakeHeavyLeds(this,_ledBakeCache);
         }
         if(this._tweening == "hiding" || this._tweening == "hidden")
         {
            this._tweening = "showing";
            this.slide(this.X_ANIMATION_OFFSET,0);
         }
         this._item = param1;
         this._upgradeBarUI.setShopItem(param1);
         this.updateStats();
         visible = true;
         mouseEnabled = true;
         mouseChildren = true;
         PadNavigator.holdIn(this,this._upgradeBarUI.plusButton);
      }
      
      public function padAction(param1:uint) : Boolean
      {
         var buttons:uint = param1;
         if(!(buttons & (Gamepad.LB | Gamepad.RB)) || !this._upgradeBarUI.visible)
         {
            return false;
         }
         padAllLevels = true;
         try
         {
            this._upgradeBarUI.stepLevel(buttons & Gamepad.RB ? 1 : -1);
         }
         finally
         {
            padAllLevels = false;
         }
         return true;
      }
      
      public function padHints() : Array
      {
         return this._upgradeBarUI.visible ? [[Gamepad.LB | Gamepad.RB,"All down / up"]] : [];
      }
      
      public function hide() : void
      {
         mouseEnabled = false;
         mouseChildren = false;
         if(this._tweening == "showing" || this._tweening == "shown")
         {
            this._tweening = "hiding";
            this.slide(0,this.X_ANIMATION_OFFSET);
         }
      }
      
      protected function slide(param1:Number, param2:Number) : void
      {
         if(this._tween)
         {
            this._tween.destroy();
         }
         this._tween = null;
         var _loc3_:Number = ShopEngine.panelSlideDuration;
         if(_loc3_ <= 0)
         {
            x = param2;
            this.tweenFinished();
            return;
         }
         this._tween = new TweenPos(this,new Point(param1,0),new Point(param2 - param1,0),_loc3_,0,TweenPos.EASE_OUT_QUINT);
         this._tween.followsUiAnimations = false;
         this._tween.finishedSignal.addOnce(this.tweenFinished);
      }
      
      protected function tweenFinished() : void
      {
         if(this._tweening == "hiding")
         {
            visible = false;
            this._tweening = "hidden";
         }
         else
         {
            this._tweening = "shown";
         }
      }
      
      public function updateStats() : void
      {
         var adKey:String;
         var statsLevel:uint;
         var s1:String;
         var s2:String;
         var s3:String;
         var s4:String;
         var s5:String;
         var levelStr:String = null;
         if(this._item == null)
         {
            return;
         }
         adKey = this._item.id + "|" + this._item.statSpecialIds + "|" + (this._item.id == "shield" ? String(this._item.statVisualClass) : "");
         if(adKey != this._lastAdKey)
         {
            this._lastAdKey = adKey;
            if(!NewItemArt.update(this.ad,this._item.id,true))
            {
               try
               {
                  this.ad.gotoAndStop(this._item.statSpecialIds);
               }
               catch(err:Error)
               {
                  Log.log("Shop ad error: item ID [",_item.id,"] not found in labels");
                  try
                  {
                     ad.gotoAndStop(_item.id);
                  }
                  catch(err2:Error)
                  {
                     ad.gotoAndStop(1);
                  }
               }
            }
            RepellerArt.colourTips(this.ad,this._item);
         }
         if(this.txtName.text != this._item.name)
         {
            this.txtName.text = this._item.name;
            this.adjustNameFontSize();
         }
         this._upgradeBarUI.updateLevel();
         if(this._item.maxLevel <= 0)
         {
            levelStr = "";
         }
         else if(this._item.level < this._item.maxLevel)
         {
            levelStr = "Level " + (this._item.level + 1);
         }
         else if(this._item.level == this._item.maxLevel)
         {
            levelStr = "Max level";
         }
         else
         {
            levelStr = "Max level + " + (this._item.level - this._item.maxLevel);
         }
         if(this.txtLevel.text != levelStr)
         {
            this.txtLevel.text = levelStr;
         }
         statsLevel = this._item.flightLevelAt(this._item.level);
         try
         {
            this.setAndAdjustItemInfo(this._item.statShopDescription,this._item.level);
         }
         catch(err:Error)
         {
            Log.log("No shop description for item ID [",_item.id,"]");
            setAndAdjustItemInfo("",_item.level);
         }
         s1 = this._item.entry.getDisplayStatName1();
         s2 = this._item.entry.getDisplayStatName2();
         s3 = this._item.entry.getDisplayStatName3();
         s4 = this._item.entry.getDisplayStatName4();
         s5 = this._item.entry.getDisplayStatName5();
         if(this.txtStat1.text != s1)
         {
            this.txtStat1.text = s1;
         }
         if(this.txtStat2.text != s2)
         {
            this.txtStat2.text = s2;
         }
         if(this.txtStat3.text != s3)
         {
            this.txtStat3.text = s3;
         }
         if(this.txtStat4.text != s4)
         {
            this.txtStat4.text = s4;
         }
         if(this.txtStat5.text != s5)
         {
            this.txtStat5.text = s5;
         }
         this.txtStat1.visible = s1 != "";
         this.txtStat2.visible = s2 != "";
         this.txtStat3.visible = s3 != "";
         this.txtStat4.visible = s4 != "";
         this.txtStat5.visible = s5 != "";
         if(this.txtLevel.textColor != 16777215)
         {
            this.txtLevel.textColor = 16777215;
         }
         if(this.txtLevel.alpha != 0.6)
         {
            this.txtLevel.alpha = 0.6;
         }
         setField(this.txtStatValue1,this._item.entry.getDisplayStatString(1,statsLevel),16777215);
         setField(this.txtStatValue2,this._item.entry.getDisplayStatString(2,statsLevel),16777215);
         setField(this.txtStatValue3,this._item.entry.getDisplayStatString(3,statsLevel),16777215);
         setField(this.txtStatValue4,this._item.entry.getDisplayStatString(4,statsLevel),16777215);
         setField(this.txtStatValue5,this._item.entry.getDisplayStatString(5,statsLevel),16777215);
         this.adjustStatsPosition();
      }
      
      protected function adjustNameFontSize() : void
      {
         var _loc4_:Number = NaN;
         var _loc1_:TextFormat = new TextFormat(null,this._defaultNameFontSize * _loc4_);
         var _loc2_:Number = this.txtName.getTextFormat().size == null ? 12 : this.txtName.getTextFormat().size as Number;
         var _loc3_:Number = _loc2_ / this._defaultNameFontSize;
         _loc4_ = this.TXTNAME_MAX_TEXTWIDTH / this.txtName.textWidth;
         if(_loc4_ < 1 * _loc3_)
         {
            _loc1_ = new TextFormat(null,this._defaultNameFontSize * _loc4_);
            this.txtName.setTextFormat(_loc1_);
         }
      }
      
      public function previewStats(param1:uint) : void
      {
         if(this._item.maxLevel <= 0)
         {
            this.txtLevel.text = "";
         }
         else if(param1 < this._item.maxLevel)
         {
            this.txtLevel.text = "Level " + (param1 + 1);
         }
         else if(param1 == this._item.maxLevel)
         {
            this.txtLevel.text = "Max level";
         }
         else
         {
            this.txtLevel.text = "Max level + " + (param1 - this._item.maxLevel).toFixed();
         }
         this.setAndAdjustItemInfo(this._item.statShopDescription,param1);
         this.txtStat1.text = this._item.entry.getDisplayStatName1();
         this.txtStat2.text = this._item.entry.getDisplayStatName2();
         this.txtStat3.text = this._item.entry.getDisplayStatName3();
         this.txtStat4.text = this._item.entry.getDisplayStatName4();
         this.txtStat5.text = this._item.entry.getDisplayStatName5();
         var _loc2_:uint = param1 >= this._item.level ? 7864183 : 16742263;
         var _loc3_:uint = this._item.flightLevelAt(this._item.level);
         param1 = this._item.flightLevelAt(param1);
         this.txtLevel.textColor = _loc2_;
         this.txtLevel.alpha = 1;
         this.txtStatValue1.textColor = this._item.entry.getDisplayStatString(1,param1) == this._item.entry.getDisplayStatString(1,_loc3_) ? 16777215 : _loc2_;
         this.txtStatValue2.textColor = this._item.entry.getDisplayStatString(2,param1) == this._item.entry.getDisplayStatString(2,_loc3_) ? 16777215 : _loc2_;
         this.txtStatValue3.textColor = this._item.entry.getDisplayStatString(3,param1) == this._item.entry.getDisplayStatString(3,_loc3_) ? 16777215 : _loc2_;
         this.txtStatValue4.textColor = this._item.entry.getDisplayStatString(4,param1) == this._item.entry.getDisplayStatString(4,_loc3_) ? 16777215 : _loc2_;
         this.txtStatValue5.textColor = this._item.entry.getDisplayStatString(5,param1) == this._item.entry.getDisplayStatString(5,_loc3_) ? 16777215 : _loc2_;
         this.txtStatValue1.text = this._item.entry.getDisplayStatString(1,param1);
         this.txtStatValue2.text = this._item.entry.getDisplayStatString(2,param1);
         this.txtStatValue3.text = this._item.entry.getDisplayStatString(3,param1);
         this.txtStatValue4.text = this._item.entry.getDisplayStatString(4,param1);
         this.txtStatValue5.text = this._item.entry.getDisplayStatString(5,param1);
         this.adjustStatsPosition();
      }
      
      protected function setAndAdjustItemInfo(param1:String, param2:uint) : void
      {
         var _loc3_:String = this.itemNote(param2);
         var _loc4_:String = this.optionsNote;
         var _loc5_:String = param1 + "0" + _loc3_ + "0" + _loc4_;
         if(_loc5_ == this._lastInfoKey)
         {
            return;
         }
         this._lastInfoKey = _loc5_;
         var _loc6_:String = _loc3_ ? param1 + "\n" + _loc3_ : param1;
         this.txtInfo.text = _loc6_;
         if(_loc4_)
         {
            this.txtInfo.text = _loc6_ + "\n\n" + _loc4_;
            if(this.txtInfo.textHeight > this._maxInfoTextHeight)
            {
               this.txtInfo.text = _loc6_ + "\n" + _loc4_;
            }
            this.txtInfo.setTextFormat(new TextFormat(null,null,WARNING_COLOR),this.txtInfo.text.length - _loc4_.length,this.txtInfo.text.length);
         }
         if(_loc3_)
         {
            this.txtInfo.setTextFormat(new TextFormat(null,Number(this.txtInfo.defaultTextFormat.size) * 0.8,this.NOTE_COLOR),param1.length + 1,param1.length + 1 + _loc3_.length);
         }
         this.txtInfo.y = this._defaultInfoTextY + (this._maxInfoTextHeight - this.txtInfo.textHeight) / 2;
      }
      
      protected function itemNote(param1:uint) : String
      {
         return "";
      }
      
      protected function get optionsNote() : String
      {
         if(this._item.flightLevelAt(this._item.level) < this._item.level)
         {
            return "⚠ Over-levels are off in Options";
         }
         return "";
      }
      
      protected function adjustStatsPosition() : void
      {
         if(this.txtStat5.text != "")
         {
            this.txtStat1.y = this._defaultStat1Y;
            this.txtStat2.y = this._defaultStat2Y;
            this.txtStat3.y = this._defaultStat3Y;
            this.txtStat4.y = this._defaultStat4Y;
            this.txtStat5.y = this._defaultStat5Y;
         }
         else if(this.txtStat4.text != "")
         {
            this.txtStat1.y = (this._defaultStat1Y + this._defaultStat2Y) / 2;
            this.txtStat2.y = (this._defaultStat2Y + this._defaultStat3Y) / 2;
            this.txtStat3.y = (this._defaultStat3Y + this._defaultStat4Y) / 2;
            this.txtStat4.y = (this._defaultStat4Y + this._defaultStat5Y) / 2;
         }
         else if(this.txtStat3.text != "")
         {
            this.txtStat1.y = this._defaultStat2Y;
            this.txtStat2.y = this._defaultStat3Y;
            this.txtStat3.y = this._defaultStat4Y;
         }
         else if(this.txtStat2.text != "")
         {
            this.txtStat1.y = (this._defaultStat2Y + this._defaultStat3Y) / 2;
            this.txtStat2.y = (this._defaultStat3Y + this._defaultStat4Y) / 2;
         }
         else if(this.txtStat1.text != "")
         {
            this.txtStat1.y = this._defaultStat3Y;
         }
         this.txtStatValue1.y = this.txtStat1.y;
         this.txtStatValue2.y = this.txtStat2.y;
         this.txtStatValue3.y = this.txtStat3.y;
         this.txtStatValue4.y = this.txtStat4.y;
         this.txtStatValue5.y = this.txtStat5.y;
      }
      
      public function get signalMouseOut() : Signal
      {
         return this._upgradeBarUI.signalMouseOut;
      }
      
      public function get signalPreviewLevel() : Signal
      {
         return this._upgradeBarUI.signalPreviewLevel;
      }
      
      public function get signalPlusClick() : Signal
      {
         return this._upgradeBarUI.signalPlusClick;
      }
      
      public function get signalMinusClick() : Signal
      {
         return this._upgradeBarUI.signalMinusClick;
      }
      
      // TAS accurate shop input helpers (real UpgradeBar minus/plus buttons).
      public function tasGetMinusButton() : SimpleButton
      {
         return this._upgradeBarUI == null ? null : this._upgradeBarUI.minusButton;
      }
      
      public function tasGetPlusButton() : SimpleButton
      {
         return this._upgradeBarUI == null ? null : this._upgradeBarUI.plusButton;
      }
      
      public function get shown() : Boolean
      {
         return this._tweening == "showing" || this._tweening == "shown";
      }
      
      public function get item() : GameStateItem
      {
         return this._item;
      }
      
      public function destroy() : void
      {
         if(this.signalCloseBar)
         {
            this.signalCloseBar.removeAll();
         }
         this.signalCloseBar = null;
         if(this.signalSellItem)
         {
            this.signalSellItem.removeAll();
         }
         this.signalSellItem = null;
         if(this._tween)
         {
            this._tween.destroy();
         }
         this._tween = null;
         this.ad = null;
         this.scanlines = null;
         this.tvSweep = null;
         this.btnSell = null;
         this.btnBack = null;
         this.penguinReflection = null;
         this.upgradeBarTarget = null;
         this.btnWatchCutscenes = null;
         this.txtName = null;
         this.txtLevel = null;
         this.txtInfo = null;
         this.txtStat1 = null;
         this.txtStat2 = null;
         this.txtStat3 = null;
         this.txtStat4 = null;
         this.txtStat5 = null;
         this.txtStatValue1 = null;
         this.txtStatValue2 = null;
         this.txtStatValue3 = null;
         this.txtStatValue4 = null;
         this.txtStatValue5 = null;
         this._item = null;
         if(this._upgradeBarUI)
         {
            this._upgradeBarUI.destroy();
         }
         this._upgradeBarUI = null;
         DisplayObjectUtil.removeAllChildFrom(this,true);
      }
   }
}


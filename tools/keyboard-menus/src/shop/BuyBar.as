package src.shop
{
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.BlendMode;
   import flash.display.DisplayObject;
   import flash.display.DisplayObjectContainer;
   import flash.display.InteractiveObject;
   import flash.display.MovieClip;
   import flash.display.PixelSnapping;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.geom.Matrix;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.text.TextField;
   import org.osflash.signals.Signal;
   import src.gui.PadNavigator;
   import src.gui.decorators.TweenPos;
   import src.reg.Registry;
   import src.reg.RegistryEntry;
   import src.system.GameStateItem;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol1972")]
   public class BuyBar extends MovieClip
   {
      
      protected static var _ledBakeCache:Object = {};
      
      public var ad:MovieClip;
      
      public var scanlines:MovieClip;
      
      public var tvSweep:TvSweepEffect;
      
      public var listMask:MovieClip;
      
      public var sortButton:SortButton;
      
      public var listTarget:MovieClip;
      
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
      
      protected var _defaultStat1Y:Number;
      
      protected var _defaultStat2Y:Number;
      
      protected var _defaultStat3Y:Number;
      
      protected var _defaultStat4Y:Number;
      
      protected var _defaultStat5Y:Number;
      
      protected const X_ANIMATION_OFFSET:Number = 350;
      
      protected var _scrollList:ScrollList;
      
      protected var _tween:TweenPos;
      
      protected var _tweening:String = "hidden";
      
      protected var _ledsBaked:Boolean = false;
      
      public function BuyBar()
      {
         var _loc2_:DisplayObject = null;
         super();
         this.scanlines.blendMode = BlendMode.NORMAL;
         this.scanlines.cacheAsBitmap = true;
         this.scanlines.mouseEnabled = this.scanlines.mouseChildren = false;
         this.tvSweep.blendMode = BlendMode.NORMAL;
         this.tvSweep.mouseEnabled = this.tvSweep.mouseChildren = false;
         var _loc1_:int = 0;
         while(_loc1_ < numChildren)
         {
            _loc2_ = getChildAt(_loc1_);
            if(Boolean(_loc2_) && _loc2_.blendMode == BlendMode.LAYER)
            {
               _loc2_.cacheAsBitmap = true;
               if(_loc2_ is InteractiveObject)
               {
                  InteractiveObject(_loc2_).mouseEnabled = false;
               }
               if(_loc2_ is DisplayObjectContainer)
               {
                  DisplayObjectContainer(_loc2_).mouseChildren = false;
               }
            }
            _loc1_++;
         }
         this.sortButton = new SortButton();
         addChild(this.sortButton);
         this.sortButton.x = this.listTarget.x;
         this.sortButton.y = this.listTarget.y - 112;
         this._scrollList = new ScrollList(this.listMask);
         addChild(this._scrollList);
         this._scrollList.x = this.listTarget.x;
         this._scrollList.y = this.listTarget.y;
         this._scrollList.signalMouseOver.add(this.onSlotOver);
         this._scrollList.signalMouseOut.add(this.onSlotOut);
         this._defaultStat1Y = this.txtStat1.y;
         this._defaultStat2Y = this.txtStat2.y;
         this._defaultStat3Y = this.txtStat3.y;
         this._defaultStat4Y = this.txtStat4.y;
         this._defaultStat5Y = this.txtStat5.y;
         this.txtStat1.text = "";
         this.txtStat2.text = "";
         this.txtStat3.text = "";
         this.txtStat4.text = "";
         this.txtStat5.text = "";
         this.txtStatValue1.text = "";
         this.txtStatValue2.text = "";
         this.txtStatValue3.text = "";
         this.txtStatValue4.text = "";
         this.txtStatValue5.text = "";
         this.txtStat1.visible = this.txtStat2.visible = this.txtStat3.visible = this.txtStat4.visible = this.txtStat5.visible = false;
         this.txtStatValue1.visible = this.txtStatValue2.visible = this.txtStatValue3.visible = this.txtStatValue4.visible = this.txtStatValue5.visible = false;
         this.sortButton.addEventListener(Event.CHANGE,this._scrollList.updateSortMethod);
         visible = false;
      }
      
      public static function bakeHeavyLeds(param1:Sprite, param2:Object) : void
      {
         var _loc4_:int = 0;
         var _loc5_:DisplayObject = null;
         var _loc6_:Array = null;
         var _loc7_:String = null;
         var _loc8_:Object = null;
         var _loc9_:Bitmap = null;
         var _loc10_:Matrix = null;
         var _loc11_:Sprite = null;
         var _loc12_:Sprite = null;
         var _loc13_:Sprite = null;
         var _loc14_:Matrix = null;
         var _loc15_:Rectangle = null;
         var _loc16_:Number = NaN;
         var _loc17_:Number = NaN;
         var _loc18_:Number = NaN;
         var _loc19_:int = 0;
         var _loc20_:int = 0;
         var _loc21_:BitmapData = null;
         var _loc3_:int = param1.numChildren;
         _loc4_ = 0;
         while(_loc4_ < _loc3_)
         {
            _loc5_ = param1.getChildAt(_loc4_);
            if(!(!_loc5_ || !_loc5_.filters || _loc5_.filters.length < 3 || _loc5_ is TextField))
            {
               _loc6_ = _loc5_.filters;
               _loc7_ = Math.round(_loc5_.x) + "," + Math.round(_loc5_.y) + "|" + _loc6_.length;
               _loc8_ = param2[_loc7_];
               if(_loc8_ == null)
               {
                  _loc12_ = new Sprite();
                  _loc13_ = new Sprite();
                  _loc14_ = _loc5_.transform.matrix.clone();
                  _loc5_.transform.matrix = new Matrix();
                  _loc5_.filters = [];
                  _loc13_.addChild(_loc5_);
                  _loc13_.filters = _loc6_;
                  _loc12_.addChild(_loc13_);
                  _loc15_ = _loc5_.getBounds(_loc12_);
                  _loc16_ = 140;
                  _loc17_ = 36;
                  _loc18_ = 1.5;
                  _loc19_ = Math.max(1,Math.ceil((_loc15_.width + _loc16_ * 2) * _loc18_));
                  _loc20_ = Math.max(1,Math.ceil((_loc15_.height + _loc17_ * 2) * _loc18_));
                  _loc21_ = new BitmapData(_loc19_,_loc20_,true,0);
                  _loc21_.draw(_loc12_,new Matrix(_loc18_,0,0,_loc18_,(-_loc15_.x + _loc16_) * _loc18_,(-_loc15_.y + _loc17_) * _loc18_),null,null,null,true);
                  _loc13_.filters = [];
                  _loc13_.removeChild(_loc5_);
                  _loc5_.filters = _loc6_;
                  _loc5_.transform.matrix = _loc14_;
                  param1.addChildAt(_loc5_,_loc4_);
                  _loc8_ = {
                     "bmd":_loc21_,
                     "x":_loc15_.x - _loc16_,
                     "y":_loc15_.y - _loc17_,
                     "invScale":1 / _loc18_
                  };
                  param2[_loc7_] = _loc8_;
               }
               _loc9_ = new Bitmap(BitmapData(_loc8_.bmd),PixelSnapping.AUTO,true);
               _loc10_ = new Matrix(_loc8_.invScale,0,0,_loc8_.invScale,_loc8_.x,_loc8_.y);
               _loc10_.concat(_loc5_.transform.matrix);
               _loc9_.transform.matrix = _loc10_;
               _loc11_ = new Sprite();
               var _temp_4:* = _loc11_;
               _loc11_.mouseChildren = false;
               _temp_4.mouseEnabled = false;
               _loc11_.addChild(_loc9_);
               param1.addChildAt(_loc11_,_loc4_ + 1);
               _loc5_.visible = false;
               _loc4_++;
               _loc3_++;
            }
            _loc4_++;
         }
      }
      
      public function show(param1:GameStateItem) : void
      {
         if(!this._ledsBaked)
         {
            this._ledsBaked = true;
            bakeHeavyLeds(this,_ledBakeCache);
         }
         if(this._tweening == "hiding" || this._tweening == "hidden")
         {
            this._tweening = "showing";
            this.slide(this.X_ANIMATION_OFFSET,0);
         }
         var _loc2_:RegistryEntry = Registry.getEntry(param1.id);
         this._scrollList.loadItemList(_loc2_.type);
         visible = true;
         mouseEnabled = true;
         mouseChildren = true;
         PadNavigator.holdIn(this);
      }
      
      public function get shown() : Boolean
      {
         return this._tweening == "showing" || this._tweening == "shown";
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
      
      protected function onSlotOver(param1:RegistryEntry) : void
      {
         this.updateStatsTexts(param1);
      }
      
      protected function onSlotOut(param1:RegistryEntry) : void
      {
         this.updateStatsTexts(null);
      }
      
      public function updateStatsTexts(param1:RegistryEntry) : void
      {
         var _loc2_:String = null;
         var _loc3_:String = null;
         var _loc4_:String = null;
         var _loc5_:String = null;
         var _loc6_:String = null;
         var _loc7_:String = null;
         var _loc8_:String = null;
         var _loc9_:String = null;
         var _loc10_:String = null;
         var _loc11_:String = null;
         if(param1 == null)
         {
            this.txtStat1.visible = this.txtStat2.visible = this.txtStat3.visible = this.txtStat4.visible = this.txtStat5.visible = false;
            this.txtStatValue1.visible = this.txtStatValue2.visible = this.txtStatValue3.visible = this.txtStatValue4.visible = this.txtStatValue5.visible = false;
            if(this.txtStat1.text != "")
            {
               this.txtStat1.text = "";
            }
            if(this.txtStat2.text != "")
            {
               this.txtStat2.text = "";
            }
            if(this.txtStat3.text != "")
            {
               this.txtStat3.text = "";
            }
            if(this.txtStat4.text != "")
            {
               this.txtStat4.text = "";
            }
            if(this.txtStat5.text != "")
            {
               this.txtStat5.text = "";
            }
            if(this.txtStatValue1.text != "")
            {
               this.txtStatValue1.text = "";
            }
            if(this.txtStatValue2.text != "")
            {
               this.txtStatValue2.text = "";
            }
            if(this.txtStatValue3.text != "")
            {
               this.txtStatValue3.text = "";
            }
            if(this.txtStatValue4.text != "")
            {
               this.txtStatValue4.text = "";
            }
            if(this.txtStatValue5.text != "")
            {
               this.txtStatValue5.text = "";
            }
         }
         else
         {
            _loc2_ = param1.getDisplayStatName1();
            _loc3_ = param1.getDisplayStatName2();
            _loc4_ = param1.getDisplayStatName3();
            _loc5_ = param1.getDisplayStatName4();
            _loc6_ = param1.getDisplayStatName5();
            if(this.txtStat1.text != _loc2_)
            {
               this.txtStat1.text = _loc2_;
            }
            if(this.txtStat2.text != _loc3_)
            {
               this.txtStat2.text = _loc3_;
            }
            if(this.txtStat3.text != _loc4_)
            {
               this.txtStat3.text = _loc4_;
            }
            if(this.txtStat4.text != _loc5_)
            {
               this.txtStat4.text = _loc5_;
            }
            if(this.txtStat5.text != _loc6_)
            {
               this.txtStat5.text = _loc6_;
            }
            this.txtStat1.visible = _loc2_ != "";
            this.txtStat2.visible = _loc3_ != "";
            this.txtStat3.visible = _loc4_ != "";
            this.txtStat4.visible = _loc5_ != "";
            this.txtStat5.visible = _loc6_ != "";
            _loc7_ = param1.getDisplayStatString(1,0);
            _loc8_ = param1.getDisplayStatString(2,0);
            _loc9_ = param1.getDisplayStatString(3,0);
            _loc10_ = param1.getDisplayStatString(4,0);
            _loc11_ = param1.getDisplayStatString(5,0);
            if(this.txtStatValue1.text != _loc7_)
            {
               this.txtStatValue1.text = _loc7_;
            }
            if(this.txtStatValue2.text != _loc8_)
            {
               this.txtStatValue2.text = _loc8_;
            }
            if(this.txtStatValue3.text != _loc9_)
            {
               this.txtStatValue3.text = _loc9_;
            }
            if(this.txtStatValue4.text != _loc10_)
            {
               this.txtStatValue4.text = _loc10_;
            }
            if(this.txtStatValue5.text != _loc11_)
            {
               this.txtStatValue5.text = _loc11_;
            }
            this.txtStatValue1.visible = _loc7_ != "";
            this.txtStatValue2.visible = _loc8_ != "";
            this.txtStatValue3.visible = _loc9_ != "";
            this.txtStatValue4.visible = _loc10_ != "";
            this.txtStatValue5.visible = _loc11_ != "";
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
      }
      
      public function get signalBuyItem() : Signal
      {
         return this._scrollList.signalBuyItem;
      }
      
      // TAS accurate shop input helpers (read-only access to the real list).
      public function tasGetScrollList() : ScrollList
      {
         return this._scrollList;
      }
      
      public function tasIsShown() : Boolean
      {
         return shown;
      }
      
      public function destroy() : void
      {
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
         this.ad = null;
         this.scanlines = null;
         this.tvSweep = null;
         this.listMask = null;
         if(this.sortButton)
         {
            this.sortButton.destroy();
         }
         this.sortButton = null;
         if(this._scrollList)
         {
            this._scrollList.destroy();
         }
         this._scrollList = null;
         this.listTarget = null;
         if(this._tween)
         {
            this._tween.destroy();
         }
         this._tween = null;
         if(stage)
         {
            parent.removeChild(this);
         }
      }
   }
}


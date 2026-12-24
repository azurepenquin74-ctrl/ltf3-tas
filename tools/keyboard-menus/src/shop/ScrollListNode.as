package src.shop
{
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.DisplayObject;
   import flash.display.MovieClip;
   import flash.display.PixelSnapping;
   import flash.events.MouseEvent;
   import flash.filters.GlowFilter;
   import flash.geom.ColorTransform;
   import flash.geom.Matrix;
   import flash.geom.Rectangle;
   import flash.text.TextField;
   import flash.text.TextFormat;
   import lbg.utils.DisplayObjectUtil;
   import lbg.utils.NumberUtils;
   import org.osflash.signals.Signal;
   import src.ItemIcon;
   import src.reg.RegistryEntry;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol1956")]
   public class ScrollListNode extends MovieClip
   {
      
      public static const MAX_FG_CACHE_ENTRIES:int = 64;
      
      protected static var _fgBakeCache:Object = {};
      
      protected static var _fgBakeOrder:Array = [];
      
      protected static const CT_NORMAL:ColorTransform = new ColorTransform();
      
      protected static const CT_OVER:ColorTransform = new ColorTransform(1.15,1.15,1.15);
      
      protected static const CT_DOWN:ColorTransform = new ColorTransform(1.25,1.25,1.25);
      
      public var signalBuyItem:Signal = new Signal(RegistryEntry);
      
      public var signalMouseOver:Signal = new Signal(RegistryEntry);
      
      public var signalMouseOut:Signal = new Signal(RegistryEntry);
      
      public var txtName:TextField;
      
      public var txtCost:TextField;
      
      public var iconTarget:MovieClip;
      
      protected var _icon:ItemIcon;
      
      protected var _entry:RegistryEntry;
      
      protected var _bakedFg:Bitmap;
      
      protected var _bakedEntry:Object;
      
      protected var _fgBaked:Boolean = false;
      
      public function ScrollListNode(param1:RegistryEntry)
      {
         var _loc2_:TextFormat = null;
         super();
         this._entry = param1;
         gotoAndStop(1);
         this.txtName.text = param1.name;
         if(param1.name.length > 13)
         {
            _loc2_ = this.txtName.getTextFormat();
            _loc2_.size = NumberUtils.interpolate2(_loc2_.size as Number,(_loc2_.size as Number) * 0.5,13,24,param1.name.length);
            this.txtName.setTextFormat(_loc2_);
         }
         this.txtCost.text = "$ " + this.itemCost.toFixed();
         this._icon = new ItemIcon(param1.id);
         this._icon.filters = [new GlowFilter(15658734,1,4,4,8,1)];
         addChild(this._icon);
         this._icon.x = this.iconTarget.x;
         this._icon.y = this.iconTarget.y;
         this._icon.setSizeInPixels(45);
         addEventListener(MouseEvent.ROLL_OVER,this.onRollOver2);
         addEventListener(MouseEvent.ROLL_OUT,this.onRollOut2);
         this.cashUpdate(ProfileState.instance.currentGameState.cash.value);
         ShopEngine.singalCashChanged.add(this.cashUpdate);
      }
      
      public static function get fgBakeCacheCount() : int
      {
         return _fgBakeOrder.length;
      }
      
      protected static function evictFgCache() : void
      {
         var _loc1_:int = 0;
         var _loc2_:int = 0;
         var _loc3_:String = null;
         var _loc4_:Object = null;
         var _loc5_:Object = null;
         while(_fgBakeOrder.length > MAX_FG_CACHE_ENTRIES)
         {
            _loc1_ = -1;
            _loc2_ = 0;
            while(_loc2_ < _fgBakeOrder.length)
            {
               _loc5_ = _fgBakeCache[_fgBakeOrder[_loc2_]];
               if(_loc5_ == null || _loc5_.refs <= 0)
               {
                  _loc1_ = _loc2_;
                  break;
               }
               _loc2_++;
            }
            if(_loc1_ < 0)
            {
               _loc1_ = 0;
            }
            _loc3_ = _fgBakeOrder.splice(_loc1_,1)[0];
            _loc4_ = _fgBakeCache[_loc3_];
            delete _fgBakeCache[_loc3_];
            if(_loc4_ != null)
            {
               _loc4_.evicted = true;
               if(_loc4_.refs <= 0 && _loc4_.bmd != null)
               {
                  BitmapData(_loc4_.bmd).dispose();
                  _loc4_.bmd = null;
               }
            }
         }
      }
      
      public function ensureBaked() : void
      {
         var _loc3_:Rectangle = null;
         var _loc4_:Rectangle = null;
         var _loc5_:Rectangle = null;
         var _loc6_:Rectangle = null;
         var _loc7_:Number = NaN;
         var _loc8_:Number = NaN;
         var _loc9_:int = 0;
         var _loc10_:int = 0;
         var _loc11_:Array = null;
         var _loc12_:int = 0;
         var _loc13_:int = 0;
         var _loc14_:BitmapData = null;
         var _loc15_:DisplayObject = null;
         var _loc16_:int = 0;
         if(this._fgBaked || this._entry == null)
         {
            return;
         }
         this._fgBaked = true;
         var _loc1_:String = this._entry.id + "|" + this.txtCost.text;
         var _loc2_:Object = _fgBakeCache[_loc1_];
         if(_loc2_ == null)
         {
            _loc3_ = this._icon.getBounds(this);
            _loc4_ = this.txtName.getBounds(this);
            _loc5_ = this.txtCost.getBounds(this);
            _loc6_ = _loc4_.union(_loc5_);
            if(_loc3_.width > 0 && _loc3_.height > 0)
            {
               _loc6_ = _loc6_.union(_loc3_);
            }
            _loc7_ = 8;
            _loc8_ = 2.5;
            _loc9_ = Math.max(1,Math.ceil((_loc6_.width + _loc7_ * 2) * _loc8_));
            _loc10_ = Math.max(1,Math.ceil((_loc6_.height + _loc7_ * 2) * _loc8_));
            _loc11_ = [];
            _loc12_ = numChildren;
            _loc13_ = 0;
            while(_loc13_ < _loc12_)
            {
               _loc15_ = getChildAt(_loc13_);
               _loc11_.push(_loc15_.visible);
               _loc15_.visible = _loc15_ == this._icon || _loc15_ == this.txtName || _loc15_ == this.txtCost;
               _loc13_++;
            }
            _loc14_ = new BitmapData(_loc9_,_loc10_,true,0);
            _loc14_.draw(this,new Matrix(_loc8_,0,0,_loc8_,(-_loc6_.x + _loc7_) * _loc8_,(-_loc6_.y + _loc7_) * _loc8_),null,null,null,true);
            _loc13_ = 0;
            while(_loc13_ < _loc12_)
            {
               getChildAt(_loc13_).visible = _loc11_[_loc13_];
               _loc13_++;
            }
            _loc2_ = {
               "key":_loc1_,
               "bmd":_loc14_,
               "x":_loc6_.x - _loc7_,
               "y":_loc6_.y - _loc7_,
               "invScale":1 / _loc8_,
               "refs":0,
               "evicted":false
            };
            _fgBakeCache[_loc1_] = _loc2_;
            _fgBakeOrder.push(_loc1_);
            evictFgCache();
         }
         else
         {
            _loc16_ = _fgBakeOrder.indexOf(_loc1_);
            if(_loc16_ >= 0 && _loc16_ < _fgBakeOrder.length - 1)
            {
               _fgBakeOrder.splice(_loc16_,1);
               _fgBakeOrder.push(_loc1_);
            }
         }
         this._bakedEntry = _loc2_;
         ++_loc2_.refs;
         this._bakedFg = new Bitmap(BitmapData(_loc2_.bmd),PixelSnapping.AUTO,true);
         this._bakedFg.x = _loc2_.x;
         this._bakedFg.y = _loc2_.y;
         this._bakedFg.scaleX = this._bakedFg.scaleY = _loc2_.invScale;
         addChild(this._bakedFg);
         this.hideBakedSource();
      }
      
      protected function hideBakedSource() : void
      {
         var _loc2_:DisplayObject = null;
         if(!this._fgBaked)
         {
            return;
         }
         if(this._icon)
         {
            this._icon.visible = false;
         }
         if(this.txtName)
         {
            this.txtName.visible = false;
         }
         if(this.txtCost)
         {
            this.txtCost.visible = false;
         }
         var _loc1_:int = 0;
         while(_loc1_ < numChildren)
         {
            _loc2_ = getChildAt(_loc1_);
            if(_loc2_ is TextField)
            {
               _loc2_.visible = false;
            }
            _loc1_++;
         }
      }
      
      protected function get itemCost() : Number
      {
         var _loc1_:Number = this._entry.statCost.valueAt(0);
         return _loc1_ - ShopEngine.instance.mainScreen.selectedSlot.getItem().totalCostAtCurrentLevel;
      }
      
      private function onScrollListNodeClick(param1:MouseEvent) : void
      {
         this.signalBuyItem.dispatch(this._entry);
      }
      
      // TAS accurate shop input helpers (read-only).
      public function tasEntryId() : String
      {
         return this._entry == null ? "" : String(this._entry.id);
      }
      
      public function tasClickable() : Boolean
      {
         return this.hasEventListener(MouseEvent.CLICK);
      }
      
      private function onRollOver2(param1:MouseEvent) : void
      {
         this.signalMouseOver.dispatch(this._entry);
      }
      
      private function onRollOut2(param1:MouseEvent) : void
      {
         this.signalMouseOut.dispatch(this._entry);
      }
      
      protected function cashUpdate(param1:Number) : void
      {
         if(param1 >= this.itemCost)
         {
            filters = null;
            transform.colorTransform = CT_NORMAL;
            addEventListener(MouseEvent.CLICK,this.onScrollListNodeClick);
            addEventListener(MouseEvent.ROLL_OVER,this.onRollOver);
            addEventListener(MouseEvent.ROLL_OUT,this.onRollOut);
            addEventListener(MouseEvent.MOUSE_DOWN,this.onMouseDown);
            addEventListener(MouseEvent.MOUSE_UP,this.onMouseUp);
         }
         else
         {
            transform.colorTransform = CT_NORMAL;
            DisplayObjectUtil.setObjectSaturation(this,0,0.6);
            removeEventListener(MouseEvent.CLICK,this.onScrollListNodeClick);
            removeEventListener(MouseEvent.ROLL_OVER,this.onRollOver);
            removeEventListener(MouseEvent.ROLL_OUT,this.onRollOut);
            removeEventListener(MouseEvent.MOUSE_DOWN,this.onMouseDown);
            removeEventListener(MouseEvent.MOUSE_UP,this.onMouseUp);
         }
      }
      
      private function onMouseDown(param1:MouseEvent) : void
      {
         transform.colorTransform = CT_DOWN;
         gotoAndStop(3);
         this.hideBakedSource();
      }
      
      private function onMouseUp(param1:MouseEvent) : void
      {
         if(hitTestPoint(param1.stageX,param1.stageY,true))
         {
            transform.colorTransform = CT_OVER;
            gotoAndStop(2);
         }
         else
         {
            transform.colorTransform = CT_NORMAL;
            gotoAndStop(1);
         }
         this.hideBakedSource();
      }
      
      private function onRollOver(param1:MouseEvent) : void
      {
         transform.colorTransform = CT_OVER;
         gotoAndStop(2);
         this.hideBakedSource();
      }
      
      private function onRollOut(param1:MouseEvent) : void
      {
         transform.colorTransform = CT_NORMAL;
         gotoAndStop(1);
         this.hideBakedSource();
      }
      
      public function destroy() : void
      {
         removeEventListener(MouseEvent.CLICK,this.onScrollListNodeClick);
         removeEventListener(MouseEvent.ROLL_OVER,this.onRollOver);
         removeEventListener(MouseEvent.ROLL_OUT,this.onRollOut);
         removeEventListener(MouseEvent.MOUSE_DOWN,this.onMouseDown);
         removeEventListener(MouseEvent.MOUSE_UP,this.onMouseUp);
         removeEventListener(MouseEvent.ROLL_OVER,this.onRollOver2);
         removeEventListener(MouseEvent.ROLL_OUT,this.onRollOut2);
         removeEventListener(MouseEvent.CLICK,this.onScrollListNodeClick);
         ShopEngine.singalCashChanged.remove(this.cashUpdate);
         if(this.signalBuyItem)
         {
            this.signalBuyItem.removeAll();
         }
         if(this.signalMouseOver)
         {
            this.signalMouseOver.removeAll();
         }
         if(this.signalMouseOut)
         {
            this.signalMouseOut.removeAll();
         }
         this.signalBuyItem = null;
         this.signalMouseOver = null;
         this.signalMouseOut = null;
         this.txtName = null;
         this.txtCost = null;
         this.iconTarget = null;
         this._icon = null;
         this._bakedFg = null;
         this._entry = null;
         if(stage)
         {
            parent.removeChild(this);
         }
         while(numChildren >= 1)
         {
            removeChildAt(0);
         }
         if(this._bakedEntry != null)
         {
            --this._bakedEntry.refs;
            if(Boolean(this._bakedEntry.evicted) && Boolean(this._bakedEntry.refs <= 0) && this._bakedEntry.bmd != null)
            {
               BitmapData(this._bakedEntry.bmd).dispose();
               this._bakedEntry.bmd = null;
            }
            this._bakedEntry = null;
         }
      }
   }
}


package src.shop
{
   import flash.display.DisplayObjectContainer;
   import flash.display.InteractiveObject;
   import flash.display.MovieClip;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.geom.Rectangle;
   import lbg.utils.NumberUtils;
   import org.osflash.signals.Signal;
   import src.Main;
   import src.gui.PadNavigator;
   import src.reg.*;
   import src.system.ContentUnlocking;
   import src.system.Input;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol1957")]
   public class ScrollList extends MovieClip
   {
      
      public var signalBuyItem:Signal = new Signal(RegistryEntry);
      
      public var signalMouseOver:Signal = new Signal(RegistryEntry);
      
      public var signalMouseOut:Signal = new Signal(RegistryEntry);
      
      protected const NODE_SPACING:Number = 60;
      
      protected const NODE_SCALE:Number = 1.1;
      
      protected const LIST_MASK_HEIGHT:Number = 356;
      
      protected const SCROLL_SPEED:Number = 4;
      
      protected const SCROLL_DRAG:Number = 0.8;
      
      protected const SCROLL_FROM_KEY_SPEED_MULT:Number = 0.25;
      
      protected var _nodeList:Vector.<ScrollListNode> = new Vector.<ScrollListNode>();
      
      protected var _scrollBar:ScrollBar = new ScrollBar();
      
      protected var _container:Sprite = new Sprite();
      
      protected var _listMask:Sprite = new Sprite();
      
      protected var _minScroll:Number = 0;
      
      protected var _maxScroll:Number = -100;
      
      protected var _scrollVy:Number = 0;
      
      protected var _sortFunction:Function;
      
      protected var _lastLoadedType:String;
      
      public function ScrollList(param1:DisplayObjectContainer)
      {
         super();
         addChild(this._container);
         addChild(this._scrollBar);
         this._scrollBar.x = 268.75;
         this._container.mask = param1;
         Input.instance.basicCommands.mouseWheelDown.signalCommandDown.add(this.scrollUp);
         Input.instance.basicCommands.mouseWheelUp.signalCommandDown.add(this.scrollDown);
         Main.unsafeTickSignal.add(this.tick);
         PadNavigator.signalFocused.add(this.scrollToShow);
         this._scrollBar.signalScroll.add(this.forceScrollPosition);
         this.updateSortMethod(null);
      }
      
      protected function tick(param1:Number) : void
      {
         var _loc2_:Number = NaN;
         _loc2_ = Main.frames(param1);
         if(Input.metaDown.isDown)
         {
            this.scrollDown(this.SCROLL_FROM_KEY_SPEED_MULT * _loc2_);
         }
         else if(Input.instance.basicCommands.metaUp.isDown)
         {
            this.scrollUp(this.SCROLL_FROM_KEY_SPEED_MULT * _loc2_);
         }
         if(this._scrollVy == 0)
         {
            return;
         }
         this._container.y += this._scrollVy * _loc2_;
         this._scrollVy *= Math.pow(this.SCROLL_DRAG,_loc2_);
         if(Math.abs(this._scrollVy) <= 0.1)
         {
            this._scrollVy = 0;
         }
         if(this._container.y >= this._minScroll)
         {
            this._container.y = this._minScroll;
            this._scrollVy = 0;
         }
         else if(this._container.y <= this._maxScroll)
         {
            this._container.y = this._maxScroll;
            this._scrollVy = 0;
         }
         this._scrollBar.updateSliderPos(NumberUtils.interpolate2(0,1,this._minScroll,this._maxScroll,this._container.y,1));
         this.showNodesInView();
      }
      
      protected function scrollUp(param1:Number = 2.1) : void
      {
         this._scrollVy += this.SCROLL_SPEED * param1;
      }
      
      protected function scrollDown(param1:Number = 2.1) : void
      {
         this._scrollVy -= this.SCROLL_SPEED * param1;
      }
      
      protected function scrollToShow(param1:InteractiveObject) : void
      {
         if(!this._container.contains(param1) || this._container.mask == null || this._container.parent == null)
         {
            return;
         }
         var _loc2_:Rectangle = this._container.mask.getBounds(this._container.parent);
         var _loc3_:Rectangle = param1.getBounds(this._container.parent);
         var _loc4_:Number = this.NODE_SPACING * this.NODE_SCALE;
         if(_loc3_.top - _loc4_ < _loc2_.top)
         {
            this._container.y += _loc2_.top - (_loc3_.top - _loc4_);
         }
         else if(_loc3_.bottom + _loc4_ > _loc2_.bottom)
         {
            this._container.y -= _loc3_.bottom + _loc4_ - _loc2_.bottom;
         }
         this._container.y = NumberUtils.constrain(this._container.y,this._maxScroll,this._minScroll);
         this._scrollVy = 0;
         this._scrollBar.updateSliderPos(NumberUtils.interpolate2(0,1,this._minScroll,this._maxScroll,this._container.y,1));
         this.showNodesInView();
      }
      
      protected function forceScrollPosition(param1:Number) : void
      {
         this._container.y = NumberUtils.interpolate(this._minScroll,this._maxScroll,param1);
         this.showNodesInView();
      }
      
      protected function showNodesInView() : void
      {
         var _loc2_:ScrollListNode = null;
         var _loc3_:Rectangle = null;
         var _loc4_:Boolean = false;
         var _loc1_:Rectangle = this._container.mask.getBounds(this);
         for each(_loc2_ in this._nodeList)
         {
            _loc3_ = _loc2_.getBounds(this);
            _loc4_ = _loc3_.bottom + 8 > _loc1_.top && _loc3_.top - 8 < _loc1_.bottom;
            _loc2_.visible = _loc4_;
            if(_loc4_)
            {
               _loc2_.ensureBaked();
            }
         }
      }
      
      protected function resetScrollPosition() : void
      {
         this.forceScrollPosition(0);
         this._scrollBar.updateSliderPos(0);
      }
      
      public function loadItemList(param1:String) : void
      {
         var _loc5_:ScrollListNode = null;
         this._lastLoadedType = param1;
         this.clearList();
         var _loc2_:Vector.<RegistryEntry> = Registry.getEntriesOfType(param1);
         _loc2_ = ContentUnlocking.filterLockedItemsOut(_loc2_);
         var _loc3_:* = _loc2_.sort(this._sortFunction);
         var _loc4_:int = 0;
         while(_loc4_ < _loc3_.length)
         {
            _loc5_ = new ScrollListNode(_loc3_[_loc4_]);
            _loc5_.scaleX = _loc5_.scaleY = this.NODE_SCALE;
            _loc5_.signalBuyItem.add(this.buyItemTriggered);
            _loc5_.signalMouseOver.add(this.signalMouseOver.dispatch);
            _loc5_.signalMouseOut.add(this.signalMouseOut.dispatch);
            this._nodeList.push(_loc5_);
            this._container.addChild(_loc5_);
            _loc5_.y = _loc4_ * this.NODE_SPACING;
            _loc4_++;
         }
         this._maxScroll = -(this._nodeList.length * this.NODE_SPACING - this.LIST_MASK_HEIGHT);
         if(this._maxScroll >= 0)
         {
            this._maxScroll = 0;
            this._scrollBar.visible = false;
         }
         else
         {
            this._scrollBar.visible = true;
         }
         this.showNodesInView();
      }
      
      protected function buyItemTriggered(param1:RegistryEntry) : void
      {
         this.signalBuyItem.dispatch(param1);
      }
      
      // TAS accurate shop input helpers (read-only list/scroll inspection; the
      // real wheel/tick physics still do all scrolling).
      public function tasFindNodeById(param1:String) : ScrollListNode
      {
         var _loc2_:int = 0;
         while(_loc2_ < this._nodeList.length)
         {
            if(String(this._nodeList[_loc2_].tasEntryId()) == String(param1)) { return this._nodeList[_loc2_]; }
            _loc2_++;
         }
         return null;
      }
      
      public function tasNodeIsVisible(param1:ScrollListNode) : Boolean
      {
         if(param1 == null || this._container == null || this._container.mask == null) { return false; }
         var _loc2_:Rectangle = this._container.mask.getBounds(this);
         var _loc3_:Rectangle = param1.getBounds(this);
         return _loc3_.bottom + 8 > _loc2_.top && _loc3_.top - 8 < _loc2_.bottom;
      }
      
      public function tasNodeCenterInMask(param1:ScrollListNode) : Boolean
      {
         if(param1 == null || this._container == null || this._container.mask == null) { return false; }
         var _loc2_:Rectangle = this._container.mask.getBounds(this);
         var _loc3_:Rectangle = param1.getBounds(this);
         var _loc4_:Number = _loc3_.x + _loc3_.width / 2;
         var _loc5_:Number = _loc3_.y + _loc3_.height / 2;
         return _loc4_ >= _loc2_.x && _loc4_ <= _loc2_.x + _loc2_.width && _loc5_ >= _loc2_.y && _loc5_ <= _loc2_.y + _loc2_.height;
      }
      
      public function tasNodeIsFullyInMask(param1:ScrollListNode) : Boolean
      {
         if(param1 == null || this._container == null || this._container.mask == null) { return false; }
         var _loc2_:Rectangle = this._container.mask.getBounds(this);
         var _loc3_:Rectangle = param1.getBounds(this);
         return _loc3_.top >= _loc2_.top - 1 && _loc3_.bottom <= _loc2_.bottom + 1;
      }
      
      public function tasListInfo() : String
      {
         return "type=" + String(this._lastLoadedType) + "|count=" + String(this._nodeList.length) + "|y=" + String(int(this._container.y)) + "|vy=" + String(int(this._scrollVy * 100) / 100) + "|min=" + String(int(this._minScroll)) + "|max=" + String(int(this._maxScroll));
      }
      
      // TAS accurate shop input helper (read-only): minimum number of stock
      // SortButton clicks (0..2 cycles price -> name -> magic -> price) from
      // the current ProfileState.shopSortMethod needed to make the requested
      // unlocked entry appear in the visible top rows with no scroll. Returns
      // -1 if no sort mode shows it in the top rows (caller then uses the real
      // scroll wheel path). Does not mutate the sort mode or the list.
      public function tasSortClicksForVisible(param1:String) : int
      {
         try
         {
            if(this._lastLoadedType == null || this._lastLoadedType == "") { return -1; }
            var entries:Vector.<RegistryEntry> = Registry.getEntriesOfType(this._lastLoadedType);
            entries = ContentUnlocking.filterLockedItemsOut(entries);
            if(entries == null || entries.length == 0) { return -1; }
            var modes:Array = ["price","name","magic"];
            var cur:String = String(ProfileState.instance.shopSortMethod);
            var curIdx:int = modes.indexOf(cur);
            if(curIdx < 0) { curIdx = 0; }
            var clicks:int = 0;
            while(clicks < 3)
            {
               var mode:String = String(modes[(curIdx + clicks) % 3]);
               var sorted:Vector.<RegistryEntry> = new Vector.<RegistryEntry>();
               var k:int = 0;
               while(k < entries.length)
               {
                  sorted.push(entries[k]);
                  k++;
               }
               if(mode == "name") { sorted.sort(this.sortByName); }
               else if(mode == "magic") { sorted.sort(this.sortByIndex); }
               else { sorted.sort(this.sortByPrice); }
               var idx:int = -1;
               var i:int = 0;
               while(i < sorted.length)
               {
                  if(String(sorted[i].id) == String(param1)) { idx = i; break; }
                  i++;
               }
               if(idx >= 0 && idx < 6) { return clicks; }
               clicks++;
            }
         }
         catch(_tasSortVisE:Error) {}
         return -1;
      }

      protected function clearList() : void
      {
         var _loc1_:ScrollListNode = null;
         for each(_loc1_ in this._nodeList)
         {
            _loc1_.destroy();
         }
         this._nodeList = new Vector.<ScrollListNode>();
         this.resetScrollPosition();
      }
      
      protected function sortByIndex(param1:RegistryEntry, param2:RegistryEntry) : Number
      {
         if(param1.index < param2.index)
         {
            return -1;
         }
         if(param1.index > param2.index)
         {
            return 1;
         }
         return 0;
      }
      
      protected function sortByPrice(param1:RegistryEntry, param2:RegistryEntry) : Number
      {
         if(param1.statCost.valueAt(0) < param2.statCost.valueAt(0))
         {
            return -1;
         }
         if(param1.statCost.valueAt(0) > param2.statCost.valueAt(0))
         {
            return 1;
         }
         return 0;
      }
      
      protected function sortByName(param1:RegistryEntry, param2:RegistryEntry) : Number
      {
         if(param1.name < param2.name)
         {
            return -1;
         }
         if(param1.name > param2.name)
         {
            return 1;
         }
         return 0;
      }
      
      public function updateSortMethod(param1:Event) : void
      {
         var _loc2_:Function = this._sortFunction;
         switch(ProfileState.instance.shopSortMethod)
         {
            case SortButton.EVENT_SORT_BY_PRICE:
               this._sortFunction = this.sortByPrice;
               break;
            case SortButton.EVENT_SORT_BY_NAME:
               this._sortFunction = this.sortByName;
               break;
            case SortButton.EVENT_SORT_BY_MAGIC:
               this._sortFunction = this.sortByIndex;
               break;
            default:
               this._sortFunction = this.sortByPrice;
         }
         if(this._sortFunction != _loc2_)
         {
            this.clearList();
            this.loadItemList(this._lastLoadedType);
         }
      }
      
      public function destroy() : void
      {
         var _loc1_:ScrollListNode = null;
         Input.instance.basicCommands.mouseWheelDown.signalCommandDown.remove(this.scrollUp);
         Input.instance.basicCommands.mouseWheelUp.signalCommandDown.remove(this.scrollDown);
         Main.unsafeTickSignal.remove(this.tick);
         PadNavigator.signalFocused.remove(this.scrollToShow);
         if(Boolean(this._scrollBar) && Boolean(this._scrollBar.signalScroll))
         {
            this._scrollBar.signalScroll.remove(this.forceScrollPosition);
         }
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
         for each(_loc1_ in this._nodeList)
         {
            _loc1_.destroy();
         }
         if(this._scrollBar)
         {
            this._scrollBar.destroy();
         }
         this._scrollBar = null;
         this._nodeList = null;
         this._container = null;
         this._scrollBar = null;
         this._listMask = null;
         this._sortFunction = null;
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


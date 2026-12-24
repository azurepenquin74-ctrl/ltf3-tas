package src.game.gameobjects.obstacles
{
   import src.gui.MainMenu;
   import flash.display.BitmapData;
   import flash.display.BitmapDataChannel;
   import flash.display.DisplayObject;
   import flash.display.MovieClip;
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.geom.Matrix;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import lbg.utils.NumberUtils;
   import lbg.utils.Trig;
   import src.Main;
   import src.game.GameCamera;
   import src.game.gameobjects.player.Player;
   
   public class ShatteredObstacle extends Sprite
   {
      
      protected static const SHARDS:int = 7;
      
      protected static const MAX_SHATTERING:int = 4;
      
      protected static const MAX_PICTURE_SIZE:Number = 384;
      
      protected static const LIFE_TICKS:Number = 45;
      
      protected static const GROWTH:Number = 0.9;
      
      protected static const WHOLE_GROWTH:Number = -0.45;
      
      protected static const BURST_SPEED:Number = 0.06;
      
      protected static const PLAYER_SPEED_SHARE:Number = 0.55;
      
      protected static const GRAVITY:Number = 0.35;
      
      protected static const DRAG:Number = 0.97;
      
      protected static var _shattering:Vector.<ShatteredObstacle> = new Vector.<ShatteredObstacle>();
      
      protected var _picture:BitmapData;
      
      protected var _shardPicture:BitmapData;
      
      protected var _pieces:Vector.<DisplayObject> = new Vector.<DisplayObject>();
      
      protected var _growths:Vector.<Number> = new Vector.<Number>();
      
      protected var _velocities:Vector.<Point> = new Vector.<Point>();
      
      protected var _spins:Vector.<Number> = new Vector.<Number>();
      
      protected var _age:Number = 0;
      
      public function ShatteredObstacle(param1:MovieClip, param2:Player, param3:Vector.<Rectangle>)
      {
         var _loc15_:Point = null;
         var _loc23_:Number = NaN;
         var _loc25_:Shape = null;
         var _loc26_:Rectangle = null;
         var _loc27_:BitmapData = null;
         var _loc28_:BitmapData = null;
         var _loc29_:Number = NaN;
         var _loc30_:Point = null;
         var _loc31_:Vector.<Point> = null;
         var _loc32_:Number = NaN;
         var _loc33_:Number = NaN;
         var _loc34_:int = 0;
         var _loc35_:Vector.<Point> = null;
         var _loc36_:Number = NaN;
         var _loc37_:Number = NaN;
         var _loc38_:Array = null;
         var _loc39_:Point = null;
         var _loc40_:Object = null;
         var _loc41_:* = 0;
         var _loc42_:Vector.<Point> = null;
         var _loc43_:Point = null;
         var _loc44_:Point = null;
         var _loc45_:Shape = null;
         var _loc46_:Matrix = null;
         var _loc47_:Point = null;
         var _loc48_:Point = null;
         var _loc49_:Number = NaN;
         var _loc50_:Point = null;
         var _loc51_:Shape = null;
         var _loc52_:Point = null;
         var _loc53_:Matrix = null;
         var _loc54_:Sprite = null;
         var _loc55_:Point = null;
         super();
         _shattering.push(this);
         GameCamera.instance.addChildToMovingLayer(this,1);
         var _loc4_:Rectangle = param1.getBounds(param1);
         var _loc5_:Matrix = param1.transform.concatenatedMatrix;
         var _loc6_:Number = Math.sqrt(_loc5_.a * _loc5_.a + _loc5_.b * _loc5_.b);
         _loc6_ = Math.min(_loc6_,MAX_PICTURE_SIZE / Math.max(_loc4_.width,_loc4_.height,1));
         var _loc7_:int = Math.max(1,Math.ceil(_loc4_.width * _loc6_));
         var _loc8_:int = Math.max(1,Math.ceil(_loc4_.height * _loc6_));
         var _loc9_:Matrix = new Matrix(1,0,0,1,-_loc4_.x,-_loc4_.y);
         _loc9_.scale(_loc6_,_loc6_);
         this._picture = new BitmapData(_loc7_,_loc8_,true,0);
         this._picture.draw(param1,_loc9_,param1.transform.colorTransform,null,null,true);
         param1.stop();
         if(param1.parent)
         {
            param1.parent.removeChild(param1);
         }
         var _loc10_:BitmapData = this._picture;
         if(param3)
         {
            _loc25_ = new Shape();
            _loc25_.graphics.beginFill(0);
            for each(_loc26_ in param3)
            {
               _loc25_.graphics.drawEllipse(_loc26_.x,_loc26_.y,_loc26_.width,_loc26_.height);
            }
            _loc25_.graphics.endFill();
            _loc27_ = new BitmapData(_loc7_,_loc8_,false,16777215);
            _loc27_.draw(_loc25_,_loc9_,null,null,null,true);
            _loc28_ = new BitmapData(_loc7_,_loc8_,true,0);
            _loc28_.copyChannel(_loc27_,_loc28_.rect,new Point(),BitmapDataChannel.RED,BitmapDataChannel.ALPHA);
            _loc10_ = new BitmapData(_loc7_,_loc8_,true,0);
            _loc10_.copyPixels(this._picture,this._picture.rect,new Point(),_loc28_,new Point(),false);
            _loc27_.dispose();
            _loc28_.dispose();
            this._shardPicture = _loc10_;
         }
         var _loc11_:Matrix = _loc9_.clone();
         _loc11_.invert();
         _loc11_.concat(param1.transform.matrix);
         var _loc12_:Point = _loc9_.transformPoint(param1.globalToLocal(param2.getMovieClip().localToGlobal(new Point())));
         var _loc13_:Point = new Point(_loc7_ / 2,_loc8_ / 2);
         var _loc14_:Point = _loc12_.subtract(_loc13_);
         if(_loc14_.length > 0)
         {
            _loc14_.normalize(Math.min(_loc7_,_loc8_) * 0.25);
         }
         _loc15_ = _loc13_.add(_loc14_);
         var _loc16_:Array = [new Point(0,0),new Point(_loc7_,0),new Point(_loc7_,_loc8_),new Point(0,_loc8_)];
         var _loc17_:Number = MainMenu.tasRandom("obstacleAI") * Math.PI * 2;
         var _loc18_:Vector.<Number> = new Vector.<Number>();
         var _loc19_:Vector.<Vector.<Point>> = new Vector.<Vector.<Point>>();
         var _loc20_:int = 0;
         while(_loc20_ < SHARDS)
         {
            _loc29_ = _loc17_ + (_loc20_ + NumberUtils.randomBoth(0.3)) * Math.PI * 2 / SHARDS;
            _loc18_.push(_loc29_);
            _loc30_ = edgeHit(_loc15_,_loc29_,_loc7_,_loc8_);
            _loc31_ = new Vector.<Point>();
            _loc31_.push(_loc15_);
            for each(_loc32_ in [0.35,0.7])
            {
               _loc33_ = NumberUtils.randomBoth(0.1) * Point.distance(_loc15_,_loc30_);
               _loc31_.push(new Point(_loc15_.x + (_loc30_.x - _loc15_.x) * _loc32_ - Math.sin(_loc29_) * _loc33_,_loc15_.y + (_loc30_.y - _loc15_.y) * _loc32_ + Math.cos(_loc29_) * _loc33_));
            }
            _loc31_.push(_loc30_);
            _loc19_.push(_loc31_);
            _loc20_++;
         }
         var _loc21_:Number = Math.max(_loc4_.width,_loc4_.height) * Math.abs(param1.scaleX);
         var _loc22_:Number = Trig.vectorX(param2.speed * PLAYER_SPEED_SHARE,param2.speedAngle);
         _loc23_ = Trig.vectorY(param2.speed * PLAYER_SPEED_SHARE,param2.speedAngle);
         _loc20_ = 0;
         while(_loc20_ < SHARDS)
         {
            _loc34_ = (_loc20_ + 1) % SHARDS;
            _loc35_ = _loc19_[_loc20_].concat();
            _loc36_ = _loc18_[_loc20_];
            _loc37_ = _loc18_[_loc34_] < _loc36_ ? _loc18_[_loc34_] + Math.PI * 2 : _loc18_[_loc34_];
            _loc38_ = [];
            for each(_loc39_ in _loc16_)
            {
               _loc49_ = Math.atan2(_loc39_.y - _loc15_.y,_loc39_.x - _loc15_.x);
               while(_loc49_ < _loc36_)
               {
                  _loc49_ += Math.PI * 2;
               }
               if(_loc49_ < _loc37_)
               {
                  _loc38_.push({
                     "point":_loc39_,
                     "angle":_loc49_
                  });
               }
            }
            _loc38_.sortOn("angle",Array.NUMERIC);
            for each(_loc40_ in _loc38_)
            {
               _loc35_.push(_loc40_.point);
            }
            _loc41_ = int(_loc19_[_loc34_].length - 1);
            while(_loc41_ > 0)
            {
               _loc35_.push(_loc19_[_loc34_][_loc41_]);
               _loc41_--;
            }
            _loc42_ = new Vector.<Point>();
            _loc43_ = new Point();
            for each(_loc44_ in _loc35_)
            {
               _loc50_ = _loc11_.transformPoint(_loc44_);
               _loc42_.push(_loc50_);
               _loc43_.x += _loc50_.x / _loc35_.length;
               _loc43_.y += _loc50_.y / _loc35_.length;
            }
            _loc45_ = new Shape();
            _loc46_ = _loc11_.clone();
            _loc46_.translate(-_loc43_.x,-_loc43_.y);
            _loc45_.graphics.beginBitmapFill(_loc10_,_loc46_,false,true);
            _loc45_.graphics.moveTo(_loc42_[0].x - _loc43_.x,_loc42_[0].y - _loc43_.y);
            _loc41_ = 1;
            while(_loc41_ < _loc42_.length)
            {
               _loc45_.graphics.lineTo(_loc42_[_loc41_].x - _loc43_.x,_loc42_[_loc41_].y - _loc43_.y);
               _loc41_++;
            }
            _loc45_.graphics.endFill();
            _loc45_.x = _loc43_.x;
            _loc45_.y = _loc43_.y;
            addChild(_loc45_);
            this._pieces.push(_loc45_);
            this._growths.push(GROWTH);
            _loc47_ = _loc11_.transformPoint(_loc15_);
            _loc48_ = _loc43_.subtract(_loc47_);
            _loc48_.normalize(_loc21_ * BURST_SPEED * NumberUtils.randomRange(0.6,1.4));
            this._velocities.push(new Point(_loc48_.x + _loc22_,_loc48_.y + _loc23_));
            this._spins.push(NumberUtils.randomBoth(6));
            _loc20_++;
         }
         var _loc24_:Matrix = _loc9_.clone();
         _loc24_.invert();
         for each(_loc26_ in param3)
         {
            _loc51_ = new Shape();
            _loc51_.graphics.beginBitmapFill(this._picture,_loc24_,false,true);
            _loc51_.graphics.drawEllipse(_loc26_.x,_loc26_.y,_loc26_.width,_loc26_.height);
            _loc51_.graphics.endFill();
            _loc52_ = param1.transform.matrix.transformPoint(new Point(_loc26_.x + _loc26_.width / 2,_loc26_.y + _loc26_.height / 2));
            _loc53_ = param1.transform.matrix;
            _loc53_.translate(-_loc52_.x,-_loc52_.y);
            _loc51_.transform.matrix = _loc53_;
            _loc54_ = new Sprite();
            _loc54_.addChild(_loc51_);
            _loc54_.x = _loc52_.x;
            _loc54_.y = _loc52_.y;
            addChild(_loc54_);
            this._pieces.push(_loc54_);
            this._growths.push(WHOLE_GROWTH);
            _loc55_ = _loc52_.subtract(_loc11_.transformPoint(_loc15_));
            if(_loc55_.length > 0)
            {
               _loc55_.normalize(_loc21_ * BURST_SPEED * 0.5);
            }
            this._velocities.push(new Point(_loc55_.x + _loc22_,_loc55_.y + _loc23_));
            this._spins.push(NumberUtils.randomBoth(3));
         }
         Main.unsafeTickSignal.add(this.tick);
      }
      
      public static function get hasRoom() : Boolean
      {
         var _loc1_:* = int(_shattering.length - 1);
         while(_loc1_ >= 0)
         {
            if(_shattering[_loc1_].stage == null)
            {
               _shattering[_loc1_].remove();
            }
            _loc1_--;
         }
         return _shattering.length < MAX_SHATTERING;
      }
      
      protected static function edgeHit(param1:Point, param2:Number, param3:Number, param4:Number) : Point
      {
         var _loc5_:Number = Math.cos(param2);
         var _loc6_:Number = Math.sin(param2);
         var _loc7_:Number = Number.MAX_VALUE;
         if(_loc5_ > 0)
         {
            _loc7_ = Math.min(_loc7_,(param3 - param1.x) / _loc5_);
         }
         if(_loc5_ < 0)
         {
            _loc7_ = Math.min(_loc7_,-param1.x / _loc5_);
         }
         if(_loc6_ > 0)
         {
            _loc7_ = Math.min(_loc7_,(param4 - param1.y) / _loc6_);
         }
         if(_loc6_ < 0)
         {
            _loc7_ = Math.min(_loc7_,-param1.y / _loc6_);
         }
         return new Point(param1.x + _loc5_ * _loc7_,param1.y + _loc6_ * _loc7_);
      }
      
      protected function tick(param1:Number) : void
      {
         var _loc5_:DisplayObject = null;
         var _loc6_:Point = null;
         this._age += param1;
         var _loc2_:Number = this._age / LIFE_TICKS;
         if(_loc2_ >= 1)
         {
            this.remove();
            return;
         }
         var _loc3_:Number = Math.pow(DRAG,Main.frames(param1));
         var _loc4_:int = 0;
         while(_loc4_ < this._pieces.length)
         {
            _loc5_ = this._pieces[_loc4_];
            _loc6_ = this._velocities[_loc4_];
            _loc5_.x += _loc6_.x * param1;
            _loc5_.y += _loc6_.y * param1;
            _loc5_.rotation += this._spins[_loc4_] * param1;
            _loc6_.y += GRAVITY * param1;
            _loc6_.x *= _loc3_;
            _loc6_.y *= _loc3_;
            _loc5_.scaleX = _loc5_.scaleY = 1 + this._growths[_loc4_] * _loc2_;
            _loc4_++;
         }
         alpha = Math.min(1,2 - _loc2_ * 2);
      }
      
      protected function remove() : void
      {
         if(_shattering.indexOf(this) < 0)
         {
            return;
         }
         Main.unsafeTickSignal.remove(this.tick);
         if(parent)
         {
            parent.removeChild(this);
         }
         this._picture.dispose();
         if(this._shardPicture)
         {
            this._shardPicture.dispose();
         }
         this._pieces.length = 0;
         _shattering.splice(_shattering.indexOf(this),1);
      }
   }
}


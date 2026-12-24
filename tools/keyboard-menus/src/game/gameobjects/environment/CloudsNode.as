package src.game.gameobjects.environment
{
   import src.gui.MainMenu;
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.MovieClip;
   import flash.display.Sprite;
   import flash.display.StageQuality;
   import flash.filters.BlurFilter;
   import flash.geom.ColorTransform;
   import flash.geom.Matrix;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import lbg.effects.MotionBlurWrapper;
   import lbg.utils.NumberUtils;
   import lbg.utils.Trig;
   import org.osflash.signals.Signal;
   import src.Main;
   import src.game.GameCamera;
   import src.game.GameEngine;
   import src.game.GameMediator;
   import src.system.ProfileState;
   
   public class CloudsNode extends Sprite
   {
      
      public static var blurredImageBudget:Number = 96 * 1024 * 1024;
      
      protected static const BLUR_STEP:Number = 4;
      
      protected static const MAX_BLUR:Number = 255;
      
      protected static var _blurredImages:Object = {};
      
      protected static var _blurredImageBytes:Number = 0;
      
      public var signalReset:Signal = new Signal(CloudsNode);
      
      public var hideAfterReset:Boolean = false;
      
      protected const MIN_TINT:Number = 0;
      
      protected const MAX_TINT:Number = 0.7;
      
      protected const TINT_EASING:Number = 1.25;
      
      protected const LAST_CLOUD_FRAME:uint = 17;
      
      protected const MIN_GROUND_CLEARANCE:Number = 600;
      
      protected var _visual:MovieClip = new DebugCloudsVisual();
      
      protected var _minScale:Number;
      
      protected var _maxScale:Number;
      
      protected var _ownSpeed:Number = 0;
      
      protected var _cachedNodeRadius:Number = 0;
      
      protected var _basicBlurFilter:BlurFilter;
      
      protected var _basicBlurMult:Number = 1.5;
      
      protected var _basicBlurSpeed:Number = 0.1;
      
      protected var _basicBlurSwitchThreshold:Number = 1.25;
      
      protected var _basicBlurX:Number = 0;
      
      protected var _basicBlurY:Number = 0;
      
      protected var _directionalBlur:MotionBlurWrapper;
      
      protected var _stageRect:Rectangle = new Rectangle(0,0,720,540);
      
      protected var _tintAmount:Number = 0;
      
      protected var _blurredBitmap:Bitmap = new Bitmap(null,"auto",true);
      
      protected var _shownImage:Object;
      
      protected var _showingBlurredImage:Boolean = false;
      
      public function CloudsNode(param1:Number, param2:Number, param3:Point, param4:Number, param5:Number)
      {
         super();
         addChild(this._visual);
         this._blurredBitmap.visible = false;
         addChild(this._blurredBitmap);
         this._minScale = param4;
         this._maxScale = param5;
         this.resetCloudsNode(param1,param2,param3,false);
         this.initMotionBlur();
      }
      
      protected function initMotionBlur() : void
      {
         if(ProfileState.instance.optionClouds == "High (blur)")
         {
            this._basicBlurFilter = new BlurFilter(0,0,1);
            GameMediator.updatePlayerMove.add(this.basicBlurVertical);
         }
         else if(ProfileState.instance.optionClouds == "Best (blur)")
         {
            GameMediator.updatePlayerSpeed.add(this.directionalBlur);
            this._directionalBlur = new MotionBlurWrapper(this);
            this._directionalBlur.blurStartSpeed = 5;
            this._directionalBlur.blurEndSpeed = 50;
            this._directionalBlur.blurEasePower = 0.9;
            this._directionalBlur.blurMaxStrength = 110;
            this._directionalBlur.forceBlur();
         }
      }
      
      public function tick(param1:Number, param2:Number, param3:Number, param4:Point) : void
      {
         var _loc5_:Number = NumberUtils.distanceBetween(x,y,param4.x,param4.y);
         if(_loc5_ > param3 + this.nodeRadius)
         {
            this.resetCloudsNode(param2,param3,param4,true);
         }
      }
      
      public function basicBlurVertical(param1:Number, param2:Number) : void
      {
         var _loc3_:Number = NaN;
         var _loc4_:* = undefined;
         var _loc5_:* = undefined;
         var _loc6_:Number = NaN;
         if(visible)
         {
            if(this._visual.currentFrame <= this.LAST_CLOUD_FRAME)
            {
               _loc3_ = Math.max(0.1,Main.frames(Main.instance.frameDelta));
               _loc4_ = 0;
               _loc5_ = Math.abs(param2 / _loc3_ * this._basicBlurMult);
               _loc6_ = NumberUtils.easeShare(this._basicBlurSpeed,_loc3_);
               this._basicBlurX += (_loc4_ - this._basicBlurX) * _loc6_;
               this._basicBlurY += (_loc5_ - this._basicBlurY) * _loc6_;
               this._basicBlurFilter.blurX = this._basicBlurX;
               this._basicBlurFilter.blurY = this._basicBlurY;
               this.showBlur();
               if(Math.abs(param1 / param2) >= this._basicBlurSwitchThreshold)
               {
                  GameMediator.updatePlayerMove.remove(this.basicBlurVertical);
                  GameMediator.updatePlayerMove.add(this.basicBlurHorizontal);
               }
            }
            else
            {
               this.showVector();
            }
         }
      }
      
      public function basicBlurHorizontal(param1:Number, param2:Number) : void
      {
         var _loc3_:Number = NaN;
         var _loc4_:* = undefined;
         var _loc5_:* = undefined;
         var _loc6_:Number = NaN;
         if(visible)
         {
            if(this._visual.currentFrame <= this.LAST_CLOUD_FRAME)
            {
               _loc3_ = Math.max(0.1,Main.frames(Main.instance.frameDelta));
               _loc4_ = Math.abs(param1 / _loc3_ * this._basicBlurMult);
               _loc5_ = 0;
               _loc6_ = NumberUtils.easeShare(this._basicBlurSpeed,_loc3_);
               this._basicBlurX += (_loc4_ - this._basicBlurX) * _loc6_;
               this._basicBlurY += (_loc5_ - this._basicBlurY) * _loc6_;
               this._basicBlurFilter.blurX = this._basicBlurX;
               this._basicBlurFilter.blurY = this._basicBlurY;
               this.showBlur();
               if(Math.abs(param2 / param1) >= this._basicBlurSwitchThreshold)
               {
                  GameMediator.updatePlayerMove.remove(this.basicBlurHorizontal);
                  GameMediator.updatePlayerMove.add(this.basicBlurVertical);
               }
            }
            else
            {
               this.showVector();
            }
         }
      }
      
      public function directionalBlur(param1:Number, param2:*) : void
      {
         if(alpha < 1 || !visible)
         {
            return;
         }
         var _loc3_:Rectangle = getRect(stage);
         if(_loc3_.intersects(this._stageRect))
         {
            this._directionalBlur.blurFromDisplacement(param1,Trig.toRadians(param2));
         }
      }
      
      public function resetCloudsNode(param1:Number, param2:Number, param3:Point, param4:Boolean = true) : void
      {
         var _loc5_:int = this.hideAfterReset ? int(MainMenu.tasRandRange("clouds", this.LAST_CLOUD_FRAME + 1,this._visual.totalFrames,true)) : int(MainMenu.tasRandRange("clouds", 1,this.LAST_CLOUD_FRAME,true));
         if(this._visual.currentFrame != _loc5_)
         {
            this._visual.gotoAndStop(_loc5_);
         }
         var _loc6_:Number = MainMenu.tasRandRange("clouds", this._minScale,this._maxScale);
         this._visual.scaleX = this._visual.scaleY = _loc6_;
         if(MainMenu.tasRandom("clouds") <= 0.5)
         {
            if(this._visual.currentFrame == 17)
            {
               this._visual.scaleX = Math.abs(this._visual.scaleX);
            }
            else
            {
               this._visual.scaleX = -this._visual.scaleX;
            }
         }
         var _loc7_:Number = this._visual.width;
         var _loc8_:Number = this._visual.height;
         this._cachedNodeRadius = Math.sqrt(_loc8_ * _loc8_ + _loc7_ * _loc7_) / 2;
         this._tintAmount = NumberUtils.interpolate2(this.MIN_TINT,this.MAX_TINT,this._maxScale,this._minScale,_loc6_,this.TINT_EASING);
         var _loc9_:Number = NumberUtils.interpolate2(1,0.6,this._maxScale,this._minScale,_loc6_,this.TINT_EASING);
         var _loc10_:Number = NumberUtils.interpolate2(1,1.25,this._maxScale,this._minScale,_loc6_,this.TINT_EASING);
         var _loc11_:uint = GameMediator.skyColor;
         var _loc12_:Number = _loc11_ >> 16 & 0xFF;
         var _loc13_:Number = _loc11_ >> 8 & 0xFF;
         var _loc14_:Number = _loc11_ & 0xFF;
         var _loc15_:Number = 0.212671 * _loc12_ + 0.71516 * _loc13_ + 0.072169 * _loc14_;
         var _loc16_:Number = this._tintAmount * _loc10_;
         var _loc17_:Number = (1 - this._tintAmount) * _loc10_;
         transform.colorTransform = new ColorTransform(_loc17_,_loc17_,_loc17_,1,(_loc15_ + (_loc12_ - _loc15_) * _loc9_) * _loc16_,(_loc15_ + (_loc13_ - _loc15_) * _loc9_) * _loc16_,(_loc15_ + (_loc14_ - _loc15_) * _loc9_) * _loc16_);
         this.moveToRandomPosition(param2,param1,param3,param4);
         this.signalReset.dispatch(this);
      }
      
      protected function moveToRandomPosition(param1:Number, param2:Number, param3:Point, param4:Boolean) : void
      {
         var _loc5_:Number = NaN;
         var _loc10_:Number = NaN;
         var _loc11_:Number = NaN;
         if(param4)
         {
            _loc5_ = param1 + this.nodeRadius + MainMenu.tasRandom("clouds") * (param2 - param1);
         }
         else
         {
            _loc5_ = MainMenu.tasRandom("clouds") * (param2 + this.nodeRadius) + 300;
         }
         var _loc6_:Number = MainMenu.tasRandom("clouds") * 360;
         var _loc7_:Number = Trig.vectorX(_loc5_,_loc6_);
         var _loc8_:Number = Trig.vectorY(_loc5_,_loc6_);
         x = param3.x + _loc7_;
         y = param3.y + _loc8_;
         var _loc9_:Number = GameEngine.instance.ground.groundLevel - GameCamera.originY - this.MIN_GROUND_CLEARANCE;
         if(y + this._cachedNodeRadius > _loc9_ - 1000)
         {
            _loc10_ = this._visual.getBounds(this).bottom;
            _loc11_ = _loc9_ - _loc10_;
            if(y > _loc11_)
            {
               if(_loc8_ > 0)
               {
                  y = param3.y - _loc8_;
               }
               if(y > _loc11_)
               {
                  y = _loc11_ - MainMenu.tasRandRange("clouds", 0,3000);
               }
            }
         }
      }
      
      protected function moveOutside(param1:Rectangle) : void
      {
         var _loc2_:Rectangle = getBounds(this.parent);
         var _loc3_:Rectangle = _loc2_.intersection(param1);
         if(_loc3_.isEmpty())
         {
            return;
         }
         if(x <= param1.x + param1.width / 2)
         {
            x -= _loc3_.width;
         }
         else
         {
            x += _loc3_.width;
         }
         if(y <= param1.y + param1.height / 2)
         {
            y -= _loc3_.height;
         }
         y += _loc3_.height;
      }
      
      public function get nodeRadius() : Number
      {
         return this._cachedNodeRadius;
      }
      
      public function get tintAmount() : Number
      {
         return this._tintAmount;
      }
      
      protected function showVector() : void
      {
         if(!this._showingBlurredImage)
         {
            return;
         }
         this._showingBlurredImage = false;
         this._blurredBitmap.visible = false;
         this._visual.visible = true;
      }
      
      protected function showBlur() : void
      {
         var _loc8_:Object = null;
         var _loc1_:int = Math.round(Math.min(this._basicBlurX,MAX_BLUR) / BLUR_STEP);
         var _loc2_:int = Math.round(Math.min(this._basicBlurY,MAX_BLUR) / BLUR_STEP);
         if(_loc1_ == 0 && _loc2_ == 0)
         {
            this.showVector();
            return;
         }
         var _loc3_:Matrix = this._visual.transform.concatenatedMatrix;
         var _loc4_:Number = Math.max(Math.sqrt(_loc3_.a * _loc3_.a + _loc3_.b * _loc3_.b),0.01);
         var _loc5_:Number = Math.pow(2,Math.ceil(Math.log(_loc4_) / Math.LN2 * 4) / 4);
         if(Math.max(_loc1_,_loc2_) >= 2)
         {
            _loc5_ *= 0.5;
         }
         var _loc6_:String = this._visual.currentFrame + "|" + _loc5_ + "|" + _loc1_ + "|" + _loc2_;
         var _loc7_:Object = _blurredImages[_loc6_];
         if(_loc7_ == null)
         {
            _loc7_ = this.drawBlurredImage(_loc5_,_loc1_ * BLUR_STEP * _loc5_ / _loc4_,_loc2_ * BLUR_STEP * _loc5_ / _loc4_);
            if(_blurredImageBytes + _loc7_.bytes > blurredImageBudget)
            {
               for each(_loc8_ in _blurredImages)
               {
                  _loc8_.cached = false;
                  if(_loc8_.users == 0)
                  {
                     _loc8_.data.dispose();
                  }
               }
               _blurredImages = {};
               _blurredImageBytes = 0;
            }
            _loc7_.cached = true;
            _blurredImages[_loc6_] = _loc7_;
            _blurredImageBytes += _loc7_.bytes;
         }
         if(_loc7_ != this._shownImage)
         {
            this.releaseShownImage();
            this._shownImage = _loc7_;
            ++_loc7_.users;
         }
         this._blurredBitmap.bitmapData = _loc7_.data;
         this._blurredBitmap.smoothing = true;
         this._blurredBitmap.transform.matrix = new Matrix(this._visual.scaleX / _loc5_,0,0,this._visual.scaleY / _loc5_,this._visual.x + this._visual.scaleX * _loc7_.x,this._visual.y + this._visual.scaleY * _loc7_.y);
         if(!this._showingBlurredImage)
         {
            this._showingBlurredImage = true;
            this._visual.visible = false;
            this._blurredBitmap.visible = true;
         }
      }
      
      protected function drawBlurredImage(param1:Number, param2:Number, param3:Number) : Object
      {
         var _loc4_:int = 2 + Math.ceil(param2);
         var _loc5_:int = 2 + Math.ceil(param3);
         var _loc6_:Rectangle = this._visual.getBounds(this._visual);
         var _loc7_:BitmapData = new BitmapData(Math.max(1,Math.ceil(_loc6_.width * param1) + 2 * _loc4_),Math.max(1,Math.ceil(_loc6_.height * param1) + 2 * _loc5_),true,0);
         _loc7_.drawWithQuality(this._visual,new Matrix(param1,0,0,param1,_loc4_ - _loc6_.x * param1,_loc5_ - _loc6_.y * param1),null,null,null,true,StageQuality.LOW);
         _loc7_.applyFilter(_loc7_,_loc7_.rect,new Point(0,0),new BlurFilter(param2,param3,1));
         return {
            "data":_loc7_,
            "x":_loc6_.x - _loc4_ / param1,
            "y":_loc6_.y - _loc5_ / param1,
            "bytes":_loc7_.width * _loc7_.height * 4,
            "users":0,
            "cached":false
         };
      }
      
      protected function releaseShownImage() : void
      {
         if(this._shownImage == null)
         {
            return;
         }
         --this._shownImage.users;
         if(this._shownImage.users == 0 && !this._shownImage.cached)
         {
            this._shownImage.data.dispose();
         }
         this._shownImage = null;
      }
      
      public function destroy() : void
      {
         if(this._blurredBitmap.parent)
         {
            this._blurredBitmap.parent.removeChild(this._blurredBitmap);
         }
         this.releaseShownImage();
         this._blurredBitmap.bitmapData = null;
         if(this._visual.stage)
         {
            this._visual.parent.removeChild(this._visual);
         }
         this._visual = null;
      }
   }
}


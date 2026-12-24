package lbg.utils
{
   import src.gui.MainMenu;
   public class NumberUtils
   {
      
      public function NumberUtils()
      {
         super();
      }
      
      public static function averageArray(param1:Array) : Number
      {
         var _loc3_:Number = NaN;
         var _loc2_:Number = 0;
         for each(_loc3_ in param1)
         {
            _loc2_ += _loc3_;
         }
         return _loc2_ / param1.length;
      }
      
      public static function average(... rest) : Number
      {
         var _loc3_:Number = NaN;
         var _loc2_:Number = 0;
         for each(_loc3_ in rest)
         {
            _loc2_ += _loc3_;
         }
         return _loc2_ / rest.length;
      }
      
      public static function distanceBetween(param1:Number, param2:Number, param3:Number, param4:Number) : Number
      {
         var _loc5_:Number = param1 - param3;
         var _loc6_:Number = param2 - param4;
         return Math.sqrt(_loc5_ * _loc5_ + _loc6_ * _loc6_);
      }
      
      public static function easeShare(param1:Number, param2:Number) : Number
      {
         return param2 == 1 ? param1 : 1 - Math.pow(1 - param1,param2);
      }
      
      public static function interpolate(param1:Number, param2:Number, param3:Number = 0.5, param4:Number = 1, param5:Boolean = true) : Number
      {
         if(param5)
         {
            param3 = NumberUtils.constrain(param3,0,1);
         }
         var _loc6_:Number = param1 + (param2 - param1) * Math.pow(param3,param4);
         if(isNaN(_loc6_))
         {
            return NaN;
         }
         return isNaN(_loc6_) ? 0 : _loc6_;
      }
      
      public static function interpolate2(param1:Number, param2:Number, param3:Number, param4:Number, param5:Number, param6:Number = 1, param7:Boolean = true) : Number
      {
         if(param3 == param4)
         {
            return param2;
         }
         return interpolate(param1,param2,(param5 - param3) / (param4 - param3),param6,param7);
      }
      
      public static function normalize(param1:Number, param2:Number, param3:Number, param4:Boolean = true) : Number
      {
         return interpolate2(0,1,param1,param2,param3,1,param4);
      }
      
      public static function interpolateRotation(param1:Number, param2:Number, param3:Number = 0.5, param4:Number = 1, param5:Boolean = false) : Number
      {
         if(Math.abs(param1 - param2) > 180)
         {
            if(param1 < 0)
            {
               param1 += 360;
            }
            else if(param2 < 0)
            {
               param2 += 360;
            }
         }
         return interpolate(param1,param2,param3,param4,param5);
      }
      
      public static function constrain(param1:Number, param2:Number = 0, param3:Number = 1) : Number
      {
         var _loc4_:Number = NaN;
         if(param2 > param3)
         {
            _loc4_ = param2;
            param2 = param3;
            param3 = param2;
         }
         if(param1 < param2)
         {
            return param2;
         }
         if(param1 > param3)
         {
            return param3;
         }
         return param1;
      }
      
      public static function randomRange(param1:Number, param2:Number, param3:Boolean = false) : Number
      {
         var _loc4_:Number = param1 + MainMenu.tasRandom("num") * (param2 - param1);
         if(param3)
         {
            return Math.round(_loc4_);
         }
         return _loc4_;
      }
      
      public static function randomBoth(param1:Number) : Number
      {
         return (MainMenu.tasRandom("num") - 0.5) * param1;
      }
      
      public static function isNaN(param1:Number) : Boolean
      {
         return param1 != param1;
      }
      
      public static function roundToNearest(param1:Number, param2:Number) : Number
      {
         return Math.round(param2 / param1) * param1;
      }
      
      public static function setPrecison(param1:Number, param2:Number = 0) : Number
      {
         param2 = Math.pow(10,Math.max(0,Math.round(param2)));
         return Math.round(param1 * param2) / param2;
      }
      
      public static function numberDelimiter(param1:Number, param2:String = ",", param3:Number = 3, param4:int = 0) : String
      {
         var _loc5_:String = "";
         var _loc6_:Number = Math.abs(param1);
         if(param4 != 0)
         {
            _loc5_ = String((_loc6_ % 1).toFixed(param4)).substring(1);
         }
         var _loc7_:String = "";
         var _loc8_:String = Math.floor(_loc6_).toString();
         if(_loc8_.indexOf("e") >= 0)
         {
            return (param1 < 0 ? "-" : "") + _loc8_;
         }
         var _loc9_:int = _loc8_.length;
         var _loc10_:int = 0;
         while(~--_loc9_)
         {
            _loc7_ = _loc8_.substr(_loc9_,1) + _loc7_;
            if(++_loc10_ == param3 && Boolean(_loc9_))
            {
               _loc7_ = param2 + _loc7_;
               _loc10_ = 0;
            }
         }
         return (param1 < 0 ? "-" : "") + _loc7_ + _loc5_;
      }
      
      public static function logx(param1:Number, param2:Number = 10) : Number
      {
         return Math.log(param1) / Math.log(param2);
      }
      
      public static function progressiveCap(param1:Number, param2:Number, param3:Number, param4:Number, param5:Number = 0) : Number
      {
         if(param1 <= param2)
         {
            return param1;
         }
         var _loc6_:Number = param1 - param2;
         var _loc7_:Number = param2;
         var _loc8_:Number = 1 - param4;
         while(_loc6_ > param3 && _loc8_ > param5)
         {
            _loc7_ += param3 * _loc8_;
            _loc6_ -= param3;
            _loc8_ = Math.max(_loc8_ - param4,param5);
         }
         return _loc7_ + _loc6_ * _loc8_;
      }
      
      public static function progressiveCap2(param1:Number, param2:Number, param3:Number, param4:Number, param5:Number = 0, param6:Number = 1) : Number
      {
         if(param1 <= param2)
         {
            return param1;
         }
         var _loc7_:Number = (param4 - param2) / param3;
         var _loc8_:Number = param1 - param2;
         var _loc9_:Number = param2;
         var _loc10_:Number = 1;
         var _loc11_:int = 0;
         while(_loc11_ <= param3)
         {
            _loc10_ = NumberUtils.interpolate2(1,param5,0,param3,_loc11_,param6);
            if(_loc8_ <= _loc7_)
            {
               return _loc9_ + _loc8_ * _loc10_;
            }
            _loc9_ += _loc7_ * _loc10_;
            _loc8_ -= _loc7_;
            _loc11_++;
         }
         if(_loc8_ > 0)
         {
            _loc9_ += _loc8_ * param5;
         }
         return _loc9_;
      }
   }
}


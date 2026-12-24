package src.game
{
   import src.gui.MainMenu;
   import lbg.compositetick.ICompositeLeaf;
   import lbg.debug.Log;
   import lbg.utils.NumberUtils;
   import src.reg.Stat;
   import src.system.Global;
   import src.system.ProfileState;
   
   public class WindEngine implements ICompositeLeaf
   {
      
      protected static var _instance:WindEngine;
      
      // TAS testing hook: when true the static wind getter returns 0 so no wind
      // force is applied to the player/visuals. Off by default (stock wind).
      public static var tasWindDisabled:Boolean = false;
      
      protected var _windForceMin:Stat = new Stat();
      
      protected var _windForceMax:Stat = new Stat();
      
      protected var _windDurationMin:Stat = new Stat();
      
      protected var _windDurationMax:Stat = new Stat();
      
      protected var _windPauseMin:Stat = new Stat();
      
      protected var _windPauseMax:Stat = new Stat();
      
      protected var _phaseCounter:Number = 0;
      
      protected var _windBlowing:Boolean = false;
      
      protected var _wind:Number = 0;
      
      protected var _direction:Number = 1;
      
      protected var _targetForce:Number = 0;
      
      protected var _fadeDuration:Number = 0;
      
      protected var _fadeIn:Number = 0;
      
      protected var _fadeOut:Number = 0;
      
      protected var _altitude:Number = 0;
      
      public function WindEngine()
      {
         var _loc1_:Number = NaN;
         super();
         if(_instance != null)
         {
            Log.log("ERROR - WindEngine already instantiated");
            _instance.destroy();
         }
         _instance = this;
         _loc1_ = -100000000;
         this._windForceMin.addLevel(_loc1_,1);
         this._windForceMax.addLevel(_loc1_,3);
         this._windDurationMin.addLevel(_loc1_,100);
         this._windDurationMax.addLevel(_loc1_,250);
         this._windPauseMin.addLevel(_loc1_,150);
         this._windPauseMax.addLevel(_loc1_,400);
         _loc1_ = 0;
         this._windForceMin.addLevel(_loc1_,1);
         this._windForceMax.addLevel(_loc1_,3);
         this._windDurationMin.addLevel(_loc1_,100);
         this._windDurationMax.addLevel(_loc1_,250);
         this._windPauseMin.addLevel(_loc1_,150);
         this._windPauseMax.addLevel(_loc1_,400);
         _loc1_ = Global.spaceAltitude * 0.75;
         this._windForceMin.addLevel(_loc1_,5,2);
         this._windForceMax.addLevel(_loc1_,12,2);
         this._windDurationMin.addLevel(_loc1_,100,2);
         this._windDurationMax.addLevel(_loc1_,500,2);
         this._windPauseMin.addLevel(_loc1_,150,2);
         this._windPauseMax.addLevel(_loc1_,600,2);
         _loc1_ = Global.spaceAltitude * 0.95;
         this._windForceMin.addLevel(_loc1_,0.5);
         this._windForceMax.addLevel(_loc1_,3);
         this._windDurationMin.addLevel(_loc1_,100);
         this._windDurationMax.addLevel(_loc1_,500);
         this._windPauseMin.addLevel(_loc1_,250);
         this._windPauseMax.addLevel(_loc1_,800);
         _loc1_ = Global.spaceAltitude * 1;
         this._windForceMin.addLevel(_loc1_,0);
         this._windForceMax.addLevel(_loc1_,0);
         this._windDurationMin.addLevel(_loc1_,0);
         this._windDurationMax.addLevel(_loc1_,1);
         this._windPauseMin.addLevel(_loc1_,20000);
         this._windPauseMax.addLevel(_loc1_,20000);
         this.startPause(0);
         GameMediator.updatePlayerAltitude.add(this.updateAltitude);
      }
      
      public static function tasSetWindDisabled(param1:Boolean) : String
      {
         tasWindDisabled = param1;
         return "ok|windOff=" + (tasWindDisabled ? "1" : "0") + "|wind=" + String(tasWindDisabled ? 0 : WindEngine.wind);
      }
      
      public static function get wind() : Number
      {
         if(tasWindDisabled)
         {
            return 0;
         }
         var _loc1_:Number = NaN;
         if(_instance)
         {
            _loc1_ = ProfileState.instance.bonusBuffsOn ? ProfileState.instance.bonusItems.bonusWind.statPower : 1;
            return _instance._wind * _instance._direction * _loc1_ * StatHooks.windEffectMult.value;
         }
         return NaN;
      }
      
      private function updateAltitude(param1:Number) : void
      {
         this._altitude = param1;
      }
      
      public function tick(param1:Number) : void
      {
         if(this._windBlowing)
         {
            if(this._fadeIn < this._fadeDuration)
            {
               this._wind = NumberUtils.interpolate2(0,this._targetForce,0,this._fadeDuration,this._fadeIn,1,true);
               this._fadeIn += param1;
            }
            else if(this._phaseCounter > 0)
            {
               this._phaseCounter -= param1;
               this._wind = this._targetForce;
            }
            else if(this._fadeOut < this._fadeDuration)
            {
               this._wind = NumberUtils.interpolate2(0,this._targetForce,this._fadeDuration,0,this._fadeOut,1,true);
               this._fadeOut += param1;
            }
            else
            {
               this.startPause(this._altitude);
            }
         }
         else if(this._phaseCounter > 0)
         {
            this._wind = 0;
            this._phaseCounter -= param1;
         }
         else
         {
            this.startWindGust(this._altitude);
         }
      }
      
      protected function startPause(param1:Number) : void
      {
         this._windBlowing = false;
         this._wind = 0;
         var _loc2_:Number = this._windPauseMin.valueAt(param1);
         var _loc3_:Number = this._windPauseMax.valueAt(param1);
         this._phaseCounter = NumberUtils.interpolate(_loc2_,_loc3_,MainMenu.tasRandom("wind"),1,true);
      }
      
      protected function startWindGust(param1:Number) : void
      {
         this._windBlowing = true;
         this._direction = MainMenu.tasRandom("wind") <= 0.5 ? 1 : -1;
         var _loc2_:Number = this._windDurationMin.valueAt(param1);
         var _loc3_:Number = this._windDurationMax.valueAt(param1);
         this._phaseCounter = NumberUtils.interpolate(_loc2_,_loc3_,MainMenu.tasRandom("wind"),1,true);
         var _loc4_:Number = this._windForceMin.valueAt(param1);
         var _loc5_:Number = this._windForceMax.valueAt(param1);
         this._targetForce = NumberUtils.interpolate(_loc4_,_loc5_,MainMenu.tasRandom("wind"),1,true);
         this._fadeDuration = NumberUtils.interpolate(15,60,MainMenu.tasRandom("wind"),1,true);
         var _temp_1:* = this;
         this._fadeOut = 0;
         _temp_1._fadeIn = 0;
      }
      
      protected function setWind(param1:Number) : void
      {
         this._wind = param1;
      }
      
      public function destroy() : void
      {
         this._windForceMin = null;
         this._windForceMax = null;
         this._windDurationMin = null;
         this._windDurationMax = null;
         this._windPauseMin = null;
         this._windPauseMax = null;
         _instance = null;
      }
   }
}


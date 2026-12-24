package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import lbg.utils.Easing;
   import src.game.gameobjects.obstacles.Obstacle;
   
   public class Drone extends Obstacle
   {
      
      protected var _swingAmount:Number = 25;
      
      protected var _swingCounter:Number = 0;
      
      protected var _swingCounterMax:Number = 100;
      
      protected var _swingingUp:Boolean = true;
      
      protected var _maxAngle:Number;
      
      protected var _minAngle:Number;
      
      public function Drone(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new DroneVisual();
            var _temp_1:* = param1;
            param1.scaleY = 0.4;
            _temp_1.scaleX = 0.4;
            param2 = getShapeCoords("drone",param1.scaleX);
         }
         super(param1,param2);
         _impulsePower = 10;
         setMass(10);
         _life = 150;
         _targetRotation = -10 + MainMenu.tasRandom("obstacleAI") * 20;
         this._minAngle = _targetRotation - this._swingAmount;
         this._maxAngle = _targetRotation + this._swingAmount;
      }
      
      override public function tick(param1:Number) : void
      {
         super.tick(param1);
         if(this._swingingUp)
         {
            this._swingCounter += param1;
            if(this._swingCounter >= this._swingCounterMax)
            {
               this._swingCounter = this._swingCounterMax;
               this._swingingUp = false;
            }
         }
         else
         {
            this._swingCounter -= param1;
            if(this._swingCounter <= 0)
            {
               this._swingCounter = 0;
               this._swingingUp = true;
            }
         }
         _targetRotation = Easing.easeBothInOutQuad(this._swingCounter,this._minAngle,this._maxAngle - this._minAngle,this._swingCounterMax);
      }
   }
}


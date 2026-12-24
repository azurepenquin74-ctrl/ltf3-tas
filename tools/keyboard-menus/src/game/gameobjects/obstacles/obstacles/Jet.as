package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import flash.events.Event;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import src.effects.LineTrail;
   import src.game.GameCamera;
   import src.game.gameobjects.obstacles.Obstacle;
   
   public class Jet extends Obstacle
   {
      
      protected var _targetBehind:MovieClip;
      
      protected var _trail:LineTrail;
      
      public function Jet(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new JetVisual();
            var _temp_1:* = param1;
            param1.scaleY = 1.8;
            _temp_1.scaleX = 1.8;
            param2 = getShapeCoords("jetObstacle",param1.scaleX);
         }
         super(param1,param2);
         keepWhole = new <Rectangle>[new Rectangle(50,-25,70,35)];
         _targetRotation = -10 + MainMenu.tasRandom("obstacleAI") * 20;
         _impulsePower = 20;
         setMass(100);
         _life = 750;
         this._targetBehind = _movieClip.tBehind as MovieClip;
         _movieClip.addEventListener(Event.ADDED_TO_STAGE,this.added);
      }
      
      private function added(param1:Event) : void
      {
         _movieClip.removeEventListener(Event.ADDED_TO_STAGE,this.added);
         this._trail = LineTrail.newLineTrail();
         this._trail.color = 16777215;
         this._trail.baseAlpha = 1;
         this._trail.fadeInLength = 15;
         this._trail.fadeInMinAlpha = 0.5;
         this._trail.fadeInPower = 0.5;
         this._trail.fadeFromLength = 1;
         this._trail.maxSegments = 60;
         this._trail.lineWidth = 18;
         GameCamera.instance.addChildToMovingLayerRelativeTo(this._trail.visual,_movieClip,-1);
      }
      
      override public function tick(param1:Number) : void
      {
         var _loc2_:Point = null;
         var _loc3_:int = 0;
         super.tick(param1);
         if(this._targetBehind)
         {
            _loc2_ = GameCamera.getPositionOnCamera(this._targetBehind);
            _loc3_ = this._trail.passTime(param1);
            if(_loc3_ > 0)
            {
               this._trail.addSegment(_loc2_.x,_loc2_.y);
               this._trail.fadeLine(0.02 * _loc3_);
            }
            this._trail.update();
         }
      }
      
      override public function destroy() : void
      {
         super.destroy();
         if(this._trail)
         {
            this._trail.destroy();
         }
         this._targetBehind = null;
      }
   }
}


package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import lbg.utils.NumberUtils;
   import src.game.gameobjects.obstacles.Obstacle;
   
   public class PaperPlane extends Obstacle
   {
      
      protected var _baseRotation:Number = -10 + MainMenu.tasRandom("obstacleAI") * 20;
      
      protected var _dropRotation:Number = this._baseRotation + 60;
      
      protected var _rotationCounterMax:Number = 100 + MainMenu.tasRandom("obstacleAI") * 150;
      
      protected var _rotationCounter:Number = this._rotationCounterMax;
      
      protected var _straightTime:Number = 10 + MainMenu.tasRandom("obstacleAI") * 70;
      
      public function PaperPlane(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new PaperPlaneVisual();
            param2 = getShapeCoords("paperPlane");
         }
         super(param1,param2);
         if(_movieClip.scaleX < 0)
         {
            this._dropRotation *= -1;
         }
         _life = 15;
         setMass(0.2);
         _impulsePower = 12;
      }
      
      override public function tick(param1:Number) : void
      {
         super.tick(param1);
         if(this._straightTime >= 0)
         {
            this._straightTime -= param1;
         }
         else
         {
            this._rotationCounter -= param1;
         }
         _targetRotation = NumberUtils.interpolate2(this._baseRotation,this._dropRotation,this._rotationCounterMax,0,this._rotationCounter,1.6,true);
      }
   }
}


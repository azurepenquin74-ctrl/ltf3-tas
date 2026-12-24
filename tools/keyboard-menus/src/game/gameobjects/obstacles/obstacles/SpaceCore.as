package src.game.gameobjects.obstacles.obstacles
{
   import src.gui.MainMenu;
   import flash.display.MovieClip;
   import src.system.Global;
   
   public class SpaceCore extends Comet
   {
      
      public function SpaceCore(param1:MovieClip = null, param2:Array = null)
      {
         if(param1 == null)
         {
            param1 = new SpaceCoreVisual();
            var _temp_1:* = param1;
            param1.scaleY = 0.4;
            _temp_1.scaleX = 0.4;
            param2 = getShapeCoords("spaceCore",param1.scaleX);
         }
         super(param1,param2);
         setMass(20);
         _life = 4000;
         this.applyCometMovement();
      }
      
      override protected function applyCometMovement() : void
      {
         _impulsePower = 150;
         vr = 5;
         _drag = 1;
         var _loc1_:Number = _impulsePower * Global.powerPerMassUnit * _body.mass;
         applyForce(this.specialRandom() * vxMult * _loc1_,this.specialRandom() * vyMult * _loc1_);
         applyRotation(this.specialRandom() * vr);
      }
      
      protected function specialRandom() : Number
      {
         var _loc2_:Number = MainMenu.tasRandom("obstacleAI");
         _loc2_ = Math.max(0.6,_loc2_);
         if(MainMenu.tasRandom("obstacleAI") >= 0.5)
         {
            return _loc2_;
         }
         return -_loc2_;
      }
   }
}


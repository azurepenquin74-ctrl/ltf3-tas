package src.game.gameobjects.environment
{
   import src.gui.MainMenu;
   import flash.filters.BlurFilter;
   import flash.geom.Point;
   import src.game.GameMediator;
   import src.system.ProfileState;
   
   public class CloudsOverNode extends CloudsNode
   {
      
      public function CloudsOverNode(param1:Number, param2:Number, param3:Point, param4:Number, param5:Number)
      {
         super(param1,param2,param3,param4,param5);
      }
      
      override protected function initMotionBlur() : void
      {
         if(ProfileState.instance.optionClouds == "High (blur)")
         {
            _basicBlurFilter = new BlurFilter(0,0,1);
            GameMediator.updatePlayerMove.add(basicBlurVertical);
         }
         else if(ProfileState.instance.optionClouds == "Best (blur)")
         {
            _basicBlurFilter = new BlurFilter(0,0,1);
            GameMediator.updatePlayerMove.add(basicBlurVertical);
         }
      }
      
      override public function resetCloudsNode(param1:Number, param2:Number, param3:Point, param4:Boolean = true) : void
      {
         super.resetCloudsNode(param1,param2,param3,param4);
         alpha = 0.2 + MainMenu.tasRandom("clouds") * 0.4;
      }
   }
}


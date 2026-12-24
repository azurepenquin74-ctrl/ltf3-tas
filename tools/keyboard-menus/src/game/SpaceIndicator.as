package src.game
{
   import flash.display.MovieClip;
   import flash.text.TextField;
   import src.Main;
   import src.gui.MainMenu;
   import src.system.Global;
   import src.system.ProfileState;
   
   [Embed(source="/_assets/assets.swf", symbol="symbol3657")]
   public class SpaceIndicator extends MovieClip
   {
      
      public var txtDistance:TextField;
      
      protected const TRIGGER_DISTANCE:Number = 15000;
      
      protected var _fade:Number = 0;
      
      public function SpaceIndicator()
      {
         super();
         alpha = 0;
         visible = false;
         if(!(ProfileState.instance.currentGameState.gameMode == "Story Mode" && ProfileState.instance.currentGameState.gameCompleted.value == true && ProfileState.instance.medals.moonBreaker >= 1))
         {
            GameMediator.updatePlayerAltitude.add(this.onAltChange);
         }
      }
      
      protected function onAltChange(param1:Number) : void
      {
         if(param1 >= Global.spaceAltitude - this.TRIGGER_DISTANCE)
         {
            this._fade = Math.min(1,this._fade + 3 / 256 * Main.frames(Main.instance.lastDelta));
            alpha = this._fade;
            visible = true;
            this.txtDistance.text = Number(Global.spaceAltitude - param1).toFixed(0);
         }
         else
         {
            this._fade = Math.max(0,this._fade - 4 / 256 * Main.frames(Main.instance.lastDelta));
            alpha = this._fade;
            if(this._fade == 0)
            {
               visible = false;
            }
         }
         if(param1 >= Global.spaceAltitude)
         {
            // TAS patch: start the stock space minigame first, then record the
            // exact synchronous hook frame for the TAS bridge (no gameplay
            // change; try/catch is inert if the TAS MainMenu class is absent).
            GameEngine.instance.toSpaceMiniGame();
            try { MainMenu.tasNoteSpaceEntry(param1,Number(Global.spaceAltitude)); } catch(_eTasSpaceNote:Error) {}
            this.destroy();
         }
      }
      
      public function destroy() : void
      {
         GameMediator.updatePlayerAltitude.remove(this.onAltChange);
         this.txtDistance = null;
         while(numChildren >= 1)
         {
            removeChildAt(0);
         }
         if(parent)
         {
            parent.removeChild(this);
         }
      }
   }
}

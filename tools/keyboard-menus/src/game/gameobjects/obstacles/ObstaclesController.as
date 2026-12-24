package src.game.gameobjects.obstacles
{
   import src.gui.MainMenu;
   import flash.display.Sprite;
   import flash.geom.Point;
   import flash.utils.getDefinitionByName;
   import nape.geom.Vec2;
   import lbg.compositetick.*;
   import lbg.utils.NumberUtils;
   import lbg.utils.Trig;
   import lbg.utils.VectorUtils;
   import src.compound.Mod;
   import src.game.GameCamera;
   import src.game.GameEngine;
   import src.game.GameMediator;
   import src.game.PhysicsEngine;
   import src.game.StatHooks;
   import src.game.gameobjects.player.Player;
   import src.system.Global;
   import src.system.ProfileState;
   
   public class ObstaclesController extends Sprite implements ICompositeLeaf
   {
      
      protected const OBSTACLE_FULL_WEIGHT_MULT:Number = 1;
      
      protected const OBSTACLE_MIN_WEIGHT_MULT:Number = 0.3;
      
      protected const PLAYER_MASS_FOR_FULL:Number = 3;
      
      protected const PLAYER_MASS_FOR_MIN:Number = 300;
      
      protected const OBSTACLE_WEIGHT_SCALING_POWER:Number = 0.3;
      
      protected const OVERALL_OBSTACLE_MASS_MULT:Number = 0.8;
      
      protected const MAX_DISTANCE_FROM_PLAYER:Number = 4000;
      
      protected const SPAWN_DISTANCE:Number = 600;
      
      protected const SPAWN_ANGLE_JITTER:Number = 120;
      
      protected const SPAWN_TIME_JITTER:Number = 0.5;
      
      protected const OBSTACLE_AMOUNT_MULT:Number = 1.3;
      
      protected const SPAWN_GROUND_MARGIN:Number = 300;
      
      protected var _compositeNode:CompositeNode;
      
      protected var _physicsEngine:PhysicsEngine;
      
      protected var _obstacleVector:Vector.<Obstacle>;
      
      protected var _player:Player;
      
      protected var _nextTriggerDistance:Number = 1500;
      
      protected var _lastAltitude:Number = 0;
      
      protected var _lastSpawnPoint:Point = new Point();
      
      protected var _currentPos:Point = new Point();
      
      protected var _massModFromPlayerWeight:Mod = new Mod(0,1);
      
      // TAS diagnostic hooks: spawning can be disabled and test obstacles spawned.
      public static var tasSpawningEnabled:Boolean = true;
      // Realistic clean-path mode: obstacles keep the stock altitude-weighted
      // type distribution, subclass AI/flip/size randomness and normal spawn
      // cadence. Only the spawn-angle jitter draw is sampled conditionally
      // (rejection sampling of legal uniform values) so the obstacle lands
      // with enough lateral clearance from the current travel segment. Every
      // consumed draw is a normal in-range random value; no impossible values
      // are queued or forced. Rejected draws are counted for a probability /
      // seed-existence estimate.
      public static var tasCleanPath:Boolean = false;
      public static var tasCleanSpawns:int = 0;
      public static var tasCleanRejected:int = 0;
      public static var tasCleanDraws:int = 0;
      public static var tasCleanLogProb:Number = 0;
      public static var tasCleanMinAngle:Number = 0;
      public static var tasCleanMaxAngle:Number = 0;
      public static var tasCleanMinClearance:Number = 0;
      private static var _tasInstance:ObstaclesController = null;
      
      public function ObstaclesController(param1:PhysicsEngine, param2:Player)
      {
         super();
         _tasInstance = this;
         this._compositeNode = new CompositeNode();
         this._obstacleVector = new Vector.<Obstacle>();
         this._physicsEngine = param1;
         this._player = param2;
         GameMediator.updatePlayerPosition.add(this.playerMoved);
         GameMediator.updatePlayerAltitude.add(this.altitudeChanged);
         GameMediator.playerWeightChange.add(this.playerWeightChange);
         StatHooks.obstacleMassMult.addMod(this._massModFromPlayerWeight);
         this._player.updateBodyMass();
      }
      
      protected function playerWeightChange(param1:Number) : void
      {
         var _loc2_:Number = this.OVERALL_OBSTACLE_MASS_MULT * NumberUtils.interpolate2(this.OBSTACLE_FULL_WEIGHT_MULT,this.OBSTACLE_MIN_WEIGHT_MULT,this.PLAYER_MASS_FOR_FULL,this.PLAYER_MASS_FOR_MIN,param1,this.OBSTACLE_WEIGHT_SCALING_POWER,true);
         this._massModFromPlayerWeight.mul = _loc2_;
         this.refreshObstaclesMass();
      }
      
      protected function refreshObstaclesMass() : void
      {
         var _loc1_:Obstacle = null;
         for each(_loc1_ in this._obstacleVector)
         {
            _loc1_.refreshMass();
         }
      }
      
      protected function playerMoved(param1:Number, param2:Number) : void
      {
         this._currentPos.x = param1;
         this._currentPos.y = param2;
         if(!tasSpawningEnabled)
         {
            return;
         }
         var _loc3_:Number = Point.distance(this._lastSpawnPoint,this._currentPos);
         if(_loc3_ >= this._nextTriggerDistance)
         {
            this.spawnObstacle();
            this.clearFarObstacles();
            this._nextTriggerDistance = this.getNewSpawnDistance();
         }
         this.breakGroundedObstacles();
      }
      
      public static function tasSetSpawning(param1:Boolean) : String
      {
         tasSpawningEnabled = param1;
         if(_tasInstance != null)
         {
            _tasInstance.tasRemoveAll();
            return "ok|spawning=" + (param1 ? 1 : 0) + "|count=" + _tasInstance._obstacleVector.length;
         }
         return "ok|spawning=" + (param1 ? 1 : 0) + "|count=0";
      }
      
      public static function tasCleanStateString() : String
      {
         var prob:Number = tasCleanLogProb < -700 ? 0 : Math.exp(tasCleanLogProb);
         return "cleanPath=" + (tasCleanPath ? "1" : "0") + "|cleanSpawns=" + tasCleanSpawns + "|cleanRejected=" + tasCleanRejected + "|cleanDraws=" + tasCleanDraws + "|cleanLogProb=" + String(Math.round(tasCleanLogProb * 1000000) / 1000000) + "|cleanProb=" + String(prob) + "|cleanAngleMin=" + String(Math.round(tasCleanMinAngle * 1000) / 1000) + "|cleanAngleMax=" + String(Math.round(tasCleanMaxAngle * 1000) / 1000) + "|cleanClearanceMin=" + String(Math.round(tasCleanMinClearance * 1000) / 1000);
      }
      
      public static function tasSetCleanPath(param1:Boolean, param2:Boolean = false) : String
      {
         tasCleanPath = param1;
         if(param1 || param2)
         {
            tasCleanSpawns = 0;
            tasCleanRejected = 0;
            tasCleanDraws = 0;
            tasCleanLogProb = 0;
            tasCleanMinAngle = 0;
            tasCleanMaxAngle = 0;
            tasCleanMinClearance = 0;
         }
         return "ok|" + tasCleanStateString();
      }
      
      public static function tasClearAll() : String
      {
         if(_tasInstance == null) { return "ok|count=0"; }
         _tasInstance.tasRemoveAll();
         return "ok|count=" + _tasInstance._obstacleVector.length;
      }
      
      public static function tasCount() : int
      {
         return _tasInstance == null ? 0 : _tasInstance._obstacleVector.length;
      }
      
      public static function tasSpawnTest(param1:String, param2:Number, param3:Number, param4:Boolean) : String
      {
         try
         {
            if(_tasInstance == null || _tasInstance._player == null)
            {
               return "err|msg=No active ObstaclesController/player";
            }
            var cls:Class = getDefinitionByName("src.game.gameobjects.obstacles.obstacles." + param1) as Class;
            if(cls == null) { return "err|msg=Unknown obstacle class " + param1; }
            var obs:Obstacle = new cls();
            obs.setPlayer(_tasInstance._player);
            _tasInstance.addObstacle(obs);
            obs.setPosition(_tasInstance._player.getPositionX() + param2, _tasInstance._player.getPositionY() + param3);
            try
            {
               obs.getBody().velocity = new Vec2(0,0);
               obs.getBody().angularVel = 0;
            }
            catch(_eVel:Error) {}
            obs.tasFrozen = param4;
            var bw:Number = NaN;
            var bh:Number = NaN;
            var bm:Number = NaN;
            try
            {
               bw = Number(obs.getBody().bounds.width);
               bh = Number(obs.getBody().bounds.height);
               bm = Number(obs.getBody().mass);
            }
            catch(_eBd:Error) {}
            return "ok|spawned=" + param1 + "|count=" + _tasInstance._obstacleVector.length + "|px=" + _tasInstance._player.getPositionX() + "|py=" + _tasInstance._player.getPositionY() + "|bw=" + bw + "|bh=" + bh + "|mass=" + bm;
         }
         catch(_eSpawn:Error)
         {
            return "err|msg=Spawn test failed: " + String(_eSpawn.message);
         }
      }
      
      protected function tasRemoveAll() : void
      {
         var i:int = int(this._obstacleVector.length - 1);
         while(i >= 0)
         {
            this.removeObstacle(this._obstacleVector[i]);
            i--;
         }
      }
      
      protected function breakGroundedObstacles() : void
      {
         var _loc3_:Obstacle = null;
         var _loc1_:Number = GameEngine.instance.ground.groundLevel;
         var _loc2_:* = int(this._obstacleVector.length - 1);
         while(_loc2_ >= 0)
         {
            _loc3_ = this._obstacleVector[_loc2_];
            if(_loc3_.bounds.bottom > _loc1_)
            {
               _loc3_.knockAway();
            }
            _loc2_--;
         }
      }
      
      // Realistic clean-path spawn angle. Draws uniform jitter values from the
      // normal obstacleSpawn stream and accepts the first one whose resulting
      // lateral clearance from the current travel segment exceeds the combined
      // player/obstacle radius plus a fixed margin. The accepted value is a
      // normal in-range uniform draw; this is ordinary rejection sampling of
      // legal random outcomes, not a forced/impossible value. If the clearance
      // cannot fit inside the jitter cone it is clamped to 85% of the maximum
      // achievable lateral offset so the acceptance probability stays >~15%.
      protected function tasCleanSpawnAngle(param1:Obstacle, param2:Number, param3:Number, param4:Number) : Number
      {
         var playerHalf:Number = 60;
         var obstacleHalf:Number = 60;
         try
         {
            var pb:Object = this._player.getBody();
            var pbd:Object = pb.bounds;
            playerHalf = Math.max(Number(pbd.width),Number(pbd.height)) * 0.5;
         }
         catch(_eCp:Error) {}
         try
         {
            var ob:Object = param1.getBody();
            var obd:Object = ob.bounds;
            obstacleHalf = Math.max(Number(obd.width),Number(obd.height)) * 0.5;
         }
         catch(_eCo:Error) {}
         var safety:Number = 80;
         var clearance:Number = playerHalf + obstacleHalf + safety;
         var dist:Number = Math.abs(param2);
         var halfRad:Number = param4 * 0.5 * Math.PI / 180;
         var maxLateral:Number = dist * Math.sin(halfRad);
         if(maxLateral > 0 && clearance > maxLateral * 0.85)
         {
            clearance = maxLateral * 0.85;
         }
         var minOffsetDeg:Number = 0;
         if(dist > 0.0001 && clearance > 0)
         {
            var ratio:Number = clearance / dist;
            if(ratio > 0.999999) { ratio = 0.999999; }
            minOffsetDeg = Math.asin(ratio) * 180 / Math.PI;
            if(minOffsetDeg > param4 * 0.5) { minOffsetDeg = param4 * 0.5; }
         }
         var pAccept:Number = 1 - (2 * minOffsetDeg / param4);
         if(pAccept < 0.05) { pAccept = 0.05; }
         if(pAccept > 1) { pAccept = 1; }
         tasCleanLogProb += Math.log(pAccept);
         var first:Boolean = tasCleanSpawns == 0;
         tasCleanSpawns++;
         var u:Number = 0.5;
         var acceptedOffset:Number = 0;
         var tries:int = 0;
         while(tries < 64)
         {
            u = MainMenu.tasRandom("obstacleSpawn");
            if(isNaN(u)) { u = 0.5; }
            if(u < 0) { u = 0; }
            if(u > 1) { u = 1; }
            tasCleanDraws++;
            var offDeg:Number = Math.abs(u - 0.5) * param4;
            if(offDeg >= minOffsetDeg - 0.000001)
            {
               acceptedOffset = offDeg;
               break;
            }
            tasCleanRejected++;
            tries++;
         }
         if(acceptedOffset <= 0)
         {
            acceptedOffset = Math.abs(u - 0.5) * param4;
         }
         if(first || acceptedOffset < tasCleanMinAngle) { tasCleanMinAngle = acceptedOffset; }
         if(first || acceptedOffset > tasCleanMaxAngle) { tasCleanMaxAngle = acceptedOffset; }
         var actualLat:Number = Math.abs(dist * Math.sin(acceptedOffset * Math.PI / 180));
         if(first || actualLat < tasCleanMinClearance) { tasCleanMinClearance = actualLat; }
         return param3 + (u - 0.5) * param4;
      }
      
      protected function spawnObstacle() : void
      {
         var _loc1_:Obstacle = this.getNewObstacle();
         this.addObstacle(_loc1_);
         var _loc2_:Number = this.SPAWN_DISTANCE / GameCamera.instance.getMovingLayer().scaleX;
         var _loc3_:Number = Trig.angleToPoint(this._lastSpawnPoint,this._currentPos);
         var _loc4_:Number = Global.power4OnNextFlight ? Global.SMASHIFIER_SPAWN_ANGLE_JITTER : this.SPAWN_ANGLE_JITTER;
         var _loc5_:Number;
         if(tasCleanPath)
         {
            _loc5_ = this.tasCleanSpawnAngle(_loc1_,_loc2_,_loc3_,_loc4_);
         }
         else
         {
            _loc5_ = _loc3_ + (MainMenu.tasRandom("obstacleSpawn") - 0.5) * _loc4_;
         }
         var _loc6_:Number = Trig.vectorX(_loc2_,_loc5_);
         var _loc7_:Number = Trig.vectorY(_loc2_,_loc5_);
         _loc1_.setPosition(this._player.getPositionX() + _loc6_,this._player.getPositionY() + _loc7_);
         this._lastSpawnPoint.x = this._player.getPositionX();
         this._lastSpawnPoint.y = this._player.getPositionY();
         if(_loc1_.bounds.bottom > GameEngine.instance.ground.groundLevel - this.SPAWN_GROUND_MARGIN)
         {
            this.removeObstacle(_loc1_);
         }
      }
      
      protected function clearFarObstacles() : void
      {
         var _loc5_:Obstacle = null;
         var _loc1_:Number = this.MAX_DISTANCE_FROM_PLAYER / GameCamera.instance.getMovingLayer().scaleX;
         var _loc2_:Number = this._player.getPositionX();
         var _loc3_:Number = this._player.getPositionY();
         var _loc4_:* = int(this._obstacleVector.length - 1);
         while(_loc4_ >= 0)
         {
            _loc5_ = this._obstacleVector[_loc4_];
            if(NumberUtils.distanceBetween(_loc2_,_loc3_,_loc5_.getPositionX(),_loc5_.getPositionY()) >= _loc1_)
            {
               this.removeObstacle(_loc5_);
            }
            _loc4_--;
         }
      }
      
      protected function altitudeChanged(param1:Number) : void
      {
         this._lastAltitude = param1;
      }
      
      protected function getNewObstacle() : Obstacle
      {
         var _loc1_:Class = ObstacleData.getObstacleType(this._lastAltitude);
         var _loc2_:Obstacle = new (_loc1_ as Class)();
         if(ProfileState.instance.obstacleSizeMult != 1)
         {
            _loc2_.getMovieClip().scaleX = _loc2_.getMovieClip().scaleY = _loc2_.getMovieClip().scaleY * ProfileState.instance.obstacleSizeMult;
         }
         _loc2_.setPlayer(this._player);
         return _loc2_;
      }
      
      protected function getNewSpawnDistance() : Number
      {
         var _loc1_:Number = NaN;
         if(this._lastAltitude <= 30000)
         {
            _loc1_ = NumberUtils.interpolate2(1500,1500,0,30000,this._lastAltitude,1);
         }
         else if(this._lastAltitude <= 70000)
         {
            _loc1_ = NumberUtils.interpolate2(1500,2500,30000,70000,this._lastAltitude,1);
         }
         else if(this._lastAltitude <= 180000)
         {
            _loc1_ = NumberUtils.interpolate2(2500,6000,70000,180000,this._lastAltitude,1);
         }
         else
         {
            _loc1_ = NumberUtils.interpolate2(6000,10000,180000,Global.spaceAltitude,this._lastAltitude,0.8);
         }
         _loc1_ += _loc1_ * MainMenu.tasRandom("obstacleSpawn") * this.SPAWN_TIME_JITTER;
         _loc1_ /= StatHooks.obstaclesMult.value;
         return _loc1_ / this.OBSTACLE_AMOUNT_MULT;
      }
      
      protected function addObstacle(param1:Obstacle) : void
      {
         param1.setPhysicsEngine(this._physicsEngine);
         addChild(param1.getMovieClip());
         this._obstacleVector.push(param1);
         param1.signalDeath.addOnce(this.obstacleJustDied);
      }
      
      protected function removeObstacle(param1:Obstacle) : void
      {
         VectorUtils.removeFromVector(this._obstacleVector,param1);
         param1.signalDeath.remove(this.obstacleJustDied);
         param1.destroy();
      }
      
      public function tick(param1:Number) : void
      {
         this._compositeNode.tick(param1);
      }
      
      protected function obstacleJustDied(param1:Obstacle) : void
      {
         VectorUtils.removeFromVector(this._obstacleVector,param1);
      }
      
      public function destroy() : void
      {
         var _loc1_:Obstacle = null;
         GameMediator.updatePlayerPosition.remove(this.playerMoved);
         GameMediator.updatePlayerAltitude.remove(this.altitudeChanged);
         GameMediator.playerWeightChange.remove(this.playerWeightChange);
         if(this._massModFromPlayerWeight)
         {
            StatHooks.obstacleMassMult.removeMod(this._massModFromPlayerWeight);
            this._massModFromPlayerWeight.destroy();
         }
         this._massModFromPlayerWeight = null;
         if(_tasInstance == this) { _tasInstance = null; }
         if(this._compositeNode)
         {
            this._compositeNode.destroy();
         }
         this._compositeNode = null;
         this._physicsEngine = null;
         if(this._obstacleVector)
         {
            for each(_loc1_ in this._obstacleVector)
            {
               _loc1_.destroy();
            }
            this._obstacleVector.length = 0;
         }
         this._obstacleVector = null;
         this._player = null;
         this._lastSpawnPoint = null;
         this._currentPos = null;
      }
   }
}


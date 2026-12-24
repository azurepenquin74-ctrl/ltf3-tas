package src.game
{
   import lbg.compositetick.*;
   import nape.callbacks.CbEvent;
   import nape.callbacks.InteractionCallback;
   import nape.callbacks.InteractionListener;
   import nape.callbacks.InteractionType;
   import nape.dynamics.CollisionArbiter;
   import nape.geom.Vec2;
   import nape.space.Space;
   import poc.NativeNape;
   import src.compound.CompoundNumber;
   import src.game.gameobjects.obstacles.Obstacle;
   import src.system.Global;
   
   public class PhysicsEngine implements ICompositeNode
   {
      
      public static var instance:PhysicsEngine;
      
      protected var _compositeNode:CompositeNode;
      
      protected var __gravity:Vec2 = new Vec2();
      
      protected var _space:Space;
      
      protected var _playerObstacleCollisionListener:InteractionListener;
      
      protected var _playerObstacleOngoingListener:InteractionListener;
      
      protected var _playerGroundCollisionListener:InteractionListener;
      
      public function PhysicsEngine()
      {
         super();
         if(instance != null)
         {
            throw new Error("PhysicsEngine already exists");
         }
         this.refreshGravity();
         StatHooks.gravityMult.signalChange.add(this.refreshGravity);
         this._compositeNode = new CompositeNode();
         this._space = new Space(this.__gravity);
         instance = this;
         this._playerObstacleCollisionListener = new InteractionListener(CbEvent.BEGIN,InteractionType.COLLISION,Global.CB_TYPE_PLAYER,Global.CB_TYPE_OBSTACLE,this.playerObstacleCollision);
         this._space.listeners.add(this._playerObstacleCollisionListener);
         this._playerObstacleOngoingListener = new InteractionListener(CbEvent.ONGOING,InteractionType.COLLISION,Global.CB_TYPE_OBSTACLE,Global.CB_TYPE_PLAYER,this.playerObstacleCollisionOngoing);
         this._space.listeners.add(this._playerObstacleOngoingListener);
         this._playerGroundCollisionListener = new InteractionListener(CbEvent.ONGOING,InteractionType.COLLISION,Global.CB_TYPE_PLAYER,Global.CB_TYPE_GROUND,this.playerGroundCollision);
         this._space.listeners.add(this._playerGroundCollisionListener);
      }
      
      protected function playerObstacleCollision(param1:InteractionCallback) : void
      {
         GameMediator.playerImpactObstacle.dispatch(param1);
      }
      
      protected function playerObstacleCollisionOngoing(param1:InteractionCallback) : void
      {
         if(param1.arbiters.length <= 0)
         {
            return;
         }
         var _loc2_:CollisionArbiter = param1.arbiters.at(0).collisionArbiter;
         var _loc3_:Obstacle = _loc2_.body1 ? _loc2_.body1.userData.__ltf3Obstacle as Obstacle : null;
         if(_loc3_ == null && Boolean(_loc2_.body2))
         {
            _loc3_ = _loc2_.body2.userData.__ltf3Obstacle as Obstacle;
         }
         if(_loc3_ != null)
         {
            _loc3_.handlePlayerCollisionOngoing(param1);
         }
      }
      
      protected function playerGroundCollision(param1:InteractionCallback) : void
      {
         GameMediator.playerHitsGround.dispatch(param1);
      }
      
      public function refreshGravity(param1:CompoundNumber = null) : void
      {
         if(this.__gravity)
         {
            this.__gravity.y = Global.baseGravity * StatHooks.gravityMult.value;
         }
         if(this._space)
         {
            this._space.gravity.y = Global.baseGravity * StatHooks.gravityMult.value;
         }
      }
      
      public function get space() : Space
      {
         return this._space;
      }
      
      public function tick(param1:Number) : void
      {
         NativeNape.step(this._space,param1);
         this._compositeNode.tick(param1);
      }
      
      public function tickWithSteps(param1:Number, param2:int) : void
      {
         var _loc3_:int = 0;
         while(_loc3_ < param2)
         {
            this._space.step(param1 * (1 / param2) / 60);
            _loc3_++;
         }
         this._compositeNode.tick(param1);
      }
      
      public function addSubscriber(param1:ICompositeLeaf) : void
      {
         this._compositeNode.addSubscriber(param1);
      }
      
      public function removeSubscriber(param1:ICompositeLeaf) : void
      {
         if(this._compositeNode)
         {
            this._compositeNode.removeSubscriber(param1);
         }
      }
      
      public function destroy() : void
      {
         instance = null;
         this._compositeNode.clearSubscribers();
         this._compositeNode = null;
         this.__gravity = null;
         this._space.clear();
         this._space = null;
      }
   }
}


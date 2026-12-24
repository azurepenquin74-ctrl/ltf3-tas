package src.game.gameobjects.obstacles
{
   import src.gui.MainMenu;
   import src.game.gameobjects.obstacles.obstacles.*;
   import src.system.Global;
   
   public class ObstacleData
   {
      
      protected static var _data:Vector.<ObstacleDataEntry>;
      
      public function ObstacleData()
      {
         super();
      }
      
      public static function getObstacleType(param1:Number) : Class
      {
         var _loc4_:int = 0;
         buildData();
         var _loc2_:Number = Math.max(0,param1) / Global.spaceAltitude;
         if(_data == null || _data.length <= 0)
         {
            throw new Error("ObstacleData - getObstacleType() error: no obstacles data.");
         }
         var _loc3_:Number = 0;
         _loc4_ = 0;
         while(_loc4_ < _data.length)
         {
            _loc3_ += _data[_loc4_].spawnRates.valueAt(_loc2_);
            _loc4_++;
         }
         if(_loc3_ <= 0)
         {
            throw new Error("ObstacleData - getObstacleType() error: no obstacle spawn at this altitude: [" + param1 + "].");
         }
         var _loc5_:Number = MainMenu.tasRandom("obstacleType") * _loc3_;
         _loc4_ = 0;
         while(_loc4_ < _data.length)
         {
            _loc5_ -= _data[_loc4_].spawnRates.valueAt(_loc2_);
            if(_loc5_ <= 0)
            {
               return _data[_loc4_].obstacleClass;
            }
            _loc4_++;
         }
         throw new Error("ObstacleData - getObstacleType() error: random value was outside odds range.");
      }
      
      protected static function buildData() : void
      {
         var _loc1_:ObstacleDataEntry = null;
         if(_data != null)
         {
            return;
         }
         _data = new Vector.<ObstacleDataEntry>();
         _loc1_ = newEntry(PaperPlane);
         _loc1_.spawnRates.addLevel(-1000,1);
         _loc1_.spawnRates.addLevel(0,1);
         _loc1_.spawnRates.addLevel(0.1,0);
         _loc1_ = newEntry(Kite);
         _loc1_.spawnRates.addLevel(0,1);
         _loc1_.spawnRates.addLevel(0.15,0);
         _loc1_ = newEntry(Seagull);
         _loc1_.spawnRates.addLevel(0,0.1);
         _loc1_.spawnRates.addLevel(0.1,1);
         _loc1_.spawnRates.addLevel(0.2,0);
         _loc1_ = newEntry(FlappyBird);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.1,0.3);
         _loc1_.spawnRates.addLevel(0.21,0);
         _loc1_ = newEntry(RCPlane);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.1,1);
         _loc1_.spawnRates.addLevel(0.21,0);
         _loc1_ = newEntry(Parachute);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.2,0);
         _loc1_.spawnRates.addLevel(0.3,1);
         _loc1_.spawnRates.addLevel(0.41,0);
         _loc1_ = newEntry(Albatross);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.2,0);
         _loc1_.spawnRates.addLevel(0.3,1);
         _loc1_.spawnRates.addLevel(0.41,0);
         _loc1_ = newEntry(HotAirBalloon);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.2,0);
         _loc1_.spawnRates.addLevel(0.3,1);
         _loc1_.spawnRates.addLevel(0.41,0);
         _loc1_ = newEntry(StudentDriver);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.2,0);
         _loc1_.spawnRates.addLevel(0.3,1);
         _loc1_.spawnRates.addLevel(0.41,0);
         _loc1_ = newEntry(StudentDriver2);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.2,0);
         _loc1_.spawnRates.addLevel(0.3,1);
         _loc1_.spawnRates.addLevel(0.41,0);
         _loc1_ = newEntry(StudentDriver3);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.2,0);
         _loc1_.spawnRates.addLevel(0.3,1);
         _loc1_.spawnRates.addLevel(0.41,0);
         _loc1_ = newEntry(Drone);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.2,0);
         _loc1_.spawnRates.addLevel(0.3,1);
         _loc1_.spawnRates.addLevel(0.41,0);
         _loc1_ = newEntry(Copter);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.4,0);
         _loc1_.spawnRates.addLevel(0.5,1);
         _loc1_.spawnRates.addLevel(0.61,0);
         _loc1_ = newEntry(RescueCopter);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.4,0);
         _loc1_.spawnRates.addLevel(0.5,1);
         _loc1_.spawnRates.addLevel(0.61,0);
         _loc1_ = newEntry(NewsCopter);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.4,0);
         _loc1_.spawnRates.addLevel(0.5,1);
         _loc1_.spawnRates.addLevel(0.61,0);
         _loc1_ = newEntry(MilitaryCopter);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.4,0);
         _loc1_.spawnRates.addLevel(0.5,1);
         _loc1_.spawnRates.addLevel(0.61,0);
         _loc1_ = newEntry(JetpackBaby);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.4,0);
         _loc1_.spawnRates.addLevel(0.5,1);
         _loc1_.spawnRates.addLevel(0.61,0);
         _loc1_ = newEntry(BigHotAirBalloon);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.4,0);
         _loc1_.spawnRates.addLevel(0.5,1);
         _loc1_.spawnRates.addLevel(0.61,0);
         _loc1_ = newEntry(BananaPlane);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.4,0);
         _loc1_.spawnRates.addLevel(0.5,1);
         _loc1_.spawnRates.addLevel(0.61,0);
         _loc1_ = newEntry(Zeppelin);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.6,0);
         _loc1_.spawnRates.addLevel(0.7,1);
         _loc1_.spawnRates.addLevel(0.81,0);
         _loc1_ = newEntry(Jet);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.6,0);
         _loc1_.spawnRates.addLevel(0.7,1);
         _loc1_.spawnRates.addLevel(0.81,0);
         _loc1_ = newEntry(BigPlane);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.6,0);
         _loc1_.spawnRates.addLevel(0.7,0.6);
         _loc1_.spawnRates.addLevel(0.81,0);
         _loc1_ = newEntry(titanFall);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.6,0);
         _loc1_.spawnRates.addLevel(0.7,0.3);
         _loc1_.spawnRates.addLevel(0.81,0);
         _loc1_ = newEntry(Comet);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,1);
         _loc1_ = newEntry(Comet2);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,1);
         _loc1_ = newEntry(FastComet);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,1);
         _loc1_ = newEntry(Satelite);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,1);
         _loc1_ = newEntry(Satelite2);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,0.3);
         _loc1_ = newEntry(SpaceCore);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,1);
         _loc1_ = newEntry(SpaceWaste);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,1);
         _loc1_ = newEntry(SpaceWaste2);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,1);
         _loc1_ = newEntry(Tardis);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,0.2);
         _loc1_ = newEntry(PotatoGlados);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,0.2);
         _loc1_ = newEntry(FrozenDodo);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,0.8);
         _loc1_ = newEntry(Dodolith);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,0.5);
         _loc1_ = newEntry(Saucer);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,1);
         _loc1_ = newEntry(Mothership);
         _loc1_.spawnRates.addLevel(0,0);
         _loc1_.spawnRates.addLevel(0.8,0);
         _loc1_.spawnRates.addLevel(1,0.2);
      }
      
      protected static function newEntry(param1:Class) : ObstacleDataEntry
      {
         var _loc2_:ObstacleDataEntry = new ObstacleDataEntry();
         _loc2_.obstacleClass = param1;
         _data.push(_loc2_);
         return _loc2_;
      }
   }
}


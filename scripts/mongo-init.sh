#!/bin/bash
set -euo pipefail

###
# Инициализация config RS, шардов (по 3 члена) и данных
###

echo "Init config server replica set..."
docker compose exec -T configSrv mongosh --port 27017 <<'EOF'
rs.initiate({
  _id: "config_server",
  configsvr: true,
  members: [{ _id: 0, host: "configSrv:27017" }]
})
EOF

echo "Init shard1 replica set (1 primary + 2 read-only secondaries)..."
docker compose exec -T shard1 mongosh --port 27018 <<'EOF'
rs.initiate({
  _id: "shard1",
  members: [
    { _id: 0, host: "shard1:27018", priority: 2 },
    { _id: 1, host: "shard1_r1:27018", priority: 0.5 },
    { _id: 2, host: "shard1_r2:27018", priority: 0.5 }
  ]
})
EOF

echo "Init shard2 replica set (1 primary + 2 read-only secondaries)..."
docker compose exec -T shard2 mongosh --port 27019 <<'EOF'
rs.initiate({
  _id: "shard2",
  members: [
    { _id: 0, host: "shard2:27019", priority: 2 },
    { _id: 1, host: "shard2_r1:27019", priority: 0.5 },
    { _id: 2, host: "shard2_r2:27019", priority: 0.5 }
  ]
})
EOF

echo "Waiting for replica sets..."
sleep 15

echo "Add shards via mongos..."
docker compose exec -T mongos_router mongosh --port 27020 <<'EOF'
sh.addShard("shard1/shard1:27018,shard1_r1:27018,shard1_r2:27018")
sh.addShard("shard2/shard2:27019,shard2_r1:27019,shard2_r2:27019")

sh.enableSharding("somedb")
sh.shardCollection("somedb.helloDoc", { name: "hashed" })

use somedb
for (var i = 0; i < 1000; i++) {
  db.helloDoc.insertOne({ age: i, name: "ly" + i })
}
EOF

echo "Mongo sharding initialized."

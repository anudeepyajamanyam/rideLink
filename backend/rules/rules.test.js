// Security rules test suite for Firebase Emulator.
// Run with:
//   npm install -D @firebase/rules-unit-testing firebase
//   firebase emulators:exec --only firestore,database "node backend/rules/rules.test.js"

const fs = require("fs");
const path = require("path");
const assert = require("assert");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");

async function main() {
  const rtdbRules = fs.readFileSync(
    path.join(__dirname, "database.rules.json"),
    "utf8"
  );

  const testEnv = await initializeTestEnvironment({
    projectId: "alongside-rules-test",
    database: { rules: rtdbRules },
  });

  // Seed membership: rider_a joined ride_1; outsider did not.
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.database();
    await db.ref("room_members/ride_1/rider_a").set(true);
    await db.ref("room_members/ride_1/rider_b").set(true);
  });

  const riderA = testEnv.authenticatedContext("rider_a").database();
  const riderB = testEnv.authenticatedContext("rider_b").database();
  const outsider = testEnv.authenticatedContext("outsider").database();

  // Member can write own location
  await assertSucceeds(
    riderA.ref("live_locations/ride_1/rider_a").set({
      uid: "rider_a",
      lat: 12.97,
      lng: 77.59,
      speedKmh: 55,
      heading: 10,
      ts: new Date().toISOString(),
    })
  );

  // Member CANNOT spoof another rider's location
  await assertFails(
    riderA.ref("live_locations/ride_1/rider_b").set({
      uid: "rider_b",
      lat: 12.97,
      lng: 77.59,
      speedKmh: 0,
      heading: 0,
      ts: new Date().toISOString(),
    })
  );

  // Joined member CAN read room locations
  await assertSucceeds(riderB.ref("live_locations/ride_1").get());

  // Outsider CANNOT read or write room locations
  await assertFails(outsider.ref("live_locations/ride_1").get());
  await assertFails(
    outsider.ref("live_locations/ride_1/outsider").set({
      uid: "outsider",
      lat: 12.9,
      lng: 77.5,
      speedKmh: 0,
      heading: 0,
      ts: new Date().toISOString(),
    })
  );

  await testEnv.cleanup();
  assert.ok(true);
  console.log("All RTDB security rules tests passed.");
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});

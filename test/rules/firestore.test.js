// Security rules tests for GEDFA Connect (steps 1.7 to 2.14a).
//
// Run while the emulators are running:
//   cd test/rules
//   npm test
//
// The tests use their own project ID (demo-gedfa-rules), so they never
// touch the data you use in the app.

import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';
import assert from 'node:assert/strict';
import { before, after, beforeEach, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  FieldPath,
  Timestamp,
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  query,
  increment,
  arrayUnion,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

const here = dirname(fileURLToPath(import.meta.url));
const D = 'districts/gomoa-east';

let testEnv;

// ---------- Sample data ----------

/** A valid player. Pass changes to make a different or broken one. */
function playerData(changes = {}) {
  const fullName = changes.fullName ?? 'Kwame Asante';
  return {
    teamId: 'royal',
    teamName: 'Royal Unique FC',
    category: 'division',
    fullName,
    fullNameLower: fullName.toLowerCase(),
    searchKeys: ['kw', 'kwa', 'kwam', 'kwame', 'as', 'asa'],
    playerKey: 'kwame-asante_2004-03-15',
    dob: Timestamp.fromDate(new Date(Date.UTC(2004, 2, 15))),
    position: 'CM',
    positionGroup: 'MID',
    jerseyNo: 10,
    photoUrl: 'https://example.com/photo-1.jpg',
    thumbUrl: 'https://example.com/thumb-1.jpg',
    status: 'pending',
    ...changes,
  };
}

/** A copy of [data] without some fields. */
function without(data, ...fields) {
  const copy = { ...data };
  for (const field of fields) delete copy[field];
  return copy;
}

/**
 * Adds a player the way the app does: player + jersey + player key in one
 * batch. All three succeed or all fail.
 */
function addPlayer(db, playerId, data) {
  const batch = writeBatch(db);
  batch.set(doc(db, `${D}/players/${playerId}`), {
    ...data,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  });
  // 'division-10', or 'juvenile-U13-10' for a juvenile player (2.14)
  const jerseyId = data.category === 'juvenile'
    ? `juvenile-${data.ageGroup}-${data.jerseyNo}`
    : `${data.category}-${data.jerseyNo}`;
  batch.set(
    doc(db, `${D}/teams/${data.teamId}/jerseys/${jerseyId}`),
    { playerId, createdAt: serverTimestamp() },
  );
  batch.set(doc(db, `${D}/playerKeys/${data.playerKey}`), {
    playerId,
    teamId: data.teamId,
    createdAt: serverTimestamp(),
  });
  return batch.commit();
}

/** Team colours: red / white at home, white / red away (2.13b). */
const COLOURS = {
  home: { main: '#D71920', second: '#FFFFFF' },
  away: { main: '#FFFFFF', second: '#D71920' },
};

/** A full set of kits, e.g. for the juvenile sides. */
const KITS = {
  home: { primary: '#1E5BC6' },
  away: { primary: '#FFFFFF' },
  goalkeeper: { primary: '#009A44', photos: { shirt: 'https://e.com/s.jpg', shorts: 'https://e.com/sh.jpg', socks: 'https://e.com/so.jpg' } },
};

/** Sends a team request the way the app does: request + name reservation. */
function sendTeamRequest(db, uid, changes = {}, { reserveJuvenile = true } = {}) {
  const data = {
    teamName: 'Test United',
    teamNameLower: 'test united',
    nameKey: 'test-united',
    shortName: 'TUN',
    town: 'Afransi',
    homeGround: 'Afransi Park',
    categories: ['division'],
    logoUrl: 'https://example.com/logo.jpg',
    clubStatus: 'existing',
    kits: {
      home: { shirt: '#D32F2F' },
      away: { shirt: '#FFFFFF' },
      goalkeeper: { shirt: '#388E3C' },
    },
    colours: COLOURS,
    officials: [{ name: 'Kofi Mensah' }, { name: 'Ama Boateng' }],
    agreedToRules: true,
    status: 'pending',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    // HT3: a juvenile club ticks its age groups
    ...((changes.categories ?? []).includes('juvenile')
      ? { juvenileCategories: ['U13', 'U15', 'U17'] } : {}),
    ...changes,
  };
  const batch = writeBatch(db);
  batch.set(doc(db, `${D}/teamRequests/${uid}`), data);
  batch.set(doc(db, `${D}/teamNames/${data.nameKey}`), {
    uid,
    createdAt: serverTimestamp(),
  });
  // A juvenile side's own name is reserved in the same batch (JSb)
  if (data.juvenileNameKey && reserveJuvenile) {
    batch.set(doc(db, `${D}/teamNames/${data.juvenileNameKey}`), {
      uid,
      createdAt: serverTimestamp(),
    });
  }
  return batch.commit();
}

/** Writes the starting data with the rules switched off. */
async function seed() {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const now = Timestamp.now();
    const set = (path, data) => setDoc(doc(db, path), data);

    // Users: two team admins and two people with no role yet
    await set(`${D}/users/admin1`, { role: 'teamAdmin', teamId: 'royal' });
    await set(`${D}/users/admin2`, { role: 'teamAdmin', teamId: 'stars' });
    await set(`${D}/users/newbie`, { email: 'newbie@example.com' });
    await set(`${D}/users/fa1`, { role: 'faAdmin' });

    // 2.6: the chairman, an FA official and a referee who joined by
    // invitation, and invitations (pending, expired, accepted)
    const days = (n) => Timestamp.fromMillis(Date.now() + n * 86400000);
    await set(`${D}/users/chair`, { role: 'faAdmin', isChairman: true });
    await set(`${D}/users/off1`, { role: 'faAdmin', name: 'Ama Boateng', email: 'off1@example.com', inviteId: 'off1@example.com', createdAt: now });
    await set(`${D}/users/ref1`, { role: 'referee', name: 'Ebo Quaye', email: 'ref1@example.com', inviteId: 'ref1@example.com', createdAt: now });
    const invite = (email, role, changes = {}) => set(`${D}/invites/${email}`, {
      email, name: 'Invited Person', role, status: 'pending',
      invitedBy: 'chair', invitedByName: 'Kofi Mensah',
      createdAt: now, expiresAt: days(14), ...changes,
    });
    await invite('kwesi@example.com', 'referee');
    await invite('efua@example.com', 'faAdmin');
    await invite('old@example.com', 'referee', { expiresAt: days(-1) });
    await invite('off1@example.com', 'faAdmin', { status: 'accepted', acceptedBy: 'off1', acceptedAt: now });
    await invite('ref1@example.com', 'referee', { status: 'accepted', acceptedBy: 'ref1', acceptedAt: now });
    await set(`${D}/users/other`, { email: 'other@example.com' });

    // Teams
    await set(`${D}/teams/royal`, { name: 'Royal Unique FC', categories: ['division'] });
    await set(`${D}/teams/stars`, { name: 'Gomoa Stars', categories: ['division'] });

    // Another person's team request
    await set(`${D}/teamRequests/other`, { teamName: 'Other FC', status: 'pending' });

    // A pending request from 'applicant' (no role yet, no user document),
    // with its team-name reservation. The FA approves or rejects it.
    await set(`${D}/teamRequests/applicant`, {
      teamName: 'Gomoa United FC',
      nameKey: 'gomoa-united-fc',
      status: 'pending',
      rejectionReason: null,
      createdAt: now,
      updatedAt: now,
    });
    await set(`${D}/teamNames/gomoa-united-fc`, { uid: 'applicant', createdAt: now });
    // The applicant's season fee is started, so the FA may approve (2.13c)
    await set(`${D}/fees/2026-27_applicant`, {
      season: '2026-27', requestUid: 'applicant', teamName: 'Gomoa United FC', confirmed: 500,
    });

    // p1: Royal, approved, #10
    await set(`${D}/players/p1`, playerData({
      status: 'approved',
      playerCode: 'GE26-0001',
      approvedAt: now,
      approvedBy: 'fa1',
      createdAt: now,
      updatedAt: now,
    }));
    await set(`${D}/teams/royal/jerseys/division-10`, { playerId: 'p1', createdAt: now });
    await set(`${D}/playerKeys/kwame-asante_2004-03-15`,
      { playerId: 'p1', teamId: 'royal', createdAt: now });

    // p3: Royal, pending, #5
    await set(`${D}/players/p3`, playerData({
      fullName: 'Kofi Owusu',
      playerKey: 'kofi-owusu_2005-06-20',
      jerseyNo: 5,
      createdAt: now,
      updatedAt: now,
    }));
    await set(`${D}/teams/royal/jerseys/division-5`, { playerId: 'p3', createdAt: now });
    await set(`${D}/playerKeys/kofi-owusu_2005-06-20`,
      { playerId: 'p3', teamId: 'royal', createdAt: now });

    // p2: Stars, pending, #7
    await set(`${D}/players/p2`, playerData({
      teamId: 'stars',
      teamName: 'Gomoa Stars',
      fullName: 'Yaw Boateng',
      playerKey: 'yaw-boateng_2002-01-01',
      jerseyNo: 7,
      createdAt: now,
      updatedAt: now,
    }));
    await set(`${D}/teams/stars/jerseys/division-7`, { playerId: 'p2', createdAt: now });
    await set(`${D}/playerKeys/yaw-boateng_2002-01-01`,
      { playerId: 'p2', teamId: 'stars', createdAt: now });
  });
}

/** Firestore as a signed-in user whose confirmed email is [email]. */
function dbAsEmail(uid, email) {
  return testEnv
    .authenticatedContext(uid, { email, email_verified: true })
    .firestore();
}

/** Firestore as a signed-in user with a confirmed email. */
function dbAs(uid) {
  return testEnv.authenticatedContext(uid, { email_verified: true }).firestore();
}

// ---------- Setup ----------

before(async () => {
  testEnv = await initializeTestEnvironment({
    // Two halves can run at once, each in its own project
    projectId: process.env.RULES_PROJECT ?? 'demo-gedfa-rules',
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: readFileSync(resolve(here, '../../firestore.rules'), 'utf8'),
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await seed();
});

after(async () => {
  await testEnv?.cleanup();
});

// ---------- Signed-out visitor ----------

describe('Signed-out visitor', () => {
  const db = () => testEnv.unauthenticatedContext().firestore();

  it('cannot read a team', async () => {
    await assertFails(getDoc(doc(db(), `${D}/teams/royal`)));
  });

  it('cannot read a player', async () => {
    await assertFails(getDoc(doc(db(), `${D}/players/p1`)));
  });

  it('cannot check team names', async () => {
    await assertFails(getDoc(doc(db(), `${D}/teamNames/test-united`)));
  });

  it('cannot send a team request', async () => {
    await assertFails(sendTeamRequest(db(), 'nobody'));
  });
});

// ---------- Role-less user ----------

describe('Role-less user (signed up, no team yet)', () => {
  it('can read their own user document', async () => {
    await assertSucceeds(getDoc(doc(dbAs('newbie'), `${D}/users/newbie`)));
  });

  it("cannot read someone else's user document", async () => {
    await assertFails(getDoc(doc(dbAs('newbie'), `${D}/users/admin1`)));
  });

  it('cannot make themselves a team admin', async () => {
    await assertFails(setDoc(doc(dbAs('newbie'), `${D}/users/newbie`),
      { role: 'teamAdmin', teamId: 'royal' }));
  });

  it('can send a team request', async () => {
    await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie'));
  });

  it('can read their own team request', async () => {
    await sendTeamRequest(dbAs('newbie'), 'newbie');
    await assertSucceeds(getDoc(doc(dbAs('newbie'), `${D}/teamRequests/newbie`)));
  });

  it('cannot send a request without a confirmed email', async () => {
    const db = testEnv.authenticatedContext('newbie', { email_verified: false }).firestore();
    await assertFails(sendTeamRequest(db, 'newbie'));
  });

  it('cannot send a request that is already approved', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', { status: 'approved' }));
  });

  it('cannot send a request in someone else\'s name', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'other'));
  });

  it("cannot read someone else's team request", async () => {
    await assertFails(getDoc(doc(dbAs('newbie'), `${D}/teamRequests/other`)));
  });

  it('cannot create a team', async () => {
    await assertFails(setDoc(doc(dbAs('newbie'), `${D}/teams/newteam`),
      { name: 'New Team', categories: ['division'] }));
  });

  it('cannot read a team', async () => {
    await assertFails(getDoc(doc(dbAs('newbie'), `${D}/teams/royal`)));
  });

  it('cannot read a player', async () => {
    await assertFails(getDoc(doc(dbAs('newbie'), `${D}/players/p1`)));
  });

  it("cannot list a team's players", async () => {
    const db = dbAs('newbie');
    await assertFails(getDocs(query(collection(db, `${D}/players`),
      where('teamId', '==', 'royal'))));
  });

  it('cannot check player keys', async () => {
    await assertFails(getDoc(doc(dbAs('newbie'), `${D}/playerKeys/kwame-asante_2004-03-15`)));
  });

  it('cannot add a player', async () => {
    await assertFails(addPlayer(dbAs('newbie'), 'x1', playerData({
      fullName: 'Kofi Mensah',
      playerKey: 'kofi-mensah_2003-05-01',
      jerseyNo: 11,
    })));
  });
});

// ---------- Team admin: reading ----------

describe('Team admin: reading', () => {
  it('can read their own team', async () => {
    await assertSucceeds(getDoc(doc(dbAs('admin1'), `${D}/teams/royal`)));
  });

  it('cannot read another team', async () => {
    await assertFails(getDoc(doc(dbAs('admin1'), `${D}/teams/stars`)));
  });

  it('can list their own players', async () => {
    const db = dbAs('admin1');
    await assertSucceeds(getDocs(query(collection(db, `${D}/players`),
      where('teamId', '==', 'royal'))));
  });

  it("cannot list another team's players", async () => {
    const db = dbAs('admin1');
    await assertFails(getDocs(query(collection(db, `${D}/players`),
      where('teamId', '==', 'stars'))));
  });

  it("cannot list every team's players", async () => {
    await assertFails(getDocs(collection(dbAs('admin1'), `${D}/players`)));
  });

  it("cannot read another team's player", async () => {
    await assertFails(getDoc(doc(dbAs('admin1'), `${D}/players/p2`)));
  });

  it('can check their own jersey numbers', async () => {
    await assertSucceeds(getDoc(doc(dbAs('admin1'), `${D}/teams/royal/jerseys/division-10`)));
  });

  it("cannot check another team's jersey numbers", async () => {
    await assertFails(getDoc(doc(dbAs('admin1'), `${D}/teams/stars/jerseys/division-7`)));
  });

  it('can check a player key (to catch duplicates)', async () => {
    await assertSucceeds(getDoc(doc(dbAs('admin1'), `${D}/playerKeys/yaw-boateng_2002-01-01`)));
  });
});

// ---------- Team admin: adding players ----------

describe('Team admin: adding players', () => {
  const newPlayer = (changes = {}) => playerData({
    fullName: 'Kofi Mensah',
    playerKey: 'kofi-mensah_2003-05-01',
    jerseyNo: 11,
    ...changes,
  });

  it('can add a valid player', async () => {
    await assertSucceeds(addPlayer(dbAs('admin1'), 'x1', newPlayer()));
  });

  it('cannot add a player without a passport photo', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'x1',
      without(newPlayer(), 'photoUrl', 'thumbUrl')));
  });

  it('cannot add a player with an empty photo link', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'x1', newPlayer({ photoUrl: '' })));
  });

  it('cannot add a player as already approved', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'x1', newPlayer({ status: 'approved' })));
  });

  it('cannot give a player their own player ID', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'x1', newPlayer({ playerCode: 'GE26-9999' })));
  });

  it('cannot use a jersey number that is taken', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'x1', newPlayer({ jerseyNo: 10 })));
  });

  it('cannot add the same person twice', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'x1', newPlayer({
      playerKey: 'kwame-asante_2004-03-15',
    })));
  });

  it('cannot add a player to another team', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'x1', newPlayer({
      teamId: 'stars',
      teamName: 'Gomoa Stars',
    })));
  });

  it('cannot add a player without the reservations', async () => {
    const db = dbAs('admin1');
    await assertFails(setDoc(doc(db, `${D}/players/x1`), {
      ...newPlayer(),
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }));
  });

  it('cannot add a juvenile player like a Division one (no age group or guardian)', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'x1', newPlayer({ category: 'juvenile' })));
  });

  it('cannot use a position that does not exist', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'x1', newPlayer({
      position: 'XX',
      positionGroup: 'MID',
    })));
  });

  it('cannot use jersey number 100', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'x1', newPlayer({ jerseyNo: 100 })));
  });
});

// ---------- Team admin: editing players ----------

describe('Team admin: editing players', () => {
  const p1 = (db) => doc(db, `${D}/players/p1`); // approved
  const p3 = (db) => doc(db, `${D}/players/p3`); // pending

  it('can change the position of an approved player (stays approved)', async () => {
    const db = dbAs('admin1');
    await assertSucceeds(updateDoc(p1(db), {
      position: 'DM',
      positionGroup: 'MID',
      updatedAt: serverTimestamp(),
    }));
  });

  it('cannot change the name of an approved player and keep it approved', async () => {
    const db = dbAs('admin1');
    await assertFails(updateDoc(p1(db), {
      fullName: 'Kwame Asante Jnr',
      fullNameLower: 'kwame asante jnr',
      updatedAt: serverTimestamp(),
    }));
  });

  it('can change the name if the player goes back to pending', async () => {
    const db = dbAs('admin1');
    await assertSucceeds(updateDoc(p1(db), {
      fullName: 'Kwame Asante Jnr',
      fullNameLower: 'kwame asante jnr',
      status: 'pending',
      updatedAt: serverTimestamp(),
    }));
  });

  it('cannot approve a player themselves', async () => {
    const db = dbAs('admin1');
    await assertFails(updateDoc(p3(db), {
      status: 'approved',
      updatedAt: serverTimestamp(),
    }));
  });

  it('cannot give a player ID themselves', async () => {
    const db = dbAs('admin1');
    await assertFails(updateDoc(p3(db), {
      playerCode: 'GE26-9999',
      updatedAt: serverTimestamp(),
    }));
  });

  it('cannot remove the passport photo', async () => {
    const db = dbAs('admin1');
    await assertFails(updateDoc(p3(db), {
      photoUrl: '',
      updatedAt: serverTimestamp(),
    }));
  });

  it('cannot move a player to another team', async () => {
    const db = dbAs('admin1');
    await assertFails(updateDoc(p3(db), {
      teamId: 'stars',
      updatedAt: serverTimestamp(),
    }));
  });

  it('cannot delete a player', async () => {
    await assertFails(deleteDoc(p3(dbAs('admin1'))));
  });

  it("cannot edit another team's player", async () => {
    const db = dbAs('admin2');
    await assertFails(updateDoc(p1(db), {
      position: 'DM',
      updatedAt: serverTimestamp(),
    }));
  });
});

// ---------- FA admin: team requests (2.1) ----------

describe('FA admin: team requests', () => {
  it('can list every team request', async () => {
    await assertSucceeds(getDocs(collection(dbAs('fa1'), `${D}/teamRequests`)));
  });

  it('can read one team request', async () => {
    await assertSucceeds(getDoc(doc(dbAs('fa1'), `${D}/teamRequests/other`)));
  });

  it('can check a team name reservation', async () => {
    await assertSucceeds(getDoc(doc(dbAs('fa1'), `${D}/teamNames/test-united`)));
  });

  it('can read and list teams', async () => {
    const db = dbAs('fa1');
    await assertSucceeds(getDoc(doc(db, `${D}/teams/royal`)));
    await assertSucceeds(getDocs(collection(db, `${D}/teams`)));
  });

  it('cannot just flip a status without the review fields', async () => {
    await assertFails(updateDoc(doc(dbAs('fa1'), `${D}/teamRequests/other`), {
      status: 'approved',
    }));
  });

  it('a team admin cannot list team requests', async () => {
    await assertFails(getDocs(collection(dbAs('admin1'), `${D}/teamRequests`)));
  });

  it('a role-less user cannot list team requests', async () => {
    await assertFails(getDocs(collection(dbAs('newbie'), `${D}/teamRequests`)));
  });

  it('a role-less user cannot list teams', async () => {
    await assertFails(getDocs(collection(dbAs('newbie'), `${D}/teams`)));
  });
});

// ---------- Juvenile players (2.14) ----------

/** A juvenile player: born 2015 (11 in 2026), U13, with a mother. */
function juvenileData(changes = {}) {
  const born = changes.born ?? 2015;
  const fullName = changes.fullName ?? 'Esi Mensah';
  const data = playerData({
    category: 'juvenile',
    fullName,
    fullNameLower: fullName.toLowerCase(),
    dob: Timestamp.fromDate(new Date(Date.UTC(born, 2, 3))),
    playerKey: `esi-mensah_${born}-03-03_juvenile`,
    ageGroup: 'U13',
    guardian: { relation: 'mother', name: 'Abena Mensah', phone: '+233245551234' },
    jerseyNo: 9,
    ...changes,
  });
  delete data.born;
  return data;
}

describe('Juvenile players', () => {
  beforeEach(async () => {
    // Royal plays in both competitions
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teams/royal`),
        { name: 'Royal Unique FC', categories: ['division', 'juvenile'] });
    });
  });

  it('a U13 player with a parent can be added', async () => {
    await assertSucceeds(addPlayer(dbAs('admin1'), 'j1', juvenileData()));
  });

  it('a younger player can play up (born 2015 in U15)', async () => {
    await assertSucceeds(addPlayer(dbAs('admin1'), 'j1', juvenileData({ ageGroup: 'U15' })));
  });

  it('nobody plays down (born 2011 = 15, not U13)', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'j1', juvenileData({ born: 2011 })));
    await assertSucceeds(addPlayer(dbAs('admin1'), 'j2', juvenileData({ born: 2011, ageGroup: 'U15' })));
  });

  it('nobody over 17 (born 2008 = 18)', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'j1', juvenileData({ born: 2008, ageGroup: 'U17' })));
  });

  it('a parent or guardian is required', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'j1', without(juvenileData(), 'guardian')));
    await assertFails(addPlayer(dbAs('admin1'), 'j1',
      juvenileData({ guardian: { relation: 'uncle', name: 'Kofi', phone: '+233245551234' } })));
  });

  it('each age group has its own jersey numbers', async () => {
    await addPlayer(dbAs('admin1'), 'j1', juvenileData());
    await assertSucceeds(addPlayer(dbAs('admin1'), 'j2', juvenileData({
      fullName: 'Ama Owusu', playerKey: 'ama-owusu_2015-03-03_juvenile', ageGroup: 'U15',
    })));
  });

  it('the same child can also be in the Division squad', async () => {
    await addPlayer(dbAs('admin1'), 'j1', juvenileData({ born: 2010, ageGroup: 'U17' }));
    await assertSucceeds(addPlayer(dbAs('admin1'), 'd1', playerData({
      fullName: 'Esi Mensah', fullNameLower: 'esi mensah',
      dob: Timestamp.fromDate(new Date(Date.UTC(2010, 2, 3))),
      playerKey: 'esi-mensah_2010-03-03', jerseyNo: 23,
    })));
  });

  it('a team not in the Juvenile competition cannot add juvenile players', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teams/royal`),
        { name: 'Royal Unique FC', categories: ['division'] });
    });
    await assertFails(addPlayer(dbAs('admin1'), 'j1', juvenileData()));
  });

  it('a Division player has no age group or guardian', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'd1', playerData({
      fullName: 'Kofi Mensah', fullNameLower: 'kofi mensah', playerKey: 'kofi-mensah_2003-05-01',
      jerseyNo: 11, ageGroup: 'U17',
    })));
  });
});

// ---------- Team requests: club status, logo, officials (2.13) ----------

const LETTER = 'https://example.com/letter.pdf';
const SEVEN = Array.from({ length: 7 }, (_, i) => ({ name: `Official ${i + 1}` }));

describe('Team requests: club status, logo and officials', () => {
  it('a club already in the district needs no letter', async () => {
    await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie'));
  });

  it('a new club can send its last league and letter', async () => {
    await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie', {
      clubStatus: 'new', lastLeague: 'Awutu Senya Division Three', letterUrl: LETTER,
    }));
  });

  it('a new club must upload the letter', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', {
      clubStatus: 'new', lastLeague: 'Awutu Senya Division Three',
    }));
  });

  it('a new club must give its last league', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', {
      clubStatus: 'new', letterUrl: LETTER,
    }));
  });

  it('a club in the district cannot keep a letter or league', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', { letterUrl: LETTER }));
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', { lastLeague: 'Some League' }));
  });

  it('the club status must be one of the two', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', { clubStatus: 'maybe' }));
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', { clubStatus: null }));
  });

  it('the logo is required', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', { logoUrl: null }));
  });

  it('a licence needs its type (photo or PDF)', async () => {
    const licenceUrl = 'https://example.com/licence.pdf';
    await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie', { licenceUrl, licenceType: 'pdf' }));
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', { licenceUrl }));
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', { licenceUrl, licenceType: 'word' }));
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', { licenceType: 'pdf' }));
  });

  it('allows 7 officials but not 8', async () => {
    await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie', { officials: SEVEN }));
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', {
      officials: [...SEVEN, { name: 'Official 8' }],
    }));
  });
});

// ---------- Team requests: kits and colours (2.13b) ----------

describe('Team requests: kits and colours', () => {
  it('a club in both competitions sends separate juvenile kits', async () => {
    await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie', {
      categories: ['division', 'juvenile'], juvenileKits: KITS,
    }));
  });

  it('a club in both competitions must send juvenile kits', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', {
      categories: ['division', 'juvenile'],
    }));
  });

  it('juvenile kits need home, away and goalkeeper', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', {
      categories: ['division', 'juvenile'],
      juvenileKits: { home: KITS.home, away: KITS.away },
    }));
  });

  it('a club in one competition has no separate juvenile kits', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', { juvenileKits: KITS }));
  });

  it('a juvenile-only club uses kits, like everyone', async () => {
    await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie', { categories: ['juvenile'] }));
  });

  it('team colours are required', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', { colours: null }));
  });

  it('team colours need home and away, each main and second', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', {
      colours: { home: COLOURS.home },
    }));
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', {
      colours: { ...COLOURS, away: { main: '#FFFFFF' } },
    }));
  });

  it('colours must be #RRGGBB', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', {
      colours: { ...COLOURS, home: { main: 'red', second: '#FFFFFF' } },
    }));
  });
});

// ---------- Season fee: payments, receipts, totals (2.13c) ----------

const SEASON = '2026-27';

/** A MoMo payment as the club sends it. Pass changes to break it. */
function momoPayment(changes = {}) {
  return {
    requestUid: 'newbie',
    teamId: null,
    teamName: 'Test United',
    season: SEASON,
    method: 'momo',
    amount: 500,
    reference: '8123456789',
    paidOn: Timestamp.fromDate(new Date(Date.UTC(2026, 9, 12))),
    proofUrl: null,
    status: 'waiting',
    recordedBy: 'club',
    createdBy: 'newbie',
    createdAt: serverTimestamp(),
    ...changes,
  };
}

function sendPayment(db, id = 'pay1', changes = {}) {
  return setDoc(doc(db, `${D}/payments/${id}`), momoPayment(changes));
}

/**
 * The FA confirms a payment the way the app does: the payment, the
 * receipt counter and the club's total in one batch.
 */
function confirmPayment(db, { id = 'pay1', uid = 'newbie', amount = 500,
  receipt = 'GEDFA-2026-0001', next = 2, total = 500, skipTotal = false, by = 'fa1' } = {}) {
  const batch = writeBatch(db);
  batch.update(doc(db, `${D}/payments/${id}`), {
    status: 'confirmed',
    amount,
    receiptNo: receipt,
    reviewedBy: by,
    reviewedAt: serverTimestamp(),
  });
  batch.set(doc(db, `${D}/settings/receiptCounter`), { next });
  if (!skipTotal) {
    batch.set(doc(db, `${D}/fees/${SEASON}_${uid}`), {
      season: SEASON, requestUid: uid, teamName: 'Test United', confirmed: total,
      updatedAt: serverTimestamp(),
    });
  }
  return batch.commit();
}

describe('Season fee: the club', () => {
  beforeEach(async () => {
    await sendTeamRequest(dbAs('newbie'), 'newbie');
  });

  it('can send a MoMo payment', async () => {
    await assertSucceeds(sendPayment(dbAs('newbie')));
  });

  it('can send a cash payment, and "already paid" without an amount', async () => {
    await assertSucceeds(sendPayment(dbAs('newbie'), 'cash1',
      { method: 'cash', reference: null, paidOn: null, paidWhen: 'September 2026' }));
    await assertSucceeds(sendPayment(dbAs('newbie'), 'before1',
      { method: 'before', amount: null, reference: null, paidOn: null }));
  });

  it('MoMo needs the transaction ID and the date', async () => {
    await assertFails(sendPayment(dbAs('newbie'), 'p', { reference: null }));
    await assertFails(sendPayment(dbAs('newbie'), 'p', { paidOn: null }));
  });

  it('the amount is 1 to 1,000 whole cedis', async () => {
    await assertFails(sendPayment(dbAs('newbie'), 'p', { amount: 1001 }));
    await assertFails(sendPayment(dbAs('newbie'), 'p', { amount: 0 }));
    await assertFails(sendPayment(dbAs('newbie'), 'p', { amount: 99.5 }));
  });

  it('"already paid" has no amount (the FA fills it in)', async () => {
    await assertFails(sendPayment(dbAs('newbie'), 'p',
      { method: 'before', amount: 500, reference: null, paidOn: null }));
  });

  it('cannot send a payment as confirmed, or with a receipt', async () => {
    await assertFails(sendPayment(dbAs('newbie'), 'p', { status: 'confirmed' }));
    await assertFails(sendPayment(dbAs('newbie'), 'p', { receiptNo: 'GEDFA-2026-0001' }));
  });

  it('cannot send a payment for another club', async () => {
    await assertFails(sendPayment(dbAs('newbie'), 'p', { requestUid: 'other', createdBy: 'other' }));
  });

  it('cannot confirm its own payment', async () => {
    await sendPayment(dbAs('newbie'));
    await assertFails(confirmPayment(dbAs('newbie'), { by: 'newbie' }));
  });

  it('reads its own total, even before anything is confirmed', async () => {
    await assertSucceeds(getDoc(doc(dbAs('newbie'), `${D}/fees/${SEASON}_newbie`)));
    await assertFails(getDoc(doc(dbAs('newbie'), `${D}/fees/${SEASON}_applicant`)));
  });

  it('cannot write its own total', async () => {
    await assertFails(setDoc(doc(dbAs('newbie'), `${D}/fees/${SEASON}_newbie`),
      { season: SEASON, requestUid: 'newbie', teamName: 'Test United', confirmed: 1000 }));
  });
});

describe('Season fee: an approved team adds a payment', () => {
  beforeEach(async () => {
    // admin1 registered Royal Unique FC (its request is approved)
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teamRequests/admin1`),
        { teamName: 'Royal Unique FC', status: 'approved', teamId: 'royal' });
    });
  });

  const royalPayment = (changes = {}) => momoPayment({
    requestUid: 'admin1', createdBy: 'admin1', teamId: 'royal', teamName: 'Royal Unique FC', ...changes,
  });

  it('for its own team', async () => {
    await assertSucceeds(setDoc(doc(dbAs('admin1'), `${D}/payments/r1`), royalPayment()));
  });

  it('not for another team', async () => {
    await assertFails(setDoc(doc(dbAs('admin1'), `${D}/payments/r2`), royalPayment({ teamId: 'stars' })));
  });

  it('reads its own payments', async () => {
    await setDoc(doc(dbAs('admin1'), `${D}/payments/r1`), royalPayment());
    await assertSucceeds(getDocs(query(collection(dbAs('admin1'), `${D}/payments`),
      where('requestUid', '==', 'admin1'), where('season', '==', SEASON))));
    await assertFails(getDocs(query(collection(dbAs('admin2'), `${D}/payments`),
      where('requestUid', '==', 'admin1'))));
  });
});

describe('Season fee: without a registration', () => {
  it('cannot send a payment', async () => {
    await assertFails(sendPayment(dbAs('newbie')));
  });
});

describe('Season fee: the FA', () => {
  beforeEach(async () => {
    await sendTeamRequest(dbAs('newbie'), 'newbie');
    await sendPayment(dbAs('newbie'));
  });

  it('confirms with the next receipt number and adds it to the total', async () => {
    await assertSucceeds(confirmPayment(dbAs('fa1')));
  });

  it('cannot skip a receipt number', async () => {
    await assertFails(confirmPayment(dbAs('fa1'), { receipt: 'GEDFA-2026-0002' }));
  });

  it("cannot confirm without adding to the club's total", async () => {
    await assertFails(confirmPayment(dbAs('fa1'), { skipTotal: true }));
    await assertFails(confirmPayment(dbAs('fa1'), { total: 1000 }));
  });

  it("cannot change the club's amount", async () => {
    await assertFails(confirmPayment(dbAs('fa1'), { amount: 600, total: 600 }));
  });

  it('cannot confirm the same payment twice', async () => {
    await confirmPayment(dbAs('fa1'));
    await assertFails(confirmPayment(dbAs('fa1'), { receipt: 'GEDFA-2026-0002', next: 3, total: 1000 }));
  });

  it('can mark a payment not found, with a reason', async () => {
    await assertSucceeds(updateDoc(doc(dbAs('fa1'), `${D}/payments/pay1`), {
      status: 'notFound', reason: 'ID not on our statement',
      reviewedBy: 'fa1', reviewedAt: serverTimestamp(),
    }));
  });

  it('cannot mark it not found without a reason', async () => {
    await assertFails(updateDoc(doc(dbAs('fa1'), `${D}/payments/pay1`), {
      status: 'notFound', reviewedBy: 'fa1', reviewedAt: serverTimestamp(),
    }));
  });

  it('can record cash: confirmed straight away, with a receipt', async () => {
    // One database handle for the whole batch: each dbAs() call makes a
    // new Firestore instance, and a batch can't mix them.
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    batch.set(doc(db, `${D}/payments/cash9`), {
      requestUid: 'newbie', teamId: null, teamName: 'Test United', season: SEASON,
      method: 'cash', amount: 300, paidWhen: 'at the meeting', status: 'confirmed',
      receiptNo: 'GEDFA-2026-0001', recordedBy: 'fa', createdBy: 'fa1',
      createdAt: serverTimestamp(), reviewedBy: 'fa1', reviewedAt: serverTimestamp(),
    });
    batch.set(doc(db, `${D}/settings/receiptCounter`), { next: 2 });
    batch.set(doc(db, `${D}/fees/${SEASON}_newbie`), {
      season: SEASON, requestUid: 'newbie', teamName: 'Test United', confirmed: 300,
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());
  });

  it('"not found" can send the registration back to the club, in one batch', async () => {
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/payments/pay1`), {
      status: 'notFound', reason: 'ID not on our statement',
      reviewedBy: 'fa1', reviewedAt: serverTimestamp(),
    });
    batch.update(doc(db, `${D}/teamRequests/newbie`), {
      status: 'rejected', rejectionReason: 'Payment not found: ID not on our statement',
      reviewedBy: 'fa1', reviewedAt: serverTimestamp(), updatedAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());
  });

  it('can correct the amount of cash it recorded (the total follows)', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, `${D}/payments/cash8`), {
        requestUid: 'newbie', teamName: 'Test United', season: SEASON, method: 'cash',
        amount: 300, status: 'confirmed', receiptNo: 'GEDFA-2026-0001', recordedBy: 'fa',
      });
      await setDoc(doc(db, `${D}/fees/${SEASON}_newbie`), {
        season: SEASON, requestUid: 'newbie', teamName: 'Test United', confirmed: 300,
      });
    });
    const correct = (total) => {
      const db = dbAs('fa1');
      const batch = writeBatch(db);
      batch.update(doc(db, `${D}/payments/cash8`), {
        amount: 200, editedBy: 'fa1', editedAt: serverTimestamp(),
      });
      batch.set(doc(db, `${D}/fees/${SEASON}_newbie`), { confirmed: total }, { merge: true });
      return batch.commit();
    };
    await assertFails(correct(300));   // total not corrected
    await assertSucceeds(correct(200));
  });

  it("cannot change the amount of a payment the club sent", async () => {
    await confirmPayment(dbAs('fa1'));
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/payments/pay1`), {
      amount: 400, editedBy: 'fa1', editedAt: serverTimestamp(),
    });
    batch.set(doc(db, `${D}/fees/${SEASON}_newbie`), { confirmed: 400 }, { merge: true });
    await assertFails(batch.commit());
  });

  it('a team admin cannot confirm payments', async () => {
    await assertFails(confirmPayment(dbAs('admin1'), { by: 'admin1' }));
  });

  it('cannot approve a team before a payment is confirmed', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await deleteDoc(doc(context.firestore(), `${D}/fees/2026-27_applicant`));
    });
    await assertFails(approve(dbAs('fa1')));
  });
});

// ---------- League settings (2.13d) ----------

const LEAGUE = `${D}/settings/league`;

function saveLeague(db, fields, by) {
  return setDoc(doc(db, LEAGUE), {
    ...fields, updatedBy: by, updatedAt: serverTimestamp(),
  }, { merge: true });
}

async function seedLeague(fields) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), LEAGUE), fields);
  });
}

describe('League settings', () => {
  it('everyone signed in can read them', async () => {
    await seedLeague({ maxSquadSize: 30 });
    await assertSucceeds(getDoc(doc(dbAs('admin1'), LEAGUE)));
  });

  it('any FA official can open or close registration and set squad numbers', async () => {
    await assertSucceeds(saveLeague(dbAs('fa1'),
      { teamRegistrationOpen: false, playerRegistrationOpen: false, maxSquadSize: 28 }, 'fa1'));
  });

  it('squad numbers stay in range', async () => {
    await assertFails(saveLeague(dbAs('fa1'), { maxSquadSize: 60 }, 'fa1'));
    await assertFails(saveLeague(dbAs('fa1'), { minPlayers: 5 }, 'fa1'));
  });

  it('only the chairman changes the season, fee and MoMo number', async () => {
    await assertFails(saveLeague(dbAs('fa1'), { fee: 1200 }, 'fa1'));
    await assertFails(saveLeague(dbAs('fa1'), { momoNumber: '0244 000 111' }, 'fa1'));
    await assertSucceeds(saveLeague(dbAs('chair'), { fee: 1200, momoNumber: '0244 000 111' }, 'chair'));
  });

  it('only the chairman asks for the signed sheet photo (4b3)', async () => {
    await assertFails(saveLeague(dbAs('fa1'), { requireSheetPhoto: true }, 'fa1'));
    await assertFails(saveLeague(dbAs('chair'), { requireSheetPhoto: 'yes' }, 'chair'));
    await assertSucceeds(saveLeague(dbAs('chair'), { requireSheetPhoto: true }, 'chair'));
  });

  it('only the chairman sets the photo switch of each competition (4d1)', async () => {
    for (const field of ['sheetPhotoDivision', 'sheetPhotoJuvenile']) {
      await assertFails(saveLeague(dbAs('fa1'), { [field]: true }, 'fa1'));
      await assertFails(saveLeague(dbAs('admin1'), { [field]: true }, 'admin1'));
      await assertFails(saveLeague(dbAs('chair'), { [field]: 'yes' }, 'chair'));
      await assertSucceeds(saveLeague(dbAs('chair'), { [field]: true }, 'chair'));
    }
  });

  it("the commissioner's report (4d1): on, off and on again, at the server's time", async () => {
    const since = (value) => ({ commissionerReportSince: value });
    const now = serverTimestamp();
    const old = Timestamp.fromMillis(Date.now() - 7 * 24 * 60 * 60 * 1000);
    const chair = dbAs('chair');
    await assertFails(saveLeague(dbAs('fa1'), since({ division: { from: now } }), 'fa1'));
    await assertFails(saveLeague(dbAs('admin1'), since({ division: { from: now } }), 'admin1'));
    await assertFails(saveLeague(chair, since({ division: { from: old } }), 'chair'));
    await assertFails(saveLeague(chair, since({ division: true }), 'chair'));
    await assertFails(saveLeague(chair, since({ division: {} }), 'chair'));
    await assertFails(saveLeague(chair, since({ cup: { from: now } }), 'chair'));
    await assertFails(saveLeague(chair, since({ division: { until: now } }), 'chair')); // never on
    await assertSucceeds(saveLeague(chair, since({ division: { from: now } }), 'chair'));
    // On already: the moment stays, and it can't be wiped
    await assertFails(saveLeague(chair, since({ division: { from: now } }), 'chair'));
    await assertFails(saveLeague(chair, since({ division: { from: old, until: now } }), 'chair'));
    await assertFails(saveLeague(chair, since({ division: { until: old } }), 'chair'));
    await assertFails(saveLeague(chair, since({ division: deleteField() }), 'chair'));
    await assertFails(saveLeague(dbAs('fa1'), since({ division: { until: now } }), 'fa1'));
    // Any FA official still changes the rest; the Juvenile goes by itself
    await assertSucceeds(saveLeague(dbAs('fa1'), { maxSquadSize: 28 }, 'fa1'));
    await assertSucceeds(saveLeague(chair, since({ juvenile: { from: now } }), 'chair'));
    await assertSucceeds(saveLeague(chair, since({ division: { until: now } }), 'chair'));
    await assertSucceeds(saveLeague(chair, since({ division: { from: now, until: deleteField() } }), 'chair'));
  });

  it('a team admin cannot change them', async () => {
    await assertFails(saveLeague(dbAs('admin1'), { playerRegistrationOpen: true }, 'admin1'));
  });

  // BK: GEDFA's bank account
  const account = {
    bankId: 'gcb', accountName: 'Gomoa East District Football Association',
    accountNumber: '1441000123456', branch: 'Kasoa',
  };

  it('BK: the chairman sets the payment account, with its history line and the FA note, in one batch', async () => {
    const db = dbAs('chair');
    const batch = writeBatch(db);
    batch.set(doc(db, LEAGUE), {
      payAccount: account, updatedBy: 'chair', updatedAt: serverTimestamp(),
    }, { merge: true });
    batch.set(doc(db, `${D}/settingsLog/bk1`), {
      by: 'chair', byName: 'Isaac Otabil', at: serverTimestamp(),
      changes: { payAccount: { from: '', to: account } },
    });
    batch.set(doc(db, `${D}/notifications/fa_payAccountChanged_league_2026-12-22`), {
      audience: 'fa', kind: 'payAccountChanged', teamId: 'league', teamName: 'GEDFA',
      names: ['Isaac Otabil||||gcb|1441000123456|Kasoa|Gomoa East District Football Association'],
      count: 1, day: '2026-12-22', updatedAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());
  });

  it('BK: an FA official who is not the chairman, or a team, cannot set the payment account', async () => {
    await assertFails(saveLeague(dbAs('fa1'), { payAccount: account }, 'fa1'));
    await assertFails(saveLeague(dbAs('admin1'), { payAccount: account }, 'admin1'));
  });

  it('BK: the payment account must be a known bank and a real number', async () => {
    const bad = (change) => saveLeague(dbAs('chair'), { payAccount: { ...account, ...change } }, 'chair');
    await assertFails(bad({ bankId: 'bog' }));
    await assertFails(bad({ accountNumber: '1441OOO123456' }));
    await assertFails(bad({ accountNumber: '1441 0001 2345 6' }));
    await assertFails(bad({ accountNumber: '1234567' }));
    await assertFails(bad({ accountNumber: '1'.repeat(21) }));
    await assertFails(bad({ accountName: 'GE' }));
    await assertFails(bad({ branch: 'K' }));
    await assertFails(bad({ swift: 'GHCBGHAC' }));
    const { branch, ...noBranch } = account;
    await assertFails(saveLeague(dbAs('chair'), { payAccount: noBranch }, 'chair'));
  });

  it('BK: a team cannot write the payment account note to the FA', async () => {
    await assertFails(setDoc(doc(dbAs('admin1'), `${D}/notifications/fa_payAccountChanged_x_2026-12-22`), {
      audience: 'fa', kind: 'payAccountChanged', teamId: 'team1', teamName: 'Royal Unique FC',
      names: ['x'], count: 1, day: '2026-12-22', updatedAt: serverTimestamp(),
    }));
  });

  // MS-d Help & contact
  const contacts = {
    contactPhone: '024 123 4567', contactWhatsApp: '+233 24 123 4567',
    contactEmail: 'office@gedfa.org', officePlace: 'FA office, Apam',
    officeDirections: 'Near the district assembly',
    officeDays: [1, 2, 3, 4, 5], officeOpens: 480, officeCloses: 1020,
  };

  it('the chairman fills in the contact details, and can clear them', async () => {
    await assertSucceeds(saveLeague(dbAs('chair'), contacts, 'chair'));
    await assertSucceeds(saveLeague(dbAs('chair'),
      { contactPhone: '', contactEmail: '', officeDays: [] }, 'chair'));
  });

  it('other FA officials and teams cannot change the contact details', async () => {
    await assertFails(saveLeague(dbAs('fa1'), { contactPhone: '024 123 4567' }, 'fa1'));
    await assertFails(saveLeague(dbAs('fa1'), { officeDays: [1, 2] }, 'fa1'));
    await assertFails(saveLeague(dbAs('admin1'), { contactEmail: 'x@y.com' }, 'admin1'));
  });

  it('contact details must look right', async () => {
    await assertFails(saveLeague(dbAs('chair'), { contactPhone: 'call me' }, 'chair'));
    await assertFails(saveLeague(dbAs('chair'), { contactWhatsApp: '123' }, 'chair'));
    await assertFails(saveLeague(dbAs('chair'), { contactEmail: 'not-an-email' }, 'chair'));
    await assertFails(saveLeague(dbAs('chair'), { officeDays: [0, 8] }, 'chair'));
    await assertFails(saveLeague(dbAs('chair'), { officeOpens: 1500 }, 'chair'));
    await assertFails(saveLeague(dbAs('chair'), { officePlace: 'x'.repeat(81) }, 'chair'));
  });

  it('the history: the FA writes its own lines, nobody edits them', async () => {
    const entry = (by) => ({ by, byName: 'Kofi', at: serverTimestamp(), changes: { fee: { from: 1000, to: 1200 } } });
    await assertSucceeds(setDoc(doc(dbAs('fa1'), `${D}/settingsLog/h1`), entry('fa1')));
    await assertFails(setDoc(doc(dbAs('fa1'), `${D}/settingsLog/h2`), entry('chair')));
    await assertFails(setDoc(doc(dbAs('admin1'), `${D}/settingsLog/h3`), entry('admin1')));
    await assertFails(updateDoc(doc(dbAs('fa1'), `${D}/settingsLog/h1`), { byName: 'Someone' }));
  });

  it('team registration closed: no new requests', async () => {
    await seedLeague({ teamRegistrationOpen: false });
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie'));
  });

  it('team registration closed: a club already registered can still edit', async () => {
    await sendTeamRequest(dbAs('newbie'), 'newbie');
    await seedLeague({ teamRegistrationOpen: false });
    await assertSucceeds(updateDoc(doc(dbAs('newbie'), `${D}/teamRequests/newbie`), {
      town: 'Afransi Junction', updatedAt: serverTimestamp(),
    }));
  });

  it('player registration closed: no new players', async () => {
    await seedLeague({ playerRegistrationOpen: false });
    await assertFails(addPlayer(dbAs('admin1'), 'x1', playerData({
      fullName: 'Kofi Mensah', playerKey: 'kofi-mensah_2003-05-01', jerseyNo: 11,
    })));
  });

  it("the fee comes from the settings (here GH₵ 1,200)", async () => {
    await seedLeague({ fee: 1200 });
    await sendTeamRequest(dbAs('newbie'), 'newbie');
    await assertSucceeds(sendPayment(dbAs('newbie'), 'big', { amount: 1100 }));
    await assertFails(sendPayment(dbAs('newbie'), 'bigger', { amount: 1300 }));
  });
});

// ---------- Juvenile side names: registration (JSb) ----------

describe('Team requests: juvenile side name (JSb)', () => {
  const BOTH = { categories: ['division', 'juvenile'], juvenileKits: KITS };
  const OWN = {
    ...BOTH,
    juvenileName: 'Test United Colts', juvenileShortName: 'TUC', juvenileNameKey: 'test-united-colts',
  };

  it('a club in both may keep "B" (no juvenile name)', async () => {
    await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie', BOTH));
  });

  it('...or send its own juvenile name, reserved in the same batch', async () => {
    await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie', OWN));
  });

  it('an own juvenile name must be reserved in the same batch', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', OWN, { reserveJuvenile: false }));
  });

  it("an own juvenile name can't be another club's name", async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teamNames/test-united-colts`), { uid: 'someoneElse' });
    });
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', OWN));
  });

  it('a club in one competition has no juvenile name', async () => {
    await assertFails(sendTeamRequest(dbAs('newbie'), 'newbie', {
      ...OWN, categories: ['juvenile'], juvenileKits: null,
    }));
  });

  it("the juvenile name and short name differ from the club's, and the short name is 3–4 capitals", async () => {
    const db = dbAs('newbie');
    await assertFails(sendTeamRequest(db, 'newbie', { ...OWN, juvenileShortName: 'TUN' }));
    await assertFails(sendTeamRequest(db, 'newbie', { ...OWN, juvenileShortName: 'tuc' }));
    await assertFails(sendTeamRequest(db, 'newbie', { ...OWN, juvenileShortName: 'TU' }));
    await assertFails(sendTeamRequest(db, 'newbie', { ...OWN, juvenileNameKey: 'test-united' }));
    await assertFails(sendTeamRequest(db, 'newbie', { ...OWN, juvenileName: 'T' }));
    // A name needs its short name, and the other way round
    await assertFails(sendTeamRequest(db, 'newbie', without(OWN, 'juvenileShortName')));
    await assertFails(sendTeamRequest(db, 'newbie', without(OWN, 'juvenileName')));
  });

  it("the club can't give up its juvenile name while its request uses it", async () => {
    await sendTeamRequest(dbAs('newbie'), 'newbie', OWN);
    await assertFails(deleteDoc(doc(dbAs('newbie'), `${D}/teamNames/test-united-colts`)));
  });

  it('switching back to "B" frees the juvenile name in the same batch', async () => {
    await sendTeamRequest(dbAs('newbie'), 'newbie', OWN);
    const db = dbAs('newbie');
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/teamRequests/newbie`), {
      juvenileName: null, juvenileShortName: null, juvenileNameKey: null, updatedAt: serverTimestamp(),
    });
    batch.delete(doc(db, `${D}/teamNames/test-united-colts`));
    await assertSucceeds(batch.commit());
  });
});

// ---------- FA admin: approve and reject (2.2) ----------

/**
 * Approves a request the way the app does: request + team + user role in
 * one batch. Pass changes to break one part on purpose.
 */
function approve(db, { uid = 'applicant', teamId = 'gomoa-united-fc', by = 'fa1',
  role = 'teamAdmin', skipTeam = false, skipUser = false, team = {}, also } = {}) {
  const batch = writeBatch(db);
  batch.update(doc(db, `${D}/teamRequests/${uid}`), {
    status: 'approved',
    teamId,
    reviewedBy: by,
    reviewedAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  });
  if (!skipTeam) {
    batch.set(doc(db, `${D}/teams/${teamId}`), {
      name: 'Gomoa United FC',
      nameKey: teamId,
      categories: ['division'],
      adminUids: [uid],
      requestUid: uid,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
      ...team,
    });
  }
  if (!skipUser) {
    batch.set(doc(db, `${D}/users/${uid}`), {
      role,
      teamId,
      createdBy: by,
      createdAt: serverTimestamp(),
    });
  }
  also?.(batch);
  return batch.commit();
}

/** Rejects a request the way the app does. */
function reject(db, { uid = 'applicant', reason = 'Logo is unclear. Please fix and send again.', by = 'fa1' } = {}) {
  return updateDoc(doc(db, `${D}/teamRequests/${uid}`), {
    status: 'rejected',
    rejectionReason: reason,
    reviewedBy: by,
    reviewedAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  });
}

describe('FA admin: approve and reject', () => {
  it('can approve: creates the team and makes the club its team admin', async () => {
    await assertSucceeds(approve(dbAs('fa1')));
  });

  it('after approval, the club can read its new team', async () => {
    await approve(dbAs('fa1'));
    await assertSucceeds(getDoc(doc(dbAs('applicant'), `${D}/teams/gomoa-united-fc`)));
  });

  it('cannot approve without creating the team', async () => {
    await assertFails(approve(dbAs('fa1'), { skipTeam: true }));
  });

  it('cannot approve without giving the team admin role', async () => {
    await assertFails(approve(dbAs('fa1'), { skipUser: true }));
  });

  it('cannot make the club an FA admin', async () => {
    await assertFails(approve(dbAs('fa1'), { role: 'faAdmin' }));
  });

  it('cannot use a team ID other than the reserved name', async () => {
    await assertFails(approve(dbAs('fa1'), { teamId: 'some-other-name' }));
  });

  it('cannot sign the review as someone else', async () => {
    await assertFails(approve(dbAs('fa1'), { by: 'admin1' }));
  });

  it("the team gets the request's juvenile side name exactly (JSb)", async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/teamRequests/applicant`), {
        juvenileName: 'Gomoa United Colts', juvenileShortName: 'GUC',
      });
    });
    await assertFails(approve(dbAs('fa1'), { team: { categories: ['division', 'juvenile'] } }));
    await assertFails(approve(dbAs('fa1'), { team: {
      categories: ['division', 'juvenile'], juvenileName: 'Other Colts', juvenileShortName: 'GUC',
    } }));
    await assertSucceeds(approve(dbAs('fa1'), { team: {
      categories: ['division', 'juvenile'], juvenileName: 'Gomoa United Colts', juvenileShortName: 'GUC',
    } }));
  });

  it('a request with "B" makes a team without a juvenile name', async () => {
    await assertFails(approve(dbAs('fa1'), { team: { juvenileName: 'Gomoa United Colts' } }));
  });

  it('cannot approve the same request twice', async () => {
    await approve(dbAs('fa1'));
    await assertFails(approve(dbAs('fa1')));
  });

  it('can reject with a reason', async () => {
    await assertSucceeds(reject(dbAs('fa1')));
  });

  it('cannot reject without a real reason', async () => {
    await assertFails(reject(dbAs('fa1'), { reason: 'No' }));
  });

  it('a team admin cannot approve', async () => {
    await assertFails(approve(dbAs('admin1'), { by: 'admin1' }));
  });

  it('the club cannot approve its own request', async () => {
    await assertFails(approve(dbAs('applicant'), { by: 'applicant' }));
  });

  it('the club can fix and resend after a rejection', async () => {
    // newbie sends a real request, the FA rejects it, newbie edits it
    await sendTeamRequest(dbAs('newbie'), 'newbie');
    await assertSucceeds(reject(dbAs('fa1'), { uid: 'newbie' }));
    await assertSucceeds(updateDoc(doc(dbAs('newbie'), `${D}/teamRequests/newbie`), {
      town: 'Afransi Junction',
      status: 'pending',
      rejectionReason: null,
      updatedAt: serverTimestamp(),
    }));
  });

  it('the club cannot write the review fields itself', async () => {
    await sendTeamRequest(dbAs('newbie'), 'newbie');
    await assertFails(updateDoc(doc(dbAs('newbie'), `${D}/teamRequests/newbie`), {
      reviewedBy: 'fa1',
      updatedAt: serverTimestamp(),
    }));
  });
});

// ---------- FA admin: players (2.3) ----------

/** This year's two digits, the same way the rules work it out (UTC). */
const YY = String(new Date().getUTCFullYear() % 100).padStart(2, '0');
const COUNTER = `${D}/settings/playerCounter`;

/** Puts the player-ID counter in place with the rules switched off. */
async function seedCounter(next) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), COUNTER), { next });
  });
}

/**
 * Approves a player the way the app does: the player and the counter
 * in one go. [counter] is 'create', 'update' or 'none'.
 */
function approvePlayer(db, playerId, {
  by = 'fa1', code, next, counter = 'update', squad = 'royal_division',
} = {}) {
  const batch = writeBatch(db);
  if (squad) addToSquad(batch, db, squad, playerId);
  batch.update(doc(db, `${D}/players/${playerId}`), {
    status: 'approved',
    ...(code === undefined ? {} : { playerCode: code }),
    approvedAt: serverTimestamp(),
    approvedBy: by,
    rejectionReason: null,
    changes: deleteField(),
    updatedAt: serverTimestamp(),
  });
  if (counter === 'create') batch.set(doc(db, COUNTER), { next });
  if (counter === 'update') batch.update(doc(db, COUNTER), { next });
  return batch.commit();
}

/**
 * Puts [playerId] on the squad list [squadId] ('royal_division',
 * 'royal_U13'…) the way the app does: one player per write (3.1a1).
 */
function addToSquad(batch, db, squadId, playerId) {
  const [teamId, group] = squadId.split('_');
  batch.set(doc(db, `${D}/squads/${squadId}`), {
    teamId, group, players: { [playerId]: true }, changed: playerId, updatedAt: serverTimestamp(),
  }, { merge: true });
}

/** Rejects a pending player with a reason. */
function rejectPlayer(db, playerId, { by = 'fa1', reason = 'Photo is not clear' } = {}) {
  return updateDoc(doc(db, `${D}/players/${playerId}`), {
    status: 'rejected',
    rejectionReason: reason,
    reviewedAt: serverTimestamp(),
    reviewedBy: by,
    changes: deleteField(),
    updatedAt: serverTimestamp(),
  });
}

describe('FA admin: players', () => {
  it('can list every player', async () => {
    await assertSucceeds(getDocs(collection(dbAs('fa1'), `${D}/players`)));
  });

  it("can read a player and check their reservations", async () => {
    const db = dbAs('fa1');
    await assertSucceeds(getDoc(doc(db, `${D}/players/p3`)));
    await assertSucceeds(getDoc(doc(db, `${D}/teams/royal/jerseys/division-5`)));
    await assertSucceeds(getDoc(doc(db, `${D}/playerKeys/kofi-owusu_2005-06-20`)));
  });

  it('can approve with the next ID and move the counter on', async () => {
    await seedCounter(2);
    await assertSucceeds(approvePlayer(dbAs('fa1'), 'p3', { code: `GE${YY}-0002`, next: 3 }));
  });

  it('the first approval ever starts the counter (ID 0001)', async () => {
    await assertSucceeds(approvePlayer(dbAs('fa1'), 'p3', {
      code: `GE${YY}-0001`, next: 2, counter: 'create',
    }));
  });

  it('cannot approve without moving the counter on', async () => {
    await seedCounter(2);
    await assertFails(approvePlayer(dbAs('fa1'), 'p3', { code: `GE${YY}-0002`, counter: 'none' }));
  });

  it('cannot skip numbers on the counter', async () => {
    await seedCounter(2);
    await assertFails(approvePlayer(dbAs('fa1'), 'p3', { code: `GE${YY}-0002`, next: 5 }));
  });

  it('cannot give an ID that is not the next number', async () => {
    await seedCounter(2);
    await assertFails(approvePlayer(dbAs('fa1'), 'p3', { code: `GE${YY}-0009`, next: 3 }));
  });

  it('cannot approve without an ID', async () => {
    await seedCounter(2);
    await assertFails(approvePlayer(dbAs('fa1'), 'p3', { counter: 'none' }));
  });

  it('cannot sign the approval as someone else', async () => {
    await seedCounter(2);
    await assertFails(approvePlayer(dbAs('fa1'), 'p3', {
      by: 'admin1', code: `GE${YY}-0002`, next: 3,
    }));
  });

  it('a re-checked player keeps their ID (the counter stays)', async () => {
    await seedCounter(2);
    // The team changes p1's name, so p1 goes back to pending with GE26-0001
    await updateDoc(doc(dbAs('admin1'), `${D}/players/p1`), {
      fullName: 'Kwame Asante Jnr',
      fullNameLower: 'kwame asante jnr',
      status: 'pending',
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(approvePlayer(dbAs('fa1'), 'p1', { counter: 'none' }));
  });

  it('cannot give a re-checked player a new ID', async () => {
    await seedCounter(2);
    await updateDoc(doc(dbAs('admin1'), `${D}/players/p1`), {
      status: 'pending',
      updatedAt: serverTimestamp(),
    });
    await assertFails(approvePlayer(dbAs('fa1'), 'p1', { code: `GE${YY}-0002`, next: 3 }));
  });

  it('cannot approve a player who is already approved', async () => {
    await assertFails(approvePlayer(dbAs('fa1'), 'p1', { counter: 'none' }));
  });

  it('cannot change player details while approving', async () => {
    await seedCounter(2);
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/players/p3`), {
      status: 'approved',
      playerCode: `GE${YY}-0002`,
      jerseyNo: 99,
      approvedAt: serverTimestamp(),
      approvedBy: 'fa1',
      updatedAt: serverTimestamp(),
    });
    batch.update(doc(db, COUNTER), { next: 3 });
    await assertFails(batch.commit());
  });

  it('can reject with a reason', async () => {
    await assertSucceeds(rejectPlayer(dbAs('fa1'), 'p3'));
  });

  it('cannot reject without a real reason', async () => {
    await assertFails(rejectPlayer(dbAs('fa1'), 'p3', { reason: 'no' }));
  });

  it('a team admin cannot approve or touch the counter', async () => {
    await seedCounter(2);
    await assertFails(approvePlayer(dbAs('admin1'), 'p3', {
      by: 'admin1', code: `GE${YY}-0002`, next: 3,
    }));
    await assertFails(updateDoc(doc(dbAs('admin1'), COUNTER), { next: 3 }));
    await assertFails(getDoc(doc(dbAs('admin1'), COUNTER)));
  });

  it('the counter cannot go backwards', async () => {
    await seedCounter(5);
    await assertFails(updateDoc(doc(dbAs('fa1'), COUNTER), { next: 4 }));
  });

  it('the team can fix and resend after a rejection', async () => {
    await rejectPlayer(dbAs('fa1'), 'p3');
    await assertSucceeds(updateDoc(doc(dbAs('admin1'), `${D}/players/p3`), {
      position: 'DM',
      positionGroup: 'MID',
      status: 'pending',
      rejectionReason: null,
      updatedAt: serverTimestamp(),
    }));
  });

  it('the team cannot write the review fields itself', async () => {
    await assertFails(updateDoc(doc(dbAs('admin1'), `${D}/players/p3`), {
      reviewedBy: 'fa1',
      updatedAt: serverTimestamp(),
    }));
  });
});

// ---------- Invitations (2.6) ----------

/** A new invitation the way the app writes it, plus its role-history line. */
function invitePerson(db, by, email, role, changes = {}) {
  const batch = writeBatch(db);
  batch.set(doc(db, `${D}/invites/${email}`), {
    email, name: 'Kojo Mensah', role, status: 'pending',
    invitedBy: by, invitedByName: 'Someone',
    createdAt: serverTimestamp(),
    expiresAt: Timestamp.fromMillis(Date.now() + 14 * 86400000),
    ...changes,
  });
  batch.set(doc(collection(db, `${D}/roleLog`)), {
    email, name: 'Kojo Mensah', role, action: 'invited',
    by, byName: 'Someone', at: serverTimestamp(),
  });
  return batch.commit();
}

/** Accepting: own user document + invitation accepted + history line. */
function acceptInvite(db, uid, email, role, changes = {}) {
  const batch = writeBatch(db);
  batch.set(doc(db, `${D}/users/${uid}`), {
    role, name: 'Kwesi Arthur', email, inviteId: email,
    createdAt: serverTimestamp(), ...changes,
  });
  batch.update(doc(db, `${D}/invites/${email}`), {
    status: 'accepted', acceptedBy: uid, acceptedAt: serverTimestamp(),
  });
  batch.set(doc(collection(db, `${D}/roleLog`)), {
    email, name: 'Kwesi Arthur', role, action: 'accepted', uid,
    by: uid, byName: 'Kwesi Arthur', at: serverTimestamp(),
  });
  return batch.commit();
}

/** Removing a role: user document + accepted invitation + history line. */
function removeRole(db, by, uid, email, role) {
  const batch = writeBatch(db);
  batch.delete(doc(db, `${D}/users/${uid}`));
  batch.delete(doc(db, `${D}/invites/${email}`));
  batch.set(doc(collection(db, `${D}/roleLog`)), {
    email, name: 'Someone', role, action: 'removed', uid,
    by, byName: 'Someone', at: serverTimestamp(),
  });
  return batch.commit();
}

describe('Invitations: who can invite', () => {
  it('an FA official can invite a referee', async () => {
    await assertSucceeds(invitePerson(dbAs('fa1'), 'fa1', 'new.ref@example.com', 'referee'));
  });

  it('an FA official cannot invite an FA official', async () => {
    await assertFails(invitePerson(dbAs('fa1'), 'fa1', 'new.off@example.com', 'faAdmin'));
  });

  it('the chairman can invite an FA official', async () => {
    await assertSucceeds(invitePerson(dbAs('chair'), 'chair', 'new.off@example.com', 'faAdmin'));
  });

  it('nobody can invite a team admin this way', async () => {
    await assertFails(invitePerson(dbAs('chair'), 'chair', 'x@example.com', 'teamAdmin'));
  });

  it('a team admin cannot invite anyone', async () => {
    await assertFails(invitePerson(dbAs('admin1'), 'admin1', 'x@example.com', 'referee'));
  });

  it('the invitation must expire in about 14 days', async () => {
    await assertFails(invitePerson(dbAs('chair'), 'chair', 'x@example.com', 'referee', {
      expiresAt: Timestamp.fromMillis(Date.now() + 90 * 86400000),
    }));
  });

  it('the email must be the document ID', async () => {
    await assertFails(invitePerson(dbAs('chair'), 'chair', 'x@example.com', 'referee', {
      email: 'someone.else@example.com',
    }));
  });

  it('cannot invite an email that already has an invitation', async () => {
    await assertFails(invitePerson(dbAs('chair'), 'chair', 'kwesi@example.com', 'referee'));
  });

  it('the FA can list invitations, people and the role history', async () => {
    const db = dbAs('fa1');
    await assertSucceeds(getDocs(collection(db, `${D}/invites`)));
    await assertSucceeds(getDocs(query(collection(db, `${D}/users`),
      where('role', 'in', ['faAdmin', 'referee']))));
    await assertSucceeds(getDocs(collection(db, `${D}/roleLog`)));
  });

  it('a team admin cannot list people or invitations', async () => {
    await assertFails(getDocs(collection(dbAs('admin1'), `${D}/users`)));
    await assertFails(getDocs(collection(dbAs('admin1'), `${D}/invites`)));
  });
});

describe('Invitations: the invited person', () => {
  it('can read their own invitation', async () => {
    await assertSucceeds(getDoc(doc(dbAsEmail('kwesi', 'kwesi@example.com'), `${D}/invites/kwesi@example.com`)));
  });

  it("cannot read someone else's invitation", async () => {
    await assertFails(getDoc(doc(dbAsEmail('kwesi', 'kwesi@example.com'), `${D}/invites/efua@example.com`)));
  });

  it('can accept and gets exactly the invited role', async () => {
    const db = dbAsEmail('kwesi', 'kwesi@example.com');
    await assertSucceeds(acceptInvite(db, 'kwesi', 'kwesi@example.com', 'referee'));
    await assertSucceeds(getDoc(doc(db, `${D}/users/kwesi`)));
  });

  it('cannot accept with a different role', async () => {
    await assertFails(acceptInvite(dbAsEmail('kwesi', 'kwesi@example.com'), 'kwesi', 'kwesi@example.com', 'faAdmin'));
  });

  it('cannot make themselves chairman while accepting', async () => {
    await assertFails(acceptInvite(dbAsEmail('efua', 'efua@example.com'), 'efua', 'efua@example.com', 'faAdmin', { isChairman: true }));
  });

  it("cannot accept someone else's invitation", async () => {
    await assertFails(acceptInvite(dbAsEmail('kwesi', 'kwesi@example.com'), 'kwesi', 'efua@example.com', 'faAdmin'));
  });

  it('cannot accept without a confirmed email', async () => {
    const db = testEnv.authenticatedContext('kwesi', { email: 'kwesi@example.com', email_verified: false }).firestore();
    await assertFails(acceptInvite(db, 'kwesi', 'kwesi@example.com', 'referee'));
  });

  it('cannot accept an expired invitation', async () => {
    await assertFails(acceptInvite(dbAsEmail('old', 'old@example.com'), 'old', 'old@example.com', 'referee'));
  });

  it('cannot accept an invitation twice', async () => {
    const db = dbAsEmail('kwesi', 'kwesi@example.com');
    await acceptInvite(db, 'kwesi', 'kwesi@example.com', 'referee');
    await assertFails(acceptInvite(db, 'kwesi', 'kwesi@example.com', 'referee'));
  });

  it('cannot give themselves a role without an invitation', async () => {
    await assertFails(setDoc(doc(dbAsEmail('newbie', 'newbie@example.com'), `${D}/users/newbie`), {
      role: 'referee', name: 'Newbie', email: 'newbie@example.com',
      inviteId: 'newbie@example.com', createdAt: serverTimestamp(),
    }));
  });

  it('can decline (deletes the invitation)', async () => {
    await assertSucceeds(deleteDoc(doc(dbAsEmail('kwesi', 'kwesi@example.com'), `${D}/invites/kwesi@example.com`)));
  });
});

describe('Invitations: removing roles', () => {
  it('an FA official can remove a referee', async () => {
    await assertSucceeds(removeRole(dbAs('fa1'), 'fa1', 'ref1', 'ref1@example.com', 'referee'));
  });

  it('an FA official cannot remove another FA official', async () => {
    await assertFails(removeRole(dbAs('fa1'), 'fa1', 'off1', 'off1@example.com', 'faAdmin'));
  });

  it('the chairman can remove an FA official', async () => {
    await assertSucceeds(removeRole(dbAs('chair'), 'chair', 'off1', 'off1@example.com', 'faAdmin'));
  });

  it("nobody can remove the chairman's role", async () => {
    await assertFails(deleteDoc(doc(dbAs('off1'), `${D}/users/chair`)));
  });

  it('nobody can remove their own role', async () => {
    await assertFails(deleteDoc(doc(dbAs('off1'), `${D}/users/off1`)));
  });

  it("a team admin's role cannot be removed this way", async () => {
    await assertFails(deleteDoc(doc(dbAs('chair'), `${D}/users/admin1`)));
  });

  it('an FA official cannot cancel an FA official invitation', async () => {
    await assertFails(deleteDoc(doc(dbAs('fa1'), `${D}/invites/efua@example.com`)));
  });

  it('the role history cannot be edited', async () => {
    const db = dbAs('chair');
    const ref = doc(collection(db, `${D}/roleLog`));
    await setDoc(ref, {
      email: 'x@example.com', role: 'referee', action: 'invited',
      by: 'chair', byName: 'Kofi', at: serverTimestamp(),
    });
    await assertFails(updateDoc(ref, { action: 'removed' }));
    await assertFails(deleteDoc(ref));
  });
});

// ---------- What the team changed (2.3c) ----------

describe('Re-check: what the team changed', () => {
  const p1 = (db) => doc(db, `${D}/players/p1`); // approved, GE26-0001

  /** The team changes p1's jersey from 10 to 14 and says so. */
  async function changeJersey() {
    const db = dbAs('admin1');
    const batch = writeBatch(db);
    batch.update(p1(db), {
      jerseyNo: 14,
      status: 'pending',
      changes: { jerseyNo: { from: '#10', to: '#14' } },
      updatedAt: serverTimestamp(),
    });
    batch.delete(doc(db, `${D}/teams/royal/jerseys/division-10`));
    batch.set(doc(db, `${D}/teams/royal/jerseys/division-14`), {
      playerId: 'p1', createdAt: serverTimestamp(),
    });
    return batch.commit();
  }

  it('the team can save the list of changes when re-submitting', async () => {
    await assertSucceeds(changeJersey());
  });

  it('the FA approval clears the list (ID kept)', async () => {
    await changeJersey();
    await assertSucceeds(approvePlayer(dbAs('fa1'), 'p1', { counter: 'none' }));
  });

  it('the FA cannot approve and leave the list behind', async () => {
    await changeJersey();
    await assertFails(updateDoc(p1(dbAs('fa1')), {
      status: 'approved',
      approvedAt: serverTimestamp(),
      approvedBy: 'fa1',
      rejectionReason: null,
      updatedAt: serverTimestamp(),
    }));
  });

  it('the FA rejection clears the list too', async () => {
    await changeJersey();
    await assertSucceeds(rejectPlayer(dbAs('fa1'), 'p1'));
  });

  it('the list cannot be added to an approved player that stays approved', async () => {
    await assertFails(updateDoc(p1(dbAs('admin1')), {
      position: 'DM',
      positionGroup: 'MID',
      changes: { position: { from: 'CM', to: 'DM' } },
      updatedAt: serverTimestamp(),
    }));
  });
});

// ---------- Player profiles and armbands (2.3d) ----------

/** A valid profile for p1 (Royal). Pass changes to break it. */
function profileData(changes = {}) {
  return {
    teamId: 'royal',
    heightCm: 182,
    weightKg: 76,
    foot: 'right',
    otherPositions: ['CB', 'DM'],
    strengths: ['heading', 'tackling', 'leadership'],
    hometown: 'Gomoa Fetteh',
    clubSince: 2023,
    previousClub: 'Afransi Stars',
    availability: 'injured',
    expectedBack: Timestamp.fromDate(new Date(Date.now() + 20 * 86400000)),
    availabilityAt: serverTimestamp(),
    emergencyName: 'Akua Boateng (mother)',
    emergencyPhone: '0241234567',
    updatedAt: serverTimestamp(),
    ...changes,
  };
}

const profile = (db, id = 'p1') => doc(db, `${D}/playerProfiles/${id}`);
const armbands = (db, team = 'royal') => doc(db, `${D}/teams/${team}/armbands/division`);

describe('Player profiles', () => {
  it('the team can save a profile without the FA', async () => {
    await assertSucceeds(setDoc(profile(dbAs('admin1')), profileData()));
  });

  it('the team can read its own profiles; the FA can read any', async () => {
    await setDoc(profile(dbAs('admin1')), profileData());
    await assertSucceeds(getDoc(profile(dbAs('admin1'))));
    await assertSucceeds(getDoc(profile(dbAs('fa1'))));
  });

  it("another team cannot read or write it (emergency contact is private)", async () => {
    await setDoc(profile(dbAs('admin1')), profileData());
    await assertFails(getDoc(profile(dbAs('admin2'))));
    await assertFails(setDoc(profile(dbAs('admin2')), profileData()));
  });

  it("cannot save a profile for another team's player", async () => {
    await assertFails(setDoc(profile(dbAs('admin1'), 'p2'), profileData()));
  });

  it('cannot use an impossible height or a strength that does not exist', async () => {
    await assertFails(setDoc(profile(dbAs('admin1')), profileData({ heightCm: 300 })));
    await assertFails(setDoc(profile(dbAs('admin1')), profileData({ strengths: ['magic'] })));
  });

  it('cannot pick more than 2 other positions or 3 strengths', async () => {
    await assertFails(setDoc(profile(dbAs('admin1')), profileData({ otherPositions: ['CB', 'DM', 'RB'] })));
    await assertFails(setDoc(profile(dbAs('admin1')), profileData({ strengths: ['pace', 'heading', 'tackling', 'passing'] })));
  });

  it('unavailable can say why (from the list only)', async () => {
    const db = dbAs('admin1');
    await assertSucceeds(setDoc(profile(db), profileData({
      availability: 'unavailable', unavailableReason: 'away',
    })));
    await assertFails(setDoc(profile(db), profileData({
      availability: 'unavailable', unavailableReason: 'sick',
    })));
    await assertFails(setDoc(profile(db), profileData({
      availability: 'injured', unavailableReason: 'away',
    })));
  });

  it('cannot write extra fields (e.g. medical details)', async () => {
    await assertFails(setDoc(profile(dbAs('admin1')), profileData({ injury: 'hamstring' })));
  });

  it("saving a profile doesn't touch the FA's approval", async () => {
    await setDoc(profile(dbAs('admin1')), profileData());
    let status;
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const snap = await getDoc(doc(context.firestore(), `${D}/players/p1`));
      status = snap.data().status;
    });
    if (status !== 'approved') throw new Error('p1 should still be approved');
  });
});

describe('Armbands', () => {
  it('the team can set its captain and vice-captain', async () => {
    await assertSucceeds(setDoc(armbands(dbAs('admin1')), {
      captainId: 'p1', viceCaptainId: 'p3', updatedAt: serverTimestamp(),
    }));
  });

  it('the same player cannot be captain and vice-captain', async () => {
    await assertFails(setDoc(armbands(dbAs('admin1')), {
      captainId: 'p1', viceCaptainId: 'p1', updatedAt: serverTimestamp(),
    }));
  });

  it("cannot make another team's player captain", async () => {
    await assertFails(setDoc(armbands(dbAs('admin1')), {
      captainId: 'p2', viceCaptainId: null, updatedAt: serverTimestamp(),
    }));
  });

  it("another team cannot change the armbands", async () => {
    await assertFails(setDoc(armbands(dbAs('admin2'), 'royal'), {
      captainId: null, viceCaptainId: null, updatedAt: serverTimestamp(),
    }));
  });
});

// ---------- Announcements and notifications (2.7 – 2.8) ----------

function announcementData(changes = {}) {
  return {
    title: 'Registration closes 15 Nov',
    body: 'All Division players must be registered by Saturday 15 November.',
    to: 'division',
    important: true,
    pinned: true,
    createdBy: 'fa1',
    createdByName: 'Kofi Mensah',
    createdAt: serverTimestamp(),
    ...changes,
  };
}

/** A grouped notification the way the app writes it (set + merge). */
function notify(db, id, data) {
  return setDoc(doc(db, `${D}/notifications/${id}`), {
    names: arrayUnion(...(data.names ?? ['Someone'])),
    count: increment(1),
    day: '2026-10-24',
    teamName: 'Royal Unique FC',
    updatedAt: serverTimestamp(),
    ...data,
    ...(data.names ? { names: arrayUnion(...data.names) } : {}),
  }, { merge: true });
}

describe('Announcements', () => {
  it('any FA admin can publish', async () => {
    await assertSucceeds(setDoc(doc(dbAs('fa1'), `${D}/announcements/a1`), announcementData()));
  });

  it('a team admin cannot publish', async () => {
    await assertFails(setDoc(doc(dbAs('admin1'), `${D}/announcements/a1`),
      announcementData({ createdBy: 'admin1' })));
  });

  it('team admins and referees can read; role-less users cannot', async () => {
    await setDoc(doc(dbAs('fa1'), `${D}/announcements/a1`), announcementData());
    await assertSucceeds(getDoc(doc(dbAs('admin1'), `${D}/announcements/a1`)));
    await assertSucceeds(getDoc(doc(dbAs('ref1'), `${D}/announcements/a1`)));
    await assertFails(getDoc(doc(dbAs('newbie'), `${D}/announcements/a1`)));
  });

  it('the FA can unpin but not rewrite the text', async () => {
    const ref = doc(dbAs('fa1'), `${D}/announcements/a1`);
    await setDoc(ref, announcementData());
    await assertSucceeds(updateDoc(ref, { pinned: false }));
    await assertFails(updateDoc(ref, { title: 'Something else' }));
  });

  it('a team marks it seen for its own team only; only the FA reads who saw it', async () => {
    await setDoc(doc(dbAs('fa1'), `${D}/announcements/a1`), announcementData());
    const mine = (db, key) => doc(db, `${D}/announcements/a1/seen/${key}`);
    await assertSucceeds(setDoc(mine(dbAs('admin1'), 'royal'), { at: serverTimestamp(), by: 'admin1' }));
    await assertFails(setDoc(mine(dbAs('admin1'), 'stars'), { at: serverTimestamp(), by: 'admin1' }));
    await assertFails(getDocs(collection(dbAs('admin1'), `${D}/announcements/a1/seen`)));
    await assertSucceeds(getDocs(collection(dbAs('fa1'), `${D}/announcements/a1/seen`)));
  });
});

// ---------- Juvenile screening days (2.14b) ----------

function screeningData(changes = {}) {
  return {
    startsAt: Timestamp.fromDate(new Date(Date.now() + 7 * 24 * 3600 * 1000)),
    venue: 'Fetteh Park',
    groups: ['U13', 'U15'],
    note: 'Birth certificate and a parent or guardian',
    announcementId: 'ann1',
    season: '2026-27',
    createdBy: 'fa1',
    createdAt: serverTimestamp(),
    ...changes,
  };
}

/** "Save and announce": the day and its announcement in one batch. */
function saveScreening(db, dayChanges = {}, announcementChanges = {}) {
  const batch = writeBatch(db);
  batch.set(doc(db, `${D}/announcements/ann1`),
    announcementData({ to: 'juvenile', pinned: false, ...announcementChanges }));
  batch.set(doc(db, `${D}/screeningDays/day1`), screeningData(dayChanges));
  return batch.commit();
}

describe('Juvenile screening days', () => {
  it('the FA saves a day together with its Juvenile announcement', async () => {
    await assertSucceeds(saveScreening(dbAs('fa1')));
  });

  it('a day needs its announcement, and it must be for Juvenile teams', async () => {
    const db = dbAs('fa1');
    await assertFails(setDoc(doc(db, `${D}/screeningDays/day1`), screeningData()));
    await assertFails(saveScreening(dbAs('fa1'), {}, { to: 'division' }));
  });

  it('a day must be in the future, with valid age groups and a venue', async () => {
    const past = Timestamp.fromDate(new Date(Date.now() - 3600 * 1000));
    await assertFails(saveScreening(dbAs('fa1'), { startsAt: past }));
    await assertFails(saveScreening(dbAs('fa1'), { groups: [] }));
    await assertFails(saveScreening(dbAs('fa1'), { groups: ['U13', 'U19'] }));
    await assertFails(saveScreening(dbAs('fa1'), { groups: ['U13', 'U13'] }));
    await assertFails(saveScreening(dbAs('fa1'), { venue: '' }));
  });

  it('a team admin cannot add a day; teams and referees can read them', async () => {
    await assertFails(saveScreening(dbAs('admin1'), { createdBy: 'admin1' },
      { createdBy: 'admin1' }));
    await saveScreening(dbAs('fa1'));
    await assertSucceeds(getDoc(doc(dbAs('admin1'), `${D}/screeningDays/day1`)));
    await assertSucceeds(getDoc(doc(dbAs('ref1'), `${D}/screeningDays/day1`)));
    await assertFails(getDoc(doc(dbAs('newbie'), `${D}/screeningDays/day1`)));
  });

  it('only the FA cancels a day, and nobody edits one', async () => {
    await saveScreening(dbAs('fa1'));
    await assertFails(updateDoc(doc(dbAs('fa1'), `${D}/screeningDays/day1`),
      { venue: 'Afransi Park' }));
    await assertFails(deleteDoc(doc(dbAs('admin1'), `${D}/screeningDays/day1`)));
    await assertSucceeds(deleteDoc(doc(dbAs('fa1'), `${D}/screeningDays/day1`)));
  });
});

// ---------- Juvenile screening decisions (2.14c) ----------

const JCOUNTER = `${D}/settings/juvenileCounter`;

/**
 * Passes a child the way the app does: the player (GJ ID, maybe an older
 * group), the moved jersey reservation and the juvenile counter together.
 */
function passJuvenile(db, playerId, {
  code, next, group = 'U13', from = 'U13', jersey = 9, counter = 'create', day = 'day1',
  squad = `royal_${group}`,
} = {}) {
  const batch = writeBatch(db);
  if (squad) addToSquad(batch, db, squad, playerId);
  batch.update(doc(db, `${D}/players/${playerId}`), {
    status: 'approved',
    screeningDayId: day,
    playerCode: code,
    ageGroup: group,
    approvedAt: serverTimestamp(),
    approvedBy: 'fa1',
    rejectionReason: null,
    changes: deleteField(),
    updatedAt: serverTimestamp(),
  });
  if (group !== from) {
    batch.delete(doc(db, `${D}/teams/royal/jerseys/juvenile-${from}-${jersey}`));
    batch.set(doc(db, `${D}/teams/royal/jerseys/juvenile-${group}-${jersey}`),
      { playerId, createdAt: serverTimestamp() });
  }
  if (counter === 'create') batch.set(doc(db, JCOUNTER), { next });
  if (counter === 'update') batch.update(doc(db, JCOUNTER), { next });
  return batch.commit();
}

/** "Not eligible for Juvenile" with a reason. */
function notEligible(db, playerId, reason = 'Looks older than 17', day = 'day1') {
  return updateDoc(doc(db, `${D}/players/${playerId}`), {
    status: 'rejected',
    notEligible: true,
    screeningDayId: day,
    rejectionReason: reason,
    reviewedAt: serverTimestamp(),
    reviewedBy: 'fa1',
    changes: deleteField(),
    updatedAt: serverTimestamp(),
  });
}

/** "Needs correcting": back to the team with a reason (2.14d). */
function sendBack(db, playerId, reason = 'Photo is not clear', day = 'day1') {
  return updateDoc(doc(db, `${D}/players/${playerId}`), {
    status: 'rejected',
    screeningDayId: day,
    rejectionReason: reason,
    reviewedAt: serverTimestamp(),
    reviewedBy: 'fa1',
    changes: deleteField(),
    updatedAt: serverTimestamp(),
  });
}

/** A screening day [hoursAgo] hours ago (negative = in the future). */
async function seedDay(id, hoursAgo, groups = ['U13', 'U15', 'U17']) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), `${D}/screeningDays/${id}`), {
      startsAt: Timestamp.fromDate(new Date(Date.now() - hoursAgo * 3600 * 1000)),
      venue: 'Fetteh Park', groups, announcementId: 'ann1', season: '2026-27',
      createdBy: 'fa1', createdAt: Timestamp.now(),
    });
  });
}

describe('Juvenile screening decisions', () => {
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teams/royal`),
        { name: 'Royal Unique FC', categories: ['division', 'juvenile'] });
    });
    await seedDay('day1', 1); // started an hour ago
    await addPlayer(dbAs('admin1'), 'j1', juvenileData()); // born 2015, U13, #9
  });

  it('the FA passes a child with the first juvenile ID (GJ…-0001)', async () => {
    await assertSucceeds(passJuvenile(dbAs('fa1'), 'j1', { code: `GJ${YY}-0001`, next: 2 }));
  });

  it('juvenile IDs have their own counter, separate from Division', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), JCOUNTER), { next: 5 });
      await setDoc(doc(context.firestore(), COUNTER), { next: 40 });
    });
    await assertFails(passJuvenile(dbAs('fa1'), 'j1', {
      code: `GJ${YY}-0040`, next: 41, counter: 'update',
    }));
    await assertSucceeds(passJuvenile(dbAs('fa1'), 'j1', {
      code: `GJ${YY}-0005`, next: 6, counter: 'update',
    }));
  });

  it('a child cannot get a Division (GE) ID', async () => {
    await assertFails(approvePlayer(dbAs('fa1'), 'j1', {
      code: `GE${YY}-0001`, next: 2, counter: 'create',
    }));
  });

  it('moved up to U15: the jersey reservation moves with the child', async () => {
    await assertSucceeds(passJuvenile(dbAs('fa1'), 'j1', {
      code: `GJ${YY}-0001`, next: 2, group: 'U15',
    }));
  });

  it('moving up without moving the jersey reservation is refused', async () => {
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/players/j1`), {
      status: 'approved', playerCode: `GJ${YY}-0001`, ageGroup: 'U15', screeningDayId: 'day1',
      approvedAt: serverTimestamp(), approvedBy: 'fa1', rejectionReason: null,
      changes: deleteField(), updatedAt: serverTimestamp(),
    });
    batch.set(doc(db, JCOUNTER), { next: 2 });
    await assertFails(batch.commit());
  });

  it('nobody is moved down (registered U15, passed in U13)', async () => {
    await addPlayer(dbAs('admin1'), 'j2', juvenileData({
      fullName: 'Ama Owusu', playerKey: 'ama-owusu_2015-03-03_juvenile', ageGroup: 'U15', jerseyNo: 4,
    }));
    await assertFails(passJuvenile(dbAs('fa1'), 'j2', {
      code: `GJ${YY}-0001`, next: 2, group: 'U13', from: 'U15', jersey: 4,
    }));
  });

  it('a team admin cannot screen its own children', async () => {
    await assertFails(notEligible(dbAs('admin1'), 'j1'));
  });

  it('not eligible needs a reason', async () => {
    await assertFails(notEligible(dbAs('fa1'), 'j1', 'No'));
    await assertSucceeds(notEligible(dbAs('fa1'), 'j1'));
  });

  it('a child found not eligible cannot be edited or added again', async () => {
    await notEligible(dbAs('fa1'), 'j1');
    await assertFails(updateDoc(doc(dbAs('admin1'), `${D}/players/j1`), {
      status: 'pending', notEligible: deleteField(), updatedAt: serverTimestamp(),
    }));
    await assertFails(addPlayer(dbAs('admin1'), 'j9', juvenileData({ ageGroup: 'U15', jerseyNo: 30 })));
  });

  it('a team cannot write the not-eligible flag itself', async () => {
    await assertFails(addPlayer(dbAs('admin1'), 'j3', juvenileData({
      fullName: 'Kojo Badu', playerKey: 'kojo-badu_2015-03-03_juvenile', jerseyNo: 11, notEligible: false,
    })));
  });

  it('2.14d: no decision before the screening day starts', async () => {
    await seedDay('later', -2); // in two hours
    await assertFails(passJuvenile(dbAs('fa1'), 'j1', { code: `GJ${YY}-0001`, next: 2, day: 'later' }));
    await assertFails(notEligible(dbAs('fa1'), 'j1', 'Looks older than 17', 'later'));
  });

  it('2.14d: no decision on an old day, or without a day', async () => {
    await seedDay('old', 30); // 30 hours ago
    await assertFails(sendBack(dbAs('fa1'), 'j1', 'Photo is not clear', 'old'));
    await assertFails(sendBack(dbAs('fa1'), 'j1', 'Photo is not clear', 'nope'));
  });

  it("2.14d: the day must cover the child's age group", async () => {
    await seedDay('u17only', 1, ['U17']);
    await assertFails(passJuvenile(dbAs('fa1'), 'j1', { code: `GJ${YY}-0001`, next: 2, day: 'u17only' }));
  });

  it('2.14d: needs correcting goes back to the team, who fix it and send it again', async () => {
    await assertFails(sendBack(dbAs('fa1'), 'j1', 'No'));
    await assertSucceeds(sendBack(dbAs('fa1'), 'j1'));
    await assertSucceeds(updateDoc(doc(dbAs('admin1'), `${D}/players/j1`), {
      status: 'pending', rejectionReason: null, updatedAt: serverTimestamp(),
    }));
  });

  it('2.14d: the team cannot change the screening day on the player', async () => {
    await sendBack(dbAs('fa1'), 'j1');
    await assertFails(updateDoc(doc(dbAs('admin1'), `${D}/players/j1`), {
      status: 'pending', screeningDayId: 'other', updatedAt: serverTimestamp(),
    }));
  });

  it('the FA tells the team: juvenile players passed / not eligible', async () => {
    await assertSucceeds(notify(dbAs('fa1'), 'team_juvenilePassed_royal',
      { audience: 'team:royal', kind: 'juvenilePassed', teamId: 'royal' }));
    await assertSucceeds(notify(dbAs('fa1'), 'team_juvenileNotEligible_royal',
      { audience: 'team:royal', kind: 'juvenileNotEligible', teamId: 'royal' }));
    await assertSucceeds(notify(dbAs('fa1'), 'team_juvenileToCorrect_royal',
      { audience: 'team:royal', kind: 'juvenileToCorrect', teamId: 'royal' }));
  });
});

// ---------- Team profile: direct edits (2.10a) ----------

const OFFICIALS = [
  { role: 'teamManager', name: 'Kwame Asante', phone: '+233244000001', licence: null },
  { role: 'headCoach', name: 'Yaw Boateng', phone: '+233244000002', licence: null },
];
describe('Team profile (2.10a)', () => {
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teams/royal`), {
        name: 'Royal Unique FC', shortName: 'RUFC', town: 'Gomoa Fetteh',
        homeGround: 'Fetteh Park', categories: ['division'], kits: KITS,
        colours: COLOURS, officials: OFFICIALS, logoUrl: 'https://example.com/logo.png',
        adminUids: ['admin1'], updatedAt: Timestamp.now(),
      });
    });
  });

  const edit = (db, changes) => updateDoc(doc(db, `${D}/teams/royal`),
    { ...changes, updatedAt: serverTimestamp() });

  it('the team admin changes the town, ground, colours, kits and officials straight away', async () => {
    const db = dbAs('admin1');
    await assertSucceeds(edit(db, { town: 'Gomoa Afransi', homeGround: 'Afransi Park', homeGroundDirections: 'Near the market' }));
    await assertSucceeds(edit(db, { colours: { ...COLOURS, away: { main: '#000000', second: '#FFFFFF' } } }));
    await assertSucceeds(edit(db, { kits: KITS }));
    await assertSucceeds(edit(db, { officials: [...OFFICIALS, { role: 'chairman', name: 'Kofi Mensah', phone: '+233244000003', licence: null }] }));
  });

  it('name, short name, logo and competitions need the FA (2.10b)', async () => {
    const db = dbAs('admin1');
    await assertFails(edit(db, { name: 'Royal Stars FC' }));
    await assertFails(edit(db, { shortName: 'RSFC' }));
    await assertFails(edit(db, { logoUrl: 'https://example.com/new.png' }));
    await assertFails(edit(db, { categories: ['division', 'juvenile'] }));
    await assertFails(edit(db, { adminUids: ['admin1', 'admin2'] }));
  });

  it('another team cannot edit it', async () => {
    await assertFails(edit(dbAs('admin2'), { homeGround: 'Somewhere Park' }));
  });

  it('edits must stay valid', async () => {
    const db = dbAs('admin1');
    await assertFails(edit(db, { homeGround: 'X' }));
    await assertFails(edit(db, { kits: { home: KITS.home, away: KITS.away } }));
    await assertFails(edit(db, { officials: [OFFICIALS[0]] }));
    await assertFails(edit(db, { colours: { home: COLOURS.home } }));
    // Separate juvenile kits only for a club in both competitions
    await assertFails(edit(db, { juvenileKits: KITS }));
  });

  it('the team tells the FA: "Royal Unique FC updated their kits"', async () => {
    await assertSucceeds(notify(dbAs('admin1'), 'fa_teamUpdated_royal',
      { audience: 'fa', kind: 'teamUpdated', teamId: 'royal' }));
    await assertFails(notify(dbAs('admin1'), 'fa_teamUpdated_stars',
      { audience: 'fa', kind: 'teamUpdated', teamId: 'stars' }));
  });
});

describe('Home ground (4d2)', () => {
  const FACTS = {
    pitch: 'grass', dressingRooms: 'each', officialsRoom: true, toilets: true,
    medicalRoom: 'couch', vehicle: 'standby', medicName: 'Akosua Badu', medicRole: 'Nurse',
    medicPhone: '+233245550143', securityName: 'Yaw Tetteh', securityPhone: '+233205550188',
  };
  const at = (db, team = 'royal') => doc(db, `${D}/homeGrounds/${team}`);
  const save = (db, by, facts = FACTS, team = 'royal', extra = {}) => setDoc(at(db, team),
    { ...facts, updatedBy: by, updatedAt: serverTimestamp(), ...extra });

  it('the club fills it in and changes it; the FA may too', async () => {
    await assertSucceeds(save(dbAs('admin1'), 'admin1'));
    await assertSucceeds(save(dbAs('admin1'), 'admin1', { pitch: 'bare' })); // one answer is fine
    await assertSucceeds(save(dbAs('admin1'), 'admin1', {})); // and none
    await assertSucceeds(save(dbAs('fa1'), 'fa1'));
  });

  it('nobody else writes it, and nobody deletes it', async () => {
    await assertFails(save(dbAs('admin2'), 'admin2'));
    await assertFails(save(dbAs('ref1'), 'ref1'));
    await assertFails(save(dbAs('newbie'), 'newbie'));
    await assertFails(save(testEnv.unauthenticatedContext().firestore(), 'admin1'));
    await assertSucceeds(save(dbAs('admin1'), 'admin1'));
    await assertFails(deleteDoc(at(dbAs('admin1'))));
    await assertFails(deleteDoc(at(dbAs('fa1'))));
  });

  it('the club, the FA and referees read it; never another club', async () => {
    // Before anything is filled in, too
    for (const uid of ['admin1', 'fa1', 'ref1']) await assertSucceeds(getDoc(at(dbAs(uid))));
    await save(dbAs('admin1'), 'admin1');
    for (const uid of ['admin1', 'fa1', 'ref1']) await assertSucceeds(getDoc(at(dbAs(uid))));
    for (const uid of ['admin2', 'newbie']) await assertFails(getDoc(at(dbAs(uid))));
    await assertFails(getDoc(at(testEnv.unauthenticatedContext().firestore())));
    await assertFails(getDocs(collection(dbAs('ref1'), `${D}/homeGrounds`)));
  });

  it('only real answers and Ghana numbers, signed by the writer at the server time', async () => {
    const db = dbAs('admin1');
    for (const wrong of [
      { pitch: 'sand' }, { dressingRooms: 'two' }, { officialsRoom: 'yes' }, { toilets: 1 },
      { medicalRoom: 'big' }, { vehicle: 'taxi' }, { medicName: 'A' }, { medicRole: 'x'.repeat(41) },
      { medicPhone: '024 555 0143' }, { securityName: 'x'.repeat(61) }, { securityPhone: '+23324' },
      { medicPhone: 245550143 }, { note: 'anything else' }, { pitch: null },
    ]) await assertFails(save(db, 'admin1', { ...FACTS, ...wrong }));
    await assertFails(save(db, 'fa1'));
    await assertFails(save(db, 'admin1', FACTS, 'royal', { updatedAt: Timestamp.fromMillis(0) }));
  });

  it('a suspended club waits; the FA does not', async () => {
    await testEnv.withSecurityRulesDisabled((c) => updateDoc(doc(c.firestore(), `${D}/teams/royal`), {
      suspension: { id: 's1', reason: 'Board decision', since: Timestamp.now() },
    }));
    await assertFails(save(dbAs('admin1'), 'admin1'));
    await assertSucceeds(save(dbAs('fa1'), 'fa1'));
  });

  it("the club saves it with the ground's name and the FA's note, all in one", async () => {
    await testEnv.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), `${D}/teams/royal`), {
      name: 'Royal Unique FC', shortName: 'RUFC', town: 'Gomoa Fetteh', homeGround: 'Fetteh Park',
      categories: ['division'], kits: KITS, colours: COLOURS, officials: OFFICIALS,
      logoUrl: 'https://example.com/logo.png', adminUids: ['admin1'], updatedAt: Timestamp.now(),
    }));
    const db = dbAs('admin1');
    const batch = writeBatch(db);
    batch.set(at(db), { ...FACTS, updatedBy: 'admin1', updatedAt: serverTimestamp() });
    batch.update(doc(db, `${D}/teams/royal`),
      { homeGround: 'Ojobi Park', homeGroundDirections: null, updatedAt: serverTimestamp() });
    await assertSucceeds(batch.commit());
  });

  it('a registration carries it, or leaves it out; wrong answers are refused', async () => {
    const db = dbAs('newbie');
    await assertFails(sendTeamRequest(db, 'newbie', { homeGroundDetails: { pitch: 'sand' } }));
    await assertFails(sendTeamRequest(db, 'newbie', { homeGroundDetails: { note: 'hello' } }));
    await assertFails(sendTeamRequest(db, 'newbie', { homeGroundDetails: 'grass' }));
    await assertSucceeds(sendTeamRequest(db, 'newbie', { homeGroundDetails: FACTS }));
  });

  it('skipped: sent as nothing, for a club in both competitions too', async () => {
    await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie', { homeGroundDetails: null }));
  });

  it('the largest registration still fits the rules limits', async () => {
    await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie', {
      categories: ['division', 'juvenile'],
      kits: KITS, juvenileKits: KITS, juvenileName: 'Test United Colts', juvenileShortName: 'TUC',
      juvenileNameKey: 'test-united-colts', clubStatus: 'new', lastLeague: 'Awutu Senya Division Three',
      letterUrl: LETTER, homeGroundDirections: 'Near the market', homeGroundDetails: FACTS,
    }));
  });

  it('the FA approves the largest club: all its details, home ground, fee and bell in one go', async () => {
    const details = {
      shortName: 'GUFC', town: 'Afransi', homeGround: 'Afransi Park', homeGroundDirections: 'Near the market',
      yearFounded: 1998, email: 'club@example.com', logoUrl: LETTER, categories: ['division', 'juvenile'],
      clubStatus: 'new', licenceUrl: null, licenceType: null, kits: KITS, juvenileKits: KITS, colours: COLOURS,
      officials: Array.from({ length: 7 }, (_, n) => ({ name: `Official ${n}`, role: 'other', phone: '+233245550143' })),
      juvenileName: 'Gomoa United Colts', juvenileShortName: 'GUC', juvenileCategories: ['U13', 'U15', 'U17'],
    };
    await testEnv.withSecurityRulesDisabled((c) => updateDoc(doc(c.firestore(), `${D}/teamRequests/applicant`),
      { ...details, teamNameLower: 'gomoa united fc', juvenileNameKey: 'gomoa-united-colts', homeGroundDetails: FACTS }));
    const db = dbAs('fa1');
    const all = (ground) => approve(db, {
      team: { ...details, nameLower: 'gomoa united fc' },
      also: (batch) => {
        batch.set(at(db, 'gomoa-united-fc'), { ...FACTS, ground, updatedBy: 'fa1', updatedAt: serverTimestamp() });
        batch.set(doc(db, `${D}/fees/2026-27_applicant`), { teamId: 'gomoa-united-fc', updatedAt: serverTimestamp() }, { merge: true });
        batch.set(doc(db, `${D}/notifications/team-gomoa-united-fc_teamApproved_gomoa-united-fc_2026-12-28`), {
          audience: 'team:gomoa-united-fc', kind: 'teamApproved', teamId: 'gomoa-united-fc', teamName: 'Gomoa United FC',
          names: arrayUnion('Gomoa United FC'), count: increment(1), day: '2026-12-28', updatedAt: serverTimestamp(),
        }, { merge: true });
      },
    });
    await assertFails(all('Another Park'));
    await assertSucceeds(all('Afransi Park'));
    await assertSucceeds(getDoc(at(dbAs('applicant'), 'gomoa-united-fc')));
  });
});

describe('Change requests (2.10b)', () => {
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      const now = Timestamp.now();
      await setDoc(doc(db, `${D}/teams/royal`), {
        name: 'Royal Unique FC', nameLower: 'royal unique fc', nameKey: 'royal',
        shortName: 'RUFC', town: 'Gomoa Fetteh', homeGround: 'Fetteh Park',
        categories: ['division'], kits: KITS, juvenileKits: null, colours: COLOURS,
        officials: OFFICIALS, logoUrl: 'https://example.com/logo.png',
        adminUids: ['admin1'], requestUid: 'admin1', updatedAt: now,
      });
      await setDoc(doc(db, `${D}/teams/stars`), {
        name: 'Gomoa Stars', shortName: 'GST', categories: ['juvenile'], kits: KITS,
        adminUids: ['admin2'], requestUid: 'admin2', updatedAt: now,
      });
      await setDoc(doc(db, `${D}/teamNames/royal`), { uid: 'admin1', createdAt: now });
      await setDoc(doc(db, `${D}/teamNames/gomoa-stars`), { uid: 'admin2', createdAt: now });
    });
  });

  /** What the team sends for [kind] (pass changes to break it). */
  const changeData = (kind, changes = {}) => ({
    teamId: 'royal',
    teamName: 'Royal Unique FC',
    kind,
    ...{
      name: { from: 'Royal Unique FC', to: 'Royal Unique Stars FC', nameKey: 'royal-unique-stars-fc' },
      shortName: { from: 'RUFC', to: 'RUSF' },
      logo: { from: 'https://example.com/logo.png', to: 'https://example.com/logo-2.jpg' },
      competition: { from: ['division'], to: 'juvenile', juvenileCategories: ['U13', 'U15', 'U17'] },
    }[kind],
    reason: 'The club merged with Fetteh Stars this season.',
    status: 'pending',
    askedBy: 'admin1',
    askedByName: 'Kwame Asante',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...changes,
  });

  const ask = (db, kind, changes = {}, id = `royal_${kind}`) =>
    setDoc(doc(db, `${D}/teamChanges/${id}`), changeData(kind, changes));

  /** Puts a pending request in place, with the rules off. */
  const seedChange = (kind, changes = {}) =>
    testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teamChanges/royal_${kind}`),
        { ...changeData(kind), createdAt: Timestamp.now(), updatedAt: Timestamp.now(), ...changes });
    });

  const decided = (db, batch, kind, status, changes = {}) =>
    batch.update(doc(db, `${D}/teamChanges/royal_${kind}`), {
      status, reviewedBy: 'fa1', reviewedAt: serverTimestamp(), updatedAt: serverTimestamp(), ...changes,
    });

  const teamUpdate = (db, batch, changes) =>
    batch.update(doc(db, `${D}/teams/royal`), { ...changes, updatedAt: serverTimestamp() });

  /** The FA's full "approve the new name" batch, as the app sends it. */
  function approveName(db, { to = 'Royal Unique Stars FC', key = 'royal-unique-stars-fc', reserve = true, players = true } = {}) {
    const batch = writeBatch(db);
    decided(db, batch, 'name', 'approved');
    teamUpdate(db, batch, { name: to, nameLower: to.toLowerCase() });
    if (reserve) {
      batch.set(doc(db, `${D}/teamNames/${key}`), { uid: 'admin1', teamId: 'royal', createdAt: serverTimestamp() });
    }
    if (players) {
      batch.update(doc(db, `${D}/players/p1`), { teamName: to });
      batch.update(doc(db, `${D}/players/p3`), { teamName: to });
    }
    return batch.commit();
  }

  it('the team asks for a new name, short name, logo or competition, with a bell note for the FA', async () => {
    const db = dbAs('admin1');
    const batch = writeBatch(db);
    batch.set(doc(db, `${D}/teamChanges/royal_name`), changeData('name'));
    batch.set(doc(db, `${D}/notifications/fa_changeRequested_royal_d`), {
      audience: 'fa', kind: 'changeRequested', teamId: 'royal', teamName: 'Royal Unique FC',
      names: arrayUnion('name'), count: increment(1), day: '2026-11-07', updatedAt: serverTimestamp(),
    }, { merge: true });
    await assertSucceeds(batch.commit());
    await assertSucceeds(ask(db, 'shortName'));
    await assertSucceeds(ask(db, 'logo'));
    await assertSucceeds(ask(db, 'competition'));
  });

  it('one pending request of each kind; asking again only after the FA decided', async () => {
    const db = dbAs('admin1');
    await seedChange('name');
    await assertFails(ask(db, 'name', { to: 'Royal Stars FC', nameKey: 'royal-stars-fc' }));
    await seedChange('name', { status: 'rejected', rejectionReason: 'Too close to another club' });
    await assertSucceeds(ask(db, 'name', { to: 'Royal Stars FC', nameKey: 'royal-stars-fc' }));
  });

  it('a name another club holds is refused; the club\'s own old name is fine', async () => {
    const db = dbAs('admin1');
    await assertFails(ask(db, 'name', { to: 'Gomoa Stars', nameKey: 'gomoa-stars' }));
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teamNames/royal-fc`), { uid: 'admin1', teamId: 'royal', createdAt: Timestamp.now() });
    });
    await assertSucceeds(ask(db, 'name', { to: 'Royal FC', nameKey: 'royal-fc' }));
  });

  it('another team cannot ask for it, and the request must be complete', async () => {
    await assertFails(ask(dbAs('admin2'), 'name'));
    await assertFails(ask(dbAs('admin2'), 'name', { teamId: 'stars' }, 'royal_name'));
    const db = dbAs('admin1');
    await assertFails(ask(db, 'name', {}, 'royal_logo'));
    await assertFails(ask(db, 'name', { reason: 'Why' }));
    await assertFails(ask(db, 'name', { to: 'Royal Unique FC' }));
    await assertFails(ask(db, 'name', { from: 'Somebody FC' }));
    await assertFails(ask(db, 'name', { status: 'approved' }));
    await assertFails(ask(db, 'name', { askedBy: 'admin2' }));
    await assertFails(ask(db, 'shortName', { to: 'rufc2' }));
    await assertFails(ask(db, 'shortName', { to: 'RUFC' }));
    await assertFails(ask(db, 'logo', { to: 'https://example.com/logo.png' }));
    // Already in Division
    await assertFails(ask(db, 'competition', { to: 'division' }));
    await assertFails(ask(db, 'competition', { to: 'futsal' }));
  });

  it('the team cannot approve its own request', async () => {
    await seedChange('name');
    const db = dbAs('admin1');
    await assertFails(updateDoc(doc(db, `${D}/teamChanges/royal_name`), { status: 'approved' }));
    await assertFails(updateDoc(doc(db, `${D}/teams/royal`), { name: 'Royal Unique Stars FC', updatedAt: serverTimestamp() }));
  });

  it('the team reads its own requests, not another team\'s; the FA reads all', async () => {
    await seedChange('name');
    await assertSucceeds(getDocs(query(collection(dbAs('admin1'), `${D}/teamChanges`), where('teamId', '==', 'royal'))));
    await assertFails(getDocs(query(collection(dbAs('admin2'), `${D}/teamChanges`), where('teamId', '==', 'royal'))));
    await assertFails(getDoc(doc(dbAs('newbie'), `${D}/teamChanges/royal_name`)));
    await assertSucceeds(getDocs(collection(dbAs('fa1'), `${D}/teamChanges`)));
  });

  it('the FA approves a new name: the team, its players and the name reservation in one batch', async () => {
    await seedChange('name');
    await assertSucceeds(approveName(dbAs('fa1')));
  });

  it('approving a name needs the team renamed and the new name reserved', async () => {
    await seedChange('name');
    const db = dbAs('fa1');
    const onlyApproved = writeBatch(db);
    decided(db, onlyApproved, 'name', 'approved');
    await assertFails(onlyApproved.commit());
    await assertFails(approveName(db, { reserve: false }));
    // Another name than the club asked for
    await assertFails(approveName(db, { to: 'Royal Kings FC', key: 'royal-kings-fc' }));
  });

  it('the FA cannot rename a team or its players without an approved request', async () => {
    const db = dbAs('fa1');
    await assertFails(updateDoc(doc(db, `${D}/teams/royal`), { name: 'Royal Kings FC', nameLower: 'royal kings fc', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db, `${D}/players/p1`), { teamName: 'Royal Kings FC' }));
    await assertFails(setDoc(doc(db, `${D}/teamNames/royal-kings-fc`), { uid: 'admin1', teamId: 'royal', createdAt: serverTimestamp() }));
  });

  it('the club can never give up its team name reservation', async () => {
    await seedChange('name');
    await approveName(dbAs('fa1'));
    await assertFails(deleteDoc(doc(dbAs('admin1'), `${D}/teamNames/royal-unique-stars-fc`)));
  });

  it('the FA approves a short name or a logo', async () => {
    await seedChange('shortName');
    await seedChange('logo');
    const db = dbAs('fa1');
    const shortName = writeBatch(db);
    decided(db, shortName, 'shortName', 'approved');
    teamUpdate(db, shortName, { shortName: 'RUSF' });
    await assertSucceeds(shortName.commit());
    const logo = writeBatch(db);
    decided(db, logo, 'logo', 'approved');
    teamUpdate(db, logo, { logoUrl: 'https://example.com/logo-2.jpg' });
    await assertSucceeds(logo.commit());
  });

  it('applying a change touches only that change', async () => {
    await seedChange('shortName');
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    decided(db, batch, 'shortName', 'approved');
    teamUpdate(db, batch, { shortName: 'RUSF', town: 'Somewhere' });
    await assertFails(batch.commit());
  });

  it('the FA adds Juvenile to a Division club', async () => {
    await seedChange('competition');
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    decided(db, batch, 'competition', 'approved');
    teamUpdate(db, batch, {
      categories: ['division', 'juvenile'], juvenileCategories: ['U13', 'U15', 'U17'],
    });
    await assertSucceeds(batch.commit());
  });

  it('adding Division to a Juvenile club keeps its kits as the juvenile kits', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await updateDoc(doc(db, `${D}/teams/royal`), { categories: ['juvenile'] });
      await setDoc(doc(db, `${D}/teamChanges/royal_competition`), {
        ...without(changeData('competition', { from: ['juvenile'], to: 'division' }), 'juvenileCategories'),
        createdAt: Timestamp.now(), updatedAt: Timestamp.now(),
      });
    });
    const db = dbAs('fa1');
    const noKits = writeBatch(db);
    decided(db, noKits, 'competition', 'approved');
    teamUpdate(db, noKits, { categories: ['juvenile', 'division'] });
    await assertFails(noKits.commit());
    const batch = writeBatch(db);
    decided(db, batch, 'competition', 'approved');
    teamUpdate(db, batch, { categories: ['juvenile', 'division'], juvenileKits: KITS });
    await assertSucceeds(batch.commit());
  });

  it('the FA refuses with a reason (10 to 500 characters)', async () => {
    await seedChange('name');
    const db = dbAs('fa1');
    const ref = doc(db, `${D}/teamChanges/royal_name`);
    const refuse = (reason) => updateDoc(ref, {
      status: 'rejected', rejectionReason: reason, reviewedBy: 'fa1',
      reviewedAt: serverTimestamp(), updatedAt: serverTimestamp(),
    });
    await assertFails(refuse('No'));
    await assertSucceeds(refuse('Too close to Royal Kings FC in the same town.'));
    // Decided: the FA can't change it again
    await assertFails(refuse('Changed my mind about this one.'));
  });

  it('bell notes: the team tells the FA; only the FA tells the team', async () => {
    await assertSucceeds(notify(dbAs('admin1'), 'fa_changeRequested_royal',
      { audience: 'fa', kind: 'changeRequested', teamId: 'royal' }));
    await assertFails(notify(dbAs('admin1'), 'fa_changeRequested_stars',
      { audience: 'fa', kind: 'changeRequested', teamId: 'stars' }));
    await assertSucceeds(notify(dbAs('fa1'), 'team-royal_changeApproved_royal',
      { audience: 'team:royal', kind: 'changeApproved', teamId: 'royal' }));
    await assertSucceeds(notify(dbAs('fa1'), 'team-royal_changeRefused_royal',
      { audience: 'team:royal', kind: 'changeRefused', teamId: 'royal' }));
    await assertFails(notify(dbAs('admin1'), 'team-royal_changeApproved_x',
      { audience: 'team:royal', kind: 'changeApproved', teamId: 'royal' }));
  });
});

// ---------- Juvenile age groups (HT3) ----------

describe('Juvenile age groups (HT3)', () => {
  const PUBLISHED = `${D}/settings/publishedGroups`;
  const seedDoc = (path, data) => testEnv.withSecurityRulesDisabled((context) =>
    setDoc(doc(context.firestore(), path), data));

  const club = (changes = {}) => ({
    name: 'Royal Unique FC', shortName: 'RUFC', categories: ['division', 'juvenile'],
    kits: KITS, juvenileKits: KITS, adminUids: ['admin1'], requestUid: 'admin1',
    updatedAt: Timestamp.now(), ...changes,
  });

  beforeEach(() => seedDoc(`${D}/teams/royal`, club({ juvenileCategories: ['U13', 'U17'] })));

  const request = (changes = {}) => ({
    teamId: 'royal', teamName: 'Royal Unique FC', kind: 'ageGroups',
    from: ['U13', 'U17'], to: ['U13', 'U15', 'U17'], reason: '', status: 'pending',
    askedBy: 'admin1', askedByName: 'Kwame Asante',
    createdAt: serverTimestamp(), updatedAt: serverTimestamp(), ...changes,
  });
  const ask = (db, changes = {}) =>
    setDoc(doc(db, `${D}/teamChanges/royal_ageGroups`), request(changes));
  const seedAsk = (changes = {}) => seedDoc(`${D}/teamChanges/royal_ageGroups`,
    { ...request(), createdAt: Timestamp.now(), updatedAt: Timestamp.now(), ...changes });

  /** The FA's approval as the app sends it: request + team + bell note. */
  const approveGroups = (db, groups, { kind = 'ageGroups', team = {} } = {}) => {
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/teamChanges/royal_${kind}`), {
      status: 'approved', reviewedBy: 'fa1',
      reviewedAt: serverTimestamp(), updatedAt: serverTimestamp(),
    });
    batch.update(doc(db, `${D}/teams/royal`),
      { juvenileCategories: groups, updatedAt: serverTimestamp(), ...team });
    batch.set(doc(db, `${D}/notifications/team-royal_changeApproved_royal_d`), {
      audience: 'team:royal', kind: 'changeApproved', teamId: 'royal', teamName: 'Royal Unique FC',
      names: arrayUnion('Age groups'), count: increment(1), day: '2026-12-26', updatedAt: serverTimestamp(),
    }, { merge: true });
    return batch.commit();
  };

  /** The FA changes them itself, with the team's bell. */
  const setGroups = (db, groups, team = {}) => {
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/teams/royal`),
      { juvenileCategories: groups, updatedAt: serverTimestamp(), ...team });
    batch.set(doc(db, `${D}/notifications/team-royal_ageGroupsChanged_royal_d`), {
      audience: 'team:royal', kind: 'ageGroupsChanged', teamId: 'royal', teamName: 'Royal Unique FC',
      names: arrayUnion('U13'), count: increment(1), day: '2026-12-26', updatedAt: serverTimestamp(),
    }, { merge: true });
    return batch.commit();
  };

  const seedSquad = (group, players) => seedDoc(`${D}/squads/royal_${group}`,
    { teamId: 'royal', group, players, changed: 'j9', updatedAt: Timestamp.now() });

  it('registration: a juvenile club ticks one, two or three age groups', async () => {
    for (const groups of [['U15'], ['U13', 'U17'], ['U13', 'U15', 'U17']]) {
      await assertSucceeds(sendTeamRequest(dbAs('newbie'), 'newbie',
        { categories: ['juvenile'], juvenileCategories: groups }));
      await testEnv.withSecurityRulesDisabled(async (context) => {
        await deleteDoc(doc(context.firestore(), `${D}/teamRequests/newbie`));
        await deleteDoc(doc(context.firestore(), `${D}/teamNames/test-united`));
      });
    }
  });

  it('registration: none, unknown or twice the same is refused; Division has none', async () => {
    const send = (changes) => sendTeamRequest(dbAs('newbie'), 'newbie', changes);
    for (const groups of [null, [], ['U14'], ['U13', 'U13'], 'U13']) {
      await assertFails(send({ categories: ['juvenile'], juvenileCategories: groups }));
    }
    await assertFails(send({ categories: ['division'], juvenileCategories: ['U13'] }));
    await assertSucceeds(send({ categories: ['division'], juvenileCategories: null }));
  });

  it('approval copies the age groups exactly as registered', async () => {
    await testEnv.withSecurityRulesDisabled((context) =>
      updateDoc(doc(context.firestore(), `${D}/teamRequests/applicant`), { juvenileCategories: ['U15'] }));
    await assertFails(approve(dbAs('fa1')));
    await assertFails(approve(dbAs('fa1'), { team: { juvenileCategories: ['U13', 'U15'] } }));
    await assertSucceeds(approve(dbAs('fa1'), { team: { juvenileCategories: ['U15'] } }));
  });

  it('a child is only added in an age group the club has entered', async () => {
    await assertSucceeds(addPlayer(dbAs('admin1'), 'j1', juvenileData()));
    const other = { fullName: 'Ama Owusu', playerKey: 'ama-owusu_2015-03-03_juvenile', jerseyNo: 4 };
    await assertFails(addPlayer(dbAs('admin1'), 'j2', juvenileData({ ...other, ageGroup: 'U15' })));
    await assertSucceeds(addPlayer(dbAs('admin1'), 'j2', juvenileData({ ...other, ageGroup: 'U17' })));
  });

  it('the team cannot move a child to an age group it has not entered', async () => {
    await addPlayer(dbAs('admin1'), 'j1', juvenileData());
    const move = (group) => {
      const db = dbAs('admin1');
      const batch = writeBatch(db);
      batch.update(doc(db, `${D}/players/j1`), { ageGroup: group, updatedAt: serverTimestamp() });
      batch.delete(doc(db, `${D}/teams/royal/jerseys/juvenile-U13-9`));
      batch.set(doc(db, `${D}/teams/royal/jerseys/juvenile-${group}-9`),
        { playerId: 'j1', createdAt: serverTimestamp() });
      return batch.commit();
    };
    await assertFails(move('U15'));
    await assertSucceeds(move('U17'));
  });

  it('at screening a child is only moved up to an entered age group', async () => {
    await seedDay('day1', 1);
    await addPlayer(dbAs('admin1'), 'j1', juvenileData());
    const pass = (group) => passJuvenile(dbAs('fa1'), 'j1', { code: `GJ${YY}-0001`, next: 2, group });
    await assertFails(pass('U15'));
    await assertSucceeds(pass('U17'));
  });

  it('the team asks for other age groups, without a reason', async () => {
    const db = dbAs('admin1');
    await assertFails(ask(db, { from: ['U13'] }));
    await assertFails(ask(db, { to: ['U17', 'U13'] })); // the same ones
    await assertFails(ask(db, { to: [] }));
    await assertFails(ask(db, { to: ['U13', 'U19'] }));
    await assertFails(ask(dbAs('admin2')));
    await assertSucceeds(ask(db));
  });

  it('a club from before HT3 plays in all three', async () => {
    await seedDoc(`${D}/teams/royal`, club());
    const db = dbAs('admin1');
    await assertFails(ask(db, { from: ['U13'], to: ['U15'] }));
    await assertSucceeds(ask(db, { from: ['U13', 'U15', 'U17'], to: ['U15'] }));
    await assertSucceeds(addPlayer(db, 'j1', juvenileData({ ageGroup: 'U15' })));
  });

  it('a Division club has no age groups to change', async () => {
    await seedDoc(`${D}/teams/royal`, club({ categories: ['division'], juvenileKits: null }));
    await assertFails(ask(dbAs('admin1'), { from: [] }));
    await assertFails(setGroups(dbAs('fa1'), ['U13']));
  });

  it('the FA approves: the team gets exactly what it asked for', async () => {
    await seedAsk();
    await assertFails(approveGroups(dbAs('fa1'), ['U13', 'U15']));
    await assertFails(approveGroups(dbAs('fa1'), ['U13', 'U15', 'U17'], { team: { town: 'Apam' } }));
    await assertFails(approveGroups(dbAs('admin1'), ['U13', 'U15', 'U17']));
    await assertSucceeds(approveGroups(dbAs('fa1'), ['U13', 'U15', 'U17']));
  });

  it('two age groups swapped for one, both squads looked at (the most lookups)', async () => {
    await seedDoc(`${D}/settings/league`, { season: '2026-27' });
    await seedDoc(PUBLISHED, { '2025-26': ['U13', 'U15', 'U17'] });
    await seedAsk({ to: ['U15'] });
    await seedSquad('U13', {});
    await seedSquad('U17', { j9: true });
    await assertFails(approveGroups(dbAs('fa1'), ['U15']));
    await seedSquad('U17', {});
    await assertSucceeds(approveGroups(dbAs('fa1'), ['U15']));
  });

  it('the FA changes them itself, with a note to the team', async () => {
    await assertFails(setGroups(dbAs('admin1'), ['U13']));
    await assertFails(setGroups(dbAs('fa1'), []));
    await assertFails(setGroups(dbAs('fa1'), ['U13'], { shortName: 'RUX' }));
    await seedSquad('U17', { j9: true });
    await assertFails(setGroups(dbAs('fa1'), ['U13']));
    await assertSucceeds(setGroups(dbAs('fa1'), ['U15', 'U17']));
  });

  it('each group by itself: a published U15 is fixed, the others still change', async () => {
    await seedDoc(PUBLISHED, { '2026-27': ['U15'] });
    await assertFails(ask(dbAs('admin1')));
    await assertFails(setGroups(dbAs('fa1'), ['U13', 'U15', 'U17']));
    await assertSucceeds(setGroups(dbAs('fa1'), ['U13']));
    await seedDoc(`${D}/teams/royal`, club({ juvenileCategories: ['U13', 'U15'] }));
    await assertFails(setGroups(dbAs('fa1'), ['U13']));
    await assertSucceeds(setGroups(dbAs('fa1'), ['U15', 'U17']));
  });

  it('published after the team asked: the FA can no longer approve', async () => {
    await seedAsk();
    await seedDoc(PUBLISHED, { '2026-27': ['U15'] });
    await assertFails(approveGroups(dbAs('fa1'), ['U13', 'U15', 'U17']));
  });

  it('Repair writes all three on an old club, also after a season is published', async () => {
    await seedDoc(`${D}/teams/royal`, club());
    await seedDoc(PUBLISHED, { '2026-27': ['U13', 'U15', 'U17'] });
    await seedSquad('U13', { j9: true });
    const write = (groups) => updateDoc(doc(dbAs('fa1'), `${D}/teams/royal`),
      { juvenileCategories: groups, updatedAt: serverTimestamp() });
    await assertFails(write(['U13']));
    await assertSucceeds(write(['U13', 'U15', 'U17']));
  });

  it('"Add Juvenile" says which age groups; the approval writes them', async () => {
    await seedDoc(`${D}/teams/royal`, club({ categories: ['division'], juvenileKits: null }));
    const add = (changes) => setDoc(doc(dbAs('admin1'), `${D}/teamChanges/royal_competition`), {
      ...request(), kind: 'competition', from: ['division'], to: 'juvenile',
      reason: 'We now have a youth side.', ...changes,
    });
    await assertFails(add({}));
    await assertFails(add({ juvenileCategories: [] }));
    await seedDoc(PUBLISHED, { '2026-27': ['U17'] });
    await assertFails(add({ juvenileCategories: ['U15', 'U17'] }));
    await assertSucceeds(add({ juvenileCategories: ['U15'] }));
    const both = { categories: ['division', 'juvenile'] };
    await assertFails(approveGroups(dbAs('fa1'), ['U13'], { kind: 'competition', team: both }));
    await assertSucceeds(approveGroups(dbAs('fa1'), ['U15'], { kind: 'competition', team: both }));
  });

  it('only the FA marks a group\'s season as published, and never unmarks it', async () => {
    const mark = (uid, data) => setDoc(doc(dbAs(uid), PUBLISHED), data, { merge: true });
    await assertFails(mark('admin1', { '2026-27': ['U15'] }));
    await assertFails(mark('fa1', { '2026-27': ['U19'] }));
    await assertFails(mark('fa1', { season: ['U15'] }));
    await assertSucceeds(mark('fa1', { '2026-27': arrayUnion('U15') }));
    await assertSucceeds(mark('fa1', { '2026-27': arrayUnion('U13') }));
    await assertFails(mark('fa1', { '2026-27': ['U13'] }));
    // The next season starts its own list, once it is the live one
    await assertFails(mark('fa1', { '2027-28': ['U13'] }));
    await seedDoc(`${D}/settings/league`, { season: '2027-28' });
    await assertSucceeds(mark('fa1', { '2027-28': ['U13'] }));
    await assertSucceeds(getDoc(doc(dbAs('admin1'), PUBLISHED)));
    await assertFails(getDoc(doc(dbAs('newbie'), PUBLISHED)));
  });

  it('only the FA tells the team its age groups changed', async () => {
    const note = { audience: 'team:royal', kind: 'ageGroupsChanged', teamId: 'royal' };
    await assertSucceeds(notify(dbAs('fa1'), 'team-royal_ageGroupsChanged_a', note));
    await assertFails(notify(dbAs('admin1'), 'team-royal_ageGroupsChanged_b', note));
  });
});

// ---------- Juvenile side names: ask the FA (JSc) ----------

describe('Juvenile side name requests (JSc)', () => {
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      const now = Timestamp.now();
      // A club in both competitions, its juvenile sides playing as "B"
      await setDoc(doc(db, `${D}/teams/royal`), {
        name: 'Royal Unique FC', nameLower: 'royal unique fc', nameKey: 'royal',
        shortName: 'RUFC', town: 'Gomoa Fetteh', homeGround: 'Fetteh Park',
        categories: ['division', 'juvenile'], kits: KITS, juvenileKits: KITS, colours: COLOURS,
        officials: OFFICIALS, logoUrl: 'https://example.com/logo.png',
        adminUids: ['admin1'], requestUid: 'admin1', updatedAt: now,
      });
      await setDoc(doc(db, `${D}/teams/stars`), {
        name: 'Gomoa Stars', shortName: 'GST', categories: ['juvenile'], kits: KITS,
        adminUids: ['admin2'], requestUid: 'admin2', updatedAt: now,
      });
      await setDoc(doc(db, `${D}/teamNames/royal`), { uid: 'admin1', createdAt: now });
      await setDoc(doc(db, `${D}/teamNames/gomoa-stars`), { uid: 'admin2', createdAt: now });
    });
  });

  const OWN = {
    from: 'Royal Unique FC B', fromShortName: 'RUFC B',
    to: 'Royal Unique Colts', toShortName: 'RUC', nameKey: 'royal-unique-colts',
  };

  /** What the team sends (kind juvenileName unless [kind] says otherwise). */
  const request = (changes = {}, kind = 'juvenileName', teamId = 'royal') => ({
    teamId,
    teamName: teamId === 'royal' ? 'Royal Unique FC' : 'Gomoa Stars',
    kind,
    ...(kind === 'juvenileName' ? OWN : {}),
    // "Add Juvenile" says which age groups (HT3)
    ...(kind === 'competition' && changes.to === 'juvenile'
      ? { juvenileCategories: ['U13', 'U15', 'U17'] } : {}),
    reason: 'Our academy is known as the Colts',
    status: 'pending',
    askedBy: teamId === 'royal' ? 'admin1' : 'admin2',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...changes,
  });

  const ask = (db, changes = {}, kind = 'juvenileName', teamId = 'royal') =>
    setDoc(doc(db, `${D}/teamChanges/${teamId}_${kind}`), request(changes, kind, teamId));

  const seedChange = (changes = {}, kind = 'juvenileName') =>
    testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teamChanges/royal_${kind}`), {
        ...request(changes, kind), createdAt: Timestamp.now(), updatedAt: Timestamp.now(),
      });
    });

  /** The FA's approve batch: the request, the team and the reservation. */
  function approve(db, { kind = 'juvenileName', team, reserve = 'royal-unique-colts' } = {}) {
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/teamChanges/royal_${kind}`), {
      status: 'approved', reviewedBy: 'fa1', reviewedAt: serverTimestamp(), updatedAt: serverTimestamp(),
    });
    batch.update(doc(db, `${D}/teams/royal`), { ...team, updatedAt: serverTimestamp() });
    if (reserve) {
      batch.set(doc(db, `${D}/teamNames/${reserve}`), { uid: 'admin1', teamId: 'royal', createdAt: serverTimestamp() });
    }
    return batch.commit();
  }

  it('a club in both asks for its juvenile side\'s own name; "Why" is optional', async () => {
    await assertSucceeds(ask(dbAs('admin1')));
  });

  it('...and may leave "Why" empty', async () => {
    await assertSucceeds(ask(dbAs('admin1'), { reason: '' }));
  });

  it('the request must say how the side plays now, and use a new, free name', async () => {
    const db = dbAs('admin1');
    await assertFails(ask(db, { from: 'Royal Unique FC', fromShortName: 'RUFC' }));
    await assertFails(ask(db, { to: 'Royal Unique FC' }));
    await assertFails(ask(db, { toShortName: 'RUFC' }));
    await assertFails(ask(db, { toShortName: 'ruc' }));
    await assertFails(ask(db, { nameKey: 'royal' }));
    // Another club's name
    await assertFails(ask(db, { to: 'Gomoa Stars', nameKey: 'gomoa-stars' }));
    // "Why" given but too short
    await assertFails(ask(db, { reason: 'Why' }));
    // Already "B": nothing to change
    await assertFails(ask(db, { to: '', toShortName: '', nameKey: null }));
  });

  it('a club in one competition has no juvenile side name to change', async () => {
    await assertFails(ask(dbAs('admin2'), {
      from: 'Gomoa Stars', fromShortName: 'GST', to: 'Gomoa Stars Colts', toShortName: 'GSC',
      nameKey: 'gomoa-stars-colts',
    }, 'juvenileName', 'stars'));
  });

  it('other kinds carry no juvenile short names, and still need a reason', async () => {
    const db = dbAs('admin1');
    await assertFails(setDoc(doc(db, `${D}/teamChanges/royal_shortName`), {
      ...request({ from: 'RUFC', to: 'RUSF', toShortName: 'RUC' }, 'shortName'),
    }));
    await assertFails(setDoc(doc(db, `${D}/teamChanges/royal_shortName`), {
      ...request({ from: 'RUFC', to: 'RUSF', reason: '' }, 'shortName'),
    }));
  });

  it('the FA approves: the team gets the name and it is reserved for the club, in one batch', async () => {
    await seedChange();
    await assertSucceeds(approve(dbAs('fa1'), {
      team: { juvenileName: 'Royal Unique Colts', juvenileShortName: 'RUC' },
    }));
  });

  it('approving needs the reservation and exactly the asked name', async () => {
    await seedChange();
    await assertFails(approve(dbAs('fa1'), {
      team: { juvenileName: 'Royal Unique Colts', juvenileShortName: 'RUC' }, reserve: null,
    }));
    await assertFails(approve(dbAs('fa1'), {
      team: { juvenileName: 'Royal Colts', juvenileShortName: 'RUC' },
    }));
  });

  it('nobody sets a juvenile name on a team without an approved request', async () => {
    const team = doc(dbAs('fa1'), `${D}/teams/royal`);
    await assertFails(updateDoc(team, {
      juvenileName: 'Royal Unique Colts', juvenileShortName: 'RUC', updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(dbAs('admin1'), `${D}/teams/royal`), {
      juvenileName: 'Royal Unique Colts', juvenileShortName: 'RUC', updatedAt: serverTimestamp(),
    }));
  });

  it('a club with its own name may go back to "B"', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/teams/royal`), {
        juvenileName: 'Royal Unique Colts', juvenileShortName: 'RUC',
      });
    });
    const back = {
      from: 'Royal Unique Colts', fromShortName: 'RUC', to: '', toShortName: '', nameKey: null,
    };
    await assertSucceeds(ask(dbAs('admin1'), back));
  });

  it('the FA approves "B": the name is removed from the team', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/teams/royal`), {
        juvenileName: 'Royal Unique Colts', juvenileShortName: 'RUC',
      });
    });
    await seedChange({
      from: 'Royal Unique Colts', fromShortName: 'RUC', to: '', toShortName: '', nameKey: null,
    });
    await assertFails(approve(dbAs('fa1'), { team: { juvenileName: 'Royal Colts' }, reserve: null }));
    await assertSucceeds(approve(dbAs('fa1'), {
      team: { juvenileName: deleteField(), juvenileShortName: deleteField() }, reserve: null,
    }));
  });

  it('"Add Juvenile" may name the juvenile side ("B" without a name)', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/teams/royal`), {
        categories: ['division'], juvenileKits: null,
      });
    });
    const db = dbAs('admin1');
    const add = { from: ['division'], to: 'juvenile' };
    // A name needs its short name and key
    await assertFails(ask(db, { ...add, juvenileName: 'Royal Unique Colts' }, 'competition'));
    await assertSucceeds(ask(db, {
      ...add, juvenileName: 'Royal Unique Colts', juvenileShortName: 'RUC', nameKey: 'royal-unique-colts',
    }, 'competition'));
  });

  it('"Add Juvenile" without a name: the side will play as "B"', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/teams/royal`), {
        categories: ['division'], juvenileKits: null,
      });
    });
    await assertSucceeds(ask(dbAs('admin1'), { from: ['division'], to: 'juvenile' }, 'competition'));
  });

  it('the FA approves "Add Juvenile" with the name, reserved in the same batch', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/teams/royal`), {
        categories: ['division'], juvenileKits: null,
      });
    });
    await seedChange({
      from: ['division'], to: 'juvenile',
      juvenileName: 'Royal Unique Colts', juvenileShortName: 'RUC', nameKey: 'royal-unique-colts',
    }, 'competition');
    const team = { categories: ['division', 'juvenile'], juvenileCategories: ['U13', 'U15', 'U17'] };
    // Without the name the team would play as "B": not what was approved
    await assertFails(approve(dbAs('fa1'), { kind: 'competition', team, reserve: null }));
    await assertSucceeds(approve(dbAs('fa1'), {
      kind: 'competition',
      team: { ...team, juvenileName: 'Royal Unique Colts', juvenileShortName: 'RUC' },
    }));
  });

  it('a Juvenile-only club adding Division names no juvenile side', async () => {
    await assertFails(ask(dbAs('admin2'), {
      from: ['juvenile'], to: 'division',
      juvenileName: 'Gomoa Stars Colts', juvenileShortName: 'GSC', nameKey: 'gomoa-stars-colts',
    }, 'competition', 'stars'));
  });
});

describe('FA corrections (2.11a)', () => {
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      const now = Timestamp.now();
      await setDoc(doc(db, `${D}/teams/royal`), {
        name: 'Royal Unique FC', nameLower: 'royal unique fc', nameKey: 'royal',
        shortName: 'RUFC', town: 'Gomoa Fetteh', homeGround: 'Fetteh Prk',
        categories: ['division'], kits: KITS, colours: COLOURS, officials: OFFICIALS,
        logoUrl: 'https://example.com/logo.png', adminUids: ['admin1'],
        requestUid: 'admin1', updatedAt: now,
      });
      await setDoc(doc(db, `${D}/teamNames/royal`), { uid: 'admin1', createdAt: now });
      await setDoc(doc(db, `${D}/teamNames/gomoa-stars`), { uid: 'admin2', createdAt: now });
    });
  });

  /**
   * The FA's correction as the app sends it: the team (pointing at the
   * log line) and the log line, in one batch. [more] adds to the batch.
   */
  function correct(db, changes, log = {}, { id = 'c1', more } = {}) {
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/teams/royal`),
      { ...changes, lastCorrectionId: id, updatedAt: serverTimestamp() });
    batch.set(doc(db, `${D}/teams/royal/corrections/${id}`), {
      section: 'details',
      fields: Object.keys(changes).filter((field) => field !== 'nameLower'),
      lines: ['Home ground: Fetteh Prk → Fetteh Park'],
      reason: 'Spelling.',
      byUid: 'fa1',
      byName: 'Ama Owusu',
      createdAt: serverTimestamp(),
      ...log,
    });
    more?.(batch);
    return batch.commit();
  }

  /** A name correction: team, log, name reservation and players. */
  function correctName(db, { to = 'Royal Unique F.C.', key = 'royal-unique-f-c', reserve = true, players = true } = {}) {
    return correct(db, { name: to, nameLower: to.toLowerCase() },
      { section: 'name', nameKey: key, lines: [`Club name: Royal Unique FC → ${to}`] },
      {
        more: (batch) => {
          if (reserve) {
            batch.set(doc(db, `${D}/teamNames/${key}`), { uid: 'admin1', teamId: 'royal', createdAt: serverTimestamp() });
          }
          if (players) {
            batch.update(doc(db, `${D}/players/p1`), { teamName: to });
            batch.update(doc(db, `${D}/players/p3`), { teamName: to });
          }
        },
      });
  }

  it('the FA corrects the ground, town, directions, year founded and email, with a log line', async () => {
    const db = dbAs('fa1');
    // With the copy of the name for the commissioner (4d4)
    await assertSucceeds(correct(db, { homeGround: 'Fetteh Park' }, {}, {
      more: (batch) => batch.set(doc(db, `${D}/homeGrounds/royal`),
        { ground: 'Fetteh Park', updatedBy: 'fa1', updatedAt: serverTimestamp() }, { merge: true }),
    }));
    await assertSucceeds(correct(db, { yearFounded: 1998, email: 'royal@gmail.com', town: 'Gomoa Afransi' }, {}, { id: 'c2' }));
    await assertSucceeds(correct(db, { homeGroundDirections: 'Behind the Methodist school' }, {}, { id: 'c3' }));
  });

  it('kits, colours and officials (sensitive): the FA asks the team instead (2.11b)', async () => {
    const db = dbAs('fa1');
    await assertFails(correct(db, { kits: { ...KITS, third: { primary: '#000000' } } }));
    await assertFails(correct(db, { colours: { ...COLOURS, away: { main: '#000000', second: '#FFFFFF' } } }));
    await assertFails(correct(db, { officials: [OFFICIALS[0], { ...OFFICIALS[1], phone: '+233244000009' }] }));
    // Other log sections are refused too
    await assertFails(correct(db, { homeGround: 'Fetteh Park' }, { section: 'officials' }));
  });

  it('the FA corrects the spelling of the name: the team, its players and the reservation in one batch', async () => {
    await assertSucceeds(correctName(dbAs('fa1')));
  });

  it('only the capitals of the name change: the club keeps its reservation', async () => {
    await assertSucceeds(correctName(dbAs('fa1'), { to: 'ROYAL UNIQUE FC', key: 'royal', reserve: false }));
  });

  it('a name correction needs the new name reserved for the club; another club\'s name is refused', async () => {
    const db = dbAs('fa1');
    await assertFails(correctName(db, { reserve: false }));
    await assertFails(correctName(db, { to: 'Gomoa Stars', key: 'gomoa-stars' }));
    await assertFails(correctName(db, { to: 'Gomoa Stars', key: 'gomoa-stars', reserve: false }));
    // The reservation is only for a name correction in the same batch
    await assertFails(setDoc(doc(db, `${D}/teamNames/royal-kings-fc`), { uid: 'admin1', teamId: 'royal', createdAt: serverTimestamp() }));
  });

  it('a correction needs its log line, listing exactly the fields that changed', async () => {
    const db = dbAs('fa1');
    // No log line
    await assertFails(updateDoc(doc(db, `${D}/teams/royal`),
      { homeGround: 'Fetteh Park', lastCorrectionId: 'c1', updatedAt: serverTimestamp() }));
    // The log says less, or more, than what changed
    await assertFails(correct(db, { homeGround: 'Fetteh Park', town: 'Apam' }, { fields: ['homeGround'] }));
    await assertFails(correct(db, { homeGround: 'Fetteh Park' }, { fields: ['homeGround', 'town'] }));
    // Nothing corrected
    await assertFails(correct(db, {}, { fields: ['homeGround'] }));
    // "What was wrong?" is required (5 to 300 characters)
    await assertFails(correct(db, { homeGround: 'Fetteh Park' }, { reason: 'Typo' }));
    await assertFails(correct(db, { homeGround: 'Fetteh Park' }, { byUid: 'fa2' }));
    // A name without its key
    await assertFails(correct(db, { name: 'Royal Unique F.C.', nameLower: 'royal unique f.c.' }, { section: 'name' }));
  });

  it('the FA cannot correct the short name, logo, competitions or team admins this way', async () => {
    const db = dbAs('fa1');
    await assertFails(correct(db, { shortName: 'RUF' }));
    await assertFails(correct(db, { logoUrl: 'https://example.com/new.png' }));
    await assertFails(correct(db, { categories: ['division', 'juvenile'] }));
    await assertFails(correct(db, { adminUids: ['admin1', 'admin2'] }));
  });

  it('corrections must stay valid', async () => {
    const db = dbAs('fa1');
    await assertFails(correct(db, { homeGround: 'X' }));
    await assertFails(correct(db, { officials: [OFFICIALS[0]] }));
    await assertFails(correct(db, { yearFounded: 1800 }));
    await assertFails(correct(db, { name: 'R', nameLower: 'r' }, { section: 'name', nameKey: 'r1' }));
    await assertFails(correct(db, { name: 'Royal Unique F.C.', nameLower: 'royal unique fc' }, { section: 'name', nameKey: 'royal' }));
  });

  it('a team admin cannot correct its team or write the log; it reads its own log', async () => {
    await assertFails(correct(dbAs('admin1'), { homeGround: 'Fetteh Park' }, { byUid: 'admin1' }));
    await correct(dbAs('fa1'), { homeGround: 'Fetteh Park' });
    await assertSucceeds(getDocs(collection(dbAs('admin1'), `${D}/teams/royal/corrections`)));
    await assertFails(getDocs(collection(dbAs('admin2'), `${D}/teams/royal/corrections`)));
    await assertSucceeds(getDocs(collection(dbAs('fa1'), `${D}/teams/royal/corrections`)));
  });

  it('the log is never edited or deleted', async () => {
    const db = dbAs('fa1');
    await correct(db, { homeGround: 'Fetteh Park' });
    await assertFails(updateDoc(doc(db, `${D}/teams/royal/corrections/c1`), { reason: 'Something else.' }));
    await assertFails(deleteDoc(doc(db, `${D}/teams/royal/corrections/c1`)));
  });

  it('the FA tells the team: "The FA corrected your team profile"', async () => {
    await assertSucceeds(notify(dbAs('fa1'), 'team-royal_teamCorrected_royal',
      { audience: 'team:royal', kind: 'teamCorrected', teamId: 'royal' }));
    await assertFails(notify(dbAs('admin1'), 'team-royal_teamCorrected_x',
      { audience: 'team:royal', kind: 'teamCorrected', teamId: 'royal' }));
  });
});

describe('Ask the team to correct (2.11b)', () => {
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teams/royal`), {
        name: 'Royal Unique FC', shortName: 'RUFC', categories: ['division'],
        adminUids: ['admin1'], requestUid: 'admin1', updatedAt: Timestamp.now(),
      });
    });
  });

  const ref = (db) => doc(db, `${D}/correctionRequests/royal`);

  /** What the FA sends (pass changes to break it). */
  const askData = (changes = {}) => ({
    teamId: 'royal',
    teamName: 'Royal Unique FC',
    items: ['officials', 'players'],
    message: "The head coach's phone number doesn't work.",
    status: 'asked',
    askedBy: 'fa1',
    askedByName: 'Ama Owusu',
    askedAt: serverTimestamp(),
    round: 1,
    updatedAt: serverTimestamp(),
    ...changes,
  });

  /** Puts a request in place with the rules off. */
  const seed = (changes = {}) => testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(ref(context.firestore()), {
      ...askData(), askedAt: Timestamp.now(), updatedAt: Timestamp.now(), ...changes,
    });
  });

  const sendBack = (db, changes = {}) => updateDoc(ref(db), {
    status: 'sentBack', sentBackBy: 'admin1', sentBackAt: serverTimestamp(), updatedAt: serverTimestamp(), ...changes,
  });

  const markDone = (db, changes = {}) => updateDoc(ref(db), {
    status: 'done', doneBy: 'fa1', doneAt: serverTimestamp(), updatedAt: serverTimestamp(), ...changes,
  });

  it('the FA asks an approved team to correct something', async () => {
    await assertSucceeds(setDoc(ref(dbAs('fa1')), askData()));
  });

  it('the request must be complete; a team admin cannot ask', async () => {
    const db = dbAs('fa1');
    await assertFails(setDoc(ref(db), askData({ message: 'Fix it' })));
    await assertFails(setDoc(ref(db), askData({ items: [] })));
    await assertFails(setDoc(ref(db), askData({ items: ['logo'] })));
    await assertFails(setDoc(ref(db), askData({ teamName: 'Somebody FC' })));
    await assertFails(setDoc(ref(db), askData({ status: 'sentBack' })));
    await assertFails(setDoc(ref(db), askData({ askedBy: 'fa2' })));
    await assertFails(setDoc(ref(db), askData({ round: 2 })));
    await assertFails(setDoc(doc(db, `${D}/correctionRequests/nobody`), askData({ teamId: 'nobody' })));
    await assertFails(setDoc(ref(dbAs('admin1')), askData({ askedBy: 'admin1' })));
  });

  it('the team sends it back; another team cannot', async () => {
    await seed();
    await assertFails(sendBack(dbAs('admin2'), { sentBackBy: 'admin2' }));
    await assertSucceeds(sendBack(dbAs('admin1')));
  });

  it('the team cannot change what was asked, or mark it done', async () => {
    await seed();
    const db = dbAs('admin1');
    await assertFails(sendBack(db, { message: 'Nothing to fix here, sorry.' }));
    await assertFails(sendBack(db, { items: ['players'] }));
    await assertFails(markDone(db, { doneBy: 'admin1' }));
  });

  it('the FA marks it done only after the team sent it back', async () => {
    await seed();
    const db = dbAs('fa1');
    await assertFails(markDone(db));
    await sendBack(dbAs('admin1'));
    await assertSucceeds(markDone(db));
    // Done is done: the team cannot send it again
    await assertFails(sendBack(dbAs('admin1')));
  });

  it('the FA asks again after the team sent it back (or after done), never while the team is on it', async () => {
    await seed();
    const db = dbAs('fa1');
    await assertFails(setDoc(ref(db), askData({ round: 2 })));
    await sendBack(dbAs('admin1'));
    await assertFails(setDoc(ref(db), askData({ round: 1 })));
    await assertSucceeds(setDoc(ref(db), askData({ round: 2, items: ['players'] })));
    await seed({ status: 'done', round: 2 });
    await assertSucceeds(setDoc(ref(db), askData({ round: 3 })));
  });

  it('the team reads its own request, not another team\'s; only the FA lists them', async () => {
    await seed();
    await assertSucceeds(getDoc(ref(dbAs('admin1'))));
    await assertFails(getDoc(ref(dbAs('admin2'))));
    await assertFails(getDocs(collection(dbAs('admin1'), `${D}/correctionRequests`)));
    await assertSucceeds(getDocs(collection(dbAs('fa1'), `${D}/correctionRequests`)));
  });

  it('bell notes: the FA asks and marks done; the team tells the FA it sent it back', async () => {
    await assertSucceeds(notify(dbAs('fa1'), 'team-royal_correctionAsked_royal',
      { audience: 'team:royal', kind: 'correctionAsked', teamId: 'royal' }));
    await assertSucceeds(notify(dbAs('fa1'), 'team-royal_correctionDone_royal',
      { audience: 'team:royal', kind: 'correctionDone', teamId: 'royal' }));
    await assertSucceeds(notify(dbAs('admin1'), 'fa_correctionSentBack_royal',
      { audience: 'fa', kind: 'correctionSentBack', teamId: 'royal' }));
    await assertFails(notify(dbAs('admin1'), 'fa_correctionSentBack_stars',
      { audience: 'fa', kind: 'correctionSentBack', teamId: 'stars' }));
    await assertFails(notify(dbAs('admin1'), 'team-royal_correctionDone_x',
      { audience: 'team:royal', kind: 'correctionDone', teamId: 'royal' }));
  });
});

describe('Suspensions (2.11c)', () => {
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teams/royal`), {
        name: 'Royal Unique FC', shortName: 'RUFC', town: 'Gomoa Fetteh',
        homeGround: 'Fetteh Park', categories: ['division'], kits: KITS,
        colours: COLOURS, officials: OFFICIALS, adminUids: ['admin1'],
        requestUid: 'admin1', updatedAt: Timestamp.now(),
      });
    });
  });

  const REASON = 'Fielded an unregistered player against Gomoa Stars on 2 Nov.';
  const inDays = (days) => Timestamp.fromMillis(Date.now() + days * 86400000);

  /** The chairman's suspend batch: the team and its history line. */
  function suspend(db, { uid = 'chair', id = 's1', until = null, team = {}, line = {} } = {}) {
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/teams/royal`), {
      suspension: {
        id, reason: REASON, since: serverTimestamp(), until, byUid: uid, byName: 'Kwesi Arthur', ...team,
      },
      updatedAt: serverTimestamp(),
    });
    batch.set(doc(db, `${D}/teams/royal/suspensions/${id}`), {
      reason: REASON, since: serverTimestamp(), until, byUid: uid, byName: 'Kwesi Arthur', ...line,
    });
    return batch.commit();
  }

  /** The chairman's lift batch: the team's suspension goes, the line says why. */
  function lift(db, { uid = 'chair', id = 's1', line = {}, clear = true } = {}) {
    const batch = writeBatch(db);
    if (clear) {
      batch.update(doc(db, `${D}/teams/royal`), { suspension: deleteField(), updatedAt: serverTimestamp() });
    }
    batch.update(doc(db, `${D}/teams/royal/suspensions/${id}`), {
      liftedAt: serverTimestamp(), liftedBy: uid, liftReason: 'finePaid',
      liftNote: 'GH₵ 500 paid, receipt GEDFA-2026-0031.', liftedByName: 'Kwesi Arthur', ...line,
    });
    return batch.commit();
  }

  /** Puts a suspension in place with the rules off. */
  const seedSuspension = (until = null) => testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const since = Timestamp.fromMillis(Date.now() - 10 * 86400000);
    await updateDoc(doc(db, `${D}/teams/royal`), {
      suspension: { id: 's0', reason: REASON, since, until, byUid: 'chair' },
    });
    await setDoc(doc(db, `${D}/teams/royal/suspensions/s0`), { reason: REASON, since, until, byUid: 'chair' });
  });

  it('the chairman suspends a team, until lifted or until a date', async () => {
    await assertSucceeds(suspend(dbAs('chair')));
    await lift(dbAs('chair'));
    await assertSucceeds(suspend(dbAs('chair'), { id: 's2', until: inDays(20) }));
  });

  it('only the chairman: not another FA official, not a team admin', async () => {
    await assertFails(suspend(dbAs('fa1'), { uid: 'fa1' }));
    await assertFails(suspend(dbAs('admin1'), { uid: 'admin1' }));
  });

  it('a suspension needs a reason, a history line that matches, and a future end date', async () => {
    const db = dbAs('chair');
    await assertFails(suspend(db, { team: { reason: 'Bad' }, line: { reason: 'Bad' } }));
    await assertFails(suspend(db, { line: { reason: 'Something else entirely.' } }));
    await assertFails(suspend(db, { until: inDays(-1) }));
    await assertFails(suspend(db, { team: { byUid: 'fa1' } }));
    // No history line
    await assertFails(updateDoc(doc(db, `${D}/teams/royal`), {
      suspension: { id: 's1', reason: REASON, since: serverTimestamp(), until: null, byUid: 'chair' },
      updatedAt: serverTimestamp(),
    }));
  });

  it('a suspended team cannot add or edit players, edit its profile or ask for changes', async () => {
    await seedSuspension();
    const db = dbAs('admin1');
    await assertFails(addPlayer(db, 'p9', playerData({ fullName: 'Kojo Arthur', playerKey: 'kojo-arthur_2004-01-01', jerseyNo: 22 })));
    await assertFails(updateDoc(doc(db, `${D}/players/p3`), { position: 'ST', positionGroup: 'FWD', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db, `${D}/teams/royal`), { homeGround: 'Afransi Park', updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db, `${D}/teamChanges/royal_shortName`), {
      teamId: 'royal', teamName: 'Royal Unique FC', kind: 'shortName', from: 'RUFC', to: 'RUSF',
      reason: 'The club merged this season.', status: 'pending', askedBy: 'admin1',
      createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    }));
    // It still reads its team
    await assertSucceeds(getDoc(doc(db, `${D}/teams/royal`)));
  });

  it('a dated suspension ends by itself: the team can edit again after the date', async () => {
    await seedSuspension(inDays(-1));
    await assertSucceeds(updateDoc(doc(dbAs('admin1'), `${D}/teams/royal`), { homeGround: 'Afransi Park', updatedAt: serverTimestamp() }));
  });

  it('a team cannot be suspended twice, but can again once a dated one has ended', async () => {
    await seedSuspension();
    await assertFails(suspend(dbAs('chair'), { id: 's2' }));
    await seedSuspension(inDays(-1));
    await assertSucceeds(suspend(dbAs('chair'), { id: 's2' }));
  });

  it('the chairman lifts it with why; "Other" needs a note', async () => {
    await seedSuspension();
    const db = dbAs('chair');
    await assertFails(lift(db, { id: 's0', line: { liftReason: 'other', liftNote: null } }));
    await assertFails(lift(db, { id: 's0', line: { liftReason: 'paidSomeone' } }));
    // The team's suspension must go in the same batch
    await assertFails(lift(db, { id: 's0', clear: false }));
    await assertFails(lift(dbAs('fa1'), { id: 's0', uid: 'fa1' }));
    await assertSucceeds(lift(db, { id: 's0' }));
    // Lifted once only
    await assertFails(updateDoc(doc(db, `${D}/teams/royal/suspensions/s0`), { liftReason: 'bondSigned' }));
  });

  it('the history: the FA and the team read it; nobody deletes it', async () => {
    await seedSuspension();
    await assertSucceeds(getDocs(collection(dbAs('admin1'), `${D}/teams/royal/suspensions`)));
    await assertSucceeds(getDocs(collection(dbAs('fa1'), `${D}/teams/royal/suspensions`)));
    await assertFails(getDocs(collection(dbAs('admin2'), `${D}/teams/royal/suspensions`)));
    await assertFails(deleteDoc(doc(dbAs('chair'), `${D}/teams/royal/suspensions/s0`)));
  });

  it('bell notes for the team: suspended and lifted (FA only)', async () => {
    await assertSucceeds(notify(dbAs('chair'), 'team-royal_teamSuspended_royal',
      { audience: 'team:royal', kind: 'teamSuspended', teamId: 'royal' }));
    await assertSucceeds(notify(dbAs('chair'), 'team-royal_suspensionLifted_royal',
      { audience: 'team:royal', kind: 'suspensionLifted', teamId: 'royal' }));
    await assertFails(notify(dbAs('admin1'), 'team-royal_suspensionLifted_x',
      { audience: 'team:royal', kind: 'suspensionLifted', teamId: 'royal' }));
  });
});

describe('Notifications', () => {
  it('the FA notifies a team, and the counts add up in one notification', async () => {
    const db = dbAs('fa1');
    const data = { audience: 'team:royal', kind: 'playersApproved', teamId: 'royal' };
    await assertSucceeds(notify(db, 'team-royal_playersApproved_2026-10-24', { ...data, names: ['Kofi Owusu (GE26-0002)'] }));
    await assertSucceeds(notify(db, 'team-royal_playersApproved_2026-10-24', { ...data, names: ['Kwame Asante (GE26-0001)'] }));
  });

  it('the team reads its own notifications, not another team\'s', async () => {
    const data = { audience: 'team:royal', kind: 'playersApproved', teamId: 'royal' };
    await notify(dbAs('fa1'), 'n1', data);
    await assertSucceeds(getDocs(query(collection(dbAs('admin1'), `${D}/notifications`),
      where('audience', '==', 'team:royal'))));
    await assertFails(getDocs(query(collection(dbAs('admin2'), `${D}/notifications`),
      where('audience', '==', 'team:royal'))));
  });

  it('a team cannot write notifications for itself or another team', async () => {
    await assertFails(notify(dbAs('admin1'), 'n1',
      { audience: 'team:royal', kind: 'playersApproved', teamId: 'royal' }));
  });

  it('a team notifies the FA about its own new players only', async () => {
    await assertSucceeds(notify(dbAs('admin1'), 'fa_playersSubmitted_royal',
      { audience: 'fa', kind: 'playersSubmitted', teamId: 'royal' }));
    await assertFails(notify(dbAs('admin1'), 'fa_playersSubmitted_stars',
      { audience: 'fa', kind: 'playersSubmitted', teamId: 'stars' }));
  });

  it('a team notifies the FA about its own new juvenile players only (2.14b)', async () => {
    await assertSucceeds(notify(dbAs('admin1'), 'fa_juvenileSubmitted_royal',
      { audience: 'fa', kind: 'juvenileSubmitted', teamId: 'royal' }));
    await assertFails(notify(dbAs('admin1'), 'fa_juvenileSubmitted_stars',
      { audience: 'fa', kind: 'juvenileSubmitted', teamId: 'stars' }));
  });

  it('only the FA reads the FA\'s notifications', async () => {
    await notify(dbAs('admin1'), 'fa_n', { audience: 'fa', kind: 'playersSubmitted', teamId: 'royal' });
    await assertSucceeds(getDocs(query(collection(dbAs('fa1'), `${D}/notifications`),
      where('audience', '==', 'fa'))));
    await assertFails(getDocs(query(collection(dbAs('admin1'), `${D}/notifications`),
      where('audience', '==', 'fa'))));
  });

  it('the FA sends a fee reminder; a team cannot (2.13c)', async () => {
    const data = { audience: 'team:royal', kind: 'feeReminder', teamId: 'royal', names: ['GH₵ 400'] };
    await assertSucceeds(notify(dbAs('fa1'), 'team-royal_feeReminder_royal_d', data));
    await assertFails(notify(dbAs('admin1'), 'team-royal_feeReminder_royal_e', data));
  });

  it('a team tells the FA about its own payment only (2.13c)', async () => {
    await assertSucceeds(notify(dbAs('admin1'), 'fa_paymentSent_royal',
      { audience: 'fa', kind: 'paymentSent', teamId: 'royal' }));
    await assertFails(notify(dbAs('admin1'), 'fa_paymentSent_stars',
      { audience: 'fa', kind: 'paymentSent', teamId: 'stars' }));
  });

  it('unknown kinds are refused', async () => {
    await assertFails(notify(dbAs('fa1'), 'n1',
      { audience: 'team:royal', kind: 'freeText', teamId: 'royal' }));
  });
});

describe('Read marks', () => {
  it('I can save when I last read my notifications, nobody else can see it', async () => {
    const mine = doc(dbAs('admin1'), `${D}/readMarks/admin1`);
    await assertSucceeds(setDoc(mine, { notificationsSeenAt: serverTimestamp(), hiddenAnnouncements: ['a1'] }));
    await assertSucceeds(getDoc(mine));
    await assertFails(getDoc(doc(dbAs('admin2'), `${D}/readMarks/admin1`)));
    await assertFails(setDoc(doc(dbAs('admin2'), `${D}/readMarks/admin1`), { notificationsSeenAt: serverTimestamp() }));
  });

  it('I can mark one note read, as it was when I read it (3.0f)', async () => {
    const mine = doc(dbAs('admin1'), `${D}/readMarks/admin1`);
    const read = Timestamp.fromDate(new Date('2026-11-09T10:42:00Z'));
    await assertSucceeds(setDoc(mine, { notificationsSeenAt: serverTimestamp() }));
    await assertSucceeds(setDoc(mine,
      { reads: { 'team-royal_playersApproved_royal_2026-11-09': read } }, { mergeFields: ['reads'] }));
    // "Mark all read" empties them again
    await assertSucceeds(setDoc(mine, { notificationsSeenAt: serverTimestamp(), reads: {} },
      { mergeFields: ['notificationsSeenAt', 'reads'] }));
  });

  it('nobody else can mark my notes read', async () => {
    const read = Timestamp.fromDate(new Date('2026-11-09T10:42:00Z'));
    await assertFails(setDoc(doc(dbAs('admin2'), `${D}/readMarks/admin1`), { reads: { n1: read } }));
    await assertFails(setDoc(doc(dbAs('fa1'), `${D}/readMarks/admin1`), { reads: { n1: read } }));
  });

  it('reads must be a map of at most 100 notes, and nothing else is saved', async () => {
    const mine = doc(dbAs('admin1'), `${D}/readMarks/admin1`);
    const read = Timestamp.fromDate(new Date('2026-11-09T10:42:00Z'));
    const many = {};
    for (let i = 0; i < 101; i++) many[`n${i}`] = read;
    await assertFails(setDoc(mine, { reads: many }));
    await assertFails(setDoc(mine, { reads: ['n1'] }));
    await assertFails(setDoc(mine, { reads: { n1: read }, unreadCount: 0 }));
    delete many.n100;
    await assertSucceeds(setDoc(mine, { reads: many }));
  });
});

// ---------- Fixtures (3.0a) ----------

/** Kits on the seeded teams for the fixture tests. */
const ROYAL_KITS = {
  home: { primary: '#7A1F2B' },
  away: { primary: '#FFFFFF' },
  goalkeeper: { primary: '#FFD100' },
};
const STARS_KITS = {
  home: { primary: '#D71920' },
  away: { primary: '#FFFFFF' },
  third: { primary: '#14213D' },
  goalkeeper: { primary: '#009A44' },
};
const COLTS_JUVENILE_KITS = {
  home: { primary: '#1E5BC6' },
  away: { primary: '#FFD100' },
  goalkeeper: { primary: '#111111' },
};

/** A Division league match, Royal (home) v Stars, in 3 days. */
function fixtureData(changes = {}) {
  return {
    season: '2026-27',
    competitionId: '2026-27_division-league',
    category: 'division',
    round: 4,
    teamIds: ['royal', 'stars'],
    home: { id: 'royal', name: 'Royal Unique FC', shortName: 'RUF', logoUrl: null, colour: '#7A1F2B' },
    away: { id: 'stars', name: 'Gomoa Stars', shortName: 'GST', logoUrl: null, colour: '#D71920' },
    kits: {
      home: { slot: 'home', kit: ROYAL_KITS.home },
      away: { slot: 'away', kit: STARS_KITS.away },
      homeGk: { slot: 'goalkeeper', kit: ROYAL_KITS.goalkeeper },
      awayGk: { slot: 'goalkeeper', kit: STARS_KITS.goalkeeper },
    },
    kickoffAt: Timestamp.fromMillis(Date.now() + 3 * 86400000),
    venue: 'Apam Park',
    status: 'scheduled',
    createdBy: 'fa1',
    createdAt: serverTimestamp(),
    updatedBy: 'fa1',
    updatedAt: serverTimestamp(),
    ...changes,
  };
}

/**
 * Adds a match the way the app does: the match, its first history line
 * and a note in each team's bell, in one batch.
 */
function addFixture(db, id, data = fixtureData(), { by = 'fa1' } = {}) {
  const batch = writeBatch(db);
  batch.set(doc(db, `${D}/fixtures/${id}`), data);
  batch.set(doc(db, `${D}/fixtures/${id}/history/h1`), {
    what: 'Match added', by, byName: 'Ama Boateng', at: serverTimestamp(),
  });
  for (const team of data.teamIds) {
    batch.set(doc(db, `${D}/notifications/team-${team}_fixtureAdded_${team}_2026-11-08`), {
      audience: `team:${team}`, kind: 'fixtureAdded', teamId: team, teamName: 'x',
      names: arrayUnion('v Someone, Sat 14 Nov, 3:00 pm'), count: increment(1),
      day: '2026-11-08', updatedAt: serverTimestamp(),
    }, { merge: true });
  }
  return batch.commit();
}

/** The FA's change to a match: the new fields plus who and when. */
function changeFixture(db, id, changes) {
  return updateDoc(doc(db, `${D}/fixtures/${id}`), {
    ...changes, updatedBy: 'fa1', updatedAt: serverTimestamp(),
  });
}

describe('Fixtures (3.0a)', () => {
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await updateDoc(doc(db, `${D}/teams/royal`), { shortName: 'RUF', logoUrl: null, kits: ROYAL_KITS });
      await updateDoc(doc(db, `${D}/teams/stars`), { shortName: 'GST', logoUrl: null, kits: STARS_KITS });
      // A club in both competitions, with separate juvenile kits
      await setDoc(doc(db, `${D}/teams/colts`), {
        name: 'Apam Colts', shortName: 'APC', logoUrl: null, categories: ['division', 'juvenile'],
        kits: STARS_KITS, juvenileKits: COLTS_JUVENILE_KITS,
      });
      await setDoc(doc(db, `${D}/teams/youth`), {
        name: 'Afransi Youth', shortName: 'AFY', logoUrl: null, categories: ['juvenile'], kits: ROYAL_KITS,
      });
    });
  });

  it('the FA adds a match with its history and both teams notes in one batch', async () => {
    await assertSucceeds(addFixture(dbAs('fa1'), 'm1'));
  });

  it('a juvenile match needs an age group and uses the juvenile kits', async () => {
    const juvenile = fixtureData({
      competitionId: '2026-27_juvenile-league', category: 'juvenile', ageGroup: 'U15',
      teamIds: ['colts', 'youth'],
      home: { id: 'colts', name: 'Apam Colts B', shortName: 'APC B', logoUrl: null, colour: '#1E5BC6' },
      away: { id: 'youth', name: 'Afransi Youth', shortName: 'AFY', logoUrl: null, colour: '#7A1F2B' },
      kits: {
        home: { slot: 'home', kit: COLTS_JUVENILE_KITS.home },
        away: { slot: 'away', kit: ROYAL_KITS.away },
        homeGk: { slot: 'goalkeeper', kit: COLTS_JUVENILE_KITS.goalkeeper },
        awayGk: { slot: 'goalkeeper', kit: ROYAL_KITS.goalkeeper },
      },
    });
    await assertSucceeds(addFixture(dbAs('fa1'), 'j1', juvenile));
    await assertFails(addFixture(dbAs('fa1'), 'j2', without(juvenile, 'ageGroup')));
    // The Colts' Division kit in a juvenile match is not their juvenile kit
    await assertFails(addFixture(dbAs('fa1'), 'j3', {
      ...juvenile, kits: { ...juvenile.kits, home: { slot: 'home', kit: STARS_KITS.home } },
    }));
  });

  // Juvenile side names: a club in both plays its juvenile matches as
  // "Apam Colts B" ("APC B"), or under its own juvenile name
  function coltsYouth(colts) {
    return fixtureData({
      competitionId: '2026-27_juvenile-league', category: 'juvenile', ageGroup: 'U13',
      teamIds: ['colts', 'youth'],
      home: { id: 'colts', logoUrl: null, colour: '#1E5BC6', ...colts },
      away: { id: 'youth', name: 'Afransi Youth', shortName: 'AFY', logoUrl: null, colour: '#7A1F2B' },
      kits: {
        home: { slot: 'home', kit: COLTS_JUVENILE_KITS.home },
        away: { slot: 'away', kit: ROYAL_KITS.away },
        homeGk: { slot: 'goalkeeper', kit: COLTS_JUVENILE_KITS.goalkeeper },
        awayGk: { slot: 'goalkeeper', kit: ROYAL_KITS.goalkeeper },
      },
    });
  }

  it('a club in both plays its juvenile matches as "<name> B" ("APC B")', async () => {
    const db = dbAs('fa1');
    await assertSucceeds(addFixture(db, 'b1', coltsYouth({ name: 'Apam Colts B', shortName: 'APC B' })));
    // ...and it can be changed later (stays under the rules' 1000-expression limit)
    await assertSucceeds(changeFixture(db, 'b1', { status: 'postponed', kickoffAt: null, note: 'Pitch waterlogged' }));
    // The club's own name is its Division side, not its juvenile side
    await assertFails(addFixture(db, 'b2', coltsYouth({ name: 'Apam Colts', shortName: 'APC' })));
    // Both the name and the short name carry the B
    await assertFails(addFixture(db, 'b3', coltsYouth({ name: 'Apam Colts B', shortName: 'APC' })));
    await assertFails(addFixture(db, 'b4', coltsYouth({ name: 'Apam Colts', shortName: 'APC B' })));
  });

  it('a juvenile side with its own name plays under that name, not "B"', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/teams/colts`), {
        juvenileName: 'Apam Colts Juniors', juvenileShortName: 'ACJ',
      });
    });
    const db = dbAs('fa1');
    await assertSucceeds(addFixture(db, 'o1', coltsYouth({ name: 'Apam Colts Juniors', shortName: 'ACJ' })));
    await assertFails(addFixture(db, 'o2', coltsYouth({ name: 'Apam Colts B', shortName: 'APC B' })));
  });

  it('a club in one competition never gets a "B", and Division keeps the club name', async () => {
    const db = dbAs('fa1');
    // Afransi Youth is Juvenile only: its own name, no B
    const withB = coltsYouth({ name: 'Apam Colts B', shortName: 'APC B' });
    await assertFails(addFixture(db, 'n1', {
      ...withB, away: { ...withB.away, name: 'Afransi Youth B', shortName: 'AFY B' },
    }));
    // The Colts' Division side plays as Apam Colts
    const division = fixtureData({
      teamIds: ['colts', 'stars'],
      home: { id: 'colts', name: 'Apam Colts', shortName: 'APC', logoUrl: null, colour: '#D71920' },
      kits: {
        home: { slot: 'home', kit: STARS_KITS.home },
        away: { slot: 'away', kit: STARS_KITS.away },
        homeGk: { slot: 'goalkeeper', kit: STARS_KITS.goalkeeper },
        awayGk: { slot: 'goalkeeper', kit: STARS_KITS.goalkeeper },
      },
    });
    await assertSucceeds(addFixture(db, 'n2', division));
    await assertFails(addFixture(db, 'n3', {
      ...division, home: { ...division.home, name: 'Apam Colts B', shortName: 'APC B' },
    }));
  });

  it('a match is refused when the teams or their details are wrong', async () => {
    const db = dbAs('fa1');
    // The same team twice
    await assertFails(addFixture(db, 'x1', fixtureData({
      teamIds: ['royal', 'royal'],
      away: { id: 'royal', name: 'Royal Unique FC', shortName: 'RUF', logoUrl: null, colour: '#7A1F2B' },
    })));
    // A team that doesn't play Division (Afransi Youth is Juvenile only)
    await assertFails(addFixture(db, 'x2', fixtureData({
      teamIds: ['royal', 'youth'],
      away: { id: 'youth', name: 'Afransi Youth', shortName: 'AFY', logoUrl: null, colour: '#7A1F2B' },
    })));
    // A name that isn't the team's real name
    await assertFails(addFixture(db, 'x3', fixtureData({
      away: { id: 'stars', name: 'Stars FC', shortName: 'GST', logoUrl: null, colour: '#D71920' },
    })));
    // A kit the team doesn't have
    await assertFails(addFixture(db, 'x4', fixtureData({
      kits: { ...fixtureData().kits, away: { slot: 'away', kit: { primary: '#000000' } } },
    })));
    // teamIds that don't match the two sides
    await assertFails(addFixture(db, 'x5', fixtureData({ teamIds: ['stars', 'royal'] })));
  });

  it('a new match must be scheduled, in the future, in its own league', async () => {
    const db = dbAs('fa1');
    await assertFails(addFixture(db, 'x1', fixtureData({ kickoffAt: Timestamp.fromMillis(Date.now() - 3600000) })));
    await assertFails(addFixture(db, 'x2', fixtureData({ status: 'postponed', note: 'Rain' })));
    await assertFails(addFixture(db, 'x3', fixtureData({ competitionId: '2026-27_juvenile-league' })));
    await assertFails(addFixture(db, 'x4', fixtureData({ ageGroup: 'U13' })));
    await assertFails(addFixture(db, 'x5', fixtureData({ round: 0 })));
    await assertFails(addFixture(db, 'x6', fixtureData({ venue: '' })));
  });

  it('a team admin cannot add a match; teams and referees can read the schedule', async () => {
    await assertFails(addFixture(dbAs('admin1'), 'm1',
      fixtureData({ createdBy: 'admin1', updatedBy: 'admin1' }), { by: 'admin1' }));
    await addFixture(dbAs('fa1'), 'm1');
    await assertSucceeds(getDoc(doc(dbAs('admin2'), `${D}/fixtures/m1`)));
    await assertSucceeds(getDocs(query(collection(dbAs('admin1'), `${D}/fixtures`),
      where('teamIds', 'array-contains', 'royal'))));
    await assertSucceeds(getDoc(doc(dbAs('ref1'), `${D}/fixtures/m1`)));
    await assertFails(getDoc(doc(dbAs('newbie'), `${D}/fixtures/m1`)));
  });

  it('the FA changes a match: teams swapped, new date and venue', async () => {
    await addFixture(dbAs('fa1'), 'm1');
    const f = fixtureData();
    await assertSucceeds(changeFixture(dbAs('fa1'), 'm1', {
      teamIds: ['stars', 'royal'], home: f.away, away: f.home,
      kits: {
        home: { slot: 'home', kit: STARS_KITS.home }, away: { slot: 'away', kit: ROYAL_KITS.away },
        homeGk: f.kits.awayGk, awayGk: f.kits.homeGk,
      },
      kickoffAt: Timestamp.fromMillis(Date.now() + 5 * 86400000),
      venue: 'Gomoa Park', note: 'The ground is booked',
    }));
  });

  it('a change cannot move a match into the past or another season', async () => {
    await addFixture(dbAs('fa1'), 'm1');
    const db = dbAs('fa1');
    await assertFails(changeFixture(db, 'm1', { kickoffAt: Timestamp.fromMillis(Date.now() - 3600000) }));
    await assertFails(changeFixture(db, 'm1', { season: '2027-28', competitionId: '2027-28_division-league' }));
    await assertFails(changeFixture(db, 'm1', { createdBy: 'fa2' }));
    await assertFails(changeFixture(dbAs('admin1'), 'm1', { venue: 'Royal Park' }));
  });

  it('postponing needs a reason; the new date can come now or later', async () => {
    await addFixture(dbAs('fa1'), 'm1');
    const db = dbAs('fa1');
    await assertFails(changeFixture(db, 'm1', { status: 'postponed', kickoffAt: null }));
    await assertSucceeds(changeFixture(db, 'm1', { status: 'postponed', kickoffAt: null, note: 'Pitch waterlogged' }));
    // A scheduled match must have a date
    await assertFails(changeFixture(db, 'm1', { status: 'scheduled', kickoffAt: null, note: null }));
    await assertSucceeds(changeFixture(db, 'm1', {
      status: 'scheduled', kickoffAt: Timestamp.fromMillis(Date.now() + 7 * 86400000), note: null,
    }));
  });

  it('a cancelled match keeps its date and can never be changed again', async () => {
    await addFixture(dbAs('fa1'), 'm1');
    const db = dbAs('fa1');
    await assertFails(changeFixture(db, 'm1', { status: 'cancelled' }));
    await assertFails(changeFixture(db, 'm1', {
      status: 'cancelled', note: 'Club withdrew', kickoffAt: Timestamp.fromMillis(Date.now() + 9 * 86400000),
    }));
    await assertSucceeds(changeFixture(db, 'm1', { status: 'cancelled', note: 'Club withdrew' }));
    await assertFails(changeFixture(db, 'm1', { status: 'scheduled', note: null }));
  });

  it('nobody deletes a match', async () => {
    await addFixture(dbAs('fa1'), 'm1');
    await assertFails(deleteDoc(doc(dbAs('fa1'), `${D}/fixtures/m1`)));
  });

  it('a history line is written by the FA, for a match that exists', async () => {
    await addFixture(dbAs('fa1'), 'm1');
    const line = { what: 'Kick-off moved to 4:00 pm', by: 'fa1', byName: 'Ama Boateng', at: serverTimestamp() };
    await assertSucceeds(setDoc(doc(dbAs('fa1'), `${D}/fixtures/m1/history/h2`), line));
    await assertFails(setDoc(doc(dbAs('fa1'), `${D}/fixtures/nope/history/h1`), line));
    await assertFails(setDoc(doc(dbAs('admin1'), `${D}/fixtures/m1/history/h3`),
      { ...line, by: 'admin1' }));
    await assertSucceeds(getDocs(collection(dbAs('admin1'), `${D}/fixtures/m1/history`)));
  });

  it('only the FA writes match notes for a team bell', async () => {
    await assertSucceeds(notify(dbAs('fa1'), 'team-royal_fixturePostponed_royal_2026-11-08',
      { audience: 'team:royal', kind: 'fixturePostponed', teamId: 'royal' }));
    await assertFails(notify(dbAs('admin1'), 'team-stars_fixtureAdded_stars_2026-11-08',
      { audience: 'team:stars', kind: 'fixtureAdded', teamId: 'stars' }));
    await assertFails(notify(dbAs('admin1'), 'fa_fixtureChanged_royal_2026-11-08',
      { audience: 'fa', kind: 'fixtureChanged', teamId: 'royal' }));
  });

  // MT-h: the rest of the league hears of a postponed / cancelled match
  const LONG_ID = '2026-27_juvenile-league_U15_md10_aBcDeFgHiJkLmNoPqRsT_v_uVwXyZ0123456789abcd';

  it("the FA tells every other team of the league, in a batch of its own, with the match's long ID", async () => {
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    for (const [team, kind] of [['royal', 'leaguePostponed'], ['stars', 'leagueCancelled']]) {
      batch.set(doc(db, `${D}/notifications/team-${team}_${kind}_${team}_2026-11-08`), {
        audience: `team:${team}`, kind, teamId: team, teamName: 'x',
        names: arrayUnion('Matchday 4: Apam Youth v Ojobi Rangers is postponed, new date to come. Reason: Waterlogged pitch.'),
        count: increment(1), day: '2026-11-08', updatedAt: serverTimestamp(), targetId: LONG_ID,
      }, { merge: true });
    }
    await assertSucceeds(batch.commit());
  });

  it('a team cannot write a league note, and the match ID has a limit', async () => {
    await assertFails(notify(dbAs('admin1'), 'team-stars_leaguePostponed_stars_2026-11-08',
      { audience: 'team:stars', kind: 'leaguePostponed', teamId: 'stars', targetId: 'm1' }));
    await assertFails(notify(dbAs('admin1'), 'team-royal_leagueCancelled_royal_2026-11-08',
      { audience: 'team:royal', kind: 'leagueCancelled', teamId: 'royal', targetId: 'm1' }));
    await assertFails(notify(dbAs('fa1'), 'team-royal_leaguePostponed_royal_2026-11-08',
      { audience: 'team:royal', kind: 'leaguePostponed', teamId: 'royal', targetId: 'x'.repeat(161) }));
    await assertFails(notify(dbAs('fa1'), 'team-royal_leagueMoved_royal_2026-11-08',
      { audience: 'team:royal', kind: 'leagueMoved', teamId: 'royal', targetId: 'm1' }));
  });
});

describe('Renamed teams in matches (JSc2)', () => {
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await updateDoc(doc(db, `${D}/teams/royal`), { shortName: 'RUF', logoUrl: null, kits: ROYAL_KITS });
      await updateDoc(doc(db, `${D}/teams/stars`), { shortName: 'GST', logoUrl: null, kits: STARS_KITS });
      await setDoc(doc(db, `${D}/teams/colts`), {
        name: 'Apam Colts', shortName: 'APC', logoUrl: null, categories: ['division', 'juvenile'],
        kits: STARS_KITS, juvenileKits: COLTS_JUVENILE_KITS,
      });
      await setDoc(doc(db, `${D}/teams/youth`), {
        name: 'Afransi Youth', shortName: 'AFY', logoUrl: null, categories: ['juvenile'], kits: ROYAL_KITS,
      });
    });
    await addFixture(dbAs('fa1'), 'm1');
  });

  /** The FA renamed a team (rules off, like the approved change). */
  const renameTeam = (id, changes) => testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), `${D}/teams/${id}`), changes);
  });

  const HOME = fixtureData().home;
  const until = () => Timestamp.fromMillis(Date.now() - 60000);

  /** The FA's rename of one match, as the app sends it. */
  const rename = (db, id, changes) => updateDoc(doc(db, `${D}/fixtures/${id}`), {
    ...changes, updatedBy: 'fa1', updatedAt: serverTimestamp(),
  });

  it('after a new club name, the FA renames the match with "Previously"', async () => {
    await renameTeam('royal', { name: 'Royal Stars FC' });
    await assertSucceeds(rename(dbAs('fa1'), 'm1', {
      home: { ...HOME, name: 'Royal Stars FC' },
      previousNames: { royal: { name: 'Royal Unique FC', until: until() } },
    }));
  });

  it('only to the name the team has now, and the old name goes in "Previously"', async () => {
    await renameTeam('royal', { name: 'Royal Stars FC' });
    const db = dbAs('fa1');
    await assertFails(rename(db, 'm1', {
      home: { ...HOME, name: 'Royal Something FC' },
      previousNames: { royal: { name: 'Royal Unique FC', until: until() } },
    }));
    // "Previously" must be the name the match had
    await assertFails(rename(db, 'm1', {
      home: { ...HOME, name: 'Royal Stars FC' },
      previousNames: { royal: { name: 'Gomoa United', until: until() } },
    }));
    // ...for a team in the match
    await assertFails(rename(db, 'm1', {
      home: { ...HOME, name: 'Royal Stars FC' },
      previousNames: { royal: { name: 'Royal Unique FC', until: until() }, colts: { name: 'X', until: until() } },
    }));
  });

  it('a rename changes nothing else, and only the FA does it', async () => {
    await renameTeam('royal', { name: 'Royal Stars FC' });
    const renamed = {
      home: { ...HOME, name: 'Royal Stars FC' },
      previousNames: { royal: { name: 'Royal Unique FC', until: until() } },
    };
    await assertFails(rename(dbAs('fa1'), 'm1', { ...renamed, venue: 'Royal Park' }));
    await assertFails(rename(dbAs('fa1'), 'm1', { ...renamed, home: { ...renamed.home, logoUrl: 'https://x.com/l.png' } }));
    await assertFails(updateDoc(doc(dbAs('admin1'), `${D}/fixtures/m1`), {
      ...renamed, updatedBy: 'admin1', updatedAt: serverTimestamp(),
    }));
  });

  it('a new short name alone changes the crest letters, with no "Previously"', async () => {
    await renameTeam('royal', { shortName: 'RSF' });
    await assertSucceeds(rename(dbAs('fa1'), 'm1', { home: { ...HOME, shortName: 'RSF' } }));
    await assertFails(rename(dbAs('fa1'), 'm1', {
      home: { ...HOME, shortName: 'RSF' },
      previousNames: { royal: { name: 'Royal Unique FC', until: until() } },
    }));
  });

  it('played and cancelled matches are renamed too, even if the kits changed since', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/fixtures/m1`), {
        status: 'cancelled', note: 'Club withdrew', kickoffAt: Timestamp.fromMillis(Date.now() - 86400000),
      });
    });
    await renameTeam('royal', { name: 'Royal Stars FC', kits: { ...ROYAL_KITS, home: { primary: '#000000' } } });
    await assertSucceeds(rename(dbAs('fa1'), 'm1', {
      home: { ...HOME, name: 'Royal Stars FC' },
      previousNames: { royal: { name: 'Royal Unique FC', until: until() } },
    }));
  });

  it('a "B" side follows its club: "Apam Colts B" becomes "Apam Rangers B"', async () => {
    const juvenile = fixtureData({
      competitionId: '2026-27_juvenile-league', category: 'juvenile', ageGroup: 'U15',
      teamIds: ['colts', 'youth'],
      home: { id: 'colts', name: 'Apam Colts B', shortName: 'APC B', logoUrl: null, colour: '#1E5BC6' },
      away: { id: 'youth', name: 'Afransi Youth', shortName: 'AFY', logoUrl: null, colour: '#7A1F2B' },
      kits: {
        home: { slot: 'home', kit: COLTS_JUVENILE_KITS.home },
        away: { slot: 'away', kit: ROYAL_KITS.away },
        homeGk: { slot: 'goalkeeper', kit: COLTS_JUVENILE_KITS.goalkeeper },
        awayGk: { slot: 'goalkeeper', kit: ROYAL_KITS.goalkeeper },
      },
    });
    await addFixture(dbAs('fa1'), 'j1', juvenile);
    await renameTeam('colts', { name: 'Apam Rangers' });
    const db = dbAs('fa1');
    // Not the club's Division name
    await assertFails(rename(db, 'j1', {
      home: { ...juvenile.home, name: 'Apam Rangers' },
      previousNames: { colts: { name: 'Apam Colts B', until: until() } },
    }));
    await assertSucceeds(rename(db, 'j1', {
      home: { ...juvenile.home, name: 'Apam Rangers B' },
      previousNames: { colts: { name: 'Apam Colts B', until: until() } },
    }));
  });

  it('a normal change keeps "Previously" as it is, and a new match has none', async () => {
    await renameTeam('royal', { name: 'Royal Stars FC' });
    await rename(dbAs('fa1'), 'm1', {
      home: { ...HOME, name: 'Royal Stars FC' },
      previousNames: { royal: { name: 'Royal Unique FC', until: until() } },
    });
    const db = dbAs('fa1');
    await assertSucceeds(changeFixture(db, 'm1', { venue: 'Gomoa Park' }));
    await assertFails(changeFixture(db, 'm1', { previousNames: {} }));
    await assertFails(addFixture(db, 'm2', fixtureData({
      home: { ...HOME, name: 'Royal Stars FC' },
      previousNames: { royal: { name: 'Royal Unique FC', until: until() } },
    })));
  });
});

describe('Fixtures: a team changes its kit after the match is made (3.0a)', () => {
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await updateDoc(doc(db, `${D}/teams/royal`), { shortName: 'RUF', logoUrl: null, kits: ROYAL_KITS });
      await updateDoc(doc(db, `${D}/teams/stars`), { shortName: 'GST', logoUrl: null, kits: STARS_KITS });
    });
  });

  it('the old copy is refused; the app sends a fresh copy with the change', async () => {
    await addFixture(dbAs('fa1'), 'm1');
    const newHome = { primary: '#1E5BC6' };
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/teams/royal`),
        { kits: { ...ROYAL_KITS, home: newHome } });
    });
    const db = dbAs('fa1');
    await assertFails(changeFixture(db, 'm1', { status: 'postponed', kickoffAt: null, note: 'Rain' }));
    await assertSucceeds(changeFixture(db, 'm1', {
      status: 'postponed', kickoffAt: null, note: 'Rain',
      kits: { ...fixtureData().kits, home: { slot: 'home', kit: newHome } },
    }));
  });
});

// ---------- Season drafts (3.0b) ----------

function draftData(changes = {}) {
  return {
    season: '2026-27',
    competitionId: '2026-27_division-league',
    category: 'division',
    settings: { homeAndAway: true, sundayToo: true, firstDay: Timestamp.now() },
    teamIds: ['royal', 'stars'],
    matches: [{ round: 1, homeId: 'royal', awayId: 'stars', kickoffAt: Timestamp.now(), venue: 'Apam Park' }],
    updatedBy: 'fa1',
    updatedAt: serverTimestamp(),
    ...changes,
  };
}

describe('Season drafts (3.0b)', () => {
  it('the FA saves, reads and deletes a draft', async () => {
    const ref = doc(dbAs('fa1'), `${D}/fixtureDrafts/2026-27_division-league`);
    await assertSucceeds(setDoc(ref, draftData()));
    await assertSucceeds(getDoc(ref));
    await assertSucceeds(setDoc(ref, draftData({ teamIds: ['royal', 'stars', 'colts'] })));
    await assertSucceeds(deleteDoc(ref));
  });

  it('teams cannot see or write a draft', async () => {
    await setDoc(doc(dbAs('fa1'), `${D}/fixtureDrafts/d1`), draftData());
    await assertFails(getDoc(doc(dbAs('admin1'), `${D}/fixtureDrafts/d1`)));
    await assertFails(setDoc(doc(dbAs('admin1'), `${D}/fixtureDrafts/d2`), draftData({ updatedBy: 'admin1' })));
    await assertFails(deleteDoc(doc(dbAs('admin1'), `${D}/fixtureDrafts/d1`)));
  });

  it('a draft must name its league and keep to the size limit', async () => {
    const ref = doc(dbAs('fa1'), `${D}/fixtureDrafts/d1`);
    await assertFails(setDoc(ref, draftData({ competitionId: '2026-27_juvenile-league' })));
    await assertFails(setDoc(ref, draftData({ extra: true })));
    await assertFails(setDoc(ref, draftData({ teamIds: Array.from({ length: 41 }, (_, i) => `t${i}`) })));
  });
});

// ---------- Cups and galas (3.0c1) ----------

/** A valid cup. Pass changes to make a gala or a broken one. */
function cupData(changes = {}) {
  return {
    season: '2026-27',
    kind: 'cup',
    name: 'GEDFA Cup 2026/27',
    category: 'division',
    entries: [
      { teamId: 'royal', category: 'division' },
      { teamId: 'stars', category: 'division' },
    ],
    format: 'knockout',
    legs: 2,
    level: 'penalties',
    bracketFrom: 8,
    seeded: false,
    stage: 'notDrawn',
    createdBy: 'fa1',
    createdAt: serverTimestamp(),
    updatedBy: 'fa1',
    updatedAt: serverTimestamp(),
    ...changes,
  };
}

function galaData(changes = {}) {
  return cupData({
    kind: 'gala',
    name: 'GEDFA Gala 2026',
    legs: 1,
    bracketFrom: 0,
    gala: {
      ground: 'Apam Park',
      firstDay: Timestamp.fromDate(new Date(Date.UTC(2026, 7, 29))),
      lastDay: Timestamp.fromDate(new Date(Date.UTC(2026, 7, 30))),
      kickoffHour: 9,
      kickoffMinute: 0,
      gapMinutes: 90,
    },
    ...changes,
  });
}

describe('Cups and galas (3.0c1)', () => {
  it('the FA makes a cup, a gala, a juvenile cup and an open cup; everyone with a role reads them', async () => {
    await assertSucceeds(setDoc(doc(dbAs('fa1'), `${D}/cups/c1`), cupData()));
    await assertSucceeds(setDoc(doc(dbAs('fa1'), `${D}/cups/g1`), galaData()));
    await assertSucceeds(setDoc(doc(dbAs('fa1'), `${D}/cups/j1`), cupData({ category: 'juvenile', ageGroup: 'U15', legs: 1, level: 'replay' })));
    await assertSucceeds(setDoc(doc(dbAs('fa1'), `${D}/cups/o1`), cupData({
      category: 'open',
      ageGroup: 'U17',
      entries: [{ teamId: 'royal', category: 'division' }, { teamId: 'royal', category: 'juvenile' }],
    })));
    await assertSucceeds(getDoc(doc(dbAs('admin1'), `${D}/cups/c1`)));
    await assertSucceeds(getDoc(doc(dbAs('ref1'), `${D}/cups/g1`)));
    await assertFails(getDoc(doc(dbAs('newbie'), `${D}/cups/c1`)));
  });

  it('only the FA makes one', async () => {
    await assertFails(setDoc(doc(dbAs('admin1'), `${D}/cups/c2`), cupData({ createdBy: 'admin1', updatedBy: 'admin1' })));
  });

  it('a cup must keep GEDFA\'s rules', async () => {
    const ref = doc(dbAs('fa1'), `${D}/cups/c1`);
    // A replay only with one-match rounds
    await assertFails(setDoc(ref, cupData({ level: 'replay' })));
    // Juvenile and open need an age group; Division has none
    await assertFails(setDoc(ref, cupData({ category: 'juvenile' })));
    await assertFails(setDoc(ref, cupData({ ageGroup: 'U17' })));
    await assertFails(setDoc(ref, cupData({ category: 'open', ageGroup: 'U19' })));
    // 2 to 64 sides
    await assertFails(setDoc(ref, cupData({ entries: [{ teamId: 'royal', category: 'division' }] })));
    await assertFails(setDoc(ref, cupData({ entries: Array.from({ length: 65 }, (_, i) => ({ teamId: `t${i}`, category: 'division' })) })));
    // It starts not drawn; a name; nothing extra; a cup has no gala part
    await assertFails(setDoc(ref, cupData({ stage: 'drawn' })));
    await assertFails(setDoc(ref, cupData({ name: 'GC' })));
    await assertFails(setDoc(ref, cupData({ extra: true })));
    await assertFails(setDoc(ref, cupData({ bracketFrom: 6 })));
    await assertFails(setDoc(ref, cupData({ gala: galaData().gala })));
  });

  it('a gala is one match per tie, at one ground, on days in order', async () => {
    const ref = doc(dbAs('fa1'), `${D}/cups/g1`);
    await assertFails(setDoc(ref, galaData({ legs: 2 })));
    await assertFails(setDoc(ref, galaData({ format: 'groups' })));
    await assertFails(setDoc(ref, galaData({ seeded: true })));
    await assertFails(setDoc(ref, without(galaData(), 'gala')));
    await assertFails(setDoc(ref, galaData({ gala: { ...galaData().gala, ground: '' } })));
    await assertFails(setDoc(ref, galaData({
      gala: { ...galaData().gala, lastDay: Timestamp.fromDate(new Date(Date.UTC(2026, 7, 28))) },
    })));
    await assertFails(setDoc(ref, galaData({ gala: { ...galaData().gala, gapMinutes: 10 } })));
  });
});

// ---------- A cup's page: change, delete, history (3.0c1b) ----------

/** A history line, as the app writes it. */
function cupLine(changes = {}) {
  return { text: 'Cup made', by: 'fa1', byName: 'Kofi Mensah', at: serverTimestamp(), ...changes };
}

describe('Cups: change, delete and history (3.0c1b)', () => {
  beforeEach(async () => {
    // A cup not drawn yet, and one drawn (made by fa1 yesterday)
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const made = Timestamp.fromDate(new Date(Date.now() - 86400000));
      const db = context.firestore();
      await setDoc(doc(db, `${D}/cups/c1`), cupData({ createdAt: made, updatedAt: made }));
      await setDoc(doc(db, `${D}/cups/c1/history/h1`), cupLine({ at: made }));
      await setDoc(doc(db, `${D}/cups/d1`), cupData({ stage: 'drawn', createdAt: made, updatedAt: made }));
    });
  });

  it('the FA makes a cup with its first history line in one batch', async () => {
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    batch.set(doc(db, `${D}/cups/c9`), cupData());
    batch.set(doc(db, `${D}/cups/c9/history/h1`), cupLine());
    await assertSucceeds(batch.commit());
  });

  it('the FA changes a cup before the draw, with a history line; everyone with a role reads the history', async () => {
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/cups/c1`), { legs: 1, level: 'replay', updatedBy: 'fa1', updatedAt: serverTimestamp() });
    batch.set(doc(db, `${D}/cups/c1/history/h2`), cupLine({ text: 'Each round: home and away → one match' }));
    await assertSucceeds(batch.commit());
    // A cup made a gala: the gala part comes in
    await assertSucceeds(updateDoc(doc(db, `${D}/cups/c1`), {
      kind: 'gala', legs: 1, level: 'penalties', bracketFrom: 0, gala: galaData().gala, updatedBy: 'fa1', updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(getDocs(collection(dbAs('admin1'), `${D}/cups/c1/history`)));
    await assertFails(getDocs(collection(dbAs('newbie'), `${D}/cups/c1/history`)));
  });

  it("nobody else changes a cup, and not after the draw, nor who made it, its season or GEDFA's rules", async () => {
    const ref = (as, id = 'c1') => doc(dbAs(as), `${D}/cups/${id}`);
    const stamp = { updatedBy: 'fa1', updatedAt: serverTimestamp() };
    await assertFails(updateDoc(ref('admin1'), { name: 'Royal Cup', updatedBy: 'admin1', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref('fa1', 'd1'), { name: 'GEDFA Cup', ...stamp }));
    await assertFails(updateDoc(ref('fa1'), { stage: 'drawn', ...stamp }));
    await assertFails(updateDoc(ref('fa1'), { createdBy: 'fa2', ...stamp }));
    await assertFails(updateDoc(ref('fa1'), { createdAt: serverTimestamp(), ...stamp }));
    await assertFails(updateDoc(ref('fa1'), { season: '2027-28', ...stamp }));
    await assertFails(updateDoc(ref('fa1'), { level: 'replay', ...stamp }));
    await assertFails(updateDoc(ref('fa1'), { name: 'GEDFA Cup' }));
  });

  it('the FA deletes a cup with its history, even after the draw; nobody else does', async () => {
    await assertFails(deleteDoc(doc(dbAs('admin1'), `${D}/cups/c1`)));
    await assertFails(deleteDoc(doc(dbAs('admin1'), `${D}/cups/c1/history/h1`)));
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    batch.delete(doc(db, `${D}/cups/c1/history/h1`));
    batch.delete(doc(db, `${D}/cups/c1`));
    await assertSucceeds(batch.commit());
    await assertSucceeds(deleteDoc(doc(db, `${D}/cups/d1`)));
  });

  it("a history line is the FA's own, now, for a cup that is there, and never changed", async () => {
    const line = (as, cup = 'c1') => doc(dbAs(as), `${D}/cups/${cup}/history/h9`);
    await assertSucceeds(setDoc(line('fa1'), cupLine({ text: 'Seeding: off → on' })));
    await assertFails(setDoc(line('admin1'), cupLine({ by: 'admin1' })));
    await assertFails(setDoc(line('fa1'), cupLine({ by: 'fa2' })));
    await assertFails(setDoc(line('fa1'), cupLine({ at: Timestamp.fromDate(new Date(2026, 0, 1)) })));
    await assertFails(setDoc(line('fa1'), cupLine({ text: 'ok' })));
    await assertFails(setDoc(line('fa1'), cupLine({ extra: true })));
    await assertFails(setDoc(line('fa1', 'nope'), cupLine()));
    await assertFails(updateDoc(doc(dbAs('fa1'), `${D}/cups/c1/history/h1`), { text: 'Cup made twice' }));
  });
});

describe('Postpone a league or a Gala (3.0c1c)', () => {
  const DAY = 86400000;
  const later = (days) => Timestamp.fromMillis(Date.now() + days * DAY);
  const teamNote = (team) => ({
    audience: `team:${team}`, kind: 'fixturePostponed', teamId: team, teamName: 'x',
    names: arrayUnion('Division League postponed 2 weeks: v Someone (Matchday 4) now Sat 19 Dec, 3:00 pm.'),
    count: increment(1), day: '2026-11-08', updatedAt: serverTimestamp(),
  });

  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await updateDoc(doc(db, `${D}/teams/royal`), { shortName: 'RUF', logoUrl: null, kits: ROYAL_KITS });
      await updateDoc(doc(db, `${D}/teams/stars`), { shortName: 'GST', logoUrl: null, kits: STARS_KITS });
      await setDoc(doc(db, `${D}/fixtures/m1`), fixtureData({ kickoffAt: later(3) }));
      await setDoc(doc(db, `${D}/fixtures/m2`), fixtureData({ round: 5, kickoffAt: later(10) }));
      await setDoc(doc(db, `${D}/fixtures/off`), fixtureData({ status: 'cancelled', note: 'Club withdrew' }));
      await setDoc(doc(db, `${D}/cups/g1`), galaData());
    });
  });

  it('the FA moves league matches 2 weeks later, each with a history line, then tells each team', async () => {
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    for (const [id, days] of [['m1', 3], ['m2', 10]]) {
      batch.update(doc(db, `${D}/fixtures/${id}`), {
        kickoffAt: later(days + 14), note: "The FA's congress", updatedBy: 'fa1', updatedAt: serverTimestamp(),
      });
      batch.set(doc(db, `${D}/fixtures/${id}/history/p1`), {
        what: 'Division League postponed: Sat 5 Dec, 3:00 pm → Sat 19 Dec, 3:00 pm',
        reason: "The FA's congress", by: 'fa1', byName: 'Kofi Mensah', at: serverTimestamp(),
      });
    }
    await assertSucceeds(batch.commit());
    const notes = writeBatch(db);
    for (const team of ['royal', 'stars']) {
      notes.set(doc(db, `${D}/notifications/team-${team}_fixturePostponed_${team}_2026-11-08`), teamNote(team), { merge: true });
    }
    await assertSucceeds(notes.commit());
  });

  it('a moved match stays in the future and in its league; a cancelled one never moves; only the FA moves them', async () => {
    const db = dbAs('fa1');
    await assertFails(changeFixture(db, 'm1', { kickoffAt: Timestamp.fromMillis(Date.now() - DAY) }));
    await assertFails(changeFixture(db, 'm1', { kickoffAt: later(17), competitionId: '2026-27_juvenile-league' }));
    await assertFails(changeFixture(db, 'off', { kickoffAt: later(14), note: "The FA's congress" }));
    await assertFails(updateDoc(doc(dbAs('admin1'), `${D}/fixtures/m1`), {
      kickoffAt: later(17), updatedBy: 'admin1', updatedAt: serverTimestamp(),
    }));
    await assertFails(setDoc(doc(dbAs('admin1'), `${D}/notifications/team-stars_fixturePostponed_stars_2026-11-08`),
      teamNote('stars'), { merge: true }));
  });

  it("the FA postpones a Gala before the draw: new days, a history line and every club's note in one batch", async () => {
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/cups/g1`), {
      gala: galaData({
        gala: {
          ...galaData().gala,
          firstDay: Timestamp.fromDate(new Date(Date.UTC(2026, 8, 26))),
          lastDay: Timestamp.fromDate(new Date(Date.UTC(2026, 8, 27))),
        },
      }).gala,
      updatedBy: 'fa1', updatedAt: serverTimestamp(),
    });
    batch.set(doc(db, `${D}/cups/g1/history/p1`), cupLine({
      text: 'Postponed 4 weeks: Sat 29 Aug – Sun 30 Aug → Sat 26 Sep – Sun 27 Sep. The ground is being repaired.',
    }));
    for (const team of ['royal', 'stars']) {
      batch.set(doc(db, `${D}/notifications/team-${team}_fixturePostponed_${team}_2026-11-08`), teamNote(team), { merge: true });
    }
    await assertSucceeds(batch.commit());
  });

  it("nobody else postpones a Gala, and its new days must make sense", async () => {
    const days = (first, last) => ({
      gala: {
        ...galaData().gala,
        firstDay: Timestamp.fromDate(new Date(Date.UTC(2026, 8, first))),
        lastDay: Timestamp.fromDate(new Date(Date.UTC(2026, 8, last))),
      },
    });
    await assertFails(updateDoc(doc(dbAs('admin1'), `${D}/cups/g1`), {
      ...days(26, 27), updatedBy: 'admin1', updatedAt: serverTimestamp(),
    }));
    // The last day before the first
    await assertFails(updateDoc(doc(dbAs('fa1'), `${D}/cups/g1`), {
      ...days(27, 26), updatedBy: 'fa1', updatedAt: serverTimestamp(),
    }));
    // Without who and when
    await assertFails(updateDoc(doc(dbAs('fa1'), `${D}/cups/g1`), days(26, 27)));
  });
});

describe('Finish a stopped postpone: postponeJobs (3.0c1d)', () => {
  const DAY = 86400000;
  const later = (days) => Timestamp.fromMillis(Date.now() + days * DAY);
  const JOB = `${D}/postponeJobs/2026-27_division-league`;
  const jobData = (changes = {}) => ({
    season: '2026-27',
    competitionId: '2026-27_division-league',
    category: 'division',
    name: 'Division League',
    days: 14,
    reason: "The FA's congress",
    moves: [
      { id: 'm1', from: later(3), to: later(17) },
      { id: 'm2', from: later(10), to: later(24) },
    ],
    done: [],
    byName: 'Kofi Mensah',
    startedBy: 'fa1',
    startedAt: serverTimestamp(),
    updatedBy: 'fa1',
    updatedAt: serverTimestamp(),
    ...changes,
  });
  const tick = (db, ids, changes = {}) => updateDoc(doc(db, JOB), {
    done: arrayUnion(...ids), updatedBy: 'fa1', updatedAt: serverTimestamp(), ...changes,
  });

  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await updateDoc(doc(db, `${D}/teams/royal`), { shortName: 'RUF', logoUrl: null, kits: ROYAL_KITS });
      await updateDoc(doc(db, `${D}/teams/stars`), { shortName: 'GST', logoUrl: null, kits: STARS_KITS });
      await setDoc(doc(db, `${D}/fixtures/m1`), fixtureData({ kickoffAt: later(3) }));
      await setDoc(doc(db, `${D}/fixtures/m2`), fixtureData({ round: 5, kickoffAt: later(10) }));
    });
  });

  it('the FA saves the job before anything moves; only the FA reads it', async () => {
    await assertFails(setDoc(doc(dbAs('admin1'), JOB), jobData({ startedBy: 'admin1', updatedBy: 'admin1' })));
    await assertSucceeds(setDoc(doc(dbAs('fa1'), JOB), jobData()));
    await assertSucceeds(getDoc(doc(dbAs('fa1'), JOB)));
    await assertSucceeds(getDocs(query(collection(dbAs('fa1'), `${D}/postponeJobs`), where('season', '==', '2026-27'))));
    await assertFails(getDoc(doc(dbAs('admin1'), JOB)));
  });

  it('a league has one job at a time, and a job must fit its league', async () => {
    const db = dbAs('fa1');
    await assertFails(setDoc(doc(db, `${D}/postponeJobs/2026-27_juvenile-league`), jobData()));
    await assertFails(setDoc(doc(db, JOB), jobData({ done: ['m1'] })));
    await assertFails(setDoc(doc(db, JOB), jobData({ days: 0 })));
    await assertFails(setDoc(doc(db, JOB), jobData({ reason: 'ok' })));
    await assertFails(setDoc(doc(db, JOB), jobData({ moves: [] })));
    await assertFails(setDoc(doc(db, JOB), jobData({ startedBy: 'fa2' })));
    await assertFails(setDoc(doc(db, JOB), jobData({ extra: true })));
    await assertSucceeds(setDoc(doc(db, JOB), jobData()));
    // A second postpone of the same league while this one is there
    await assertFails(setDoc(doc(db, JOB), jobData({ days: 7 })));
  });

  it('each batch moves matches and ticks them off; ticks only grow and nothing else changes', async () => {
    const db = dbAs('fa1');
    await setDoc(doc(db, JOB), jobData());
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/fixtures/m1`), {
      kickoffAt: later(17), note: "The FA's congress", updatedBy: 'fa1', updatedAt: serverTimestamp(),
    });
    batch.set(doc(db, `${D}/fixtures/m1/history/p1`), {
      what: 'Division League postponed: Sat 5 Dec, 3:00 pm → Sat 19 Dec, 3:00 pm',
      reason: "The FA's congress", by: 'fa1', byName: 'Kofi Mensah', at: serverTimestamp(),
    });
    batch.update(doc(db, JOB), { done: arrayUnion('m1'), updatedBy: 'fa1', updatedAt: serverTimestamp() });
    await assertSucceeds(batch.commit());
    await assertFails(tick(db, ['m2'], { days: 7 }));
    await assertFails(tick(db, ['m2'], { reason: 'Something else' }));
    await assertFails(updateDoc(doc(db, JOB), { done: [], updatedBy: 'fa1', updatedAt: serverTimestamp() }));
    await assertFails(tick(db, ['m2', 'x1']));
    await assertFails(tick(dbAs('admin1'), ['m2'], { updatedBy: 'admin1' }));
    await assertSucceeds(tick(db, ['m2']));
  });

  it('the FA removes the finished job with the last notes; nobody else does', async () => {
    const db = dbAs('fa1');
    await setDoc(doc(db, JOB), jobData());
    await assertFails(deleteDoc(doc(dbAs('admin1'), JOB)));
    const batch = writeBatch(db);
    batch.set(doc(db, `${D}/notifications/team-royal_fixturePostponed_royal_2026-11-09`), {
      audience: 'team:royal', kind: 'fixturePostponed', teamId: 'royal', teamName: 'x',
      names: arrayUnion('Division League postponed 2 weeks: v Gomoa Stars (Matchday 4) now Sat 19 Dec, 3:00 pm.'),
      count: increment(1), day: '2026-11-09', updatedAt: serverTimestamp(),
    }, { merge: true });
    batch.delete(doc(db, JOB));
    await assertSucceeds(batch.commit());
  });
});

// ---------- Squad lists (3.1a1) ----------

describe('Squad lists (3.1a1)', () => {
  const list = (db, id = 'royal_division') => doc(db, `${D}/squads/${id}`);
  /** royal_division already holds p1 (approved), with the rules off. */
  async function seedList(players = { p1: true }) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(list(context.firestore()), {
        teamId: 'royal', group: 'division', players, changed: 'p1', updatedAt: Timestamp.now(),
      });
    });
  }
  /** The team edits approved p1's name: p1 goes back to pending. */
  function sendBackP1(db, { removeFromList = true } = {}) {
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/players/p1`), {
      fullName: 'Kwame Asante Jnr', fullNameLower: 'kwame asante jnr',
      status: 'pending', updatedAt: serverTimestamp(),
    });
    if (removeFromList) {
      batch.update(list(db), {
        'players.p1': deleteField(), changed: 'p1', updatedAt: serverTimestamp(),
      });
    }
    return batch.commit();
  }

  it('approving a player puts them on the squad list', async () => {
    await seedCounter(2);
    await assertSucceeds(approvePlayer(dbAs('fa1'), 'p3', { code: `GE${YY}-0002`, next: 3 }));
    const snap = await getDoc(list(dbAs('admin1')));
    assert(snap.data().players.p3 === true);
  });

  it('an approval without the squad list is refused', async () => {
    await seedCounter(2);
    await assertFails(approvePlayer(dbAs('fa1'), 'p3', { code: `GE${YY}-0002`, next: 3, squad: null }));
  });

  it("the player can't go on another team's list or the wrong competition", async () => {
    await seedCounter(2);
    await assertFails(approvePlayer(dbAs('fa1'), 'p3', { code: `GE${YY}-0002`, next: 3, squad: 'stars_division' }));
    await assertFails(approvePlayer(dbAs('fa1'), 'p3', { code: `GE${YY}-0002`, next: 3, squad: 'royal_U17' }));
  });

  it('the FA can add a player approved before (repairing the list)', async () => {
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    addToSquad(batch, db, 'royal_division', 'p1');
    await assertSucceeds(batch.commit());
  });

  it('a pending player cannot be put on the list', async () => {
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    addToSquad(batch, db, 'royal_division', 'p3');
    await assertFails(batch.commit());
  });

  it('only one player per write, and the write names them', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/players/p3`), { status: 'approved' });
    });
    await assertFails(setDoc(list(dbAs('fa1')), {
      teamId: 'royal', group: 'division', players: { p1: true, p3: true }, changed: 'p1', updatedAt: serverTimestamp(),
    }));
    await assertFails(setDoc(list(dbAs('fa1')), {
      teamId: 'royal', group: 'division', players: { p1: true }, changed: 'p3', updatedAt: serverTimestamp(),
    }));
  });

  it('a team admin cannot add a player to their own list', async () => {
    const db = dbAs('admin1');
    const batch = writeBatch(db);
    addToSquad(batch, db, 'royal_division', 'p1');
    await assertFails(batch.commit());
  });

  it('the team reads its own list; another team cannot', async () => {
    await seedList();
    await assertSucceeds(getDoc(list(dbAs('admin1'))));
    await assertFails(getDoc(list(dbAs('admin2'))));
    await assertFails(getDoc(list(dbAs('newbie'))));
  });

  it('a team may look for a list that does not exist yet', async () => {
    await assertSucceeds(getDoc(list(dbAs('admin1'), 'royal_U15')));
  });

  it('an approved player sent back to pending leaves the list in the same batch', async () => {
    await seedList();
    await assertSucceeds(sendBackP1(dbAs('admin1')));
  });

  it('sending a listed player back to pending without taking them off is refused', async () => {
    await seedList();
    await assertFails(sendBackP1(dbAs('admin1'), { removeFromList: false }));
  });

  it('a team cannot take an approved player off the list', async () => {
    await seedList();
    await assertFails(updateDoc(list(dbAs('admin1')), {
      'players.p1': deleteField(), changed: 'p1', updatedAt: serverTimestamp(),
    }));
  });

  it("another team cannot touch the team's list", async () => {
    await seedList();
    const db = dbAs('admin2');
    await assertFails(updateDoc(list(db), {
      'players.p1': deleteField(), changed: 'p1', updatedAt: serverTimestamp(),
    }));
  });

  it('a child passed at screening goes on the list of the age group they end in', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teams/royal`),
        { name: 'Royal Unique FC', categories: ['division', 'juvenile'] });
    });
    await seedDay('day1', 1);
    await addPlayer(dbAs('admin1'), 'j1', juvenileData()); // U13, #9
    await assertFails(passJuvenile(dbAs('fa1'), 'j1', {
      code: `GJ${YY}-0001`, next: 2, group: 'U15', squad: 'royal_U13',
    }));
    await assertFails(passJuvenile(dbAs('fa1'), 'j1', { code: `GJ${YY}-0001`, next: 2, squad: null }));
    await assertSucceeds(passJuvenile(dbAs('fa1'), 'j1', {
      code: `GJ${YY}-0001`, next: 2, group: 'U15',
    }));
  });
});

// ---------- Juveniles in the Division (3.1d1) ----------

describe('Player photos for the face check (3.6a)', () => {
  const ref = (db, id = 'p1') => doc(db, `${D}/playerPhotos/${id}`);
  const copy = (changes = {}) => ({
    teamId: 'royal',
    photoUrl: 'https://example.com/photo-1.jpg',
    thumbUrl: 'https://example.com/thumb-1.jpg',
    updatedAt: serverTimestamp(),
    ...changes,
  });

  it("the FA copies an approved player's own photo links", async () => {
    await assertSucceeds(setDoc(ref(dbAs('fa1')), copy()));
  });

  it("the copy can't hold another photo, team or extra field", async () => {
    const db = dbAs('fa1');
    await assertFails(setDoc(ref(db), copy({ photoUrl: 'https://example.com/someone-else.jpg' })));
    await assertFails(setDoc(ref(db), copy({ thumbUrl: 'https://example.com/someone-else.jpg' })));
    await assertFails(setDoc(ref(db), copy({ teamId: 'stars' })));
    await assertFails(setDoc(ref(db), copy({ note: 'x' })));
    await assertFails(setDoc(ref(db), without(copy(), 'thumbUrl')));
  });

  it('a pending player has no copy yet', async () => {
    await assertFails(setDoc(ref(dbAs('fa1'), 'p3'), copy()));
  });

  it('approving a player copies the photo in the same write', async () => {
    await seedCounter(2);
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    addToSquad(batch, db, 'royal_division', 'p3');
    batch.update(doc(db, `${D}/players/p3`), {
      status: 'approved', playerCode: `GE${YY}-0002`, approvedAt: serverTimestamp(),
      approvedBy: 'fa1', rejectionReason: null, changes: deleteField(), updatedAt: serverTimestamp(),
    });
    batch.update(doc(db, COUNTER), { next: 3 });
    batch.set(ref(db, 'p3'), copy());
    await assertSucceeds(batch.commit());
  });

  it("a club can't write or read the copies", async () => {
    await assertFails(setDoc(ref(dbAs('admin1')), copy()));
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(ref(context.firestore()), { ...copy(), updatedAt: Timestamp.now() });
    });
    await assertFails(getDoc(ref(dbAs('admin1'))));
    await assertFails(getDoc(ref(dbAs('newbie'))));
  });

  it('the FA and referees read them; a referee writes nothing', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(ref(context.firestore()), { ...copy(), updatedAt: Timestamp.now() });
    });
    await assertSucceeds(getDoc(ref(dbAs('fa1'))));
    await assertSucceeds(getDoc(ref(dbAs('ref1'))));
    await assertFails(setDoc(ref(dbAs('ref1')), copy()));
  });
});

describe('The group photo when a face does not match (4d7)', () => {
  const ASK = 'f1_royal';
  const ask = (db, id = ASK) => doc(db, `${D}/groupPhotos/${id}`);
  const URL = 'https://firebasestorage.googleapis.com/v0/b/x/o/districts%2Fgomoa-east%2FgroupPhotos%2Ff1_royal%2Fa-1.jpg?token=1';

  /** f1 kicks off in 30 minutes; ref2 is its commissioner, royal has p1 and p3. */
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, `${D}/users/ref2`), { role: 'referee', name: 'Esi Owusu' });
      await setDoc(doc(db, `${D}/fixtures/f1`), fixtureData({ kickoffAt: Timestamp.fromMillis(Date.now() + 30 * 60000) }));
      await setDoc(doc(db, `${D}/fixtureOfficials/f1`), {
        fixtureId: 'f1', season: '2026-27',
        officials: { referee: { uid: 'ref1', name: 'Ebo Quaye' }, commissioner: { uid: 'ref2', name: 'Esi Owusu' } },
        officialIds: ['ref1', 'ref2'], updatedBy: 'fa1', updatedAt: Timestamp.now(),
      });
      await setDoc(doc(db, `${D}/teamSheets/f1_royal`), {
        fixtureId: 'f1', teamId: 'royal', starters: ['p1'], bench: ['p3'], savedBy: 'admin1', savedAt: Timestamp.now(),
      });
    });
  });

  /** What the app writes: the check, the FA's note and the request. */
  function record(db, { player = 'p1', result = 'mismatch', by = 'ref2', withCheck = true, change = {}, asked = {}, id = ASK } = {}) {
    const batch = writeBatch(db);
    const wrong = result === 'mismatch';
    if (withCheck) {
      batch.set(doc(db, `${D}/playerChecks/f1`), {
        fixtureId: 'f1',
        results: { [player]: { result, teamId: 'royal', at: serverTimestamp(), note: wrong ? 'Looks older' : deleteField() } },
        changed: player, by, byName: 'Esi Owusu', updatedAt: serverTimestamp(),
      }, { merge: true });
    }
    if (withCheck && wrong) {
      batch.set(doc(db, `${D}/notifications/fa_playerMismatch_all_2027-01-09`), {
        audience: 'fa', kind: 'playerMismatch', teamId: '', teamName: 'Esi Owusu', targetId: 'f1',
        names: arrayUnion('#9 Nana'), count: increment(1), day: '2027-01-09', updatedAt: serverTimestamp(),
      }, { merge: true });
    }
    batch.set(ask(db, id), {
      fixtureId: 'f1', teamId: 'royal', season: '2026-27', commissionerId: by, commissionerName: 'Esi Owusu',
      players: { [player]: wrong ? { name: 'Nana Agyei', number: 9, code: 'GE26-0001', at: serverTimestamp(), ...asked } : deleteField() },
      updatedAt: serverTimestamp(), ...change,
    }, { merge: true });
    return batch.commit();
  }

  function send(db, uid, { photoId = '1', players = ['p1'], both = true, photo = {}, change = {} } = {}) {
    const batch = writeBatch(db);
    batch.set(doc(ask(db), 'photos', photoId), {
      url: URL, playerIds: players, by: uid, byName: 'Esi Owusu', side: uid === 'ref2' ? 'commissioner' : 'team',
      takenAt: Timestamp.now(), gallery: false, sentAt: serverTimestamp(), ...photo,
    });
    if (both) {
      batch.update(ask(db), {
        sent: arrayUnion(...players), sentAt: serverTimestamp(), lastPhoto: photoId, updatedAt: serverTimestamp(), ...change,
      });
    }
    return batch.commit();
  }

  it("a mismatch asks for it, with the check and the FA's note; another answer takes the player out", async () => {
    const db = dbAs('ref2');
    await assertSucceeds(record(db));
    await assertSucceeds(record(db, { player: 'p3' }));
    await assertSucceeds(record(db, { player: 'p1', result: 'match' }));
    const left = (await getDoc(ask(db))).data().players;
    assert.deepEqual(Object.keys(left), ['p3']);
    // A first answer that isn't a mismatch may leave an empty request
    await clearAsk();
    await assertSucceeds(record(db, { player: 'p1', result: 'absent' }));
  });
  async function clearAsk() {
    await testEnv.withSecurityRulesDisabled(async (c) => deleteDoc(ask(c.firestore())));
  }

  it('never without that check, nor with other players, names or teams', async () => {
    const db = dbAs('ref2');
    await assertFails(record(db, { withCheck: false }));
    await assertFails(record(db, { asked: { note: 'Looks older' } }));
    await assertFails(record(db, { asked: { name: '' } }));
    await assertFails(record(db, { change: { teamId: 'stars' } }));
    await assertFails(record(db, { change: { teamId: 'stars' }, id: 'f1_stars' }));
    await assertFails(record(db, { change: { season: '2025-26' } }));
    await assertFails(record(db, { change: { sent: ['p1'] } }));
    await assertFails(record(db, { change: { commissionerId: 'ref1' } }));
    await assertFails(record(dbAs('ref1'), { by: 'ref1' }));
    await assertFails(record(dbAs('fa1'), { by: 'fa1' }));
  });

  it("the FA, that commissioner and that club read it; not the other club or the referee", async () => {
    await assertSucceeds(record(dbAs('ref2')));
    for (const uid of ['fa1', 'ref2', 'admin1']) await assertSucceeds(getDoc(ask(dbAs(uid))));
    for (const uid of ['admin2', 'ref1', 'newbie']) await assertFails(getDoc(ask(dbAs(uid))));
    const list = (uid, ...by) => getDocs(query(collection(dbAs(uid), `${D}/groupPhotos`), where('season', '==', '2026-27'), ...by));
    await assertSucceeds(list('fa1'));
    await assertSucceeds(list('ref2', where('commissionerId', '==', 'ref2')));
    await assertSucceeds(list('admin1', where('teamId', '==', 'royal')));
    await assertFails(list('admin2', where('teamId', '==', 'royal')));
    await assertFails(list('admin1'));
  });

  it('the commissioner sends a photo, and so does the club', async () => {
    await assertSucceeds(record(dbAs('ref2')));
    await assertSucceeds(send(dbAs('ref2'), 'ref2'));
    await assertSucceeds(send(dbAs('admin1'), 'admin1', { photoId: '2' }));
    assert.deepEqual((await getDoc(ask(dbAs('fa1')))).data().sent, ['p1']);
    // Sent ones stay when the commissioner checks on
    await assertSucceeds(record(dbAs('ref2'), { player: 'p3' }));
    await assertFails(send(dbAs('ref2'), 'ref2')); // that ID is taken
  });

  it('nobody else sends; the photo and the request go together', async () => {
    await assertSucceeds(record(dbAs('ref2')));
    for (const uid of ['admin2', 'ref1', 'fa1']) await assertFails(send(dbAs(uid), uid));
    const db = dbAs('admin1');
    await assertFails(send(db, 'admin1', { both: false }));
    await assertFails(updateDoc(ask(db), { sent: ['p1'], sentAt: serverTimestamp(), lastPhoto: 'x', updatedAt: serverTimestamp() }));
    await assertFails(send(db, 'admin1', { players: ['p3'] })); // not asked for
    await assertFails(send(db, 'admin1', { players: [] , change: { sent: [] } }));
    await assertFails(send(db, 'admin1', { change: { sent: ['p1', 'p3'] } }));
    await assertFails(send(db, 'admin1', { change: { players: {} } }));
    await assertFails(send(db, 'admin1', { photo: { side: 'commissioner' } }));
    await assertFails(send(db, 'admin1', { photo: { by: 'ref2' } }));
    await assertFails(send(db, 'admin1', { photo: { url: 'https://example.com/x.jpg' } }));
    await assertFails(send(db, 'admin1', { photo: { takenAt: Timestamp.fromMillis(Date.now() + 3600000) } }));
    await assertFails(send(db, 'admin1', { photo: { note: 'x' } }));
  });

  it('the FA sees every photo, a sender only their own; none is changed', async () => {
    await assertSucceeds(record(dbAs('ref2')));
    await assertSucceeds(send(dbAs('ref2'), 'ref2'));
    await assertSucceeds(send(dbAs('admin1'), 'admin1', { photoId: '2' }));
    const photos = (uid) => collection(ask(dbAs(uid)), 'photos');
    assert.equal((await assertSucceeds(getDocs(photos('fa1')))).size, 2);
    assert.equal((await assertSucceeds(getDocs(query(photos('admin1'), where('by', '==', 'admin1'))))).size, 1);
    await assertFails(getDocs(photos('admin1')));
    await assertFails(getDoc(doc(photos('admin1'), '1')));
    await assertFails(updateDoc(doc(photos('ref2'), '1'), { gallery: true }));
    await assertFails(deleteDoc(doc(photos('ref2'), '1')));
    await assertFails(deleteDoc(ask(dbAs('ref2'))));
  });
});

describe('Juveniles in the Division (3.1d1)', () => {
  const ID = 'royal_divisionJuveniles';
  const ref = (db, id = ID) => doc(db, `${D}/squads/${id}`);

  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await updateDoc(doc(db, `${D}/teams/royal`), { categories: ['division', 'juvenile'] });
      const list = (group, ids) => setDoc(doc(db, `${D}/squads/royal_${group}`), {
        teamId: 'royal', group, players: Object.fromEntries(ids.map((i) => [i, true])),
        changed: ids[0], updatedAt: Timestamp.now(),
      });
      // Royal's approved children
      await list('U13', ['a13', 'b13']);
      await list('U15', ['a15', 'b15', 'c15', 'd15']);
      await list('U17', ['a17', 'b17', 'c17', 'd17', 'e17', 'f17', 'g17']);
    });
  });

  /** The list already holds [players] (rules off). */
  async function seedNamed(players) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(ref(context.firestore()), {
        teamId: 'royal', group: 'divisionJuveniles', players,
        changed: Object.keys(players)[0], updatedAt: Timestamp.now(),
      });
    });
  }
  const name = (db, id, group, changes = {}) => setDoc(ref(db), {
    teamId: 'royal', group: 'divisionJuveniles', players: { [id]: group },
    changed: id, updatedAt: serverTimestamp(), ...changes,
  }, { merge: true });
  const unname = (db, id) => updateDoc(ref(db), {
    [`players.${id}`]: deleteField(), changed: id, updatedAt: serverTimestamp(),
  });

  it('the team names an approved juvenile', async () => {
    await assertSucceeds(name(dbAs('admin1'), 'a15', 'U15'));
    await assertSucceeds(name(dbAs('admin1'), 'a17', 'U17'));
  });

  it('only approved juveniles of that age group', async () => {
    await assertFails(name(dbAs('admin1'), 'pending15', 'U15'));
    await assertFails(name(dbAs('admin1'), 'a15', 'U17'));
    await assertFails(name(dbAs('admin1'), 'a15', 'U19'));
  });

  it('at most 1 U13', async () => {
    await seedNamed({ a13: 'U13' });
    await assertFails(name(dbAs('admin1'), 'b13', 'U13'));
  });

  it('at most 3 U15', async () => {
    await seedNamed({ a15: 'U15', b15: 'U15' });
    await assertSucceeds(name(dbAs('admin1'), 'c15', 'U15'));
    await assertFails(name(dbAs('admin1'), 'd15', 'U15'));
  });

  it('7 at most; U17 has no limit of its own', async () => {
    await seedNamed({ a17: 'U17', b17: 'U17', c17: 'U17', d17: 'U17', e17: 'U17', f17: 'U17' });
    await assertSucceeds(name(dbAs('admin1'), 'g17', 'U17'));
    await assertFails(name(dbAs('admin1'), 'a15', 'U15'));
  });

  it('the team removes one', async () => {
    await seedNamed({ a15: 'U15', a17: 'U17' });
    await assertSucceeds(unname(dbAs('admin1'), 'a15'));
  });

  it('one player per write, and their group never changes', async () => {
    await seedNamed({ a15: 'U15' });
    await assertFails(setDoc(ref(dbAs('admin1')), {
      teamId: 'royal', group: 'divisionJuveniles', players: { b15: 'U15', a17: 'U17' },
      changed: 'b15', updatedAt: serverTimestamp(),
    }, { merge: true }));
    await assertFails(name(dbAs('admin1'), 'a15', 'U17'));
  });

  it('never another team, the FA, or a club in one competition', async () => {
    await assertFails(name(dbAs('admin2'), 'a15', 'U15'));
    await assertFails(name(dbAs('fa1'), 'a15', 'U15'));
    await assertFails(name(dbAs('admin1'), 'a15', 'U15', { teamId: 'stars' }));
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/teams/royal`), { categories: ['division'] });
    });
    await assertFails(name(dbAs('admin1'), 'a15', 'U15'));
  });

  it('the team tells the FA: "Royal Unique FC: juveniles in the Division"', async () => {
    await assertSucceeds(notify(dbAs('admin1'), 'fa_divisionJuveniles_royal',
      { audience: 'fa', kind: 'divisionJuveniles', teamId: 'royal', names: ['+ Kojo Brew (U15)'] }));
    await assertFails(notify(dbAs('admin1'), 'fa_divisionJuveniles_stars',
      { audience: 'fa', kind: 'divisionJuveniles', teamId: 'stars' }));
  });

  it('3.1d2: a juvenile leaving their age list leaves the Division list too', async () => {
    await seedNamed({ a15: 'U15', a17: 'U17' });
    // a15 is no longer approved (the team corrected them: pending again)
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/players/a15`),
        juvenileData({ ageGroup: 'U15', born: 2012, status: 'pending' }));
    });
    function offLists(db, { offDivision }) {
      const batch = writeBatch(db);
      batch.update(doc(db, `${D}/squads/royal_U15`), {
        'players.a15': deleteField(), changed: 'a15', updatedAt: serverTimestamp(),
      });
      if (offDivision) {
        batch.update(doc(db, `${D}/squads/${ID}`), {
          'players.a15': deleteField(), changed: 'a15', updatedAt: serverTimestamp(),
        });
      }
      return batch.commit();
    }
    await assertFails(offLists(dbAs('admin1'), { offDivision: false }));
    await assertSucceeds(offLists(dbAs('admin1'), { offDivision: true }));
  });

  it('the team and the FA read it; another team does not', async () => {
    await seedNamed({ a15: 'U15' });
    await assertSucceeds(getDoc(ref(dbAs('admin1'))));
    await assertSucceeds(getDoc(ref(dbAs('fa1'))));
    await assertFails(getDoc(ref(dbAs('admin2'))));
  });
});

// ---------- Team sheets (3.1a2) ----------

describe('Team sheets (3.1a2)', () => {
  const ids = (prefix, from, to) => Array.from({ length: to - from + 1 }, (_, i) => `${prefix}${from + i}`);
  const ELEVEN = ids('s', 1, 11);

  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      const list = (id, players) => setDoc(doc(db, `${D}/squads/${id}`), {
        teamId: id.split('_')[0], group: id.split('_')[1],
        players: Object.fromEntries(players.map((p) => [p, true])),
        changed: players[0], updatedAt: Timestamp.now(),
      });
      // Royal's 20 approved Division players, s1 to s20
      await list('royal_division', ids('s', 1, 20));
      // Royal's children: one U13, eleven U15, one U17
      await list('royal_U13', ['k13']);
      await list('royal_U15', ids('k', 1, 11));
      await list('royal_U17', ['k17']);
      await setDoc(doc(db, `${D}/fixtures/f1`), fixtureData());
      await setDoc(doc(db, `${D}/fixtures/fj`), fixtureData({
        competitionId: '2026-27_juvenile-league', category: 'juvenile', ageGroup: 'U15',
      }));
    });
  });

  const OFFICIALS = [
    { role: 'teamManager', name: 'Kojo Antwi' },
    { role: 'headCoach', name: 'Kofi Mensah', licence: 'CAF D' },
    { role: 'kitManager', name: 'Ama Serwaa' },
  ];

  // A valid sheet; roles (3.1b) follow the players unless given:
  // the first starter captains and keeps goal, numbers 1, 2, 3…
  function sheet(changes = {}) {
    const base = {
      fixtureId: 'f1', teamId: 'royal', category: 'division',
      starters: ELEVEN, bench: ids('s', 12, 16),
      savedBy: 'admin1', savedAt: serverTimestamp(), ...changes,
    };
    const picked = [...base.starters, ...base.bench];
    return {
      captainId: base.starters[0], goalkeeperId: base.starters[0],
      numbers: Object.fromEntries(picked.map((p, i) => [p, i + 1])),
      officials: OFFICIALS,
      players: Object.fromEntries(picked.map((p, i) =>
        [p, { name: `Player ${p}`, position: 'CM', usual: i + 1 }])),
      ...base,
    };
  }
  const save = (db, data = sheet(), id = `${data.fixtureId}_${data.teamId}`) =>
    setDoc(doc(db, `${D}/teamSheets/${id}`), data);

  it('the team saves 11 starting and 5 on the bench', async () => {
    await assertSucceeds(save(dbAs('admin1')));
  });

  it('the team can save it again with changes', async () => {
    await save(dbAs('admin1'));
    await assertSucceeds(save(dbAs('admin1'), sheet({ bench: ids('s', 12, 18) })));
  });

  it('7 starting and no bench is allowed; 6 is not', async () => {
    await assertSucceeds(save(dbAs('admin1'), sheet({ starters: ids('s', 1, 7), bench: [] })));
    await assertFails(save(dbAs('admin1'), sheet({ starters: ids('s', 1, 6), bench: [] })));
  });

  it('never more than 11 starting', async () => {
    await assertFails(save(dbAs('admin1'), sheet({ starters: ids('s', 1, 12), bench: [] })));
  });

  it('the bench opens only when 11 start', async () => {
    await assertFails(save(dbAs('admin1'), sheet({ starters: ids('s', 1, 10), bench: ['s11'] })));
  });

  it('never more than 7 on the bench', async () => {
    await assertFails(save(dbAs('admin1'), sheet({ bench: ids('s', 12, 19) })));
  });

  it('a smaller matchday squad in League settings is respected', async () => {
    await seedLeague({ matchdaySquad: 16 });
    await assertSucceeds(save(dbAs('admin1'), sheet({ bench: ids('s', 12, 16) })));
    await assertFails(save(dbAs('admin1'), sheet({ bench: ids('s', 12, 17) })));
  });

  it('the same player cannot be picked twice', async () => {
    await assertFails(save(dbAs('admin1'), sheet({ bench: ['s1', 's12'] })));
  });

  it('only players on the squad list (approved)', async () => {
    await assertFails(save(dbAs('admin1'), sheet({ bench: ['p3'] })));
    await assertFails(save(dbAs('admin1'), sheet({ starters: [...ids('s', 1, 10), 'k1'] })));
  });

  it('a juvenile U15 sheet takes U15 and U13 children, never U17', async () => {
    const juvenile = (changes) => sheet({
      fixtureId: 'fj', category: 'juvenile', ageGroup: 'U15',
      starters: [...ids('k', 1, 10), 'k13'], bench: ['k11'], ...changes,
    });
    await assertSucceeds(save(dbAs('admin1'), juvenile()));
    await assertSucceeds(save(dbAs('admin1'), juvenile({ bench: [] })));
    await assertFails(save(dbAs('admin1'), juvenile({ starters: [...ids('k', 1, 10), 'k17'], bench: [] })));
    await assertFails(save(dbAs('admin1'), juvenile({ ageGroup: 'U17', bench: [] })));
  });

  it('3.1e3: a ban from another competition, marked on a juvenile match by the FA, blocks a playing-up child', async () => {
    // The FA's sync sets the whole list for the team (a Division ban)
    await assertSucceeds(updateDoc(doc(dbAs('fa1'), `${D}/fixtures/fj`), { 'banned.royal': ['k13'] }));
    const juvenile = (changes) => sheet({
      fixtureId: 'fj', category: 'juvenile', ageGroup: 'U15',
      starters: [...ids('k', 1, 10), 'k13'], bench: [], ...changes,
    });
    await assertFails(save(dbAs('admin1'), juvenile()));
    await assertSucceeds(save(dbAs('admin1'), juvenile({ starters: ids('k', 1, 11) })));
    // Lifted: the FA's sync empties the list, and the child plays again
    await assertSucceeds(updateDoc(doc(dbAs('fa1'), `${D}/fixtures/fj`), { 'banned.royal': [] }));
    await assertSucceeds(save(dbAs('admin1'), juvenile()));
  });

  it('another team cannot save it, nor a sheet for a match it is not in', async () => {
    await assertFails(save(dbAs('admin2'), sheet({ savedBy: 'admin2' })));
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/fixtures/f2`),
        fixtureData({ teamIds: ['stars', 'other'] }));
    });
    await assertFails(save(dbAs('admin1'), sheet({ fixtureId: 'f2' })));
  });

  it('the sheet ID must be the match and the team', async () => {
    await assertFails(save(dbAs('admin1'), sheet(), 'f1_stars'));
  });

  it('locked from 1 hour before kick-off', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/fixtures/f1`),
        { kickoffAt: Timestamp.fromMillis(Date.now() + 50 * 60000) });
    });
    await assertFails(save(dbAs('admin1')));
  });

  it('not for a postponed match', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/fixtures/f1`),
        { status: 'postponed', kickoffAt: null, note: 'Rain' });
    });
    await assertFails(save(dbAs('admin1')));
  });

  // ----- 3.1d2: juveniles in the Division; play-up limits -----

  it('3.1d2: a Division sheet may pick the club\'s named juveniles', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/squads/royal_divisionJuveniles`), {
        teamId: 'royal', group: 'divisionJuveniles', players: { k1: 'U15', k17: 'U17' },
        changed: 'k1', updatedAt: Timestamp.now(),
      });
    });
    await assertSucceeds(save(dbAs('admin1'), sheet({ bench: ['s12', 'k1', 'k17'] })));
    // k2 is an approved U15 child, but not named for the Division
    await assertFails(save(dbAs('admin1'), sheet({ bench: ['s12', 'k2'] })));
  });

  it('3.1d2: in a U17 match at most 1 U13 and 5 U15 play up', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, `${D}/squads/royal_U13`), {
        teamId: 'royal', group: 'U13', players: { k13: true, k13b: true },
        changed: 'k13', updatedAt: Timestamp.now(),
      });
      await setDoc(doc(db, `${D}/fixtures/f17`), fixtureData({
        competitionId: '2026-27_juvenile-league', category: 'juvenile', ageGroup: 'U17',
      }));
    });
    const u17 = (starters) => sheet({
      fixtureId: 'f17', category: 'juvenile', ageGroup: 'U17', starters, bench: [],
    });
    const five15 = ['k1', 'k2', 'k3', 'k4', 'k5'];
    await assertSucceeds(save(dbAs('admin1'), u17(['k17', 'k13', ...five15])));
    // The heaviest save (3 age lists AND League settings): still within
    // the rules' 10 lookups
    await seedLeague({ matchdaySquad: 18, minPlayers: 7 });
    await assertSucceeds(save(dbAs('admin1'), u17(['k17', 'k13', ...five15])));
    await assertFails(save(dbAs('admin1'), u17(['k17', 'k13', 'k13b', ...five15])));
    await assertFails(save(dbAs('admin1'), u17(['k17', 'k13', ...five15, 'k6'])));
  });

  it('a sheet saves when League settings were never saved (the defaults)', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await deleteDoc(doc(context.firestore(), LEAGUE));
    });
    await assertSucceeds(save(dbAs('admin1')));
  });

  // ----- 3.2: copies of the players; the opponent from the lock -----

  it('3.2: a copy of each picked player, nobody else', async () => {
    const copies = sheet().players;
    const missing = { ...copies };
    delete missing.s16;
    await assertFails(save(dbAs('admin1'), sheet({ players: missing })));
    await assertFails(save(dbAs('admin1'), sheet({
      players: { ...copies, s20: { name: 'X', position: 'ST', usual: 20 } },
    })));
    const noCopies = sheet();
    delete noCopies.players;
    await assertFails(save(dbAs('admin1'), noCopies));
  });

  it('3.2: the opponent reads it from the lock, not before; others never', async () => {
    await save(dbAs('admin1'));
    const read = (db) => getDoc(doc(db, `${D}/teamSheets/f1_royal`));
    await assertFails(read(dbAs('admin2')));
    await assertSucceeds(read(dbAs('fa1')));
    // 50 minutes before kick-off: locked
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/fixtures/f1`),
        { kickoffAt: Timestamp.fromMillis(Date.now() + 50 * 60000) });
    });
    await assertSucceeds(read(dbAs('admin2')));
    // A team not in the match: never
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/fixtures/f1`), { teamIds: ['royal', 'other'] });
    });
    await assertFails(read(dbAs('admin2')));
  });

  it('3.5c (MC1): the appointed officials read both sheets from the lock, not before; other referees never', async () => {
    await save(dbAs('admin1'));
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, `${D}/users/ref2`), { role: 'referee', name: 'Esi Owusu' });
      await setDoc(doc(db, `${D}/fixtureOfficials/f1`), {
        fixtureId: 'f1', season: '2026-27',
        officials: { referee: { uid: 'ref1', name: 'Ebo Quaye' }, commissioner: { uid: 'off1', name: 'Ama Boateng' } },
        officialIds: ['ref1', 'off1'], updatedBy: 'fa1', updatedAt: Timestamp.now(),
      });
    });
    const read = (db) => getDoc(doc(db, `${D}/teamSheets/f1_royal`));
    // 3 days before: not yet
    await assertFails(read(dbAs('ref1')));
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/fixtures/f1`),
        { kickoffAt: Timestamp.fromMillis(Date.now() + 50 * 60000) });
    });
    await assertSucceeds(read(dbAs('ref1')));
    await assertFails(read(dbAs('ref2')));
    // A referee of another match (no officials there): never. (MD-fix: a
    // sheet nobody saved may be looked at, and nothing is found.)
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/teamSheets/fj_royal`), {
        fixtureId: 'fj', teamId: 'royal', starters: ['k1'], bench: [], savedBy: 'admin1', savedAt: Timestamp.now(),
      });
    });
    await assertFails(getDoc(doc(dbAs('ref1'), `${D}/teamSheets/fj_royal`)));
  });

  // ----- 3.1c: a team lists its own sheets -----

  it('3.1c: a team lists its own sheets, never another team\'s', async () => {
    await save(dbAs('admin1'));
    const sheets = (db, teamId) =>
      getDocs(query(collection(db, `${D}/teamSheets`), where('teamId', '==', teamId)));
    await assertSucceeds(sheets(dbAs('admin1'), 'royal'));
    await assertFails(sheets(dbAs('admin2'), 'royal'));
    await assertFails(getDocs(collection(dbAs('admin1'), `${D}/teamSheets`)));
  });

  // ----- 3.1b roles and numbers -----

  it('3.1b: a full sheet with captain, vice-captain, goalkeeper, numbers and officials', async () => {
    await assertSucceeds(save(dbAs('admin1'), sheet({
      captainId: 's4', viceCaptainId: 's14', goalkeeperId: 's1',
    })));
  });

  it('3.1b: the captain must start', async () => {
    await assertFails(save(dbAs('admin1'), sheet({ captainId: 's12' })));
    await assertFails(save(dbAs('admin1'), sheet({ captainId: 'p3' })));
    const noCaptain = sheet();
    delete noCaptain.captainId;
    await assertFails(save(dbAs('admin1'), noCaptain));
  });

  it('3.1b: the vice-captain is on the sheet and is not the captain; none is fine', async () => {
    await assertSucceeds(save(dbAs('admin1'), sheet({ viceCaptainId: 's16' })));
    await assertFails(save(dbAs('admin1'), sheet({ viceCaptainId: 's17' })));
    await assertFails(save(dbAs('admin1'), sheet({ viceCaptainId: 's1' })));
  });

  it('3.1b: any starter may keep goal; a bench player may not; one is required', async () => {
    await assertSucceeds(save(dbAs('admin1'), sheet({ goalkeeperId: 's7' })));
    await assertFails(save(dbAs('admin1'), sheet({ goalkeeperId: 's12' })));
    const noKeeper = sheet();
    delete noKeeper.goalkeeperId;
    await assertFails(save(dbAs('admin1'), noKeeper));
  });

  it('3.1b: shirt numbers 1 to 99, no two the same', async () => {
    const numbers = (changes) => ({ ...sheet().numbers, ...changes });
    await assertSucceeds(save(dbAs('admin1'), sheet({ numbers: numbers({ s16: 99 }) })));
    await assertFails(save(dbAs('admin1'), sheet({ numbers: numbers({ s16: 100 }) })));
    await assertFails(save(dbAs('admin1'), sheet({ numbers: numbers({ s16: 0 }) })));
    await assertFails(save(dbAs('admin1'), sheet({ numbers: numbers({ s16: 2.5 }) })));
    await assertFails(save(dbAs('admin1'), sheet({ numbers: numbers({ s16: '13' }) })));
    // s16 wears 2, like s2
    await assertFails(save(dbAs('admin1'), sheet({ numbers: numbers({ s16: 2 }) })));
  });

  it('3.1b: a number for every picked player and nobody else', async () => {
    const all = sheet().numbers;
    const missing = { ...all };
    delete missing.s16;
    await assertFails(save(dbAs('admin1'), sheet({ numbers: missing })));
    await assertFails(save(dbAs('admin1'), sheet({ numbers: { ...missing, s20: 16 } })));
    await assertFails(save(dbAs('admin1'), sheet({ numbers: { ...all, s20: 40 } })));
  });

  it('3.1b: 2 to 7 officials, the team manager first and the head coach second', async () => {
    const seven = [...OFFICIALS, ...ids('o', 1, 4).map((n) => ({ role: 'other', name: n, title: 'Welfare' }))];
    await assertSucceeds(save(dbAs('admin1'), sheet({ officials: OFFICIALS.slice(0, 2) })));
    await assertSucceeds(save(dbAs('admin1'), sheet({ officials: seven })));
    await assertFails(save(dbAs('admin1'), sheet({ officials: [...seven, { role: 'secretary', name: 'X' }] })));
    await assertFails(save(dbAs('admin1'), sheet({ officials: OFFICIALS.slice(0, 1) })));
    await assertFails(save(dbAs('admin1'), sheet({ officials: [OFFICIALS[1], OFFICIALS[0]] })));
    await assertFails(save(dbAs('admin1'), sheet({ officials: [OFFICIALS[0], OFFICIALS[2]] })));
  });

  it('3.1b: no other fields', async () => {
    await assertFails(save(dbAs('admin1'), sheet({ note: 'hello' })));
  });

  it('signed by the person saving, at server time', async () => {
    await assertFails(save(dbAs('admin1'), sheet({ savedBy: 'fa1' })));
    await assertFails(save(dbAs('admin1'), sheet({ savedAt: Timestamp.now() })));
  });

  it('the FA cannot write a team sheet', async () => {
    await assertFails(save(dbAs('fa1'), sheet({ savedBy: 'fa1' })));
  });

  it('the team and the FA read it; the other team does not (until 3.2)', async () => {
    await save(dbAs('admin1'));
    await assertSucceeds(getDoc(doc(dbAs('admin1'), `${D}/teamSheets/f1_royal`)));
    await assertSucceeds(getDoc(doc(dbAs('fa1'), `${D}/teamSheets/f1_royal`)));
    await assertFails(getDoc(doc(dbAs('admin2'), `${D}/teamSheets/f1_royal`)));
  });

  it('3.1e2: a player suspended for the match can never be picked', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/fixtures/f1`), { banned: { royal: ['s14'], stars: ['s1'] } });
    });
    // s14 is on the bench of the usual sheet
    await assertFails(save(dbAs('admin1')));
    await assertFails(save(dbAs('admin1'), sheet({ bench: ['s14'] })));
    // Without them it saves; another team's ban doesn't count here
    await assertSucceeds(save(dbAs('admin1'), sheet({ bench: ids('s', 15, 19) })));
  });

  it('a team may look for its sheet before making it', async () => {
    await assertSucceeds(getDoc(doc(dbAs('admin1'), `${D}/teamSheets/f1_royal`)));
  });
});

// ---------- Player suspensions (3.1e1) ----------

describe('Player suspensions (3.1e1)', () => {
  const now = () => Timestamp.now();

  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      // Royal plays both competitions; the match kits are real so a normal
      // FA change can be tested on a match with marks
      await updateDoc(doc(db, `${D}/teams/royal`), {
        categories: ['division', 'juvenile'], shortName: 'RUF', logoUrl: null, kits: ROYAL_KITS,
      });
      await updateDoc(doc(db, `${D}/teams/stars`), { shortName: 'GST', logoUrl: null, kits: STARS_KITS });
      // Two approved Royal juveniles: j15 (U15, named for the Division), j17 (U17)
      for (const [id, group, born] of [['j15', 'U15', 2012], ['j17', 'U17', 2010]]) {
        await setDoc(doc(db, `${D}/players/${id}`), juvenileData({
          fullName: `Kojo ${group}`, ageGroup: group, born, status: 'approved',
          playerCode: `GJ26-00${born % 100}`, createdAt: now(), updatedAt: now(),
        }));
      }
      await setDoc(doc(db, `${D}/squads/royal_divisionJuveniles`), {
        teamId: 'royal', group: 'divisionJuveniles', players: { j15: 'U15' },
        changed: 'j15', updatedAt: now(),
      });
      await setDoc(doc(db, `${D}/fixtures/f1`), fixtureData());
      await setDoc(doc(db, `${D}/fixtures/f2`), fixtureData({
        round: 5, kickoffAt: Timestamp.fromMillis(Date.now() + 10 * 86400000),
      }));
    });
  });

  /** Kwame Asante (p1, Royal, approved) for 2 Division matches. */
  function ban(changes = {}) {
    return {
      playerId: 'p1', playerName: 'Kwame Asante', playerCode: 'GE26-0001',
      teamId: 'royal', teamName: 'Royal Unique FC', season: '2026-27',
      category: 'division', group: 'division', reason: 'redCard',
      matches: 2, fixtureIds: ['f1', 'f2'],
      byUid: 'off1', byName: 'Ama Boateng', at: serverTimestamp(), ...changes,
    };
  }
  const banRef = (db, id = 'b1') => doc(db, `${D}/playerSuspensions/${id}`);

  /** The way the app suspends: the page, a mark on each match, the note. */
  function suspend(db, data = ban(), id = 'b1') {
    const batch = writeBatch(db);
    batch.set(banRef(db, id), data);
    for (const f of data.fixtureIds) {
      batch.update(doc(db, `${D}/fixtures/${f}`), { [`banned.${data.teamId}`]: arrayUnion(data.playerId) });
    }
    batch.set(doc(db, `${D}/notifications/team-royal_playerSuspended_royal_2026-11-11`), {
      audience: 'team:royal', kind: 'playerSuspended', teamId: 'royal', teamName: 'Royal Unique FC',
      names: arrayUnion('Kwame Asante suspended for 2 matches — Red card. Misses …'),
      count: increment(1), day: '2026-11-11', updatedAt: serverTimestamp(), targetId: data.playerId,
    }, { merge: true });
    return batch.commit();
  }

  async function seedBan(changes = {}) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(banRef(context.firestore()), { ...ban(changes), at: now() });
    });
  }
  const lift = (db, changes = {}) => updateDoc(banRef(db), {
    liftedAt: serverTimestamp(), liftReason: 'appealWon', liftedByUid: 'off1', ...changes,
  });

  it('any FA official suspends an approved player, marks the matches and tells the club', async () => {
    await assertSucceeds(suspend(dbAs('off1')));
    await assertSucceeds(suspend(dbAs('fa1'), ban({ byUid: 'fa1' }), 'b2'));
  });

  it('10 matches in one batch stay within the rules limits', async () => {
    const ten = Array.from({ length: 10 }, (_, i) => `m${i}`);
    await testEnv.withSecurityRulesDisabled(async (context) => {
      for (const [i, id] of ten.entries()) {
        await setDoc(doc(context.firestore(), `${D}/fixtures/${id}`), fixtureData({
          round: i + 1, kickoffAt: Timestamp.fromMillis(Date.now() + (i + 1) * 7 * 86400000),
        }));
      }
    });
    await assertSucceeds(suspend(dbAs('off1'), ban({ matches: 10, fixtureIds: ten })));
  });

  it('a team admin, a referee or another person cannot suspend', async () => {
    await assertFails(setDoc(banRef(dbAs('admin1')), ban({ byUid: 'admin1' })));
    await assertFails(setDoc(banRef(dbAs('ref1')), ban({ byUid: 'ref1' })));
    await assertFails(setDoc(banRef(dbAs('newbie')), ban({ byUid: 'newbie' })));
  });

  it('only an approved player, with their own name, ID and team', async () => {
    await assertFails(setDoc(banRef(dbAs('off1')), ban({ playerId: 'p3', playerName: 'Kofi Owusu', playerCode: null })));
    await assertFails(setDoc(banRef(dbAs('off1')), ban({ playerName: 'Someone Else' })));
    await assertFails(setDoc(banRef(dbAs('off1')), ban({ playerCode: 'GE26-0099' })));
    await assertFails(setDoc(banRef(dbAs('off1')), ban({ teamId: 'stars' })));
  });

  it('red card, violent conduct, yellow cards, or other with what for', async () => {
    for (const reason of ['violentConduct', 'yellowCards']) {
      await assertSucceeds(setDoc(banRef(dbAs('off1'), reason), ban({ reason })));
    }
    await assertSucceeds(setDoc(banRef(dbAs('off1'), 'o'), ban({ reason: 'other', reasonText: 'Abusing the referee' })));
    await assertFails(setDoc(banRef(dbAs('off1'), 'x1'), ban({ reason: 'other' })));
    await assertFails(setDoc(banRef(dbAs('off1'), 'x2'), ban({ reasonText: 'Not with a red card' })));
    await assertFails(setDoc(banRef(dbAs('off1'), 'x3'), ban({ reason: 'diving' })));
  });

  it('1 to 10 matches, and never more matches to miss than that', async () => {
    await assertSucceeds(setDoc(banRef(dbAs('off1'), 'a'), ban({ matches: 10 })));
    await assertSucceeds(setDoc(banRef(dbAs('off1'), 'b'), ban({ matches: 3, fixtureIds: ['f1'] })));
    await assertFails(setDoc(banRef(dbAs('off1'), 'c'), ban({ matches: 0, fixtureIds: [] })));
    await assertFails(setDoc(banRef(dbAs('off1'), 'd'), ban({ matches: 11 })));
    await assertFails(setDoc(banRef(dbAs('off1'), 'e'), ban({ matches: 1 })));
  });

  it('signed by the person saving, at server time; no other fields', async () => {
    await assertFails(setDoc(banRef(dbAs('off1')), ban({ byUid: 'fa1' })));
    await assertFails(setDoc(banRef(dbAs('off1')), ban({ at: now() })));
    await assertFails(setDoc(banRef(dbAs('off1')), ban({ liftedAt: serverTimestamp() })));
    await assertFails(setDoc(banRef(dbAs('off1')), ban({ extra: true })));
  });

  it('a juvenile in their own age group; in the Division only when named for it', async () => {
    const kojo = (id, group) => ({
      playerId: id, playerName: `Kojo ${group}`, playerCode: `GJ26-00${group === 'U15' ? 12 : 10}`,
    });
    await assertSucceeds(setDoc(banRef(dbAs('off1'), 'j1'), ban({ ...kojo('j15', 'U15'), category: 'juvenile', group: 'U15' })));
    await assertSucceeds(setDoc(banRef(dbAs('off1'), 'j2'), ban({ ...kojo('j15', 'U15') })));
    await assertFails(setDoc(banRef(dbAs('off1'), 'j3'), ban({ ...kojo('j15', 'U15'), category: 'juvenile', group: 'U17' })));
    await assertFails(setDoc(banRef(dbAs('off1'), 'j4'), ban({ ...kojo('j17', 'U17') })));
    await assertFails(setDoc(banRef(dbAs('off1'), 'j5'), ban({ category: 'juvenile', group: 'U17' })));
  });

  it('the FA lifts it once, with why; "Other" needs a note', async () => {
    await seedBan();
    await assertFails(lift(dbAs('off1'), { liftReason: 'other' }));
    await assertFails(lift(dbAs('off1'), { liftReason: 'paidOff' }));
    await assertSucceeds(lift(dbAs('off1'), { liftNote: 'Disciplinary committee, 12 Nov' }));
    await assertFails(lift(dbAs('fa1'), { liftedByUid: 'fa1' }));
  });

  it('lifting changes nothing else; the team cannot lift; never deleted', async () => {
    await seedBan();
    await assertFails(lift(dbAs('off1'), { matches: 1 }));
    await assertFails(lift(dbAs('admin1'), { liftedByUid: 'admin1' }));
    await assertFails(deleteDoc(banRef(dbAs('off1'))));
  });

  it('the club and the FA read it; another team does not', async () => {
    await seedBan();
    await assertSucceeds(getDoc(banRef(dbAs('admin1'))));
    await assertSucceeds(getDoc(banRef(dbAs('fa1'))));
    await assertSucceeds(getDocs(query(collection(dbAs('admin1'), `${D}/playerSuspensions`), where('teamId', '==', 'royal'))));
    await assertSucceeds(getDocs(query(collection(dbAs('fa1'), `${D}/playerSuspensions`), where('season', '==', '2026-27'))));
    await assertFails(getDoc(banRef(dbAs('admin2'))));
    await assertFails(getDocs(query(collection(dbAs('admin2'), `${D}/playerSuspensions`), where('teamId', '==', 'royal'))));
  });

  it('matches: only the FA marks a player, and nothing else with it', async () => {
    const mark = (db, changes = {}) => updateDoc(doc(db, `${D}/fixtures/f1`), { 'banned.royal': ['p1'], ...changes });
    await assertSucceeds(mark(dbAs('off1')));
    await assertFails(mark(dbAs('admin1')));
    await assertFails(mark(dbAs('off1'), { venue: 'Elsewhere Park' }));
    await assertFails(updateDoc(doc(dbAs('off1'), `${D}/fixtures/f1`), { 'banned.royal': 'p1' }));
    await assertFails(updateDoc(doc(dbAs('off1'), `${D}/fixtures/f1`), {
      'banned.royal': Array.from({ length: 31 }, (_, i) => `x${i}`),
    }));
  });

  it('matches: a new match has no marks; a normal change keeps them as they are', async () => {
    await assertFails(addFixture(dbAs('fa1'), 'f9', fixtureData({ banned: { royal: ['p1'] } })));
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/fixtures/f1`), { banned: { royal: ['p1'] } });
    });
    await assertSucceeds(changeFixture(dbAs('fa1'), 'f1', { venue: 'Gomoa Park' }));
    await assertFails(changeFixture(dbAs('fa1'), 'f1', { venue: 'Apam Park', banned: {} }));
  });

  // ---------- 3.1e2: a postponed or cancelled match ----------

  /** The move as the app does it, in its own batch just before the
   *  postpone: the match's marks go, the suspension's new list, a mark on
   *  the next match. */
  function moveBan(db, { ids = ['f2', 'f3'], to = 'f3' } = {}) {
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/fixtures/f1`), { banned: deleteField() });
    batch.update(banRef(db), { fixtureIds: ids });
    if (to) batch.update(doc(db, `${D}/fixtures/${to}`), { 'banned.royal': arrayUnion('p1') });
    return batch.commit();
  }
  const postpone = (uid, changes) => updateDoc(doc(dbAs(uid), `${D}/fixtures/f1`), {
    ...changes, updatedBy: uid, updatedAt: serverTimestamp(),
  });

  async function seedMarked() {
    await seedBan();
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, `${D}/fixtures/f3`), fixtureData({
        round: 6, kickoffAt: Timestamp.fromMillis(Date.now() + 17 * 86400000),
      }));
      for (const f of ['f1', 'f2']) {
        await updateDoc(doc(db, `${D}/fixtures/${f}`), { banned: { royal: ['p1'] } });
      }
    });
  }

  it('3.1e2: postponed, the ban moves to the club\'s next match first, then the postpone', async () => {
    await seedMarked();
    await assertSucceeds(moveBan(dbAs('off1')));
    await assertSucceeds(postpone('off1', { status: 'postponed', kickoffAt: null, note: 'Pitch waterlogged' }));
  });

  it('3.1e2: with no next match the list just gets shorter (cancelled)', async () => {
    await seedMarked();
    await assertSucceeds(moveBan(dbAs('fa1'), { ids: ['f2'], to: null }));
    await assertSucceeds(postpone('fa1', { status: 'cancelled', note: 'Team withdrew' }));
  });

  it('3.1e2: marks never change with an ordinary change or a postpone', async () => {
    await seedMarked();
    await assertFails(postpone('off1', { status: 'postponed', kickoffAt: null, note: 'Rain', banned: deleteField() }));
    await assertFails(postpone('off1', { venue: 'Gomoa Park', 'banned.royal': ['p1', 'p3'] }));
    await assertFails(updateDoc(doc(dbAs('admin1'), `${D}/fixtures/f1`), { banned: deleteField() }));
    await assertFails(moveBan(dbAs('admin1')));
  });

  it('3.1e2: a suspension\'s matches change alone, never past the number, never once lifted', async () => {
    await seedMarked();
    const move = (db, changes) => updateDoc(banRef(db), changes);
    await assertFails(move(dbAs('off1'), { fixtureIds: ['f1', 'f2', 'f3'] }));
    await assertFails(move(dbAs('off1'), { fixtureIds: ['f2', 'f3'], matches: 3 }));
    await assertFails(move(dbAs('admin1'), { fixtureIds: ['f2', 'f3'] }));
    await assertSucceeds(move(dbAs('off1'), { fixtureIds: ['f2', 'f3'] }));
    await assertSucceeds(lift(dbAs('off1')));
    await assertFails(move(dbAs('off1'), { fixtureIds: ['f3'] }));
  });

  it('the club\'s note carries the player to open; never a number', async () => {
    const note = (targetId) => setDoc(doc(dbAs('off1'), `${D}/notifications/team-royal_playerSuspensionLifted_royal_2026-11-11`), {
      audience: 'team:royal', kind: 'playerSuspensionLifted', teamId: 'royal', teamName: 'Royal Unique FC',
      names: ['Kwame Asante — Appeal won.'], count: 1, day: '2026-11-11',
      updatedAt: serverTimestamp(), targetId,
    });
    await assertSucceeds(note('p1'));
    await assertFails(note(42));
  });
});

// ---------- Match officials (3.5a) ----------

describe('Match officials (3.5a)', () => {
  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, `${D}/users/ref2`), { role: 'referee', name: 'Esi Owusu' });
      // f1 in 3 days; soon in 12 hours (the clubs may see its officials)
      await setDoc(doc(db, `${D}/fixtures/f1`), fixtureData());
      await setDoc(doc(db, `${D}/fixtures/soon`), fixtureData({
        kickoffAt: Timestamp.fromMillis(Date.now() + 12 * 3600000),
      }));
    });
  });

  const ref = (db, id = 'f1') => doc(db, `${D}/fixtureOfficials/${id}`);
  function officials(places, changes = {}) {
    return {
      fixtureId: 'f1', season: '2026-27', officials: places,
      officialIds: Object.values(places).map((p) => p.uid),
      updatedBy: 'fa1', updatedAt: serverTimestamp(), ...changes,
    };
  }
  const REF1 = { uid: 'ref1', name: 'Ebo Quaye' };
  const REF2 = { uid: 'ref2', name: 'Esi Owusu' };
  const OFF1 = { uid: 'off1', name: 'Ama Boateng' };

  /** The app's save: the officials and a note to each person told. */
  function appoint(db, data, told = []) {
    const batch = writeBatch(db);
    batch.set(ref(db, data.fixtureId), data);
    for (const uid of told) {
      batch.set(doc(db, `${D}/notifications/person-${uid}_appointed_all_2026-11-12`), {
        audience: `person:${uid}`, kind: 'appointed', teamId: '', teamName: '',
        names: arrayUnion('You are the referee — Royal Unique FC v Gomoa Stars, Sat 14 Nov.'),
        count: increment(1), day: '2026-11-12', updatedAt: serverTimestamp(), targetId: data.fixtureId,
      }, { merge: true });
    }
    return batch.commit();
  }
  async function seedAppointed() {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const data = officials({ referee: REF1, commissioner: OFF1 });
      await setDoc(ref(context.firestore()), { ...data, updatedAt: Timestamp.now() });
      await setDoc(ref(context.firestore(), 'soon'), { ...data, fixtureId: 'soon', updatedAt: Timestamp.now() });
    });
  }

  it('the FA appoints a referee and a commissioner (an FA official), and tells them', async () => {
    await assertSucceeds(appoint(dbAs('fa1'), officials({ referee: REF1, commissioner: OFF1 }), ['ref1', 'off1']));
  });

  it('all five places; a referee may be the commissioner', async () => {
    await assertSucceeds(appoint(dbAs('fa1'), officials({ referee: REF1, assistant1: REF2, commissioner: OFF1 })));
    await assertSucceeds(appoint(dbAs('off1'), officials({ referee: REF2, commissioner: REF1 }, { updatedBy: 'off1' })));
  });

  it('only referees referee, assist or are 4th official', async () => {
    await assertFails(appoint(dbAs('fa1'), officials({ referee: OFF1 })));
    await assertFails(appoint(dbAs('fa1'), officials({ fourth: { uid: 'admin1', name: 'A team admin' } })));
    await assertFails(appoint(dbAs('fa1'), officials({ commissioner: { uid: 'admin1', name: 'A team admin' } })));
  });

  it('one place each, the list of IDs exact, known places only', async () => {
    await assertFails(appoint(dbAs('fa1'), officials({ referee: REF1, assistant1: REF1 })));
    await assertFails(appoint(dbAs('fa1'), officials({ referee: REF1 }, { officialIds: ['ref2'] })));
    await assertFails(appoint(dbAs('fa1'), officials({ referee: REF1 }, { officialIds: ['ref1', 'ref2'] })));
    await assertFails(appoint(dbAs('fa1'), officials({ linesman: REF1 })));
    await assertFails(appoint(dbAs('fa1'), officials({ referee: { uid: 'ref1' } })));
  });

  it('the right match and season, signed by the FA official at server time', async () => {
    await assertFails(appoint(dbAs('fa1'), officials({ referee: REF1 }, { season: '2025-26' })));
    await assertFails(setDoc(ref(dbAs('fa1'), 'soon'), officials({ referee: REF1 })));
    await assertFails(appoint(dbAs('fa1'), officials({ referee: REF1 }, { updatedBy: 'off1' })));
  });

  it('a team admin or a referee cannot appoint', async () => {
    await assertFails(appoint(dbAs('admin1'), officials({ referee: REF1 }, { updatedBy: 'admin1' })));
    await assertFails(appoint(dbAs('ref1'), officials({ referee: REF1 }, { updatedBy: 'ref1' })));
  });

  it('the FA and the appointed officials read it; another referee does not', async () => {
    await seedAppointed();
    await assertSucceeds(getDoc(ref(dbAs('fa1'))));
    await assertSucceeds(getDoc(ref(dbAs('ref1'))));
    await assertSucceeds(getDoc(ref(dbAs('off1'))));
    await assertSucceeds(getDocs(query(collection(dbAs('ref1'), `${D}/fixtureOfficials`), where('officialIds', 'array-contains', 'ref1'))));
    await assertFails(getDoc(ref(dbAs('ref2'))));
    await assertFails(getDocs(query(collection(dbAs('ref2'), `${D}/fixtureOfficials`), where('officialIds', 'array-contains', 'ref1'))));
  });

  it('the clubs read it from 24 hours before kick-off, not before; other people never', async () => {
    await seedAppointed();
    await assertFails(getDoc(ref(dbAs('admin1'))));
    await assertSucceeds(getDoc(ref(dbAs('admin1'), 'soon')));
    await assertSucceeds(getDoc(ref(dbAs('admin2'), 'soon')));
    await assertFails(getDoc(ref(dbAs('newbie'), 'soon')));
  });

  it('a person reads their own notes; nobody else does; only the FA writes them', async () => {
    await assertSucceeds(appoint(dbAs('fa1'), officials({ referee: REF1 }), ['ref1']));
    const note = (db) => doc(db, `${D}/notifications/person-ref1_appointed_all_2026-11-12`);
    await assertSucceeds(getDoc(note(dbAs('ref1'))));
    await assertSucceeds(getDocs(query(collection(dbAs('ref1'), `${D}/notifications`), where('audience', '==', 'person:ref1'))));
    await assertFails(getDoc(note(dbAs('ref2'))));
    await assertFails(setDoc(doc(dbAs('admin1'), `${D}/notifications/person-ref2_appointed_all_2026-11-12`), {
      audience: 'person:ref2', kind: 'appointed', teamId: '', teamName: '', names: ['x'], count: 1,
      day: '2026-11-12', updatedAt: serverTimestamp(),
    }));
    await assertFails(setDoc(doc(dbAs('fa1'), `${D}/notifications/person-ref2_teamApproved_all_2026-11-12`), {
      audience: 'person:ref2', kind: 'teamApproved', teamId: '', teamName: '', names: ['x'], count: 1,
      day: '2026-11-12', updatedAt: serverTimestamp(),
    }));
  });

  // ---------- HT2: the clubs hear of a changed official ----------

  const clubNote = (db, batch, { team = 'royal', match = 'soon', line = 'Assistant 1 for RUF v GST is now E. Owusu' } = {}) =>
    batch.set(doc(db, `${D}/notifications/team-${team}_officialsChanged_${team}_2026-11-12`), {
      audience: `team:${team}`, kind: 'officialsChanged', teamId: team, teamName: team,
      names: arrayUnion(`${line} — Royal Unique FC v Gomoa Stars.`), count: increment(1),
      day: '2026-11-12', updatedAt: serverTimestamp(), targetId: match,
    }, { merge: true });
  const tellClub = (db, options) => {
    const batch = writeBatch(db);
    clubNote(db, batch, options);
    return batch.commit();
  };

  it('HT2: from 24 hours before, both clubs are told with the change itself', async () => {
    await seedAppointed();
    let teams = [];
    await testEnv.withSecurityRulesDisabled(async (context) => {
      teams = (await getDoc(doc(context.firestore(), `${D}/fixtures/soon`))).data().teamIds;
    });
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    // The referee moves to assistant 1 and somebody new is referee: two
    // places change, so each club's note is written twice
    batch.set(ref(db, 'soon'), officials({ referee: REF2, assistant1: REF1, commissioner: OFF1 }, { fixtureId: 'soon' }));
    for (const uid of ['ref1', 'ref2']) {
      batch.set(doc(db, `${D}/notifications/person-${uid}_appointed_all_2026-11-12`), {
        audience: `person:${uid}`, kind: 'appointed', teamId: '', teamName: '', names: arrayUnion('You'),
        count: increment(1), day: '2026-11-12', updatedAt: serverTimestamp(), targetId: 'soon',
      }, { merge: true });
    }
    for (const line of ['Referee is now E. Owusu', 'Assistant 1 is now E. Quaye']) {
      for (const team of teams) clubNote(db, batch, { team, line });
    }
    await assertSucceeds(batch.commit());
  });

  it('HT2: never earlier than 24 hours before, never another club, never by anyone else', async () => {
    await assertSucceeds(tellClub(dbAs('fa1')));
    await assertFails(tellClub(dbAs('fa1'), { match: 'f1' }));
    await assertFails(tellClub(dbAs('fa1'), { team: 'elsewhere' }));
    await assertFails(tellClub(dbAs('ref1')));
    await assertFails(tellClub(dbAs('admin1')));
  });
});

// ---------- Can't make it (3.5b) ----------

describe("Can't make it (3.5b)", () => {
  const ref = (db) => doc(db, `${D}/fixtureOfficials/f1`);
  const REF1 = { uid: 'ref1', name: 'Ebo Quaye' };

  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, `${D}/users/ref2`), { role: 'referee', name: 'Esi Owusu' });
      await setDoc(doc(db, `${D}/fixtures/f1`), fixtureData());
      await setDoc(ref(db), {
        fixtureId: 'f1', season: '2026-27', officials: { referee: REF1 },
        officialIds: ['ref1'], updatedBy: 'fa1', updatedAt: Timestamp.now(),
      });
    });
  });

  const note = (db, uid = 'ref1', targetId = 'f1') => ({
    path: doc(db, `${D}/notifications/fa_cantMakeIt_all_2026-11-12`),
    data: {
      audience: 'fa', kind: 'cantMakeIt', teamId: '', teamName: 'Ebo Quaye',
      names: arrayUnion('Ebo Quaye (Referee) — Royal Unique FC v Gomoa Stars. "Funeral"'),
      count: increment(1), day: '2026-11-12', updatedAt: serverTimestamp(), targetId,
    },
  });
  function cantMakeIt(db, uid = 'ref1', reason = 'Family funeral') {
    const batch = writeBatch(db);
    batch.update(ref(db), { [`cantMake.${uid}`]: { reason } });
    const n = note(db, uid);
    batch.set(n.path, n.data, { merge: true });
    return batch.commit();
  }

  it('the appointed official says why, and the FA is told in the same batch', async () => {
    await assertSucceeds(cantMakeIt(dbAs('ref1')));
  });

  it('only their own line, with a reason; nobody else, nothing else', async () => {
    await assertFails(cantMakeIt(dbAs('ref2'), 'ref2'));
    await assertFails(cantMakeIt(dbAs('ref1'), 'ref1', 'no'));
    await assertFails(updateDoc(ref(dbAs('ref1')), { 'cantMake.ref2': { reason: 'Not me' } }));
    await assertFails(updateDoc(ref(dbAs('ref1')), { 'cantMake.ref1': { reason: 'Ill', at: 1 } }));
    await assertFails(updateDoc(ref(dbAs('ref1')), { 'officials.assistant1': REF1 }));
    await assertFails(cantMakeIt(dbAs('admin1'), 'admin1'));
  });

  it('the note to the FA only comes with the reason saved', async () => {
    const n = note(dbAs('ref1'));
    await assertFails(setDoc(n.path, n.data, { merge: true }));
    const other = note(dbAs('ref2'));
    await assertFails(setDoc(other.path, other.data, { merge: true }));
  });

  it("the FA keeps it, or clears it; only for people still appointed", async () => {
    const save = (cantMake, places = { referee: REF1 }) => setDoc(ref(dbAs('fa1')), {
      fixtureId: 'f1', season: '2026-27', officials: places,
      officialIds: Object.values(places).map((p) => p.uid),
      cantMake, updatedBy: 'fa1', updatedAt: serverTimestamp(),
    });
    await assertSucceeds(save({ ref1: { reason: 'Family funeral' } }));
    await assertSucceeds(save({}));
    await assertFails(save({ ref2: { reason: 'Ill' } }));
  });

  // ---------- HT2: when they said so, and "I can come after all" ----------

  const kickOffIn = (hours) => testEnv.withSecurityRulesDisabled((context) =>
    updateDoc(doc(context.firestore(), `${D}/fixtures/f1`),
      { kickoffAt: Timestamp.fromMillis(Date.now() + hours * 3600000) }));

  function comeAfterAll(db, uid = 'ref1', { save = true, tell = true } = {}) {
    const batch = writeBatch(db);
    if (save) batch.update(ref(db), { [`cantMake.${uid}`]: deleteField() });
    if (tell) {
      batch.set(doc(db, `${D}/notifications/fa_canComeAfterAll_all_2026-11-12`), {
        ...note(db).data, kind: 'canComeAfterAll',
      }, { merge: true });
    }
    return batch.commit();
  }

  it('HT2: the time they said so is the server\'s, on match day too', async () => {
    await kickOffIn(1);
    await assertSucceeds(updateDoc(ref(dbAs('ref1')), {
      'cantMake.ref1': { reason: 'My car broke down', at: serverTimestamp() },
    }));
    await assertFails(updateDoc(ref(dbAs('ref1')), {
      'cantMake.ref1': { reason: 'My car broke down', at: Timestamp.fromMillis(0) },
    }));
  });

  it('HT2: they can come after all, and the FA is told in the same batch', async () => {
    await assertSucceeds(cantMakeIt(dbAs('ref1')));
    await assertSucceeds(comeAfterAll(dbAs('ref1')));
  });

  it('HT2: only their own line, only before kick-off, only when they had said it', async () => {
    await assertFails(comeAfterAll(dbAs('ref1')));
    await testEnv.withSecurityRulesDisabled((context) => updateDoc(ref(context.firestore()), {
      officials: { referee: REF1, assistant1: { uid: 'ref2', name: 'Esi Owusu' } },
      officialIds: ['ref1', 'ref2'], cantMake: { ref1: { reason: 'Ill' } },
    }));
    await assertFails(comeAfterAll(dbAs('ref2'), 'ref1'));
    await assertFails(comeAfterAll(dbAs('ref2'), 'ref2', { save: false }));
    await assertFails(comeAfterAll(dbAs('ref1'), 'ref1', { save: false }));
    await kickOffIn(-0.1);
    await assertFails(comeAfterAll(dbAs('ref1')));
    await kickOffIn(0.1);
    await assertSucceeds(comeAfterAll(dbAs('ref1')));
  });
});

describe('Players check (3.6b)', () => {
  const ref = (db) => doc(db, `${D}/playerChecks/f1`);
  const MIN = 60000;

  /** f1 kicks off in [minutes]; ref2 is its commissioner, ref1 its referee. */
  async function seedMatch(minutes = 30) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, `${D}/users/ref2`), { role: 'referee', name: 'Esi Owusu' });
      await setDoc(doc(db, `${D}/fixtures/f1`),
        fixtureData({ kickoffAt: Timestamp.fromMillis(Date.now() + minutes * MIN) }));
      await setDoc(doc(db, `${D}/fixtureOfficials/f1`), {
        fixtureId: 'f1', season: '2026-27',
        officials: { referee: { uid: 'ref1', name: 'Ebo Quaye' }, commissioner: { uid: 'ref2', name: 'Esi Owusu' } },
        officialIds: ['ref1', 'ref2'], updatedBy: 'fa1', updatedAt: Timestamp.now(),
      });
      await setDoc(doc(db, `${D}/teamSheets/f1_royal`), {
        fixtureId: 'f1', teamId: 'royal', starters: ['p1'], bench: ['p3'], savedBy: 'admin1', savedAt: Timestamp.now(),
      });
    });
  }

  function check(db, { player = 'p1', result = 'match', note, teamId = 'royal', by = 'ref2', extra = {} } = {}) {
    return setDoc(ref(db), {
      fixtureId: 'f1',
      results: { [player]: { result, teamId, at: serverTimestamp(), ...(note === undefined ? {} : { note }), ...extra } },
      changed: player, by, byName: 'Esi Owusu', updatedAt: serverTimestamp(),
    }, { merge: true });
  }

  it('the commissioner records Matches, Absent, and Doesn\'t match with a note', async () => {
    await seedMatch();
    const db = dbAs('ref2');
    await assertSucceeds(check(db));
    await assertSucceeds(check(db, { player: 'p3', result: 'absent' }));
    await assertSucceeds(check(db, { player: 'p1', result: 'mismatch', note: 'Face different from the photo' }));
  });

  it("Doesn't match needs a note; the entry holds nothing else", async () => {
    await seedMatch();
    const db = dbAs('ref2');
    await assertFails(check(db, { result: 'mismatch' }));
    await assertFails(check(db, { result: 'mismatch', note: 'no' }));
    await assertFails(check(db, { result: 'struck' }));
    await assertFails(check(db, { extra: { photoUrl: 'x' } }));
  });

  it('only the commissioner: not the referee, the FA or a club', async () => {
    await seedMatch();
    await assertFails(check(dbAs('ref1'), { by: 'ref1' }));
    await assertFails(check(dbAs('fa1'), { by: 'fa1' }));
    await assertFails(check(dbAs('admin1'), { by: 'admin1' }));
    await assertFails(check(dbAs('ref2'), { by: 'ref1' }));
  });

  it('only a player on that team\'s saved sheet, one per write', async () => {
    await seedMatch();
    const db = dbAs('ref2');
    await assertFails(check(db, { player: 'p2' }));
    await assertFails(check(db, { teamId: 'stars' }));
    await assertFails(setDoc(ref(db), {
      fixtureId: 'f1',
      results: {
        p1: { result: 'match', teamId: 'royal', at: serverTimestamp() },
        p3: { result: 'match', teamId: 'royal', at: serverTimestamp() },
      },
      changed: 'p1', by: 'ref2', byName: 'Esi Owusu', updatedAt: serverTimestamp(),
    }));
  });

  it('only from the lock until 2 hours after kick-off', async () => {
    await seedMatch(90); // 1 h 30 before: not yet
    await assertFails(check(dbAs('ref2')));
    await seedMatch(-150); // 2 h 30 after: closed
    await assertFails(check(dbAs('ref2')));
    await seedMatch(-100); // 1 h 40 after: still open
    await assertSucceeds(check(dbAs('ref2')));
  });

  it('with no commissioner the referee does it (4d8); with one, only the commissioner', async () => {
    await seedMatch();
    await assertFails(check(dbAs('ref1'), { by: 'ref1' }));
    await testEnv.withSecurityRulesDisabled((c) => updateDoc(doc(c.firestore(), `${D}/fixtureOfficials/f1`), {
      officials: { referee: { uid: 'ref1', name: 'Ebo Quaye' }, assistant1: { uid: 'ref2', name: 'Esi Owusu' } },
    }));
    await assertFails(check(dbAs('ref2')));
    await assertSucceeds(check(dbAs('ref1'), { by: 'ref1' }));
  });

  it('before anyone is checked (no document yet) the commissioner and FA may look', async () => {
    await seedMatch();
    await assertSucceeds(getDoc(ref(dbAs('ref2'))));
    await assertSucceeds(getDoc(ref(dbAs('ref1'))));
    await assertSucceeds(getDoc(ref(dbAs('fa1'))));
    await assertFails(getDoc(ref(dbAs('admin1'))));
  });

  it('the commissioner reads both sheets and the photos from the lock', async () => {
    await seedMatch();
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/playerPhotos/p1`), {
        teamId: 'royal', photoUrl: 'https://example.com/photo-1.jpg',
        thumbUrl: 'https://example.com/thumb-1.jpg', updatedAt: Timestamp.now(),
      });
    });
    await assertSucceeds(getDoc(doc(dbAs('ref2'), `${D}/teamSheets/f1_royal`)));
    await assertSucceeds(getDoc(doc(dbAs('ref2'), `${D}/fixtureOfficials/f1`)));
    await assertSucceeds(getDoc(doc(dbAs('ref2'), `${D}/playerPhotos/p1`)));
  });

  it('read by the FA and the match officials, not by clubs or other referees', async () => {
    await seedMatch();
    await assertSucceeds(check(dbAs('ref2')));
    await assertSucceeds(getDoc(ref(dbAs('fa1'))));
    await assertSucceeds(getDoc(ref(dbAs('ref1'))));
    await assertSucceeds(getDoc(ref(dbAs('ref2'))));
    await assertFails(getDoc(ref(dbAs('admin1'))));
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `${D}/users/ref3`), { role: 'referee', name: 'Yaw Mensah' });
    });
    await assertFails(getDoc(ref(dbAs('ref3'))));
  });
});

describe('Live log (4a2)', () => {
  const ref = (db) => doc(db, `${D}/liveLogs/f1`);
  const MIN = 60000;
  const REF1 = { uid: 'ref1', name: 'Ebo Quaye' };
  const REF2 = { uid: 'ref2', name: 'Esi Owusu' };
  const REF3 = { uid: 'ref3', name: 'Yaw Mensah' };

  /** f1 kicked off [minutes] ago; ref1 referees, ref2 is the 4th official,
   *  ref3 the commissioner; ref4 has nothing to do with it. */
  async function seedMatch({ minutes = 20, officials = { referee: REF1, fourth: REF2, commissioner: REF3 }, fixture = {} } = {}) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      for (const uid of ['ref2', 'ref3', 'ref4']) {
        await setDoc(doc(db, `${D}/users/${uid}`), { role: 'referee', name: uid });
      }
      await setDoc(doc(db, `${D}/fixtures/f1`),
        fixtureData({ kickoffAt: Timestamp.fromMillis(Date.now() - minutes * MIN), ...fixture }));
      await setDoc(doc(db, `${D}/fixtureOfficials/f1`), {
        fixtureId: 'f1', season: '2026-27', officials,
        officialIds: Object.values(officials).map((o) => o.uid), updatedBy: 'fa1', updatedAt: Timestamp.now(),
      });
      await setDoc(doc(db, `${D}/teamSheets/f1_royal`), {
        fixtureId: 'f1', teamId: 'royal', starters: ['p1', 'p2'], bench: ['p3'], savedBy: 'admin1', savedAt: Timestamp.now(),
      });
    });
  }

  const goal = (changes = {}) => ({ id: 1000, type: 'goal', teamId: 'royal', playerId: 'p1', minute: 23, goal: 'open', ...changes });
  const card = (changes = {}) => ({ id: 1001, type: 'card', teamId: 'royal', playerId: 'p2', minute: 31, card: 'yellow', ...changes });
  const sub = (changes = {}) => ({ id: 1002, type: 'sub', teamId: 'royal', playerId: 'p1', onId: 'p3', minute: 58, ...changes });
  const head = (by = 'ref2', place = 'fourth') => ({ fixtureId: 'f1', by, byName: 'Esi Owusu', place, updatedAt: serverTimestamp() });

  /** The app's save of one event (null removes it): only its own fields. */
  function log(db, e, { by = 'ref2', place = 'fourth', key = `${e.id}`, remove = false, extra = {} } = {}) {
    const top = { ...head(by, place), changed: key, ...extra };
    return setDoc(ref(db), { ...top, events: { [key]: remove ? deleteField() : e } },
      { mergeFields: [...Object.keys(top), new FieldPath('events', key)] });
  }
  function period(db, stage, addedTime, { secondHalfAt } = {}) {
    const data = { ...head(), changed: 'period', stage, addedTime, ...(secondHalfAt ? { secondHalfAt } : {}) };
    return setDoc(ref(db), data, { mergeFields: Object.keys(data) });
  }

  it('the 4th official logs a goal, a card with no reason, a substitution; corrects and removes one', async () => {
    await seedMatch();
    const db = dbAs('ref2');
    await assertSucceeds(log(db, goal()));
    await assertSucceeds(log(db, card()));
    await assertSucceeds(log(db, sub({ reason: 'Head injury', serious: true })));
    await assertSucceeds(log(db, goal({ assistId: 'p2' })));
    await assertSucceeds(log(db, goal({ minute: 45, added: 2, goal: 'penalty' }))); // the assist goes
    await assertSucceeds(log(db, card({ id: 1004, playerId: 'official-1', reason: 'Dissent' })));
    await assertSucceeds(log(db, card(), { remove: true }));
    const saved = (await getDoc(ref(db))).data();
    assert.deepEqual(Object.keys(saved.events).sort(), ['1000', '1002', '1004']);
    assert.equal('assistId' in saved.events['1000'], false);
  });

  it('half-time with its added time, the second half, full time', async () => {
    await seedMatch();
    const db = dbAs('ref2');
    await assertSucceeds(log(db, goal()));
    await assertSucceeds(period(db, 'halfTime', { 0: 2 }));
    await assertSucceeds(period(db, 'second', { 0: 2 }, { secondHalfAt: Timestamp.now() }));
    await assertSucceeds(log(db, card())); // the period stays as it was
    await assertSucceeds(period(db, 'finished', { 0: 2, 1: 5 }));
    await assertFails(period(db, 'finished', { 0: 2, 1: 21 }));
    await assertFails(period(db, 'finished', { 7: 1 }));
    await assertFails(period(db, 'extra', { 0: 2 }));
  });

  it('only the 4th official: not the commissioner, the referee, the FA, a club or another referee', async () => {
    await seedMatch();
    await assertFails(log(dbAs('ref3'), goal(), { by: 'ref3', place: 'commissioner' }));
    await assertFails(log(dbAs('ref3'), goal(), { by: 'ref3' }));
    await assertFails(log(dbAs('ref1'), goal(), { by: 'ref1' }));
    await assertFails(log(dbAs('fa1'), goal(), { by: 'fa1' }));
    await assertFails(log(dbAs('admin1'), goal(), { by: 'admin1' }));
    await assertFails(log(dbAs('ref4'), goal(), { by: 'ref4' }));
    await assertFails(log(dbAs('ref2'), goal(), { by: 'ref1' })); // in someone else's name
  });

  it('no 4th official: the commissioner logs, an FA official too', async () => {
    await seedMatch({ officials: { referee: REF1, commissioner: REF3 } });
    await assertSucceeds(log(dbAs('ref3'), goal(), { by: 'ref3', place: 'commissioner' }));
    await assertFails(log(dbAs('ref3'), card(), { by: 'ref3', place: 'fourth' }));
    await seedMatch({ officials: { referee: REF1, commissioner: { uid: 'fa1', name: 'Ama Boateng' } } });
    await assertSucceeds(log(dbAs('fa1'), card(), { by: 'fa1', place: 'commissioner' }));
  });

  it('a referee alone keeps it (4d8), and nobody else; with a commissioner or a 4th official they do not', async () => {
    await seedMatch({ officials: { referee: REF1 } });
    const db = dbAs('ref1');
    await assertSucceeds(log(db, goal(), { by: 'ref1', place: 'referee' }));
    const half = { ...head('ref1', 'referee'), changed: 'period', stage: 'halfTime', addedTime: { 0: 2 } };
    await assertSucceeds(setDoc(ref(db), half, { mergeFields: Object.keys(half) }));
    await assertFails(log(db, card(), { by: 'ref1', place: 'fourth' }));
    await assertFails(log(dbAs('ref4'), card(), { by: 'ref4', place: 'referee' }));
    await seedMatch({ officials: { referee: REF1, commissioner: REF3 } });
    await assertFails(log(db, card(), { by: 'ref1', place: 'referee' }));
    await seedMatch({ officials: { referee: REF1, fourth: REF2 } });
    await assertFails(log(db, card(), { by: 'ref1', place: 'referee' }));
    // The 4th official didn't come, and there is no commissioner
    await assertFails(updateDoc(doc(dbAs('ref2'), `${D}/fixtureOfficials/f1`), { fourthAbsent: { by: 'ref2', at: serverTimestamp() } }));
    await assertSucceeds(updateDoc(doc(db, `${D}/fixtureOfficials/f1`), { fourthAbsent: { by: 'ref1', at: serverTimestamp() } }));
    await assertSucceeds(log(db, card(), { by: 'ref1', place: 'referee' }));
  });

  const absent = (db, by = 'ref3') => updateDoc(doc(db, `${D}/fixtureOfficials/f1`),
    { fourthAbsent: { by, at: serverTimestamp() } });

  it("the 4th official isn't here: the commissioner says so and logs; they arrive: back again", async () => {
    await seedMatch();
    await assertSucceeds(absent(dbAs('ref3')));
    await assertSucceeds(log(dbAs('ref3'), goal(), { by: 'ref3', place: 'commissioner' }));
    await assertFails(log(dbAs('ref2'), card()));
    await assertSucceeds(updateDoc(doc(dbAs('ref3'), `${D}/fixtureOfficials/f1`), { fourthAbsent: deleteField() }));
    await assertSucceeds(log(dbAs('ref2'), card()));
    await assertFails(log(dbAs('ref3'), sub(), { by: 'ref3', place: 'commissioner' }));
  });

  it("only the commissioner says it, in their own name, from the lock, and nothing else with it", async () => {
    await seedMatch();
    for (const uid of ['ref1', 'ref2', 'ref4', 'admin1']) await assertFails(absent(dbAs(uid), uid));
    await assertFails(absent(dbAs('ref3'), 'ref1'));
    await assertFails(updateDoc(doc(dbAs('ref3'), `${D}/fixtureOfficials/f1`),
      { fourthAbsent: { by: 'ref3', at: serverTimestamp() }, season: '2027-28' }));
    await seedMatch({ minutes: -90 }); // 1 h 30 before kick-off
    await assertFails(absent(dbAs('ref3')));
    await seedMatch({ officials: { referee: REF1, commissioner: REF3 } }); // there is no 4th official
    await assertFails(absent(dbAs('ref3')));
  });

  it("the FA's changes keep the mark or clear it, never invent it", async () => {
    await seedMatch();
    await assertSucceeds(absent(dbAs('ref3')));
    const ref4 = doc(dbAs('fa1'), `${D}/fixtureOfficials/f1`);
    const { fourthAbsent } = (await getDoc(ref4)).data();
    const save = (extra) => setDoc(ref4, {
      fixtureId: 'f1', season: '2026-27', officials: { referee: REF1, fourth: REF2, commissioner: REF3 },
      officialIds: ['ref1', 'ref2', 'ref3'], updatedBy: 'fa1', updatedAt: serverTimestamp(), ...extra,
    });
    await assertSucceeds(save({ fourthAbsent }));
    await assertFails(save({ fourthAbsent: { by: 'fa1', at: Timestamp.now() } }));
    await assertSucceeds(save({}));
  });

  it('from kick-off (5 minutes for a fast clock), and later when the signal is back; not for a postponed match', async () => {
    await seedMatch({ minutes: -30 });
    await assertFails(log(dbAs('ref2'), goal()));
    await seedMatch({ minutes: -3 });
    await assertSucceeds(log(dbAs('ref2'), goal()));
    await seedMatch({ minutes: 600 });
    await assertSucceeds(log(dbAs('ref2'), card()));
    await seedMatch({ fixture: { status: 'postponed' } });
    await assertFails(log(dbAs('ref2'), sub()));
  });

  it('a person on that team\'s sheet, a sensible minute, nothing else in the entry', async () => {
    await seedMatch();
    const db = dbAs('ref2');
    await assertFails(log(db, goal({ playerId: 'p9' })));
    await assertFails(log(db, goal({ teamId: 'other' })));
    await assertFails(log(db, goal({ playerId: 'official-1' })));
    await assertFails(log(db, goal({ minute: 0 })));
    await assertFails(log(db, goal({ minute: 121 })));
    await assertFails(log(db, goal({ added: 21 })));
    await assertFails(log(db, goal({ goal: 'penalty', assistId: 'p2' })));
    await assertFails(log(db, goal({ assistId: 'p1' })));
    await assertFails(log(db, sub({ onId: 'p2' }))); // started
    await assertFails(log(db, card({ card: 'blue' })));
    await assertFails(log(db, card({ reason: 'x'.repeat(61) })));
    await assertFails(log(db, goal({ photoUrl: 'x' })));
    await assertFails(log(db, goal(), { extra: { score: '1-0' } }));
    await assertFails(log(db, goal(), { key: '999' })); // under another ID
  });

  it('HT5: a header (with its assist), a free kick and a missed penalty', async () => {
    await seedMatch();
    const db = dbAs('ref2');
    const miss = (changes = {}) => ({ id: 1005, type: 'miss', teamId: 'royal', playerId: 'p1', minute: 60, ...changes });
    await assertSucceeds(log(db, goal({ goal: 'header', assistId: 'p2' })));
    await assertSucceeds(log(db, goal({ id: 1003, goal: 'freeKick' })));
    await assertSucceeds(log(db, miss()));
    await assertSucceeds(log(db, miss({ minute: 45, added: 1 })));
    await assertSucceeds(log(db, goal({ id: 1005, goal: 'penalty' }))); // corrected: it went in
    await assertSucceeds(log(db, miss())); // and back
    // No assist for a free kick; a miss is never a goal and has no assist
    await assertFails(log(db, goal({ id: 1003, goal: 'freeKick', assistId: 'p2' })));
    await assertFails(log(db, goal({ goal: 'missed' })));
    await assertFails(log(db, miss({ goal: 'penalty' })));
    await assertFails(log(db, miss({ assistId: 'p2' })));
    await assertFails(log(db, miss({ card: 'yellow' })));
    await assertFails(log(db, miss({ reason: 'Saved' })));
    // Only a player on that team's sheet, and only the one who keeps the log
    await assertFails(log(db, miss({ playerId: 'official-1' })));
    await assertFails(log(db, miss({ playerId: 'p9' })));
    await assertFails(log(dbAs('ref1'), miss(), { by: 'ref1' }));
    await assertFails(log(dbAs('admin1'), miss(), { by: 'admin1' }));
  });

  it('one entry per write: no second event, no period slipped in', async () => {
    await seedMatch();
    const db = dbAs('ref2');
    await assertFails(setDoc(ref(db), { ...head(), changed: '1000', events: { 1000: goal(), 1001: card() } }));
    await assertFails(setDoc(ref(db), { ...head(), changed: '1000', events: { 1000: goal() }, stage: 'finished' }));
    await assertFails(setDoc(ref(db), { ...head(), changed: 'period', stage: 'first', addedTime: {}, events: { 1000: goal() } }));
    await assertSucceeds(log(db, goal()));
    await assertFails(setDoc(ref(db), { ...head(), changed: '1001', events: { 1001: card() } })); // drops the goal
    await assertFails(deleteDoc(ref(db)));
  });

  it('read by the officials who keep it, the referee and the FA (HT6); never by a club or another referee', async () => {
    await seedMatch();
    for (const uid of ['ref1', 'ref2', 'ref3']) await assertSucceeds(getDoc(ref(dbAs(uid))));
    await assertSucceeds(log(dbAs('ref2'), goal()));
    for (const uid of ['ref1', 'ref2', 'ref3', 'fa1']) await assertSucceeds(getDoc(ref(dbAs(uid))));
    for (const uid of ['admin1', 'ref4']) await assertFails(getDoc(ref(dbAs(uid))));
  });

  it('closed once the referee has sent the report', async () => {
    await seedMatch({ fixture: { result: { home: 1, away: 0, status: 'submitted', ending: 'fullTime' } } });
    await assertFails(log(dbAs('ref2'), goal()));
  });
});

// ---------- The FA's Remind and the live log (HT6) ----------

describe('Remind and watching live (HT6)', () => {
  const MIN = 60000;
  const DAY = '2026-12-26';

  /** f1 kicks off in [minutes]; ref1 is the referee; Royal may have a sheet. */
  async function seedMatch({ minutes = 120, sheet = false, fixture = {}, last = null } = {}) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, `${D}/fixtures/f1`),
        fixtureData({ kickoffAt: Timestamp.fromMillis(Date.now() + minutes * MIN), ...fixture }));
      await setDoc(doc(db, `${D}/fixtureOfficials/f1`), {
        fixtureId: 'f1', season: '2026-27', officials: { referee: { uid: 'ref1', name: 'Ebo Quaye' } },
        officialIds: ['ref1'], updatedBy: 'fa1', updatedAt: Timestamp.now(),
      });
      if (sheet) await setDoc(doc(db, `${D}/teamSheets/f1_royal`), { fixtureId: 'f1', teamId: 'royal' });
      if (last !== null) {
        await setDoc(doc(db, `${D}/notifications/team-royal_sheetReminder_f1_${DAY}`), {
          audience: 'team:royal', kind: 'sheetReminder', teamId: 'royal', teamName: 'Royal', names: ['x'],
          count: 1, day: DAY, targetId: 'f1', updatedAt: Timestamp.fromMillis(Date.now() - last * MIN),
        });
      }
    });
  }

  const remind = (db, { audience = 'team:royal', kind = 'sheetReminder', match = 'f1', id } = {}) =>
    setDoc(doc(db, `${D}/notifications/${id ?? `${audience.replace(':', '-')}_${kind}_${match}_${DAY}`}`), {
      audience, kind, teamId: audience.startsWith('team:') ? audience.slice(5) : '', teamName: '',
      names: arrayUnion('RUF v GST — It locks at 2:00 pm.'), count: increment(1), day: DAY,
      updatedAt: serverTimestamp(), targetId: match,
    }, { merge: true });
  const remindReferee = (db, options = {}) =>
    remind(db, { audience: 'person:ref1', kind: 'reportReminder', ...options });

  it('the FA reminds a club without a sheet; nobody else can', async () => {
    await seedMatch();
    await assertFails(remind(dbAs('admin1')));
    await assertFails(remind(dbAs('ref1')));
    await assertSucceeds(remind(dbAs('fa1')));
  });

  it('not once the sheet is saved, after the lock, for a cancelled match or for another club', async () => {
    await seedMatch({ sheet: true });
    await assertFails(remind(dbAs('fa1')));
    await testEnv.clearFirestore();
    await seed();
    await seedMatch({ minutes: 50 });
    await assertFails(remind(dbAs('fa1')));
    await seedMatch({ fixture: { status: 'cancelled' } });
    await assertFails(remind(dbAs('fa1')));
    await seedMatch();
    await assertFails(remind(dbAs('fa1'), { audience: 'team:elsewhere' }));
  });

  it('it rests for 10 minutes, and another note ID is no way round it', async () => {
    await seedMatch({ last: 5 });
    await assertFails(remind(dbAs('fa1')));
    await assertFails(remind(dbAs('fa1'), { id: 'team-royal_sheetReminder_again' }));
    await seedMatch({ last: 11 });
    await assertSucceeds(remind(dbAs('fa1')));
    // … and now it rests again, for the other FA official too
    await assertFails(remind(dbAs('off1')));
  });

  it('the referee: only when the report is late, not sent, and only that referee', async () => {
    await seedMatch({ minutes: -20 * 60 });
    await assertFails(remindReferee(dbAs('fa1')));
    await seedMatch({ minutes: -27 * 60, fixture: { result: { home: 1, away: 0, status: 'submitted' } } });
    await assertFails(remindReferee(dbAs('fa1')));
    await seedMatch({ minutes: -27 * 60 });
    await assertFails(remindReferee(dbAs('fa1'), { audience: 'person:off1' }));
    await assertFails(remindReferee(dbAs('admin1')));
    await assertSucceeds(remindReferee(dbAs('fa1')));
    await assertFails(remindReferee(dbAs('fa1')));
  });

  it('the FA sees when it last reminded; a club sees its own, nobody else\'s', async () => {
    await seedMatch({ last: 3 });
    const list = (db) => getDocs(query(collection(db, `${D}/notifications`),
      where('kind', '==', 'sheetReminder'), where('day', '==', DAY)));
    await assertSucceeds(list(dbAs('fa1')));
    await assertFails(list(dbAs('admin2')));
    await assertFails(list(dbAs('ref1')));
    await assertSucceeds(getDoc(doc(dbAs('admin1'), `${D}/notifications/team-royal_sheetReminder_f1_${DAY}`)));
    // Not the clubs' other notes
    await assertFails(getDocs(query(collection(dbAs('fa1'), `${D}/notifications`),
      where('kind', '==', 'playersApproved'))));
  });

  it('the FA watches the live log but never writes it; a club still can\'t read it', async () => {
    await seedMatch({ minutes: -20 });
    await testEnv.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), `${D}/liveLogs/f1`), { fixtureId: 'f1', stage: 'first', events: {} }));
    await assertSucceeds(getDoc(doc(dbAs('fa1'), `${D}/liveLogs/f1`)));
    await assertFails(getDoc(doc(dbAs('admin1'), `${D}/liveLogs/f1`)));
    await assertFails(setDoc(doc(dbAs('fa1'), `${D}/liveLogs/f1`), {
      fixtureId: 'f1', by: 'fa1', byName: 'FA', place: 'fourth', updatedAt: serverTimestamp(), changed: 'period',
      stage: 'halfTime', addedTime: {},
    }));
  });

  it('the FA lists the saved sheets of its matches; a club cannot', async () => {
    await seedMatch({ sheet: true });
    const list = (db) => getDocs(query(collection(db, `${D}/teamSheets`), where('fixtureId', 'in', ['f1', 'f2'])));
    await assertSucceeds(list(dbAs('fa1')));
    await assertFails(list(dbAs('admin2')));
  });
});

describe("A referee's phone number (4b2)", () => {
  const me = (db, uid = 'ref1') => doc(db, `${D}/users/${uid}`);

  it('the referee types their own; the FA reads it; a club does not', async () => {
    await assertSucceeds(updateDoc(me(dbAs('ref1')), { phone: '+233241234567' }));
    assert.equal((await assertSucceeds(getDoc(me(dbAs('fa1'))))).data().phone, '+233241234567');
    await assertFails(getDoc(me(dbAs('admin1'))));
  });

  it('only a real Ghana number, only their own, and never the role with it', async () => {
    const db = dbAs('ref1');
    for (const phone of ['0241234567', '+233', 'call me', 241234567]) await assertFails(updateDoc(me(db), { phone }));
    await assertFails(updateDoc(me(db), { phone: '+233241234567', role: 'faAdmin' }));
    await assertFails(updateDoc(me(db), { role: 'faAdmin' }));
    await assertFails(updateDoc(me(db, 'fa1'), { phone: '+233241234567' }));
    await assertFails(updateDoc(me(dbAs('admin1'), 'admin1'), { phone: '+233241234567' }));
  });

  it('an FA official types their own too, and nothing else with it', async () => {
    const db = dbAs('fa1');
    await assertSucceeds(updateDoc(me(db, 'fa1'), { phone: '+233241234567' }));
    await assertFails(updateDoc(me(db, 'fa1'), { phone: '+233241234567', isChairman: true }));
    await assertFails(updateDoc(me(db, 'fa1'), { phone: '0241234567' }));
    await assertFails(updateDoc(me(db, 'chair'), { phone: '+233241234567' }));
    await assertFails(updateDoc(me(db, 'ref1'), { phone: '+233241234567' }));
  });
});

describe('Match reports: score now, details after approval (4b, 4c)', () => {
  const MIN = 60000;
  const at = (db, c) => doc(db, `${D}/${c}/f1`);
  const EVENTS = [{ id: 1, type: 'goal', teamId: 'royal', playerId: 'p1', minute: 23, goal: 'open' }];

  /** f1 ended 10 minutes ago; ref1 is the main referee, ref2 the 4th. */
  async function seed({ fixture = {} } = {}) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      for (const uid of ['ref2', 'ref4']) await setDoc(doc(db, `${D}/users/${uid}`), { role: 'referee', name: uid });
      await setDoc(doc(db, `${D}/users/clubStars`), { role: 'teamAdmin', teamId: 'stars' });
      await setDoc(doc(db, `${D}/users/clubOther`), { role: 'teamAdmin', teamId: 'other' });
      await updateDoc(doc(db, `${D}/teams/royal`), { shortName: 'RUF', logoUrl: null, kits: ROYAL_KITS });
      await updateDoc(doc(db, `${D}/teams/stars`), { shortName: 'GST', logoUrl: null, kits: STARS_KITS });
      await setDoc(at(db, 'fixtures'), fixtureData({ kickoffAt: Timestamp.fromMillis(Date.now() - 130 * MIN), ...fixture }));
      await setDoc(at(db, 'fixtureOfficials'), {
        fixtureId: 'f1', season: '2026-27',
        officials: { referee: { uid: 'ref1', name: 'Ebo Quaye' }, fourth: { uid: 'ref2', name: 'Esi' } },
        officialIds: ['ref1', 'ref2'], updatedBy: 'fa1', updatedAt: Timestamp.now(),
      });
    });
  }

  /** The app's Send: the report, its private notes and the score. */
  function send(db, { by = 'ref1', score = { home: 2, away: 1 }, onMatch, report = {}, notes = {}, result = {}, skip = [] } = {}) {
    const batch = writeBatch(db);
    if (!skip.includes('report')) {
      batch.set(at(db, 'matchReports'), {
        fixtureId: 'f1', season: '2026-27', teamIds: ['royal', 'stars'], refereeId: by, refereeName: 'Ebo Quaye',
        status: 'submitted', events: EVENTS, addedTime: { 0: 2 }, squads: { royal: {}, stars: {} },
        end: { ending: 'fullTime' }, score, ending: 'fullTime',
        signedAt: Timestamp.fromMillis(Date.now() - MIN), sentAt: serverTimestamp(), ...report,
      });
    }
    if (!skip.includes('notes')) {
      batch.set(at(db, 'matchReportNotes'), {
        fixtureId: 'f1', refereeId: by, incidents: ['Crowd trouble'], notes: 'Late kick-off', serious: [],
        updatedAt: serverTimestamp(), ...notes,
      });
    }
    if (!skip.includes('score')) {
      batch.update(at(db, 'fixtures'), { result: { ...(onMatch ?? score), status: 'submitted', ending: 'fullTime', ...result } });
    }
    return batch.commit();
  }
  function correct(db, score, { sent = { home: 2, away: 1 }, by = 'fa1', skipScore = false } = {}) {
    const batch = writeBatch(db);
    batch.update(at(db, 'matchReports'), { events: [], score, correctedBy: by, correctedAt: serverTimestamp() });
    if (!skipScore) {
      batch.update(at(db, 'fixtures'), { result: { ...score, status: 'submitted', ending: 'fullTime', ...(sent ? { sent } : {}) } });
    }
    return batch.commit();
  }
  function approve(db, { by = 'fa1', both = true } = {}) {
    const batch = writeBatch(db);
    batch.update(at(db, 'matchReports'), { status: 'approved', approvedBy: by, approvedByName: 'Ama Boateng', approvedAt: serverTimestamp() });
    if (both) batch.update(at(db, 'fixtures'), { 'result.status': 'approved' });
    return batch.commit();
  }
  const award = (db, by = 'fa1', extra = {}) => updateDoc(at(db, 'fixtures'),
    { 'result.awarded': { home: 0, away: 3, reason: 'Art. 33', by, at: serverTimestamp(), ...extra } });
  const sendBack = (db, reason = 'Check the scorer at 23') => updateDoc(at(db, 'matchReports'),
    { status: 'returned', returnReason: reason, returnedBy: 'fa1', returnedAt: serverTimestamp() });

  // ---------- matchStats (Season Stats 2, D) ----------

  /** The app's short copy of what send() sent. */
  const STATS = {
    fixtureId: 'f1', season: '2026-27', teamIds: ['royal', 'stars'], events: EVENTS, addedTime: { 0: 2 },
    squads: { royal: { players: [{ id: 'p1', name: 'Kofi', number: 9, starter: true }], officials: [{ id: 'official-0' }] }, stars: {} },
    end: { ending: 'fullTime' },
  };
  const statsOf = (extra = {}) => ({ ...STATS, updatedAt: serverTimestamp(), ...extra });
  function approveWithStats(db, { by = 'fa1', stats = {} } = {}) {
    const batch = writeBatch(db);
    batch.update(at(db, 'matchReports'), { status: 'approved', approvedBy: by, approvedByName: 'Ama Boateng', approvedAt: serverTimestamp() });
    batch.update(at(db, 'fixtures'), { 'result.status': 'approved' });
    batch.set(at(db, 'matchStats'), statsOf(stats));
    return batch.commit();
  }
  const statsList = (db) => getDocs(query(collection(db, `${D}/matchStats`), where('season', '==', '2026-27')));

  it('SS-D: approved with its stats in one batch; the FA, teams and referees read them, also other clubs', async () => {
    await seed();
    await assertSucceeds(send(dbAs('ref1')));
    await assertSucceeds(approveWithStats(dbAs('fa1')));
    for (const uid of ['fa1', 'admin1', 'clubStars', 'clubOther', 'ref1', 'ref4']) {
      assert.equal((await assertSucceeds(getDoc(at(dbAs(uid), 'matchStats')))).data().events.length, 1);
      assert.equal((await assertSucceeds(statsList(dbAs(uid)))).size, 1);
    }
  });

  it('SS-D: nobody without a role reads them', async () => {
    await testEnv.withSecurityRulesDisabled(async (c) => {
      await setDoc(at(c.firestore(), 'matchStats'), { ...STATS, updatedAt: Timestamp.now() });
      await setDoc(doc(c.firestore(), `${D}/users/newcomer`), { name: 'New' });
    });
    for (const db of [dbAs('newcomer'), dbAs('nobody'), testEnv.unauthenticatedContext().firestore()]) {
      await assertFails(getDoc(at(db, 'matchStats')));
      await assertFails(statsList(db));
    }
  });

  it('SS-D: only the FA writes them, only of an approved report, and nobody deletes them', async () => {
    await seed();
    await assertSucceeds(send(dbAs('ref1')));
    await assertFails(setDoc(at(dbAs('fa1'), 'matchStats'), statsOf())); // not approved yet
    await assertSucceeds(approve(dbAs('fa1')));
    for (const uid of ['ref1', 'admin1', 'clubOther']) await assertFails(setDoc(at(dbAs(uid), 'matchStats'), statsOf()));
    await assertSucceeds(setDoc(at(dbAs('fa1'), 'matchStats'), statsOf())); // Repair
    for (const uid of ['ref1', 'admin1']) await assertFails(updateDoc(at(dbAs(uid), 'matchStats'), { events: [] }));
    await assertFails(deleteDoc(at(dbAs('fa1'), 'matchStats')));
    await assertFails(setDoc(doc(dbAs('fa1'), `${D}/matchStats/f9`), statsOf({ fixtureId: 'f9' }))); // no such report
  });

  it('SS-D: what is private has no place in them, and they are of this match', async () => {
    await seed();
    await assertSucceeds(send(dbAs('ref1')));
    const db = dbAs('fa1');
    for (const stats of [
      { refereeId: 'ref1' }, { refereeName: 'Ebo Quaye' }, { incidents: ['Crowd trouble'] }, { notes: 'x' }, { sheetPhotoUrl: 'x' },
      { end: { ending: 'fullTime', notes: 'x' } }, { end: { ending: 'fullTime', reason: 'x' } }, { end: { ending: 'abandoned' } },
      { fixtureId: 'f2' }, { season: '2025-26' }, { teamIds: ['royal', 'other'] }, { squads: { other: {} } },
      { addedTime: { 0: 9 } }, { events: [...EVENTS, ...EVENTS] }, { updatedAt: Timestamp.fromMillis(0) },
    ]) await assertFails(approveWithStats(db, { stats }));
    await assertSucceeds(approveWithStats(db));
  });

  it("SS-D: still refused: other clubs' players and profiles, and a list of all reports", async () => {
    await seed();
    await testEnv.withSecurityRulesDisabled(async (c) => {
      await setDoc(doc(c.firestore(), `${D}/players/secret`), { teamId: 'royal', fullName: 'Kofi', dob: 'x' });
      await setDoc(doc(c.firestore(), `${D}/playerProfiles/secret`), { teamId: 'royal', phone: 'x' });
    });
    await assertSucceeds(send(dbAs('ref1')));
    await assertSucceeds(approveWithStats(dbAs('fa1')));
    for (const uid of ['ref1', 'ref4', 'clubOther']) {
      for (const c of ['players', 'playerProfiles']) {
        await assertFails(getDoc(doc(dbAs(uid), `${D}/${c}/secret`)));
        await assertFails(getDocs(collection(dbAs(uid), `${D}/${c}`)));
      }
      await assertFails(getDocs(collection(dbAs(uid), `${D}/matchReports`)));
      await assertFails(getDocs(query(collection(dbAs(uid), `${D}/matchReports`), where('status', '==', 'approved'))));
    }
  });

  it('a club BEFORE the approval: the score yes, the events no', async () => {
    await seed();
    await assertSucceeds(send(dbAs('ref1')));
    for (const uid of ['admin1', 'clubStars', 'clubOther']) {
      const match = await assertSucceeds(getDoc(at(dbAs(uid), 'fixtures')));
      assert.deepEqual(match.data().result, { home: 2, away: 1, status: 'submitted', ending: 'fullTime' });
      await assertFails(getDoc(at(dbAs(uid), 'matchReports')));
      await assertFails(getDoc(at(dbAs(uid), 'matchReportNotes')));
      await assertFails(getDocs(collection(dbAs(uid), `${D}/matchReports`)));
    }
  });

  it('a club AFTER the approval: both; never the notes; not another club', async () => {
    await seed();
    await assertSucceeds(send(dbAs('ref1')));
    await assertSucceeds(approve(dbAs('fa1')));
    for (const uid of ['admin1', 'clubStars']) {
      assert.equal((await assertSucceeds(getDoc(at(dbAs(uid), 'matchReports')))).data().events.length, 1);
      await assertFails(getDoc(at(dbAs(uid), 'matchReportNotes')));
    }
    await assertFails(getDoc(at(dbAs('clubOther'), 'matchReports')));
    await assertSucceeds(getDoc(at(dbAs('fa1'), 'matchReportNotes')));
    await assertSucceeds(getDoc(at(dbAs('ref1'), 'matchReportNotes')));
    await assertFails(getDoc(at(dbAs('ref2'), 'matchReportNotes')));
  });

  it('only the main referee sends, with all three parts and the same score', async () => {
    await seed();
    await assertFails(send(dbAs('ref2'), { by: 'ref2' }));
    await assertFails(send(dbAs('ref4'), { by: 'ref4' }));
    await assertFails(send(dbAs('admin1'), { by: 'admin1' }));
    await assertFails(send(dbAs('fa1'), { by: 'fa1' }));
    const db = dbAs('ref1');
    await assertFails(send(db, { onMatch: { home: 5, away: 1 } }));
    for (const part of ['report', 'notes', 'score']) await assertFails(send(db, { skip: [part] }));
    await assertFails(send(db, { score: { home: -1, away: 0 } }));
    await assertFails(send(db, { report: { status: 'approved' } }));
    await assertFails(send(db, { result: { status: 'approved' } }));
    await assertFails(send(db, { report: { end: { ending: 'fullTime', notes: 'seen by clubs' } } }));
    await assertFails(send(db, { result: { awarded: { home: 3, away: 0, reason: 'Art. 33', by: 'ref1', at: serverTimestamp() } } }));
    await assertSucceeds(send(db));
    await assertFails(send(db, { score: { home: 9, away: 0 } })); // sent is sent
  });

  it('4b3: with the switch on, no photo of the signed sheet = not sent', async () => {
    const url = 'https://example.com/sheet-1.jpg';
    await seed();
    await seedLeague({ requireSheetPhoto: true });
    const db = dbAs('ref1');
    await assertFails(send(db));
    await assertFails(send(db, { notes: { sheetPhotoUrl: '' } }));
    await assertFails(send(db, { report: { end: { ending: 'fullTime', sheetPhotoUrl: url } }, notes: { sheetPhotoUrl: url } }));
    await assertSucceeds(send(db, { notes: { sheetPhotoUrl: url } }));
    await assertSucceeds(approve(dbAs('fa1')));
    await assertFails(getDoc(at(dbAs('admin1'), 'matchReportNotes'))); // never a club
  });

  it('4d1: each competition has its own photo switch; the old one counts until it is set', async () => {
    const other = { sheetPhotoDivision: false, sheetPhotoJuvenile: true };
    await seed();
    await seedLeague({ sheetPhotoDivision: true, sheetPhotoJuvenile: false });
    await assertFails(send(dbAs('ref1')));
    await seedLeague({ requireSheetPhoto: true, sheetPhotoJuvenile: false });
    await assertFails(send(dbAs('ref1')));
    await seedLeague({ requireSheetPhoto: true, ...other });
    await assertSucceeds(send(dbAs('ref1'))); // a Division match
    await seed({ fixture: { category: 'juvenile' } });
    await testEnv.withSecurityRulesDisabled((c) => deleteDoc(at(c.firestore(), 'matchReports')));
    await assertFails(send(dbAs('ref1')));
    await seedLeague({ requireSheetPhoto: true, sheetPhotoJuvenile: false });
    await assertSucceeds(send(dbAs('ref1')));
  });

  it('4b3: switched off (or never set), it goes without one', async () => {
    await seed();
    await seedLeague({ requireSheetPhoto: false });
    await assertSucceeds(send(dbAs('ref1')));
  });

  it('signed after kick-off and not in the future; signed earlier with no signal is fine', async () => {
    await seed();
    const db = dbAs('ref1');
    await assertFails(send(db, { report: { signedAt: Timestamp.fromMillis(Date.now() - 200 * MIN) } }));
    await assertFails(send(db, { report: { signedAt: Timestamp.fromMillis(Date.now() + 30 * MIN) } }));
    await assertSucceeds(send(db, { report: { signedAt: Timestamp.fromMillis(Date.now() - 9 * MIN) } }));
    await seed({ fixture: { kickoffAt: Timestamp.fromMillis(Date.now() + 60 * MIN) } });
    await testEnv.withSecurityRulesDisabled((c) => deleteDoc(at(c.firestore(), 'matchReports')));
    await assertFails(send(db, { report: { signedAt: Timestamp.now() } }));
  });

  it("only the FA approves: not the referee, not a club, not half of it", async () => {
    await seed();
    await assertSucceeds(send(dbAs('ref1')));
    await assertFails(approve(dbAs('ref1'), { by: 'ref1' }));
    await assertFails(approve(dbAs('admin1'), { by: 'admin1' }));
    await assertFails(approve(dbAs('fa1'), { both: false }));
    await assertFails(updateDoc(at(dbAs('fa1'), 'fixtures'), { 'result.status': 'approved' }));
    await assertSucceeds(approve(dbAs('fa1')));
  });

  it('the FA corrects before approving; a changed score keeps the first one', async () => {
    await seed();
    await assertSucceeds(send(dbAs('ref1')));
    await assertFails(correct(dbAs('ref1'), { home: 1, away: 1 }, { by: 'ref1' }));
    await assertFails(correct(dbAs('admin1'), { home: 1, away: 1 }, { by: 'admin1' }));
    await assertFails(correct(dbAs('fa1'), { home: 1, away: 1 }, { sent: null })); // no record
    await assertFails(correct(dbAs('fa1'), { home: 1, away: 1 }, { sent: { home: 9, away: 9 } }));
    await assertFails(correct(dbAs('fa1'), { home: 1, away: 1 }, { skipScore: true }));
    await assertSucceeds(correct(dbAs('fa1'), { home: 2, away: 1 }, { skipScore: true })); // a scorer only
    await assertSucceeds(correct(dbAs('fa1'), { home: 1, away: 1 }));
    await assertSucceeds(correct(dbAs('fa1'), { home: 1, away: 0 })); // again: still the referee's
    await assertSucceeds(approve(dbAs('fa1')));
    await assertFails(correct(dbAs('fa1'), { home: 3, away: 0 })); // too late
  });

  it('only the FA awards a result, with a reason, in its own name; the played score stays', async () => {
    await seed();
    await assertFails(award(dbAs('fa1'))); // nothing played yet
    await assertSucceeds(send(dbAs('ref1')));
    await assertFails(award(dbAs('admin1'), 'admin1'));
    await assertFails(award(dbAs('ref1'), 'ref1'));
    await assertFails(award(dbAs('fa1'), 'ref1'));
    await assertFails(award(dbAs('fa1'), 'fa1', { reason: '' }));
    await assertFails(updateDoc(at(dbAs('fa1'), 'fixtures'), { 'result.home': 0, 'result.away': 3 }));
    await assertSucceeds(award(dbAs('fa1')));
    await assertSucceeds(approve(dbAs('fa1')));
    await assertSucceeds(award(dbAs('fa1'), 'fa1', { away: 4 })); // after the approval too
    const { result } = (await getDoc(at(dbAs('admin1'), 'fixtures'))).data();
    assert.deepEqual([result.home, result.away, result.awarded.away], [2, 1, 4]);
    await assertSucceeds(updateDoc(at(dbAs('fa1'), 'fixtures'), { 'result.awarded': deleteField() }));
  });

  it('sent back with a reason: the referee sends again; the clubs still see only the score', async () => {
    await seed();
    await assertSucceeds(send(dbAs('ref1')));
    await assertFails(sendBack(dbAs('fa1'), ''));
    await assertSucceeds(sendBack(dbAs('fa1')));
    await assertFails(approve(dbAs('fa1')));
    await assertFails(getDoc(at(dbAs('admin1'), 'matchReports')));
    // The lists on Home (4b2): the referee's own, and the FA's
    const mine = (db, uid, status) => query(collection(db, `${D}/matchReports`),
      where('refereeId', '==', uid), where('status', '==', status));
    assert.equal((await assertSucceeds(getDocs(mine(dbAs('ref1'), 'ref1', 'returned')))).size, 1);
    await assertFails(getDocs(mine(dbAs('ref4'), 'ref1', 'returned')));
    await assertFails(getDocs(mine(dbAs('admin1'), 'ref1', 'returned')));
    assert.equal((await assertSucceeds(getDocs(query(collection(dbAs('fa1'), `${D}/matchReports`),
      where('season', '==', '2026-27'), where('status', '==', 'submitted'))))).size, 0);
    await assertSucceeds(send(dbAs('ref1'), { score: { home: 2, away: 2 } }));
    await assertSucceeds(approve(dbAs('fa1')));
  });

  it("the FA's ordinary changes to a match can't touch the score", async () => {
    await seed();
    await assertSucceeds(send(dbAs('ref1')));
    const { result, ...data } = (await getDoc(at(dbAs('fa1'), 'fixtures'))).data();
    const save = (r) => setDoc(at(dbAs('fa1'), 'fixtures'), { ...data, venue: 'Ojobi Park', updatedBy: 'fa1', updatedAt: serverTimestamp(), ...(r ? { result: r } : {}) });
    await assertFails(save({ ...result, home: 9 }));
    await assertFails(save(null));
    await assertSucceeds(save(result));
  });

  it('4c2: all five officials read an approved report, not before; never the notes', async () => {
    await seed();
    await testEnv.withSecurityRulesDisabled((context) => updateDoc(at(context.firestore(), 'fixtureOfficials'), {
      officials: Object.fromEntries(['referee', 'assistant1', 'assistant2', 'fourth', 'commissioner']
        .map((place, i) => [place, { uid: `ref${i + 1}`, name: `Official ${i + 1}` }])),
      officialIds: ['ref1', 'ref2', 'ref3', 'ref4', 'ref5'],
    }));
    await assertSucceeds(send(dbAs('ref1')));
    for (const uid of ['ref2', 'ref3', 'ref4']) await assertFails(getDoc(at(dbAs(uid), 'matchReports')));
    await assertSucceeds(getDoc(at(dbAs('ref5'), 'matchReports'))); // the commissioner, from Send (4d4)
    await assertFails(getDoc(at(dbAs('ref5'), 'matchReportNotes')));
    await assertSucceeds(approve(dbAs('fa1')));
    for (const uid of ['ref1', 'ref2', 'ref3', 'ref4', 'ref5']) await assertSucceeds(getDoc(at(dbAs(uid), 'matchReports')));
    await assertFails(getDoc(at(dbAs('ref6'), 'matchReports')));
    await assertFails(getDocs(collection(dbAs('ref5'), `${D}/matchReports`)));
    await assertFails(getDoc(at(dbAs('ref5'), 'matchReportNotes')));
  });

  it('the referee may look before sending; an official or a club with nothing to find may not', async () => {
    await seed();
    await assertSucceeds(getDoc(at(dbAs('ref1'), 'matchReports')));
    await assertSucceeds(getDoc(at(dbAs('fa1'), 'matchReports')));
    await assertFails(getDoc(at(dbAs('ref4'), 'matchReports')));
    await assertFails(getDoc(at(dbAs('admin1'), 'matchReports')));
  });
});

describe("The commissioner's report (4d4 to 4d6)", () => {
  const MIN = 60000;
  const ago = (minutes) => Timestamp.fromMillis(Date.now() - minutes * MIN);
  const at = (db, c = 'commissionerReports') => doc(db, `${D}/${c}/f1`);
  const ANSWERS = {
    homeMeeting: 'onTime', awayMeeting: 'late', homeKits: 'yes', awayKits: 'yes', balls: 'yes', protest: 'none',
    vehicle: 'present', vehicleType: 'standby', medic: 'notThere', medicalRoom: 'present', firstAid: 'present',
    aed: 'present', contacts: 'present', pitch: 'fair', lines: 'yes', nets: 'yes', flags: 'yes', benches: 'yes',
    security: 'present', spectators: 'good', unusual: 'nothing', referee: 'veryGood', control: 'good',
  };

  /** f1 kicked off [since] minutes ago; ref3 is its commissioner, ref1 its referee. */
  async function seed({ since = 130, spell = { from: ago(10000) }, category = 'division', fixture = {}, commissioner = 'ref3' } = {}) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      for (const uid of ['ref1', 'ref2', 'ref3', 'ref4']) await setDoc(doc(db, `${D}/users/${uid}`), { role: 'referee', name: uid });
      await setDoc(doc(db, `${D}/settings/league`), { commissionerReportSince: spell ? { [category]: spell } : {} });
      await setDoc(at(db, 'fixtures'), fixtureData({ kickoffAt: ago(since), ...fixture }));
      await setDoc(at(db, 'fixtureOfficials'), {
        fixtureId: 'f1', season: '2026-27',
        officials: {
          referee: { uid: 'ref1', name: 'Ebo Quaye' },
          ...(commissioner ? { commissioner: { uid: commissioner, name: 'Efua Quansah' } } : {}),
        },
        officialIds: ['ref1', ...(commissioner ? [commissioner] : [])], updatedBy: 'fa1', updatedAt: Timestamp.now(),
      });
    });
  }

  const data = (extra = {}, answers = {}) => ({
    fixtureId: 'f1', season: '2026-27', writerId: 'ref3', writerName: 'Efua Quansah', place: 'commissioner',
    status: 'submitted', answers: { ...ANSWERS, ...answers },
    times: { arrivedAt: ago(220), meetingAt: ago(190), kickOff: ago(130), halfTime: ago(83), secondHalf: ago(68) },
    notes: { medic: 'Nobody came' }, rated: { referee: 'ref1' }, names: { referee: 'Ebo Quaye' },
    crowd: 350, signedAt: ago(1), sentAt: serverTimestamp(), ...extra,
  });
  const send = (uid = 'ref3', extra, answers) => setDoc(at(dbAs(uid)), data(extra, answers));
  const setStatus = (status) => testEnv.withSecurityRulesDisabled((c) => updateDoc(at(c.firestore()), { status }));

  it('the commissioner sends it once; again only when the FA sent it back', async () => {
    await seed();
    await assertSucceeds(send());
    await assertFails(send('ref3', { crowd: 400 }));
    await setStatus('read');
    await assertFails(send('ref3', { crowd: 400 }));
    await setStatus('returned');
    await assertSucceeds(send('ref3', { crowd: 400 }));
    await assertFails(deleteDoc(at(dbAs('ref3'))));
  });

  it('nobody else: not the referee, another official, the FA or a club', async () => {
    await seed();
    for (const uid of ['ref1', 'ref4', 'fa1', 'admin1']) await assertFails(send(uid, { writerId: uid, rated: {}, names: {} }));
    await assertFails(send('ref3', { writerId: 'ref1' }));
    await assertFails(setDoc(at(testEnv.unauthenticatedContext().firestore()), data()));
  });

  it('an FA official who is the commissioner sends it too', async () => {
    await seed({ commissioner: 'fa1' });
    await assertSucceeds(send('fa1', { writerId: 'fa1' }));
  });

  it('a referee alone sends it too, as the referee, never rating themselves (4d8)', async () => {
    const mine = { writerId: 'ref1', writerName: 'Ebo Quaye', place: 'referee', rated: {}, names: {} };
    await seed({ commissioner: null });
    await assertSucceeds(getDoc(at(dbAs('ref1')))); // nothing there yet
    await assertFails(send('ref1', { ...mine, place: 'commissioner' }));
    await assertFails(send('ref1', { ...mine, rated: { referee: 'ref1' }, names: { referee: 'Ebo Quaye' } }));
    await assertFails(send('ref4', { ...mine, writerId: 'ref4' }));
    await assertSucceeds(send('ref1', mine));
    await assertFails(getDoc(at(dbAs('ref4'))));
    await testEnv.withSecurityRulesDisabled((c) => deleteDoc(at(c.firestore())));
    await seed(); // a commissioner is there: theirs, not the referee's
    await assertFails(send('ref1', mine));
    await assertFails(send('ref3', { place: 'referee' }));
  });

  it('only where the switch was on at kick-off', async () => {
    await seed({ spell: null });
    await assertFails(send());
    await seed({ category: 'juvenile' }); // on, but for the other competition
    await assertFails(send());
    await seed({ spell: { from: ago(60) } }); // turned on after kick-off
    await assertFails(send());
    await seed({ spell: { from: ago(10000), until: ago(200) } }); // off before it
    await assertFails(send());
    await seed({ spell: { from: ago(10000), until: ago(60) } }); // off only later
    await assertSucceeds(send());
  });

  it('no league settings at all: not asked for', async () => {
    await seed();
    await testEnv.withSecurityRulesDisabled((c) => deleteDoc(doc(c.firestore(), `${D}/settings/league`)));
    await assertFails(send());
  });

  it('after the match; sooner only when abandoned, or when the referee has sent', async () => {
    await seed({ since: 40 });
    await assertFails(send());
    await assertSucceeds(send('ref3', {}, { unusual: 'abandoned' }));
    await testEnv.withSecurityRulesDisabled((c) => deleteDoc(at(c.firestore())));
    await seed({ since: 40, fixture: { result: { home: 1, away: 0, status: 'submitted', ending: 'abandoned' } } });
    await assertSucceeds(send());
  });

  it('not before kick-off, not for a match called off, not signed in the future', async () => {
    await seed({ since: -30 });
    await assertFails(send('ref3', {}, { unusual: 'abandoned' }));
    await seed({ fixture: { status: 'postponed' } });
    await assertFails(send());
    await seed();
    await assertFails(send('ref3', { signedAt: Timestamp.fromMillis(Date.now() + 20 * MIN) }));
    await assertFails(send('ref3', { signedAt: ago(131) }));
    await assertFails(send('ref3', { sentAt: ago(1) }));
  });

  it('every question answered, with known answers and nothing else', async () => {
    await seed();
    const { medic, ...without } = ANSWERS;
    await assertFails(setDoc(at(dbAs('ref3')), { ...data(), answers: without }));
    await assertFails(send('ref3', {}, { pitch: 'awful' }));
    for (const wrong of [
      { status: 'read' }, { place: 'referee' }, { crowd: '350' }, { crowd: -1 }, { times: {} }, { notes: 'x' },
      { notes: { medic: 'x'.repeat(19000) } }, { season: '2025-26' }, { plate: 'x'.repeat(13) }, { left: 'yes' },
      { photoUrl: 'https://example.com' }, { writerName: '' },
    ]) await assertFails(send('ref3', wrong));
  });

  it("rates this match's officials only, never oneself", async () => {
    await seed();
    await assertFails(send('ref3', { rated: { referee: 'ref4' } }));
    await assertFails(send('ref3', { rated: { referee: 'ref3' } }));
    await assertFails(send('ref3', { names: {} }));
    await assertFails(send('ref3', { rated: { commissioner: 'ref1' }, names: { commissioner: 'E' } }));
  });

  it('read by the FA and the writer; never the clubs or the rated officials', async () => {
    await seed();
    await assertSucceeds(getDoc(at(dbAs('ref3')))); // nothing there yet
    await assertFails(getDoc(at(dbAs('ref1'))));
    await assertSucceeds(send());
    for (const uid of ['ref3', 'fa1']) await assertSucceeds(getDoc(at(dbAs(uid))));
    for (const uid of ['ref1', 'ref4', 'admin1']) await assertFails(getDoc(at(dbAs(uid))));
    const all = (db) => collection(db, `${D}/commissionerReports`);
    await assertSucceeds(getDocs(all(dbAs('fa1'))));
    await assertSucceeds(getDocs(query(all(dbAs('ref3')), where('writerId', '==', 'ref3'))));
    await assertFails(getDocs(all(dbAs('ref3'))));
    await assertFails(getDocs(query(all(dbAs('ref1')), where('writerId', '==', 'ref3'))));
  });

  // ---------- The FA (4d5) ----------
  const read = (uid = 'fa1', extra = {}) => updateDoc(at(dbAs(uid)), {
    status: 'read', readBy: uid, readByName: 'Ama Owusu', readAt: serverTimestamp(), ...extra,
  });
  const sendBack = (uid = 'fa1', extra = {}) => updateDoc(at(dbAs(uid)), {
    status: 'returned', returnReason: 'Which goal has the hole?', returnedBy: uid, returnedAt: serverTimestamp(), ...extra,
  });

  it('the FA marks it as read: then it is closed for everyone', async () => {
    await seed();
    await assertSucceeds(send());
    await assertSucceeds(read());
    await assertFails(read());
    await assertFails(sendBack());
    await assertFails(send('ref3', { crowd: 400 }));
  });

  it('the FA sends it back with a reason; corrected, it waits again', async () => {
    await seed();
    await assertSucceeds(send());
    await assertSucceeds(sendBack());
    await assertFails(read()); // it is with the commissioner now
    await assertFails(sendBack());
    await assertSucceeds(send('ref3', { crowd: 400 }));
    const again = (await getDoc(at(dbAs('fa1')))).data();
    assert.equal(again.status, 'submitted');
    assert.equal(again.returnReason, undefined);
    await assertSucceeds(read());
  });

  it("an FA official can't do it with their own report, another one can", async () => {
    await seed({ commissioner: 'fa1' });
    await assertSucceeds(send('fa1', { writerId: 'fa1' }));
    await assertFails(read('fa1'));
    await assertFails(sendBack('fa1'));
    await testEnv.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), `${D}/users/fa9`), { role: 'faAdmin', name: 'Ama Owusu' }));
    await assertSucceeds(read('fa9'));
  });

  it('nobody else, not in another name or at another time, and no word of the report', async () => {
    await seed();
    await assertFails(read()); // nothing sent yet
    await assertSucceeds(send());
    for (const uid of ['ref1', 'ref3', 'ref4', 'admin1']) {
      await assertFails(read(uid));
      await assertFails(sendBack(uid));
    }
    for (const wrong of [{ readBy: 'fa2' }, { readByName: '' }, { readAt: ago(5) }, { crowd: 1 }, { answers: {} }, { returnReason: 'Hm, no' }]) {
      await assertFails(read('fa1', wrong));
    }
    for (const wrong of [{ returnReason: 'x' }, { returnReason: 'x'.repeat(301) }, { returnedBy: 'fa2' }, { returnedAt: ago(5) }, { notes: {} }, { signedAt: ago(1) }]) {
      await assertFails(sendBack('fa1', wrong));
    }
    await assertFails(updateDoc(at(dbAs('fa1')), { status: 'submitted' }));
  });

  it('the lists: To read for the FA, sent back for the writer', async () => {
    await seed();
    await assertSucceeds(send());
    const all = (db) => collection(db, `${D}/commissionerReports`);
    const waiting = (db) => getDocs(query(all(db), where('season', '==', '2026-27'), where('status', '==', 'submitted')));
    assert.equal((await assertSucceeds(waiting(dbAs('fa1')))).size, 1);
    for (const uid of ['ref1', 'ref3', 'admin1']) await assertFails(waiting(dbAs(uid)));
    await assertSucceeds(sendBack());
    const back = (db, uid) => getDocs(query(all(db), where('writerId', '==', uid), where('status', '==', 'returned')));
    assert.equal((await assertSucceeds(back(dbAs('ref3'), 'ref3'))).size, 1);
    await assertFails(back(dbAs('ref1'), 'ref3'));
  });

  // ---------- The FA's Remind (4d6) ----------
  const remind = (uid = 'fa1', { to = 'ref3', day = '2026-12-28', id } = {}) => {
    const db = dbAs(uid);
    return setDoc(doc(db, `${D}/notifications/${id ?? `person-${to}_commissionerReminder_f1_${day}`}`), {
      audience: `person:${to}`, kind: 'commissionerReminder', teamId: '', teamName: '',
      names: arrayUnion('RUF v GST'), count: increment(1), day, updatedAt: serverTimestamp(), targetId: 'f1',
    }, { merge: true });
  };
  const LATE = 27 * 60;

  it('the FA reminds the commissioner of a late report, and it rests for 10 minutes', async () => {
    await seed({ since: LATE });
    for (const uid of ['ref1', 'ref3', 'admin1']) await assertFails(remind(uid));
    await assertSucceeds(remind());
    await assertFails(remind()); // too soon again
    await assertFails(remind('fa1', { id: 'another-id' }));
    await testEnv.withSecurityRulesDisabled((c) => updateDoc(
      doc(c.firestore(), `${D}/notifications/person-ref3_commissionerReminder_f1_2026-12-28`), { updatedAt: ago(11) }));
    await assertSucceeds(remind());
  });

  it('only that commissioner, only when it is late, and not once it was sent', async () => {
    await seed({ since: LATE });
    await assertFails(remind('fa1', { to: 'ref1' }));
    await assertFails(remind('fa1', { to: 'ref4' }));
    await seed({ since: 25 * 60 });
    await assertFails(remind());
    await seed({ since: LATE, fixture: { status: 'cancelled' } });
    await assertFails(remind());
    // The referee's result changes nothing: the commissioner still owes
    await seed({ since: LATE, fixture: { result: { home: 1, away: 0, status: 'approved', ending: 'fullTime' } } });
    await assertSucceeds(send());
    await assertFails(remind());
    await testEnv.withSecurityRulesDisabled((c) => deleteDoc(at(c.firestore())));
    await assertSucceeds(remind());
  });

  it('a referee alone is the one reminded (4d8)', async () => {
    await seed({ since: LATE, commissioner: null });
    await assertFails(remind('fa1', { to: 'ref3' }));
    await assertSucceeds(remind('fa1', { to: 'ref1' }));
  });

  it('not where the switch was off at kick-off', async () => {
    await seed({ since: LATE, spell: null });
    await assertFails(remind());
    await seed({ since: LATE, spell: { from: ago(60) } });
    await assertFails(remind());
    await seed({ since: LATE, spell: { from: ago(10000), until: ago(LATE - 60) } }); // off after it
    await assertSucceeds(remind());
  });

  it('the FA sees when it last reminded; the commissioner reads the note; nobody else', async () => {
    await seed({ since: LATE });
    await assertSucceeds(remind());
    const note = (uid) => getDoc(doc(dbAs(uid), `${D}/notifications/person-ref3_commissionerReminder_f1_2026-12-28`));
    const list = (uid) => getDocs(query(collection(dbAs(uid), `${D}/notifications`),
      where('kind', '==', 'commissionerReminder'), where('day', '==', '2026-12-28')));
    assert.equal((await assertSucceeds(list('fa1'))).size, 1);
    await assertSucceeds(note('ref3'));
    for (const uid of ['ref1', 'admin1']) {
      await assertFails(note(uid));
      await assertFails(list(uid));
    }
  });

  it('the lists behind "late": the whole season for the FA, their own for the writer', async () => {
    await seed();
    await assertSucceeds(send());
    const all = (uid, ...by) => getDocs(query(collection(dbAs(uid), `${D}/commissionerReports`), ...by));
    await assertSucceeds(all('fa1', where('season', '==', '2026-27')));
    await assertSucceeds(all('ref3', where('season', '==', '2026-27'), where('writerId', '==', 'ref3')));
    await assertFails(all('ref3', where('season', '==', '2026-27')));
    await assertFails(all('ref1', where('season', '==', '2026-27')));
  });

  it("the commissioner reads the referee's report once sent, not its notes, and changes nothing", async () => {
    await seed();
    await assertSucceeds(getDoc(at(dbAs('ref3'), 'matchReports'))); // not sent yet
    await testEnv.withSecurityRulesDisabled(async (c) => {
      await setDoc(at(c.firestore(), 'matchReports'), { fixtureId: 'f1', teamIds: ['royal', 'stars'], refereeId: 'ref1', status: 'submitted' });
      await setDoc(at(c.firestore(), 'matchReportNotes'), { fixtureId: 'f1', refereeId: 'ref1', notes: 'For the FA' });
    });
    await assertSucceeds(getDoc(at(dbAs('ref3'), 'matchReports')));
    for (const uid of ['ref4', 'admin1']) await assertFails(getDoc(at(dbAs(uid), 'matchReports')));
    await assertFails(getDoc(at(dbAs('ref3'), 'matchReportNotes')));
    await assertFails(updateDoc(at(dbAs('ref3'), 'matchReports'), { status: 'approved' }));
  });

  it("the ground's name in homeGrounds is the team's own", async () => {
    await testEnv.withSecurityRulesDisabled((c) => updateDoc(doc(c.firestore(), `${D}/teams/royal`), { homeGround: 'Ojobi Park' }));
    const save = (uid, ground, team) => {
      const db = dbAs(uid);
      const batch = writeBatch(db);
      if (team) batch.update(doc(db, `${D}/teams/royal`), { homeGround: team, updatedAt: serverTimestamp() });
      batch.set(doc(db, `${D}/homeGrounds/royal`), { ground, updatedBy: uid, updatedAt: serverTimestamp() }, { merge: true });
      return batch.commit();
    };
    await assertSucceeds(save('admin1', 'Ojobi Park'));
    await assertSucceeds(save('fa1', 'Ojobi Park'));
    await assertFails(save('admin1', 'Apam Park'));
    await assertSucceeds(save('admin1', 'Apam Park', 'Apam Park')); // both change together
  });
});

describe("A player who doesn't match: the FA's note (3.6c)", () => {
  const MIN = 60000;
  const checkRef = (db) => doc(db, `${D}/playerChecks/f1`);
  const noteRef = (db) => doc(db, `${D}/notifications/fa_playerMismatch_all_2026-11-12`);

  beforeEach(async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, `${D}/users/ref2`), { role: 'referee', name: 'Esi Owusu' });
      await setDoc(doc(db, `${D}/fixtures/f1`),
        fixtureData({ kickoffAt: Timestamp.fromMillis(Date.now() + 30 * MIN) }));
      await setDoc(doc(db, `${D}/fixtureOfficials/f1`), {
        fixtureId: 'f1', season: '2026-27',
        officials: { referee: { uid: 'ref1', name: 'Ebo Quaye' }, commissioner: { uid: 'ref2', name: 'Esi Owusu' } },
        officialIds: ['ref1', 'ref2'], updatedBy: 'fa1', updatedAt: Timestamp.now(),
      });
      await setDoc(doc(db, `${D}/teamSheets/f1_royal`), {
        fixtureId: 'f1', teamId: 'royal', starters: ['p1'], bench: ['p3'], savedBy: 'admin1', savedAt: Timestamp.now(),
      });
    });
  });

  const note = (targetId = 'f1') => ({
    audience: 'fa', kind: 'playerMismatch', teamId: '', teamName: 'Esi Owusu',
    names: arrayUnion('#10 Kwame Asante (Royal Unique FC). "Face different from the photo"'),
    count: increment(1), day: '2026-11-12', updatedAt: serverTimestamp(), targetId,
  });

  function record(db, { by = 'ref2', result = 'mismatch', withNote = true, targetId = 'f1' } = {}) {
    const batch = writeBatch(db);
    batch.set(checkRef(db), {
      fixtureId: 'f1',
      results: {
        p1: {
          result, teamId: 'royal', at: serverTimestamp(),
          ...(result === 'mismatch' ? { note: 'Face different from the photo' } : {}),
        },
      },
      changed: 'p1', by, byName: 'Esi Owusu', updatedAt: serverTimestamp(),
    }, { merge: true });
    if (withNote) batch.set(noteRef(db), note(targetId), { merge: true });
    return batch.commit();
  }

  it('a referee alone tells the FA too (4d8)', async () => {
    await testEnv.withSecurityRulesDisabled((c) => updateDoc(doc(c.firestore(), `${D}/fixtureOfficials/f1`), {
      officials: { referee: { uid: 'ref1', name: 'Ebo Quaye' } }, officialIds: ['ref1'],
    }));
    await assertFails(record(dbAs('ref2')));
    await assertSucceeds(record(dbAs('ref1'), { by: 'ref1' }));
  });

  it("the commissioner's Doesn't match tells the FA in the same batch", async () => {
    await assertSucceeds(record(dbAs('ref2')));
  });

  it('no note for Matches or Absent, nor for another match', async () => {
    await assertFails(record(dbAs('ref2'), { result: 'match' }));
    await assertFails(record(dbAs('ref2'), { result: 'absent' }));
    await assertFails(record(dbAs('ref2'), { targetId: 'f9' }));
  });

  it('the note alone is refused, and nobody else may send it', async () => {
    await assertFails(setDoc(noteRef(dbAs('ref2')), note(), { merge: true }));
    await assertFails(record(dbAs('ref1'), { by: 'ref1' }));
    await assertFails(setDoc(noteRef(dbAs('admin1')), note(), { merge: true }));
  });
});

describe('Who may see a match\'s sheets and players check (MD-fix)', () => {
  const MIN = 60000;
  const DAY = 24 * 60 * MIN;
  const ROYAL = (db) => doc(db, `${D}/teamSheets/f1_royal`);
  const STARS = (db) => doc(db, `${D}/teamSheets/f1_stars`);
  const CHECK = (db) => doc(db, `${D}/playerChecks/f1`);
  const OFFS = (db) => doc(db, `${D}/fixtureOfficials/f1`);
  const REF1 = { uid: 'ref1', name: 'Ebo Quaye' };
  const REF2 = { uid: 'ref2', name: 'Esi Owusu' };
  const REF3 = { uid: 'ref3', name: 'Yaw Mensah' };
  let kickoffMs;

  /** f1 kicks off in [minutes] (negative: already played). ref1 referees,
   *  ref2 (a referee) is the commissioner; both sheets and a check saved. */
  async function seed(minutes) {
    kickoffMs = Date.now() + minutes * MIN;
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      // Real kits, so the FA's ordinary match changes (postpone) check out
      await updateDoc(doc(db, `${D}/teams/royal`), { shortName: 'RUF', logoUrl: null, kits: ROYAL_KITS });
      await updateDoc(doc(db, `${D}/teams/stars`), { shortName: 'GST', logoUrl: null, kits: STARS_KITS });
      for (const [uid, name] of [['ref2', 'Esi Owusu'], ['ref3', 'Yaw Mensah'], ['ref4', 'Kofi Asante']]) {
        await setDoc(doc(db, `${D}/users/${uid}`), { role: 'referee', name });
      }
      await setDoc(doc(db, `${D}/fixtures/f1`), fixtureData({ kickoffAt: Timestamp.fromMillis(kickoffMs) }));
      await setDoc(OFFS(db), {
        fixtureId: 'f1', season: '2026-27',
        officials: { referee: REF1, commissioner: REF2 },
        officialIds: ['ref1', 'ref2'], updatedBy: 'fa1', updatedAt: Timestamp.now(),
      });
      for (const team of ['royal', 'stars']) {
        await setDoc(doc(db, `${D}/teamSheets/f1_${team}`), {
          fixtureId: 'f1', teamId: team, starters: ['p1'], bench: [], savedBy: 'admin1', savedAt: Timestamp.now(),
        });
      }
      await setDoc(CHECK(db), {
        fixtureId: 'f1', results: { p1: { result: 'match', teamId: 'royal', at: Timestamp.now() } },
        changed: 'p1', by: 'ref2', byName: 'Esi Owusu', updatedAt: Timestamp.now(),
      });
    });
  }

  const readsAll = async (uid) => {
    await assertSucceeds(getDoc(ROYAL(dbAs(uid))));
    await assertSucceeds(getDoc(STARS(dbAs(uid))));
    await assertSucceeds(getDoc(CHECK(dbAs(uid))));
  };
  const readsNone = async (uid) => {
    await assertFails(getDoc(ROYAL(dbAs(uid))));
    await assertFails(getDoc(STARS(dbAs(uid))));
    await assertFails(getDoc(CHECK(dbAs(uid))));
  };

  /** The FA's save of the officials (the app's OfficialsRepository.save). */
  const appoint = (db, officials, former) => setDoc(OFFS(db), {
    fixtureId: 'f1', season: '2026-27', officials,
    officialIds: Object.values(officials).map((o) => o.uid),
    ...(former === undefined ? {} : { formerOfficialIds: former }),
    updatedBy: 'fa1', updatedAt: serverTimestamp(),
  });

  it('the referee commissioner reads both sheets and the check 1 h before, 3 h after and 3 days after kick-off', async () => {
    for (const minutes of [59, -180, -3 * 24 * 60]) {
      await seed(minutes);
      await readsAll('ref2');
    }
  });

  it('another appointed referee reads them too, from the lock', async () => {
    await seed(59);
    await readsAll('ref1');
    await seed(-3 * 24 * 60);
    await readsAll('ref1');
  });

  it('the officials not before the lock', async () => {
    await seed(3 * 24 * 60);
    await assertFails(getDoc(ROYAL(dbAs('ref2'))));
    await assertFails(getDoc(CHECK(dbAs('ref1'))));
  });

  it('the chairman and an FA official read them any time', async () => {
    await seed(3 * 24 * 60);
    await readsAll('chair');
    await readsAll('off1');
    await seed(-3 * 24 * 60);
    await readsAll('chair');
    await readsAll('fa1');
  });

  it('a referee NOT appointed to the match is refused, before and after', async () => {
    await seed(59);
    await readsNone('ref4');
    await seed(-3 * 24 * 60);
    await readsNone('ref4');
  });

  it('a club: its own sheet always, the opponent\'s only from the lock, never the check', async () => {
    await seed(3 * 24 * 60);
    await assertSucceeds(getDoc(ROYAL(dbAs('admin1'))));
    await assertFails(getDoc(STARS(dbAs('admin1'))));
    await assertFails(getDoc(ROYAL(dbAs('admin2'))));
    await seed(59);
    await assertSucceeds(getDoc(STARS(dbAs('admin1'))));
    await assertSucceeds(getDoc(ROYAL(dbAs('admin2'))));
    await assertFails(getDoc(CHECK(dbAs('admin1'))));
  });

  it('a sheet not saved yet: a club or a referee may look and finds nothing', async () => {
    await seed(59);
    await assertSucceeds(getDoc(doc(dbAs('ref1'), `${D}/teamSheets/f1_nobody`)));
    await assertSucceeds(getDoc(doc(dbAs('admin1'), `${D}/teamSheets/f1_nobody`)));
  });

  it('the commissioner can\'t RECORD after 2 h, but still reads', async () => {
    await seed(-150);
    await assertFails(setDoc(CHECK(dbAs('ref2')), {
      fixtureId: 'f1', results: { p1: { result: 'absent', teamId: 'royal', at: serverTimestamp() } },
      changed: 'p1', by: 'ref2', byName: 'Esi Owusu', updatedAt: serverTimestamp(),
    }, { merge: true }));
    await readsAll('ref2');
  });

  it('a commissioner replaced after the match keeps reading (read-only); the FA must keep them in formerOfficialIds', async () => {
    await seed(-180);
    // Taking ref2 off without keeping them: refused
    await assertFails(appoint(dbAs('fa1'), { referee: REF1, commissioner: REF3 }));
    await assertFails(appoint(dbAs('fa1'), { referee: REF1, commissioner: REF3 }, []));
    // Kept: allowed
    await assertSucceeds(appoint(dbAs('fa1'), { referee: REF1, commissioner: REF3 }, ['ref2']));
    await readsAll('ref2');
    await assertSucceeds(getDoc(OFFS(dbAs('ref2'))));
    await readsAll('ref3');
    // Read-only: no longer the commissioner, can't record
    await assertFails(setDoc(CHECK(dbAs('ref2')), {
      fixtureId: 'f1', results: { p1: { result: 'absent', teamId: 'royal', at: serverTimestamp() } },
      changed: 'p1', by: 'ref2', byName: 'Esi Owusu', updatedAt: serverTimestamp(),
    }, { merge: true }));
    // formerOfficialIds only grows
    await assertFails(appoint(dbAs('fa1'), { referee: REF1, commissioner: REF3 }, []));
    await assertSucceeds(appoint(dbAs('fa1'), { referee: REF1, commissioner: REF3 }, ['ref2']));
  });

  it('one replaced the day before never worked the match: no access', async () => {
    await seed(24 * 60);
    // Before the lock nobody becomes "former"
    await assertFails(appoint(dbAs('fa1'), { referee: REF1, commissioner: REF3 }, ['ref2']));
    await assertSucceeds(appoint(dbAs('fa1'), { referee: REF1, commissioner: REF3 }));
    // The match is played
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), `${D}/fixtures/f1`),
        { kickoffAt: Timestamp.fromMillis(Date.now() - 180 * MIN) });
    });
    await readsNone('ref2');
    await readsAll('ref3');
  });

  it('postponed with no new date after the lock: the officials keep reading the locked sheets', async () => {
    await seed(30);
    const postpone = (db, extra) => updateDoc(doc(db, `${D}/fixtures/f1`), {
      status: 'postponed', kickoffAt: null, note: 'Heavy rain on the pitch',
      updatedBy: 'fa1', updatedAt: serverTimestamp(), ...extra,
    });
    // The lock it keeps must be the real one
    await assertFails(postpone(dbAs('fa1'), { sheetsLockedAt: Timestamp.fromMillis(kickoffMs) }));
    await assertSucceeds(postpone(dbAs('fa1'), { sheetsLockedAt: Timestamp.fromMillis(kickoffMs - 60 * MIN) }));
    await readsAll('ref2');
    await readsAll('ref1');
    await readsNone('ref4');
    await assertSucceeds(getDoc(STARS(dbAs('admin1'))));
  });

  it("the app's postpone (the match with its kept lock, a history line and both clubs' notes) fits in one batch", async () => {
    await seed(30);
    const db = dbAs('fa1');
    const batch = writeBatch(db);
    batch.update(doc(db, `${D}/fixtures/f1`), {
      home: fixtureData().home, away: fixtureData().away, kits: fixtureData().kits,
      status: 'postponed', kickoffAt: null, note: 'Heavy rain on the pitch',
      sheetsLockedAt: Timestamp.fromMillis(kickoffMs - 60 * MIN),
      updatedBy: 'fa1', updatedAt: serverTimestamp(),
    });
    batch.set(doc(db, `${D}/fixtures/f1/history/p1`), {
      what: 'Postponed (new date to come)', reason: 'Heavy rain on the pitch',
      by: 'fa1', byName: 'Kofi Mensah', at: serverTimestamp(),
    });
    for (const team of ['royal', 'stars']) {
      batch.set(doc(db, `${D}/notifications/team-${team}_fixturePostponed_${team}_2026-12-22`), {
        audience: `team:${team}`, kind: 'fixturePostponed', teamId: team, teamName: 'x',
        names: arrayUnion('v Someone (Matchday 4): postponed, new date to come. Heavy rain on the pitch.'),
        count: increment(1), day: '2026-12-22', updatedAt: serverTimestamp(),
      }, { merge: true });
    }
    await assertSucceeds(batch.commit());
    await readsAll('ref2');
  });

  it('postponed before the lock keeps no lock: the officials wait for the new date', async () => {
    await seed(3 * 24 * 60);
    await assertFails(updateDoc(doc(dbAs('fa1'), `${D}/fixtures/f1`), {
      status: 'postponed', kickoffAt: null, note: 'Heavy rain on the pitch',
      sheetsLockedAt: Timestamp.fromMillis(kickoffMs - 60 * MIN),
      updatedBy: 'fa1', updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(dbAs('fa1'), `${D}/fixtures/f1`), {
      status: 'postponed', kickoffAt: null, note: 'Heavy rain on the pitch',
      updatedBy: 'fa1', updatedAt: serverTimestamp(),
    }));
    await assertFails(getDoc(ROYAL(dbAs('ref2'))));
  });

  it('a new match never starts with a kept lock', async () => {
    await assertFails(setDoc(doc(dbAs('fa1'), `${D}/fixtures/fnew`), fixtureData({
      sheetsLockedAt: Timestamp.fromMillis(Date.now()),
    })));
  });
});

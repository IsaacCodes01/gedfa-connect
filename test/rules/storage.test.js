// Storage rules tests for GEDFA Connect (4b3: the signed team sheet).
// They need both emulators, because the rules look into Firestore:
//   firebase emulators:exec --only firestore,storage --project demo-gedfa-rules "cd test/rules && npm run test:storage"

import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';
import { before, after, describe, it } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { doc, setDoc } from 'firebase/firestore';
import { getBytes, ref, uploadBytes } from 'firebase/storage';

const here = dirname(fileURLToPath(import.meta.url));
const D = 'districts/gomoa-east';
let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-gedfa-rules',
    firestore: { rules: readFileSync(resolve(here, '../../firestore.rules'), 'utf8') },
    storage: { rules: readFileSync(resolve(here, '../../storage.rules'), 'utf8') },
  });
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), `${D}/fixtureOfficials/f1`), {
      officials: { referee: { uid: 'ref1', name: 'Ebo' }, fourth: { uid: 'ref2', name: 'Esi' } },
    });
    await setDoc(doc(context.firestore(), `${D}/groupPhotos/f1_royal`), {
      fixtureId: 'f1', teamId: 'royal', commissionerId: 'com1',
    });
    for (const [uid, teamId] of [['admin1', 'royal'], ['admin2', 'stars']]) {
      await setDoc(doc(context.firestore(), `${D}/users/${uid}`), { role: 'teamAdmin', teamId });
    }
  });
});
after(async () => {
  await testEnv.clearStorage();
  await testEnv.clearFirestore();
  await testEnv.cleanup();
});

describe('The signed team sheet (4b3)', () => {
  const file = (uid, name = 'sheet-1.jpg', match = 'f1') =>
    ref(testEnv.authenticatedContext(uid).storage(), `${D}/matchReports/${match}/${name}`);
  const jpg = { contentType: 'image/jpeg' };
  const photo = new Uint8Array(2000);

  it("the match's referee uploads it and reads it back", async () => {
    await assertSucceeds(uploadBytes(file('ref1'), photo, jpg));
    await assertSucceeds(getBytes(file('ref1')));
  });

  it('nobody else uploads or reads it by its path', async () => {
    for (const uid of ['ref2', 'admin1', 'fa1']) {
      await assertFails(uploadBytes(file(uid, 'sheet-2.jpg'), photo, jpg));
      await assertFails(getBytes(file(uid)));
    }
    await assertFails(uploadBytes(file('ref1', 'sheet-3.jpg', 'other'), photo, jpg));
  });

  it('a JPEG with its own name, under 1 MB, and never replaced', async () => {
    await assertFails(uploadBytes(file('ref1', 'sheet-4.png'), photo, { contentType: 'image/png' }));
    await assertFails(uploadBytes(file('ref1', 'virus.jpg'), photo, jpg));
    await assertFails(uploadBytes(file('ref1', 'sheet-5.jpg'), photo, { contentType: 'text/html' }));
    await assertFails(uploadBytes(file('ref1', 'sheet-6.jpg'), new Uint8Array(1024 * 1024 + 1), jpg));
    await assertFails(uploadBytes(file('ref1', 'sheet-1.jpg'), photo, jpg));
  });
});

describe('The group photo when a face does not match (4d7)', () => {
  const file = (uid, name = `${uid}-1.jpg`, id = 'f1_royal') =>
    ref(testEnv.authenticatedContext(uid).storage(), `${D}/groupPhotos/${id}/${name}`);
  const jpg = { contentType: 'image/jpeg' };
  const photo = new Uint8Array(2000);

  it("the commissioner and the player's club add one and read their own", async () => {
    for (const uid of ['com1', 'admin1']) {
      await assertSucceeds(uploadBytes(file(uid), photo, jpg));
      await assertSucceeds(getBytes(file(uid)));
    }
    await assertFails(getBytes(file('admin1', 'com1-1.jpg')));
    await assertFails(getBytes(file('admin2', 'com1-1.jpg')));
  });

  it('nobody else, not in another name, and not where nothing was asked', async () => {
    for (const uid of ['admin2', 'ref1', 'fa1']) await assertFails(uploadBytes(file(uid), photo, jpg));
    await assertFails(uploadBytes(file('com1', 'admin1-2.jpg'), photo, jpg));
    await assertFails(uploadBytes(file('com1', 'com1-2.jpg', 'f2_royal'), photo, jpg));
  });

  it('a JPEG under 1 MB, never replaced', async () => {
    await assertFails(uploadBytes(file('com1', 'com1-3.png'), photo, { contentType: 'image/png' }));
    await assertFails(uploadBytes(file('com1', 'com1-3.jpg'), photo, { contentType: 'text/html' }));
    await assertFails(uploadBytes(file('com1', 'com1-3.jpg'), new Uint8Array(1024 * 1024 + 1), jpg));
    await assertSucceeds(uploadBytes(file('com1', 'com1-4.jpg'), photo, jpg));
    await assertFails(uploadBytes(file('com1', 'com1-4.jpg'), photo, jpg));
  });
});

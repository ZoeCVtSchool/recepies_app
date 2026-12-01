import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test, { after, before, beforeEach } from 'node:test';
import {
  assertFails,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { performance } from 'node:perf_hooks';
import { deleteApp, initializeApp } from 'firebase/app';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';
import {
  connectAuthEmulator,
  createUserWithEmailAndPassword,
  getAuth,
  signInWithEmailAndPassword,
  signOut,
} from 'firebase/auth';

const projectId = 'demo-smartpantry';
const foreignIncidentId = 'uid-b_REP-B-001';
const foreignUid = 'uid-b';
const ownerUid = 'uid-a';
const incident = (creadoPor = ownerUid) => ({
  codigo: 'REP-001',
  equipo: 'Router',
  descripcion: 'No enciende',
  prioridad: 'Media',
  estado: 'Abierto',
  creadoPor,
  creadoEn: serverTimestamp(),
  actualizadoEn: serverTimestamp(),
});

let environment;
let authApp;
let auth;

before(async () => {
  environment = await initializeTestEnvironment({
    projectId,
    firestore: {
      host: '127.0.0.1',
      port: 8083,
      rules: await readFile(new URL('../firestore.rules', import.meta.url), 'utf8'),
    },
  });
  authApp = initializeApp(
    {
      apiKey: 'fake-api-key',
      authDomain: 'localhost',
      projectId,
      appId: '1:123456789:web:rules-tests',
    },
    'auth-rules-tests',
  );
  auth = getAuth(authApp);
  connectAuthEmulator(auth, 'http://127.0.0.1:9099');
});

after(async () => {
  await environment?.cleanup();
  await deleteApp(authApp);
});

beforeEach(async () => {
  await environment.clearFirestore();
  await environment.withSecurityRulesDisabled(async (context) => {
    await setDoc(
      doc(context.firestore(), 'incidencias', foreignIncidentId),
      {
        ...incident(foreignUid),
        creadoEn: new Date(),
        actualizadoEn: new Date(),
      },
    );
  });
});

test('SEG-01: Firebase Authentication permite iniciar sesión con credenciales válidas', async () => {
  const email = `valid-${Date.now()}@example.test`;
  const password = 'TestPass123!';
  await createUserWithEmailAndPassword(auth, email, password);
  await signOut(auth);
  const credential = await signInWithEmailAndPassword(auth, email, password);
  assert.ok(credential.user.uid);
  await signOut(auth);
});

test('SEG-02: Firebase Authentication rechaza una contraseña incorrecta', async () => {
  const email = `invalid-${Date.now()}@example.test`;
  await createUserWithEmailAndPassword(auth, email, 'TestPass123!');
  await signOut(auth);
  await assert.rejects(
    signInWithEmailAndPassword(auth, email, 'WrongPass123!'),
    (error) => ['auth/invalid-credential', 'auth/wrong-password'].includes(error.code),
  );
  await signOut(auth);
});

test('SEG-03: una cuenta autenticada crea una incidencia propia', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();
  await setDoc(doc(database, 'incidencias', 'uid-a_REP-001'), incident());
  assert.equal(
    (await getDoc(doc(database, 'incidencias', 'uid-a_REP-001'))).data().creadoPor,
    ownerUid,
  );
});

test('SEG-04: Firestore rechaza una incidencia con propietario suplantado', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();
  await assertFails(
    setDoc(
      doc(database, 'incidencias', 'uid-a_REP-SPOOF'),
      incident(foreignUid),
    ),
  );
});

test('SEG-05: el propietario no puede leer la incidencia de otra cuenta', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();
  await assertFails(
    getDoc(doc(database, 'incidencias', foreignIncidentId)),
  );
});

test('SEG-06: el propietario no puede actualizar la incidencia ajena', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();
  await assertFails(
    updateDoc(doc(database, 'incidencias', foreignIncidentId), {
      estado: 'Resuelto',
      actualizadoEn: serverTimestamp(),
    }),
  );
});

test('SEG-07: el propietario no puede eliminar la incidencia ajena', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();
  await assertFails(
    deleteDoc(doc(database, 'incidencias', foreignIncidentId)),
  );
});

test('SEG-08: el propietario puede actualizar su propia incidencia', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();
  await environment.withSecurityRulesDisabled(async (context) => {
    await setDoc(
      doc(context.firestore(), 'incidencias', 'uid-a_REP-OWN'),
      {
        ...incident(ownerUid),
        creadoEn: new Date(),
        actualizadoEn: new Date(),
      },
    );
  });
  await updateDoc(doc(database, 'incidencias', 'uid-a_REP-OWN'), {
    estado: 'En atención',
    actualizadoEn: serverTimestamp(),
  });
  assert.equal(
    (await getDoc(doc(database, 'incidencias', 'uid-a_REP-OWN'))).data().estado,
    'En atención',
  );
});

test('SEG-09: Firestore rechaza cambiar el UID propietario', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();
  await environment.withSecurityRulesDisabled(async (context) => {
    await setDoc(
      doc(context.firestore(), 'incidencias', 'uid-a_REP-OWN'),
      {
        ...incident(ownerUid),
        creadoEn: new Date(),
        actualizadoEn: new Date(),
      },
    );
  });
  await assertFails(
    updateDoc(doc(database, 'incidencias', 'uid-a_REP-OWN'), {
      creadoPor: foreignUid,
      actualizadoEn: serverTimestamp(),
    }),
  );
});

test('SEG-10: Firestore rechaza operaciones sin autenticación', async () => {
  const database = environment.unauthenticatedContext().firestore();
  await assertFails(
    getDoc(doc(database, 'incidencias', foreignIncidentId)),
  );
  await assertFails(
    setDoc(
      doc(database, 'incidencias', 'anonymous-incident'),
      incident('anonymous'),
    ),
  );
});

test('DB-09: Firestore rechaza campos incompletos y valores fuera de rango', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();

  await assertFails(
    setDoc(doc(database, 'incidencias', 'uid-a_REP-MISSING'), {
      ...incident(),
      descripcion: '',
    }),
  );
  await assertFails(
    setDoc(doc(database, 'incidencias', 'uid-a_REP-PRIORITY'), {
      ...incident(),
      prioridad: 'Urgente',
    }),
  );
  await assertFails(
    setDoc(doc(database, 'incidencias', 'uid-a_REP-LENGTH'), {
      ...incident(),
      descripcion: 'x'.repeat(2001),
    }),
  );
});

test('DB-10: el propietario consulta documentos existentes e inexistentes', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();
  const existingReference = doc(database, 'incidencias', 'uid-a_REP-EXISTS');
  await setDoc(existingReference, incident());

  const existingSnapshot = await getDoc(existingReference);
  const missingQuery = await getDocs(
    query(
      collection(database, 'incidencias'),
      where('creadoPor', '==', ownerUid),
      where('codigo', '==', 'REP-MISSING'),
    ),
  );
  assert.equal(existingSnapshot.exists(), true);
  assert.equal(missingQuery.empty, true);
});

test('DB-11: el propietario elimina su incidencia y se verifica su ausencia', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();
  const reference = doc(database, 'incidencias', 'uid-a_REP-DELETE');
  await setDoc(reference, incident());
  assert.equal((await getDoc(reference)).exists(), true);

  await deleteDoc(reference);

  const remaining = await getDocs(
    query(
      collection(database, 'incidencias'),
      where('creadoPor', '==', ownerUid),
      where('codigo', '==', 'REP-001'),
    ),
  );
  assert.equal(remaining.empty, true);
});

test('DB-12: registra tres tiempos de lectura de Firestore Emulator', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();
  const reference = doc(database, 'incidencias', 'uid-a_REP-TIMING');
  await setDoc(reference, incident());
  const elapsedMilliseconds = [];

  for (var index = 0; index < 3; index++) {
    const startedAt = performance.now();
    const snapshot = await getDoc(reference);
    elapsedMilliseconds.push(
      Number((performance.now() - startedAt).toFixed(2)),
    );
    assert.equal(snapshot.exists(), true);
  }

  console.log(
    `DB_QUERY_TIMINGS_MS=${JSON.stringify(elapsedMilliseconds)}`,
  );
});

test('DB-02/04/06/08: cada cuenta consulta y sincroniza sus propios documentos', async () => {
  const databaseA = environment.authenticatedContext(ownerUid).firestore();
  const databaseB = environment.authenticatedContext(foreignUid).firestore();
  const incidentA = doc(databaseA, 'incidencias', 'uid-a_REP-A');
  const incidentB = doc(databaseB, 'incidencias', 'uid-b_REP-B');

  await setDoc(incidentA, incident(ownerUid));
  await setDoc(incidentB, incident(foreignUid));
  await updateDoc(incidentA, {
    estado: 'En atención',
    actualizadoEn: serverTimestamp(),
  });

  assert.equal((await getDoc(incidentA)).data().estado, 'En atención');
  assert.equal((await getDoc(incidentB)).data().creadoPor, foreignUid);
  assert.equal((await getDoc(incidentA)).data().creadoPor, ownerUid);
});

test('DB-03/05: las consultas sin filtro de propietario y las lecturas cruzadas se deniegan', async () => {
  const databaseA = environment.authenticatedContext(ownerUid).firestore();
  await assertFails(
    getDocs(query(collection(databaseA, 'incidencias'))),
  );
  await assertFails(
    getDocs(
      query(
        collection(databaseA, 'incidencias'),
        where('creadoPor', '==', foreignUid),
      ),
    ),
  );
});

test('DB-07: actualizaciones parciales concurrentes conservan campos distintos', async () => {
  const database = environment.authenticatedContext(ownerUid).firestore();
  const reference = doc(database, 'incidencias', 'uid-a_REP-CONCURRENT');
  await setDoc(reference, incident());
  await Promise.all([
    updateDoc(reference, {
      estado: 'En atención',
      actualizadoEn: serverTimestamp(),
    }),
    updateDoc(reference, {
      prioridad: 'Alta',
      actualizadoEn: serverTimestamp(),
    }),
  ]);
  const finalData = (await getDoc(reference)).data();
  assert.equal(finalData.estado, 'En atención');
  assert.equal(finalData.prioridad, 'Alta');
});

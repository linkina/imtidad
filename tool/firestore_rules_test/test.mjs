import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { readFileSync } from 'fs';
import { doc, setDoc, getDoc, updateDoc, deleteDoc, deleteField, writeBatch, collection, query, where, getDocs, getCountFromServer, arrayUnion, arrayRemove, increment, runTransaction } from 'firebase/firestore';

const env = await initializeTestEnvironment({ projectId: 'demo-imtidad', firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8085 } });
const db = (uid) => env.authenticatedContext(uid).firestore();
let ok = 0, ko = 0;
async function t(name, p) { try { await p; ok++; console.log('OK ', name); } catch (e) { ko++; console.log('FAIL', name, e.message); } }

const A = db('a'), B = db('b'), C = db('c');
const group = { name: 'Famille', code: 'ABCDEF', ownerUid: 'a', riwaya: 'hafs', round: 1, memberUids: ['a'], kind: 'together', paceUnit: 'juz', perDay: 1, total: 30, startDay: '2026-12-16' };
// création (comme dans l'app : transaction)
await t('create group+code+member', assertSucceeds(runTransaction(A, async (tr) => {
  const c = doc(A, 'codes/ABCDEF'); await tr.get(c);
  tr.set(doc(A, 'groups/g1'), { ...group, createdAt: new Date() });
  tr.set(c, { gid: 'g1' });
  tr.set(doc(A, 'groups/g1/members/a'), { name: 'Amina', doneCount: 0 });
})));
await t('ancien type de cercle refusé', assertFails(setDoc(doc(A, 'groups/gx1'), { ...group, kind: 'free', split: 'juz' })));
await t('rythme invalide refusé', assertFails(setDoc(doc(A, 'groups/gx2'), { ...group, paceUnit: 'surah' })));
await t('date invalide refusée', assertFails(setDoc(doc(A, 'groups/gx3'), { ...group, startDay: 'demain' })));
await t('khatma 2 à la création refusée', assertFails(setDoc(doc(A, 'groups/gx4'), { ...group, round: 2 })));
await t('code pris par autrui refusé', assertFails(setDoc(doc(B, 'codes/ABCDEF'), { gid: 'gx' })));
await t('lire code', assertSucceeds(getDoc(doc(B, 'codes/ABCDEF'))));
await t('lister codes refusé', assertFails(getDocs(collection(B, 'codes'))));
await t('non-membre ne lit pas le cercle', assertFails(getDoc(doc(B, 'groups/g1'))));
// rejoindre
let bt = writeBatch(B); bt.update(doc(B, 'groups/g1'), { memberUids: arrayUnion('b') }); bt.set(doc(B, 'groups/g1/members/b'), { name: 'Bilal', doneCount: 0 });
await t('rejoindre', assertSucceeds(bt.commit()));
await t('membre lit', assertSucceeds(getDoc(doc(B, 'groups/g1'))));
await t('liste mes cercles', assertSucceeds(getDocs(query(collection(B, 'groups'), where('memberUids', 'array-contains', 'b')))));
await t('ajouter quelqu\'un d\'autre refusé', assertFails(updateDoc(doc(C, 'groups/g1'), { memberUids: arrayUnion('c', 'd') })));
await t('membre ne renomme pas', assertFails(updateDoc(doc(B, 'groups/g1'), { name: 'X' })));
await t('créatrice renomme', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { name: 'Famille 2' })));
// lire ensemble : chacun coche ses jours
await t('cocher ses jours lus', assertSucceeds(updateDoc(doc(B, 'groups/g1/members/b'), { readRound: 1, readDays: [1, 2], doneCount: 2 })));
await t('cocher les jours d\'autrui refusé', assertFails(updateDoc(doc(B, 'groups/g1/members/a'), { readRound: 1, readDays: [1] })));
await t('jours lus pas en liste refusé', assertFails(updateDoc(doc(B, 'groups/g1/members/b'), { readDays: 3 })));
await t('autre champ refusé', assertFails(updateDoc(doc(B, 'groups/g1/members/b'), { admin: true })));
await t('non-membre ne lit pas les membres', assertFails(getDocs(collection(C, 'groups/g1/members'))));
await t('plus de parts réparties', assertFails(setDoc(doc(B, 'groups/g1/parts/1_1'), { number: 1, round: 1, uid: 'b', name: 'Bilal', done: false })));
// khatma suivante : la créatrice seule, une à la fois
await t('un membre ne lance pas la khatma suivante', assertFails(updateDoc(doc(B, 'groups/g1'), { round: 2, startDay: '2027-01-15' })));
await t('khatma suivante', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { round: 2, startDay: '2027-01-15' })));
await t('sauter une khatma refusé', assertFails(updateDoc(doc(A, 'groups/g1'), { round: 4, startDay: '2027-01-15' })));
await t('changer le rythme refusé', assertFails(updateDoc(doc(A, 'groups/g1'), { perDay: 2 })));
// quiz
await t('créatrice règle le quiz', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { quizRhythm: 'daily', quizLevel: 'medium' })));
await t('niveau inconnu refusé', assertFails(updateDoc(doc(A, 'groups/g1'), { quizLevel: 'expert' })));
await t('membre ne règle pas le quiz', assertFails(updateDoc(doc(B, 'groups/g1'), { quizRhythm: 'weekly' })));
const qs = { uid: 'b', name: 'Bilal', period: 'w2026-12-14', week: 'w2026-12-14', month: '2026-12', score: 0, correct: 0, done: false, at: new Date() };
await t('commencer le quiz', assertSucceeds(runTransaction(B, async (tr) => { const r = doc(B, 'groups/g1/quizScores/w2026-12-14_b'); await tr.get(r); tr.set(r, qs); })));
await t('commencer avec une note refusé', assertFails(setDoc(doc(B, 'groups/g1/quizScores/w2026-12-21_b'), { ...qs, period: 'w2026-12-21', score: 50 })));
await t('résultat au nom d\'autrui refusé', assertFails(setDoc(doc(A, 'groups/g1/quizScores/w2026-12-14_a'), qs)));
await t('note trop haute refusée', assertFails(updateDoc(doc(B, 'groups/g1/quizScores/w2026-12-14_b'), { score: 151, correct: 10, done: true })));
await t('finir le quiz', assertSucceeds(updateDoc(doc(B, 'groups/g1/quizScores/w2026-12-14_b'), { score: 120, correct: 9, done: true })));
await t('rejouer : note plus basse refusée', assertFails(updateDoc(doc(B, 'groups/g1/quizScores/w2026-12-14_b'), { score: 90, correct: 9, done: true })));
await t('rejouer : meilleure note acceptée', assertSucceeds(updateDoc(doc(B, 'groups/g1/quizScores/w2026-12-14_b'), { score: 140, correct: 9, done: true })));
await t('rejouer : note trop haute refusée', assertFails(updateDoc(doc(B, 'groups/g1/quizScores/w2026-12-14_b'), { score: 151, correct: 9, done: true })));
await t('recommencer refusé', assertFails(setDoc(doc(B, 'groups/g1/quizScores/w2026-12-14_b'), qs)));
await t('membre lit le classement', assertSucceeds(getDocs(query(collection(A, 'groups/g1/quizScores'), where('week', '==', 'w2026-12-14')))));
await t('membre compte les quiz joués', assertSucceeds(getCountFromServer(collection(A, 'groups/g1/quizScores'))));
await t('non-membre ne compte pas les quiz', assertFails(getCountFromServer(collection(C, 'groups/g1/quizScores'))));
await t('non-membre ne lit pas le classement', assertFails(getDocs(collection(C, 'groups/g1/quizScores'))));
// quiz : source des questions, séries figées, questions du cercle
await t('créatrice choisit la banque', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { quizSource: 'bank', quizTheme: 'sira', quizLang: 'ar' })));
await t('source inconnue refusée', assertFails(updateDoc(doc(A, 'groups/g1'), { quizSource: 'web' })));
await t('thème inconnu refusé', assertFails(updateDoc(doc(A, 'groups/g1'), { quizTheme: 'musique' })));
await t('langue inconnue refusée', assertFails(updateDoc(doc(A, 'groups/g1'), { quizLang: 'de' })));
await t('membre ne change pas la source', assertFails(updateDoc(doc(B, 'groups/g1'), { quizSource: 'circle' })));
await t('figer une série', assertSucceeds(setDoc(doc(B, 'groups/g1/quizSets/w_bank_sira_ar'), { ids: ['q1', 'q2', 'q3'], at: new Date() })));
await t('changer une série figée refusé', assertFails(setDoc(doc(A, 'groups/g1/quizSets/w_bank_sira_ar'), { ids: ['q9'], at: new Date() })));
await t('série trop longue refusée', assertFails(setDoc(doc(B, 'groups/g1/quizSets/x'), { ids: Array.from({ length: 11 }, (_, i) => 'q' + i), at: new Date() })));
await t('non-membre ne fige pas', assertFails(setDoc(doc(C, 'groups/g1/quizSets/y'), { ids: [], at: new Date() })));
await t('membre lit la série', assertSucceeds(getDoc(doc(A, 'groups/g1/quizSets/w_bank_sira_ar'))));
const cq = { text: 'Question ?', options: ['A', 'B', 'C'], answer: 1, reference: '', authorUid: 'a', createdAt: new Date() };
await t('créatrice écrit une question', assertSucceeds(setDoc(doc(A, 'groups/g1/circleQuestions/c1'), cq)));
await t('membre n\'écrit pas de question', assertFails(setDoc(doc(B, 'groups/g1/circleQuestions/c2'), { ...cq, authorUid: 'b' })));
await t('bonne réponse hors liste refusée', assertFails(setDoc(doc(A, 'groups/g1/circleQuestions/c3'), { ...cq, answer: 3 })));
await t('une seule réponse refusée', assertFails(setDoc(doc(A, 'groups/g1/circleQuestions/c3'), { ...cq, options: ['A'], answer: 0 })));
await t('question trop longue refusée', assertFails(setDoc(doc(A, 'groups/g1/circleQuestions/c3'), { ...cq, text: 'x'.repeat(301) })));
await t('créatrice modifie sa question', assertSucceeds(updateDoc(doc(A, 'groups/g1/circleQuestions/c1'), { answer: 2 })));
await t('membre lit les questions du cercle', assertSucceeds(getDocs(collection(B, 'groups/g1/circleQuestions'))));
await t('non-membre ne lit pas les questions', assertFails(getDocs(collection(C, 'groups/g1/circleQuestions'))));
await t('membre ne supprime pas une question', assertFails(deleteDoc(doc(B, 'groups/g1/circleQuestions/c1'))));
// hifz du cercle et verset de la semaine
await t('créatrice choisit la sourate du hifz', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { hifzSura: 67, hifzRound: increment(1) })));
await t('sourate 115 refusée', assertFails(updateDoc(doc(A, 'groups/g1'), { hifzSura: 115 })));
await t('membre ne choisit pas la sourate', assertFails(updateDoc(doc(B, 'groups/g1'), { hifzSura: 1 })));
await t('membre valide la sourate', assertSucceeds(updateDoc(doc(B, 'groups/g1/members/b'), { hifzDone: arrayUnion(67) })));
await t('valider pour autrui refusé', assertFails(updateDoc(doc(B, 'groups/g1/members/a'), { hifzDone: arrayUnion(67) })));
await t('créatrice choisit le verset de la semaine', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { weekSura: 2, weekAyah: 255, weekDay: '2026-12-14' })));
await t('verset hors limites refusé', assertFails(updateDoc(doc(A, 'groups/g1'), { weekSura: 2, weekAyah: 300, weekDay: '2026-12-14' })));
await t('date mal écrite refusée', assertFails(updateDoc(doc(A, 'groups/g1'), { weekSura: 1, weekAyah: 1, weekDay: '14/12/2026' })));
await t('membre ne choisit pas le verset', assertFails(updateDoc(doc(B, 'groups/g1'), { weekSura: 1, weekAyah: 1, weekDay: '2026-12-14' })));
// 60 membres au plus
await env.withSecurityRulesDisabled(async (c) => { await setDoc(doc(c.firestore(), 'groups/big'), { ...group, code: 'GGGGGG', memberUids: ['a', ...Array.from({ length: 58 }, (_, i) => 'm' + i)] }); });
bt = writeBatch(B); bt.update(doc(B, 'groups/big'), { memberUids: arrayUnion('b') }); bt.set(doc(B, 'groups/big/members/b'), { name: 'Bilal', doneCount: 0 });
await t('60e membre accepté', assertSucceeds(bt.commit()));
bt = writeBatch(C); bt.update(doc(C, 'groups/big'), { memberUids: arrayUnion('c') }); bt.set(doc(C, 'groups/big/members/c'), { name: 'C', doneCount: 0 });
await t('61e membre refusé', assertFails(bt.commit()));
await t('60e membre lit toujours le cercle', assertSucceeds(getDoc(doc(B, 'groups/big'))));
// changer son nom
await t('changer mon nom', assertSucceeds(updateDoc(doc(B, 'groups/g1/members/b'), { name: 'Bilal B' })));
// C rejoint puis la créatrice le retire
bt = writeBatch(C); bt.update(doc(C, 'groups/g1'), { memberUids: arrayUnion('c') }); bt.set(doc(C, 'groups/g1/members/c'), { name: 'C', doneCount: 0 });
await t('C rejoint', assertSucceeds(bt.commit()));
bt = writeBatch(A); bt.delete(doc(A, 'groups/g1/members/c')); bt.update(doc(A, 'groups/g1'), { memberUids: arrayRemove('c') });
await t('créatrice retire C', assertSucceeds(bt.commit()));
// quitter puis revenir avec le code ; code ressaisi sans avoir quitté : les
// règles refusent, l'app vérifie donc d'abord si elle peut lire le cercle
const joinC = () => { const b = writeBatch(C); b.update(doc(C, 'groups/g1'), { memberUids: arrayUnion('c') }); b.set(doc(C, 'groups/g1/members/c'), { name: 'C', doneCount: 0 }); return b.commit(); };
const leaveC = () => { const b = writeBatch(C); b.delete(doc(C, 'groups/g1/members/c')); b.update(doc(C, 'groups/g1'), { memberUids: arrayRemove('c') }); return b.commit(); };
await t('C revient', assertSucceeds(joinC()));
await t('C, déjà membre, lit le cercle', assertSucceeds(getDoc(doc(C, 'groups/g1'))));
await t('C, déjà membre, ne s\'ajoute pas deux fois', assertFails(joinC()));
await t('C quitte', assertSucceeds(leaveC()));
await t('C parti ne lit plus le cercle', assertFails(getDoc(doc(C, 'groups/g1'))));
await t('C revient après avoir quitté', assertSucceeds(joinC()));
await t('C quitte à nouveau', assertSucceeds(leaveC()));
await t('B ne peut pas retirer A', assertFails(updateDoc(doc(B, 'groups/g1'), { memberUids: arrayRemove('a') })));
// la créatrice part : transmet puis se retire
await t('transmettre', assertSucceeds(updateDoc(doc(A, 'groups/g1'), { ownerUid: 'b' })));
bt = writeBatch(A); bt.delete(doc(A, 'groups/g1/members/a')); bt.update(doc(A, 'groups/g1'), { memberUids: arrayRemove('a') });
await t('A quitte', assertSucceeds(bt.commit()));
// B supprime
for (const sub of ['parts', 'quizScores', 'quizSets', 'circleQuestions', 'members']) { const s = await getDocs(collection(B, 'groups/g1/' + sub)); const b2 = writeBatch(B); s.docs.forEach(d => b2.delete(d.ref)); await t('suppr ' + sub, assertSucceeds(b2.commit())); }
bt = writeBatch(B); bt.delete(doc(B, 'codes/ABCDEF')); bt.delete(doc(B, 'groups/g1'));
await t('supprimer cercle + code', assertSucceeds(bt.commit()));
// ---- ancien cercle (parts réparties) converti par la créatrice ----
const old = { name: 'Jour', code: 'DDDDDD', ownerUid: 'a', split: 'hizb', riwaya: 'hafs', round: 0, memberUids: ['a', 'b'], leaderboard: false, kind: 'daily', target: 3, delayDays: 0, total: 60, roundMembers: [], roundStart: null, deadline: null };
await env.withSecurityRulesDisabled(async (c) => {
  const f = c.firestore();
  await setDoc(doc(f, 'groups/d1'), old);
  await setDoc(doc(f, 'groups/d1/parts/1_1'), { number: 1, round: 1, uid: 'b', name: 'B', done: true });
  const { kind: _k, ...free } = old;
  await setDoc(doc(f, 'groups/f1'), { ...free, code: 'FFFFFF', split: 'juz', round: 3 });
});
const conv = { kind: 'together', paceUnit: 'hizb', perDay: 1, total: 60, startDay: '2026-12-16', round: 1 };
await t('un membre ne convertit pas', assertFails(updateDoc(doc(B, 'groups/d1'), conv)));
await t('conversion sans date refusée', assertFails(updateDoc(doc(A, 'groups/d1'), { ...conv, startDay: null })));
await t('conversion avec autre champ refusée', assertFails(updateDoc(doc(A, 'groups/d1'), { ...conv, name: 'X' })));
await t('la créatrice convertit', assertSucceeds(updateDoc(doc(A, 'groups/d1'), conv)));
await t('reconvertir refusé', assertFails(updateDoc(doc(A, 'groups/d1'), { ...conv, perDay: 2 })));
await t('ancien cercle libre converti (khatmas gardées)', assertSucceeds(updateDoc(doc(A, 'groups/f1'), { ...conv, paceUnit: 'juz', total: 30, round: 3 })));
await t('B efface son ancienne part', assertSucceeds(deleteDoc(doc(B, 'groups/d1/parts/1_1'))));
// signalements
await t('signaler une question de quiz', assertSucceeds(setDoc(doc(B, 'reports/rq'), { kind: 'quiz', target: 'hafs:nextVerse:2:255', reason: 'quizWrong', details: '', riwaya: 'hafs', extra: {}, reporterUid: 'b', status: 'new', createdAt: new Date() })));
const rep = { kind: 'verse', target: '2:255', reason: 'verseText', details: 'x', riwaya: 'hafs', extra: {}, reporterUid: 'b', status: 'new', createdAt: new Date() };
await t('envoyer un signalement', assertSucceeds(setDoc(doc(B, 'reports/r1'), rep)));
await t('signalement au nom d\'autrui refusé', assertFails(setDoc(doc(B, 'reports/r2'), { ...rep, reporterUid: 'a' })));
await t('signalement trop long refusé', assertFails(setDoc(doc(B, 'reports/r3'), { ...rep, details: 'x'.repeat(501) })));
await t('lire les signalements refusé (non admin)', assertFails(getDoc(doc(B, 'reports/r1'))));
await env.withSecurityRulesDisabled(async (c) => { await setDoc(doc(c.firestore(), 'admins/z'), {}); });
const Z = db('z');
await t('admin lit', assertSucceeds(getDoc(doc(Z, 'reports/r1'))));
await t('admin marque traité', assertSucceeds(updateDoc(doc(Z, 'reports/r1'), { status: 'done' })));
// messages du formulaire
const msg = { topic: 'question', message: 'Salam', email: '', lang: 'fr', version: '0.1.0+1', senderUid: 'b', status: 'new', createdAt: new Date() };
await t('envoyer un message', assertSucceeds(setDoc(doc(B, 'messages/m1'), msg)));
await t('message vide refusé', assertFails(setDoc(doc(B, 'messages/m2'), { ...msg, message: '' })));
await t('lire le message d\'un autre refusé', assertFails(getDoc(doc(A, 'messages/m1'))));
await t('l\'auteur relit son message', assertSucceeds(getDoc(doc(B, 'messages/m1'))));
await t('l\'auteur liste ses messages', assertSucceeds(getDocs(query(collection(B, 'messages'), where('senderUid', '==', 'b')))));
await t('lister tous les messages refusé (non admin)', assertFails(getDocs(collection(B, 'messages'))));
await t('message avec nom', assertSucceeds(setDoc(doc(B, 'messages/m3'), { ...msg, name: 'Sarah', email: 's@exemple.org' })));
await t('nom trop long refusé', assertFails(setDoc(doc(B, 'messages/m4'), { ...msg, name: 'x'.repeat(101) })));
await t('l\'auteur ne se répond pas', assertFails(updateDoc(doc(B, 'messages/m1'), { reply: 'ok' })));
await t('admin lit les messages', assertSucceeds(getDoc(doc(Z, 'messages/m1'))));
await t('admin répond', assertSucceeds(updateDoc(doc(Z, 'messages/m1'), { reply: 'Wa alaykum salam', repliedAt: new Date(), status: 'done' })));
await t('admin ne change pas le message', assertFails(updateDoc(doc(Z, 'messages/m1'), { message: 'autre' })));
// testeurs (désignés par l'admin, voir reviewers)
await t('non testeur refusé', assertFails(setDoc(doc(A, 'testers/a'), { name: 'A', updatedAt: new Date(), hafs: {}, warsh: {} })));
await env.withSecurityRulesDisabled(async (c) => { await setDoc(doc(c.firestore(), 'reviewers/a'), { name: 'A' }); });
await t('testeur', assertSucceeds(setDoc(doc(A, 'testers/a'), { name: 'A', updatedAt: new Date(), hafs: {}, warsh: {} })));
// suppression du compte
await t('B ne supprime pas la fiche testeur de A', assertFails(deleteDoc(doc(B, 'testers/a'))));
await t('supprimer sa fiche testeur', assertSucceeds(deleteDoc(doc(A, 'testers/a'))));
const D = db('d'), E = db('e');
await t('D crée un cercle', assertSucceeds(runTransaction(D, async (tr) => {
  const c = doc(D, 'codes/DELETE'); await tr.get(c);
  tr.set(doc(D, 'groups/g9'), { ...group, code: 'DELETE', ownerUid: 'd', memberUids: ['d'], createdAt: new Date() });
  tr.set(c, { gid: 'g9' });
  tr.set(doc(D, 'groups/g9/members/d'), { name: 'Dounia', doneCount: 0 });
})));
bt = writeBatch(E); bt.update(doc(E, 'groups/g9'), { memberUids: arrayUnion('e') }); bt.set(doc(E, 'groups/g9/members/e'), { name: 'E', doneCount: 0 });
await t('E rejoint', assertSucceeds(bt.commit()));
await t('D coche ses jours', assertSucceeds(updateDoc(doc(D, 'groups/g9/members/d'), { readRound: 1, readDays: [1], doneCount: 1 })));
await t('suppression : confier le cercle', assertSucceeds(updateDoc(doc(D, 'groups/g9'), { ownerUid: 'e' })));
bt = writeBatch(D); bt.delete(doc(D, 'groups/g9/members/d')); bt.update(doc(D, 'groups/g9'), { memberUids: arrayRemove('d') });
await t('suppression : quitter le cercle', assertSucceeds(bt.commit()));
await t('E reste créatrice', assertSucceeds(updateDoc(doc(E, 'groups/g9'), { name: 'Suite' })));
// banque de questions : A testeur, Z admin, B simple utilisateur
const bq = { text: 'Question ?', options: ['A', 'B'], answer: 0, reference: 'Livre, p. 1', theme: 'sira', level: 'beginner', lang: 'fr', status: 'draft', authorUid: 'a', authorName: 'A', createdAt: new Date() };
await t('testeur propose une question', assertSucceeds(setDoc(doc(A, 'quizQuestions/b1'), bq)));
await t('testeur ne valide pas lui-même', assertFails(setDoc(doc(A, 'quizQuestions/b2'), { ...bq, status: 'validated' })));
await t('source obligatoire', assertFails(setDoc(doc(A, 'quizQuestions/b2'), { ...bq, reference: '' })));
await t('thème inconnu refusé (banque)', assertFails(setDoc(doc(A, 'quizQuestions/b2'), { ...bq, theme: 'musique' })));
await t('non testeur n\'écrit pas', assertFails(setDoc(doc(B, 'quizQuestions/b3'), { ...bq, authorUid: 'b' })));
await t('signaler un brouillon refusé', assertFails(updateDoc(doc(B, 'quizQuestions/b1'), { reported: true })));
await t('brouillon invisible pour tous', assertFails(getDoc(doc(B, 'quizQuestions/b1'))));
await t('testeur lit les brouillons', assertSucceeds(getDocs(collection(A, 'quizQuestions'))));
await t('testeur corrige son brouillon', assertSucceeds(updateDoc(doc(A, 'quizQuestions/b1'), { text: 'Question corrigée ?' })));
await t('testeur ne valide pas son brouillon', assertFails(updateDoc(doc(A, 'quizQuestions/b1'), { status: 'validated' })));
await t('changer l\'autrice refusé', assertFails(updateDoc(doc(Z, 'quizQuestions/b1'), { authorUid: 'z' })));
await t('admin valide', assertSucceeds(updateDoc(doc(Z, 'quizQuestions/b1'), { status: 'validated' })));
await t('question validée lisible par tous', assertSucceeds(getDoc(doc(B, 'quizQuestions/b1'))));
await t('liste des validées', assertSucceeds(getDocs(query(collection(B, 'quizQuestions'), where('status', '==', 'validated'), where('lang', '==', 'fr')))));
await t('liste complète refusée (non testeur)', assertFails(getDocs(collection(B, 'quizQuestions'))));
await t('joueur signale une question validée', assertSucceeds(updateDoc(doc(B, 'quizQuestions/b1'), { reported: true })));
await t('joueur ne modifie pas la question', assertFails(updateDoc(doc(B, 'quizQuestions/b1'), { answer: 1 })));
await t('joueur ne lève pas le signalement', assertFails(updateDoc(doc(B, 'quizQuestions/b1'), { reported: false })));
await t('admin relit et remet en jeu', assertSucceeds(updateDoc(doc(Z, 'quizQuestions/b1'), { reported: false })));
await t('testeur ne modifie plus une validée', assertFails(updateDoc(doc(A, 'quizQuestions/b1'), { text: 'Autre ?' })));
await t('testeur ne supprime pas une validée', assertFails(deleteDoc(doc(A, 'quizQuestions/b1'))));
await t('admin écrit une question validée', assertSucceeds(setDoc(doc(Z, 'quizQuestions/b4'), { ...bq, authorUid: 'z', status: 'validated' })));
await t('admin supprime', assertSucceeds(deleteDoc(doc(Z, 'quizQuestions/b1'))));
// sauvegarde en ligne
const part = { data: '{"format":1,"stores":{}}', index: 0 };
await t('écrire un morceau de sa sauvegarde', assertSucceeds(setDoc(doc(A, 'backups/a/parts/x_0'), part)));
await t('écrire sa fiche de sauvegarde', assertSucceeds(setDoc(doc(A, 'backups/a'), { format: 1, savedAt: new Date(), records: 3, parts: ['x_0'] })));
await t('lire sa sauvegarde', assertSucceeds(getDoc(doc(A, 'backups/a/parts/x_0'))));
await t('lire la sauvegarde d\'autrui refusé', assertFails(getDoc(doc(B, 'backups/a'))));
await t('lire un morceau d\'autrui refusé', assertFails(getDoc(doc(B, 'backups/a/parts/x_0'))));
await t('écrire chez autrui refusé', assertFails(setDoc(doc(B, 'backups/a/parts/y_0'), part)));
await t('champ inconnu refusé', assertFails(setDoc(doc(A, 'backups/a'), { format: 1, savedAt: new Date(), records: 3, parts: [], extra: 1 })));
await t('morceau trop gros refusé', assertFails(setDoc(doc(A, 'backups/a/parts/x_1'), { data: 'x'.repeat(300001), index: 1 })));
await t('supprimer sa sauvegarde', assertSucceeds(deleteDoc(doc(A, 'backups/a/parts/x_0'))));
// dates hégiriennes officielles
await env.withSecurityRulesDisabled(async (c) => { await setDoc(doc(c.firestore(), 'config/hijri'), { format: 1, countries: {} }); });
await t('lire les dates officielles', assertSucceeds(getDoc(doc(A, 'config/hijri'))));
await t('modifier les dates officielles refusé', assertFails(setDoc(doc(A, 'config/hijri'), { format: 1, countries: { MA: { '1400-01': '2000-01-01' } } })));
await t('admin fixe un début de mois', assertSucceeds(setDoc(doc(Z, 'config/hijri'), { format: 1, countries: { MA: { '1400-01': '2000-01-01' } } }, { merge: true })));
await t('admin retire un début de mois', assertSucceeds(setDoc(doc(Z, 'config/hijri'), { format: 1, countries: { MA: { '1400-01': deleteField() } } }, { merge: true })));
await t('champ inconnu refusé dans les dates', assertFails(setDoc(doc(Z, 'config/hijri'), { format: 1, countries: {}, extra: 1 })));
console.log(`\n${ok} OK, ${ko} échecs`);
await env.cleanup();
process.exit(ko ? 1 : 0);

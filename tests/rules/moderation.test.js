const {describe, it, before, after, beforeEach} = require('node:test');
const h = require('./helpers');

const {assertFails, assertSucceeds, as, doc, getDoc, setDoc, updateDoc, writeBatch} = h;

let env;
before(async () => { env = await h.createEnv(); });
after(async () => { await env.cleanup(); });
beforeEach(async () => { await h.seed(env); });

const entry = (id, rating, hidden = false) => ({
  id, userId: 'guest', userName: 'Guest', rating, comment: 'ok', date: '2026-01-01', hidden,
});

// Two reviews (5 and 2 stars) on stay1: count 2, sum 7.
async function plantReviews(hiddenId) {
  const a = entry('BM-R1', 5, hiddenId === 'BM-R1');
  const b = entry('BM-R2', 2, hiddenId === 'BM-R2');
  const visible = [a, b].filter((r) => !r.hidden);
  const sum = visible.reduce((t, r) => t + r.rating, 0);
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'stays', 'stay1', 'reviews', 'BM-R1'), a);
    await setDoc(doc(db, 'stays', 'stay1', 'reviews', 'BM-R2'), b);
    await updateDoc(doc(db, 'stays', 'stay1'), {
      reviewCount: visible.length, ratingSum: sum, rating: visible.length ? sum / visible.length : 0,
      reviews: [a, b],
    });
  });
}

async function moderate(db, code, hide, {stay = {}, review = {}, skipReview = false, skipStay = false} = {}) {
  const snap = (await getDoc(doc(db, 'stays', 'stay1'))).data();
  const list = snap.reviews;
  const target = list.find((r) => r.id === code);
  const delta = hide ? -1 : 1;
  const count = snap.reviewCount + delta;
  const sum = snap.ratingSum + delta * target.rating;
  const batch = writeBatch(db);
  if (!skipReview) batch.update(doc(db, 'stays', 'stay1', 'reviews', code), {hidden: hide, ...review});
  if (!skipStay) {
    batch.update(doc(db, 'stays', 'stay1'), {
      reviewCount: count, ratingSum: sum, rating: count === 0 ? 0 : sum / count,
      reviews: list.map((r) => (r.id === code ? {...r, hidden: hide} : r)),
      moderatedReview: code, ...stay,
    });
  }
  return batch.commit();
}

describe('review moderation', () => {
  it('lets an admin hide a review and recomputes the rating', async () => {
    await plantReviews(null);
    const db = as(env, 'admin');
    await assertSucceeds(moderate(db, 'BM-R1', true));
    const stay = (await getDoc(doc(db, 'stays', 'stay1'))).data();
    if (stay.reviewCount !== 1 || stay.ratingSum !== 2 || stay.rating !== 2) {
      throw new Error('unexpected ' + JSON.stringify(stay));
    }
  });

  it('lets an admin restore a hidden review', async () => {
    await plantReviews('BM-R1');
    await assertSucceeds(moderate(as(env, 'admin'), 'BM-R1', false));
    const stay = (await getDoc(doc(as(env, 'admin'), 'stays', 'stay1'))).data();
    if (stay.reviewCount !== 2 || stay.ratingSum !== 7 || stay.rating !== 3.5) {
      throw new Error('unexpected ' + JSON.stringify(stay));
    }
  });

  it('hiding the last review gives a rating of 0', async () => {
    await plantReviews('BM-R1');
    await assertSucceeds(moderate(as(env, 'admin'), 'BM-R2', true));
    const stay = (await getDoc(doc(as(env, 'admin'), 'stays', 'stay1'))).data();
    if (stay.reviewCount !== 0 || stay.rating !== 0) throw new Error('unexpected ' + JSON.stringify(stay));
  });

  it('rejects anyone who is not an admin', async () => {
    await plantReviews(null);
    await assertFails(moderate(as(env, 'host'), 'BM-R1', true));
    await assertFails(moderate(as(env, 'guest'), 'BM-R1', true));
  });

  it('rejects a wrong rating, count or list', async () => {
    await plantReviews(null);
    const db = as(env, 'admin');
    await assertFails(moderate(db, 'BM-R1', true, {stay: {rating: 5, ratingSum: 7}}));
    await assertFails(moderate(db, 'BM-R1', true, {stay: {reviewCount: 0, ratingSum: 0, rating: 0}}));
    await assertFails(moderate(db, 'BM-R1', true, {stay: {reviews: []}}));
    await assertFails(moderate(db, 'BM-R1', true, {stay: {rating: 4.9}}));
  });

  it('rejects moving the figures without flipping the review, and the reverse', async () => {
    await plantReviews(null);
    const db = as(env, 'admin');
    await assertFails(moderate(db, 'BM-R1', true, {skipReview: true}));
    await assertFails(moderate(db, 'BM-R1', true, {skipStay: true}));
  });

  it('rejects flipping a different review than the one named', async () => {
    await plantReviews(null);
    const db = as(env, 'admin');
    const batch = writeBatch(db);
    batch.update(doc(db, 'stays', 'stay1', 'reviews', 'BM-R2'), {hidden: true});
    batch.update(doc(db, 'stays', 'stay1'), {
      reviewCount: 1, ratingSum: 2, rating: 2, moderatedReview: 'BM-R1',
      reviews: [{...entry('BM-R1', 5), hidden: true}, entry('BM-R2', 2)],
    });
    await assertFails(batch.commit());
  });

  it('rejects editing other fields of a review or the stay', async () => {
    await plantReviews(null);
    const db = as(env, 'admin');
    await assertFails(moderate(db, 'BM-R1', true, {review: {comment: 'changed'}}));
    await assertFails(moderate(db, 'BM-R1', true, {stay: {name: 'Renamed'}}));
    await assertFails(updateDoc(doc(db, 'stays', 'stay1', 'reviews', 'BM-R1'), {rating: 1}));
  });
});

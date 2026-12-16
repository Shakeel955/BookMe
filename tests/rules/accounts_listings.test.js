const {describe, it, before, after, beforeEach} = require('node:test');
const h = require('./helpers');

const {
  assertFails, assertSucceeds, as, doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch, serverTimestamp, Bytes,
} = h;

let env;
before(async () => { env = await h.createEnv(); });
after(async () => { await env.cleanup(); });
beforeEach(async () => { await h.seed(env, {users: ['guest', 'host', 'admin', 'newbie']}); });

const profile = (uid) => h.userData(uid);

describe('user profiles', () => {
  it('creates a profile with exactly the allowed fields', async () => {
    await assertSucceeds(setDoc(doc(as(env, 'fresh'), 'users', 'fresh'), profile('fresh')));
  });

  it('rejects a profile that grants host or verified status', async () => {
    const db = as(env, 'fresh');
    await assertFails(setDoc(doc(db, 'users', 'fresh'), {...profile('fresh'), isHost: true}));
    await assertFails(setDoc(doc(db, 'users', 'fresh'), {...profile('fresh'), studentStatus: 2}));
  });

  it('rejects a profile with another email or extra fields', async () => {
    const db = as(env, 'fresh');
    await assertFails(setDoc(doc(db, 'users', 'fresh'), {...profile('fresh'), email: 'other@example.test'}));
    await assertFails(setDoc(doc(db, 'users', 'fresh'), {...profile('fresh'), role: 'admin'}));
  });

  it('rejects creating a profile for another user', async () => {
    await assertFails(setDoc(doc(as(env, 'guest'), 'users', 'newbie'), profile('newbie')));
  });

  it('lets the owner edit name and phone only', async () => {
    const db = as(env, 'guest');
    await assertSucceeds(updateDoc(doc(db, 'users', 'guest'), {name: 'New Name', phone: '0300'}));
    await assertFails(updateDoc(doc(db, 'users', 'guest'), {studentStatus: 2}));
    await assertFails(updateDoc(doc(db, 'users', 'guest'), {isHost: false, email: 'x@y.z'}));
  });

  it('keeps profiles private except to admins', async () => {
    await assertSucceeds(getDoc(doc(as(env, 'guest'), 'users', 'guest')));
    await assertFails(getDoc(doc(as(env, 'host'), 'users', 'guest')));
    await assertSucceeds(getDoc(doc(as(env, 'admin'), 'users', 'guest')));
  });
});

describe('admin accounts', () => {
  it('are readable by their own user and never writable by the app', async () => {
    await assertSucceeds(getDoc(doc(as(env, 'admin'), 'admins', 'admin')));
    await assertFails(getDoc(doc(as(env, 'guest'), 'admins', 'admin')));
    await assertFails(setDoc(doc(as(env, 'guest'), 'admins', 'guest'), {name: 'x'}));
    await assertFails(deleteDoc(doc(as(env, 'admin'), 'admins', 'admin')));
  });
});

describe('listings', () => {
  const fresh = (id, overrides = {}) => {
    const {approval, hostId, ...rest} = h.stayData();
    return {
      ...rest, id, hostId: 'guest', approval: 'pending', createdAt: serverTimestamp(), ...overrides,
    };
  };

  async function submit(db, id, overrides = {}, {skipTouch = false} = {}) {
    const batch = writeBatch(db);
    batch.set(doc(db, 'stays', id), fresh(id, overrides));
    if (!skipTouch) batch.update(doc(db, 'users', 'guest'), {isHost: true, lastActionAt: serverTimestamp()});
    batch.set(...h.notification(db, 'guest', {type: 'stay', id}, 'Listing submitted', 'Waiting'));
    return batch.commit();
  }

  it('creates a pending listing and marks the user as a host', async () => {
    await assertSucceeds(submit(as(env, 'guest'), 'L1'));
  });

  it('lets a signed-in user read a listing id that does not exist yet', async () => {
    // ListingRepository.createListing reads the new id inside its transaction.
    await assertSucceeds(getDoc(doc(as(env, 'guest'), 'stays', 'brand-new')));
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'stays', 'brand-new')));
  });

  it('creates a listing with an uploaded photo in one batch', async () => {
    const db = as(env, 'guest');
    const batch = writeBatch(db);
    batch.set(doc(db, 'stays', 'LP1'), fresh('LP1', {photos: ['fs:photoOne'], amenities: ['WiFi', 'Hot water']}));
    batch.set(doc(db, 'stay_photos', 'photoOne'), {
      hostId: 'guest', stayId: 'LP1', data: Bytes.fromUint8Array(new Uint8Array(5000)),
      contentType: 'image/jpeg', width: 1200, height: 800, createdAt: serverTimestamp(),
    });
    batch.update(doc(db, 'users', 'guest'), {isHost: true, lastActionAt: serverTimestamp()});
    batch.set(...h.notification(db, 'guest', {type: 'stay', id: 'LP1'}, 'Listing submitted', 'Waiting'));
    await assertSucceeds(batch.commit());
  });

  it('rejects publishing straight away', async () => {
    await assertFails(submit(as(env, 'guest'), 'L2', {approval: 'published'}));
  });

  it('rejects a listing for another host', async () => {
    await assertFails(submit(as(env, 'guest'), 'L3', {hostId: 'host'}));
  });

  it('rejects an unverified email', async () => {
    const db = env.authenticatedContext('guest', {email: 'guest@example.test', email_verified: false}).firestore();
    await assertFails(submit(db, 'L4'));
  });

  it('rejects a wrong starting price, bad type, plain-http photo and 11 rooms', async () => {
    const db = as(env, 'guest');
    await assertFails(submit(db, 'L5', {startingPricePerNight: 1}));
    await assertFails(submit(db, 'L6', {type: 'Castle'}));
    await assertFails(submit(db, 'L7', {photos: ['http://example.com/a.jpg']}));
    await assertFails(submit(db, 'L8', {rooms: Array.from({length: 11}, () => h.room())}));
    await assertFails(submit(db, 'L9', {photos: []}));
  });

  it('rejects a listing with fake ratings', async () => {
    await assertFails(submit(as(env, 'guest'), 'L10', {rating: 5, reviewCount: 10}));
  });

  it('rejects a listing submitted without the throttle write', async () => {
    await assertFails(submit(as(env, 'guest'), 'L11', {}, {skipTouch: true}));
  });

  it('rejects a second listing inside the throttle window', async () => {
    const db = as(env, 'guest');
    await assertSucceeds(submit(db, 'L12'));
    await assertFails(submit(db, 'L13'));
  });

  describe('admin decision', () => {
    beforeEach(async () => {
      await env.withSecurityRulesDisabled((context) =>
        setDoc(doc(context.firestore(), 'stays', 'pend'), h.stayData({id: 'pend', approval: 'pending'})));
    });

    const decide = (db, approval) => {
      const batch = writeBatch(db);
      batch.update(doc(db, 'stays', 'pend'), {
        approval, reviewedAt: serverTimestamp(), reviewedBy: 'admin',
      });
      batch.set(...h.notification(db, 'host', {type: 'stay', id: 'pend'}, 'Listing ' + approval, 'Margalla Hostel'));
      return batch.commit();
    };

    it('lets an admin publish a pending listing', async () => {
      await assertSucceeds(decide(as(env, 'admin'), 'published'));
    });

    it('rejects a non-admin decision, including by the host', async () => {
      await assertFails(decide(as(env, 'guest'), 'published'));
      await assertFails(decide(as(env, 'host'), 'published'));
    });

    it('rejects archiving a pending listing', async () => {
      await assertFails(decide(as(env, 'admin'), 'archived'));
    });
  });
});

describe('student verification', () => {
  const requestData = (uid, overrides = {}) => ({
    userId: uid, university: 'NUST', idNumber: 'S-1234', studentEmail: 'a@nust.edu.pk',
    name: 'Guest ' + uid, status: 'pending', submittedAt: serverTimestamp(), ...overrides,
  });

  function submit(db, overrides = {}) {
    const batch = writeBatch(db);
    batch.set(doc(db, 'student_verifications', 'guest'), requestData('guest', overrides));
    batch.update(doc(db, 'users', 'guest'), {studentStatus: 1, university: 'NUST'});
    return batch.commit();
  }

  it('records a pending request and flags the profile', async () => {
    await assertSucceeds(submit(as(env, 'guest')));
  });

  it('rejects a bad institutional email', async () => {
    await assertFails(submit(as(env, 'guest'), {studentEmail: 'not-an-email'}));
  });

  it('rejects an unverified email account', async () => {
    const db = env.authenticatedContext('guest', {email: 'guest@example.test', email_verified: false}).firestore();
    await assertFails(submit(db));
  });

  it('rejects granting oneself verified status', async () => {
    await assertFails(updateDoc(doc(as(env, 'guest'), 'users', 'guest'), {studentStatus: 2}));
  });

  describe('admin decision', () => {
    beforeEach(async () => {
      await env.withSecurityRulesDisabled(async (context) => {
        const db = context.firestore();
        await setDoc(doc(db, 'student_verifications', 'guest'), requestData('guest', {submittedAt: new Date()}));
        await updateDoc(doc(db, 'users', 'guest'), {studentStatus: 1, university: 'NUST'});
      });
    });

    const decide = (db, status, studentStatus) => {
      const batch = writeBatch(db);
      batch.update(doc(db, 'student_verifications', 'guest'), {
        status, reviewedBy: 'admin', reviewedAt: serverTimestamp(),
      });
      batch.update(doc(db, 'users', 'guest'), {studentStatus});
      batch.set(...h.notification(db, 'guest', {type: 'verification', id: 'guest'}, 'Student verification ' + status, 'NUST'));
      return batch.commit();
    };

    it('lets an admin verify a pending request', async () => {
      await assertSucceeds(decide(as(env, 'admin'), 'verified', 2));
    });

    it('rejects a non-admin decision', async () => {
      await assertFails(decide(as(env, 'host'), 'verified', 2));
    });

    it('rejects a decision whose profile status does not match', async () => {
      await assertFails(decide(as(env, 'admin'), 'rejected', 2));
    });
  });
});

describe('notifications', () => {
  it('rejects a notification to a stranger with no shared booking', async () => {
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'bookings', 'BM-N'), {
        ...h.bookingPayload('BM-N', 'guest'), bookingDate: new Date(), updatedAt: new Date(),
      }));
    const db = as(env, 'newbie');
    const batch = writeBatch(db);
    batch.set(...h.notification(db, 'guest', {type: 'booking', id: 'BM-N'}));
    await assertFails(batch.commit());
  });

  it('lets a recipient only mark a notification read', async () => {
    const id = 'note1';
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'users', 'guest', 'notifications', id), {
        title: 'x', message: 'y', read: false, createdAt: new Date(), ref: {type: 'booking', id: 'b'},
      }));
    const db = as(env, 'guest');
    await assertFails(updateDoc(doc(db, 'users', 'guest', 'notifications', id), {title: 'changed'}));
    await assertSucceeds(updateDoc(doc(db, 'users', 'guest', 'notifications', id), {read: true}));
    await assertFails(getDoc(doc(as(env, 'host'), 'users', 'guest', 'notifications', id)));
  });
});

describe('listing size limits', () => {
  it('accepts the largest listing: 10 rooms and 8 photos', async () => {
    const db = as(env, 'guest');
    const {approval, hostId, ...rest} = h.stayData();
    const rooms = Array.from({length: 10}, (_, index) => h.room({
      id: 'room-' + (index + 1), name: 'Room ' + (index + 1), pricePerNight: 4500 + index * 100,
    }));
    const batch = writeBatch(db);
    batch.set(doc(db, 'stays', 'BIG'), {
      ...rest, id: 'BIG', hostId: 'guest', approval: 'pending', createdAt: serverTimestamp(),
      rooms, startingPricePerNight: 4500,
      photos: Array.from({length: 8}, (_, index) => 'https://example.com/' + index + '.jpg'),
      amenities: Array.from({length: 20}, (_, index) => 'Amenity ' + index),
    });
    batch.update(doc(db, 'users', 'guest'), {isHost: true, lastActionAt: serverTimestamp()});
    await assertSucceeds(batch.commit());
  });
});

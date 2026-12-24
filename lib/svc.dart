import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';

typedef M = Map<String, dynamic>;

/// Friend / block sets for the signed-in user. Call [Rel.load] after login and after changes.
class Rel {
  static Set<String> friends = {};
  static Set<String> blocked = {}; // both directions
  static Set<String> hidden = {};

  static Future<void> load() async {
    final db = Svc.db, uid = Svc.uid;
    final r = await Future.wait([
      db.collection('friends').where('userId', isEqualTo: uid).get(),
      db.collection('blockedUsers').where('blockerId', isEqualTo: uid).get(),
      db.collection('blockedUsers').where('blockedId', isEqualTo: uid).get(),
      db.collection('users').doc(uid).collection('hiddenPosts').get(),
    ]);
    friends = r[0].docs.map((d) => d.data()['friendId'] as String).toSet();
    blocked = {
      ...r[1].docs.map((d) => d.data()['blockedId'] as String),
      ...r[2].docs.map((d) => d.data()['blockerId'] as String),
    };
    hidden = r[3].docs.map((d) => d.id).toSet();
  }

  /// none | me | friend | sent | received | blocked
  static Future<String> of(String other) async {
    if (other == Svc.uid) return 'me';
    if (blocked.contains(other)) return 'blocked';
    if (friends.contains(other)) return 'friend';
    final r = await Future.wait([
      Svc.db.collection('friendRequests').doc('${Svc.uid}_$other').get(),
      Svc.db.collection('friendRequests').doc('${other}_${Svc.uid}').get(),
    ]);
    if (r[0].exists) return 'sent';
    if (r[1].exists) return 'received';
    return 'none';
  }
}

class Svc {
  static final auth = FirebaseAuth.instance;
  static final db = FirebaseFirestore.instance;
  static final storage = FirebaseStorage.instance;
  static final fns = FirebaseFunctions.instance;

  static User get me => auth.currentUser!;
  static String get uid => me.uid;

  static Future<dynamic> call(String name, [M? data]) async => (await fns.httpsCallable(name).call(data)).data;

  // ---------------- users ----------------
  static final Map<String, M> _cache = {};
  static void forget(String id) => _cache.remove(id);

  static Future<M> user(String id) async {
    if (_cache.containsKey(id)) return _cache[id]!;
    M u;
    try {
      final s = await db.collection('users').doc(id).get();
      u = s.exists ? {'id': s.id, ...s.data()!} : {'id': id, 'fullName': 'Bondhon user', 'username': 'user'};
    } catch (_) {
      u = {'id': id, 'fullName': 'Bondhon user', 'username': 'user'};
    }
    _cache[id] = u;
    return u;
  }

  static Future<void> createProfile(User u, {required String fullName, String phone = ''}) async {
    final base = fullName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final username = '${base.isEmpty ? 'user' : base.substring(0, base.length > 16 ? 16 : base.length)}${1000 + DateTime.now().millisecond * 9}';
    await db.collection('users').doc(u.uid).set({
      'uid': u.uid, 'fullName': fullName, 'nameLower': fullName.toLowerCase(),
      'username': username, 'usernameLower': username,
      'bio': '', 'location': '', 'education': '', 'workplace': '', 'gender': '',
      'photoUrl': '', 'coverUrl': '', 'profilePrivacy': 'public', 'status': 'active',
      'friendsCount': 0, 'postsCount': 0, 'fcmTokens': <String>[],
      'lastActiveAt': FieldValue.serverTimestamp(), 'createdAt': FieldValue.serverTimestamp(),
    });
    await db.collection('userPrivate').doc(u.uid).set({'email': u.email ?? '', 'phone': phone, 'dob': ''});
    await db.collection('userSettings').doc(u.uid).set({'notifyLikes': true, 'notifyComments': true, 'notifyFriendPosts': true});
  }

  // ---------------- auth ----------------
  static Future<void> signIn(String email, String pw) => auth.signInWithEmailAndPassword(email: email, password: pw);

  static Future<void> signUp({required String name, required String email, required String phone, required String pw}) async {
    final c = await auth.createUserWithEmailAndPassword(email: email, password: pw);
    await createProfile(c.user!, fullName: name, phone: phone);
    await c.user!.sendEmailVerification();
  }

  static Future<void> google() async {
    UserCredential c;
    if (kIsWeb) {
      c = await auth.signInWithPopup(GoogleAuthProvider());
    } else {
      final g = await GoogleSignIn().signIn();
      if (g == null) return; // cancelled
      final a = await g.authentication;
      c = await auth.signInWithCredential(GoogleAuthProvider.credential(accessToken: a.accessToken, idToken: a.idToken));
    }
    final s = await db.collection('users').doc(c.user!.uid).get();
    if (!s.exists) await createProfile(c.user!, fullName: c.user!.displayName ?? 'Bondhon user', phone: c.user!.phoneNumber ?? '');
  }

  static Future<void> reset(String email) => auth.sendPasswordResetEmail(email: email);

  static Future<void> reauth(String password) =>
      me.reauthenticateWithCredential(EmailAuthProvider.credential(email: me.email!, password: password));

  static bool get usesPassword => me.providerData.any((p) => p.providerId == 'password');

  static Future<void> signOut() async {
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    _cache.clear();
    await auth.signOut();
  }

  // ---------------- push ----------------
  static Future<void> registerPush() async {
    try {
      final m = FirebaseMessaging.instance;
      await m.requestPermission();
      final t = await m.getToken();
      if (t != null) await db.collection('users').doc(uid).update({'fcmTokens': FieldValue.arrayUnion([t])});
      m.onTokenRefresh.listen((t) => db.collection('users').doc(uid).update({'fcmTokens': FieldValue.arrayUnion([t])}));
    } catch (_) {}
  }

  // ---------------- images ----------------
  static Future<String> uploadImage(String path, XFile f, {int maxSide = 1600}) async {
    Uint8List bytes = await f.readAsBytes();
    if (!kIsWeb) {
      bytes = await FlutterImageCompress.compressWithList(bytes, minWidth: maxSide, minHeight: maxSide, quality: 82, format: CompressFormat.jpeg);
    } else if (bytes.length > 9 * 1024 * 1024) {
      throw 'Image is too large (max 9 MB).';
    }
    final ref = storage.ref(path);
    await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
    return ref.getDownloadURL();
  }

  static Future<void> setProfileImage(XFile f, {required bool cover}) async {
    final folder = cover ? 'coverPhotos' : 'profilePhotos';
    final url = await uploadImage('$folder/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg', f, maxSide: cover ? 1600 : 600);
    await db.collection('users').doc(uid).update({cover ? 'coverUrl' : 'photoUrl': url});
    forget(uid);
  }

  // ---------------- posts ----------------
  static Future<void> createPost({required String text, required List<XFile> images, required String privacy, M? shared}) async {
    final ref = db.collection('posts').doc();
    final urls = <String>[];
    for (var i = 0; i < images.length; i++) {
      urls.add(await uploadImage('postImages/$uid/${ref.id}/$i.jpg', images[i]));
    }
    await ref.set({
      'authorId': uid, 'text': text, 'imageUrls': urls, 'privacy': privacy,
      'likesCount': 0, 'commentsCount': 0, 'status': 'active',
      if (shared != null) 'shared': shared,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static M _d(QueryDocumentSnapshot<M> d) => {'id': d.id, ...d.data()};

  /// Feed page. [before] is the createdAt of the last post already shown.
  /// One query per author keeps Firestore rules provable for list queries.
  static Future<List<M>> feed({required bool publicTab, Timestamp? before}) async {
    Query<M> page(Query<M> q, int n) {
      q = q.orderBy('createdAt', descending: true).limit(n);
      if (before != null) q = q.where('createdAt', isLessThan: before);
      return q;
    }

    final posts = db.collection('posts');
    List<M> out;
    if (publicTab) {
      final s = await page(posts.where('privacy', isEqualTo: 'public').where('status', isEqualTo: 'active'), 12).get();
      out = s.docs.map(_d).toList();
    } else {
      final authors = [uid, ...Rel.friends.where((f) => !Rel.blocked.contains(f))].take(40);
      final futures = <Future<QuerySnapshot<M>>>[];
      for (final a in authors) {
        if (a == uid) {
          futures.add(page(posts.where('authorId', isEqualTo: a), 6).get());
        } else {
          for (final p in ['friends', 'public']) {
            futures.add(page(posts.where('authorId', isEqualTo: a).where('privacy', isEqualTo: p).where('status', isEqualTo: 'active'), 6).get());
          }
        }
      }
      final all = (await Future.wait(futures)).expand((s) => s.docs.map(_d)).toList();
      all.sort((a, b) => (b['createdAt'] as Timestamp).compareTo(a['createdAt'] as Timestamp));
      out = all.take(12).toList();
    }
    return out.where((p) => p['status'] == 'active' && !Rel.hidden.contains(p['id']) && !Rel.blocked.contains(p['authorId'])).toList();
  }

  static Future<List<M>> postsOf(String other, String rel) async {
    final posts = db.collection('posts');
    Query<M> q(String? privacy) {
      var x = posts.where('authorId', isEqualTo: other);
      if (privacy != null) x = x.where('privacy', isEqualTo: privacy).where('status', isEqualTo: 'active');
      return x.orderBy('createdAt', descending: true).limit(20);
    }

    final list = <M>[];
    if (rel == 'me') {
      list.addAll((await q(null).get()).docs.map(_d));
    } else {
      if (rel == 'friend') list.addAll((await q('friends').get()).docs.map(_d));
      list.addAll((await q('public').get()).docs.map(_d));
      list.sort((a, b) => (b['createdAt'] as Timestamp).compareTo(a['createdAt'] as Timestamp));
    }
    return list;
  }

  static Future<void> react(String postId, String? current, String reaction) async {
    final ref = db.collection('likes').doc('${postId}_$uid');
    if (current == reaction) {
      await ref.delete();
    } else if (current != null) {
      await ref.update({'reaction': reaction});
    } else {
      await ref.set({'postId': postId, 'userId': uid, 'reaction': reaction, 'createdAt': FieldValue.serverTimestamp()});
    }
  }

  static Future<String?> myReaction(String postId) async {
    try {
      final s = await db.collection('likes').doc('${postId}_$uid').get();
      return s.exists ? s.data()!['reaction'] as String : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> hidePost(String id) async {
    await db.collection('users').doc(uid).collection('hiddenPosts').doc(id).set({'createdAt': FieldValue.serverTimestamp()});
    Rel.hidden.add(id);
  }

  static Future<void> report({required String type, required String targetId, required String targetUserId, required String reason, String details = ''}) =>
      db.collection('reports').add({
        'reporterId': uid, 'type': type, 'targetId': targetId, 'targetUserId': targetUserId,
        'reason': reason, 'details': details, 'status': 'open', 'createdAt': FieldValue.serverTimestamp(),
      });

  // ---------------- friends ----------------
  static Future<void> sendRequest(String to) => db.collection('friendRequests').doc('${uid}_$to').set({
        'fromUid': uid, 'toUid': to, 'status': 'pending', 'createdAt': FieldValue.serverTimestamp(),
      });
  static Future<void> cancelRequest(String to) => db.collection('friendRequests').doc('${uid}_$to').delete();
  static Future<void> respond(String from, bool accept) async {
    await call('respondFriendRequest', {'fromUid': from, 'accept': accept});
    await Rel.load();
  }

  static Future<void> unfriend(String other) async {
    await call('removeFriend', {'friendUid': other});
    await Rel.load();
  }

  static Future<void> block(String other) async {
    await call('blockUser', {'targetUid': other});
    await Rel.load();
  }

  static Future<void> unblock(String other) async {
    await db.collection('blockedUsers').doc('${uid}_$other').delete();
    await Rel.load();
  }

  static Future<List<M>> searchUsers(String q) async {
    q = q.toLowerCase().replaceAll('@', '').trim();
    if (q.length < 2) return [];
    Future<QuerySnapshot<M>> run(String f) => db
        .collection('users')
        .where('profilePrivacy', isEqualTo: 'public')
        .where('status', isEqualTo: 'active')
        .orderBy(f)
        .startAt([q])
        .endAt(['$q\uf8ff'])
        .limit(15)
        .get();
    final r = await Future.wait([run('usernameLower'), run('nameLower')]);
    final m = <String, M>{};
    for (final d in [...r[0].docs, ...r[1].docs]) {
      m[d.id] = _d(d);
    }
    return m.values.where((u) => u['id'] != uid && !Rel.blocked.contains(u['id'])).toList();
  }

  static Future<List<M>> suggestions() async {
    final s = await db
        .collection('users')
        .where('profilePrivacy', isEqualTo: 'public')
        .where('status', isEqualTo: 'active')
        .orderBy('createdAt', descending: true)
        .limit(30)
        .get();
    return s.docs.map(_d).where((u) => u['id'] != uid && !Rel.friends.contains(u['id']) && !Rel.blocked.contains(u['id'])).take(12).toList();
  }

  // ---------------- notifications ----------------
  static Stream<QuerySnapshot<M>> notifications() =>
      db.collection('notifications').where('toUid', isEqualTo: uid).orderBy('createdAt', descending: true).limit(50).snapshots();
  static Stream<int> unreadCount() =>
      notifications().map((s) => s.docs.where((d) => d.data()['read'] == false && !Rel.blocked.contains(d.data()['fromUid'])).length);
}

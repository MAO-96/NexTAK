use super::*;

fn hub() -> Hub {
    Hub::new(Store::in_memory().unwrap()).unwrap()
}

fn new_room(h: &Hub, capacity: u32) -> String {
    let f = |id: &str| Faction {
        id: id.into(),
        name: id.to_uppercase(),
    };
    h.create_room(NewRoom {
        name: "場次一".into(),
        capacity,
        factions: vec![f("red"), f("blue")],
    })
    .unwrap()
    .id
}

fn player(name: &str, faction: Option<&str>) -> NewMember {
    NewMember {
        name: name.into(),
        role: Role::Player,
        faction: faction.map(Into::into),
        external_ref: None,
    }
}

fn organizer() -> NewMember {
    NewMember {
        role: Role::Organizer,
        ..player("主辦", None)
    }
}

/// 入場並連線，回傳成員代碼與連線。
fn join(h: &Hub, room: &str, m: NewMember) -> (String, Session) {
    let a = h.admit(room, m).unwrap();
    (a.member.id, h.connect(&a.credential, 0).unwrap())
}

fn send(epoch: u64, to: To, key: Option<&str>, ttl_s: u32, data: &str) -> ClientMsg {
    ClientMsg::Send {
        epoch,
        to,
        key: key.map(Into::into),
        ttl_s,
        log: false,
        ack: None,
        data: data.into(),
    }
}

fn mine(data: &str) -> ClientMsg {
    send(1, To::Faction { id: None }, None, 0, data)
}

/// 取出目前收到的內容（只看轉送的 data）。
fn data(s: &Session) -> Vec<String> {
    s.outbox
        .drain()
        .into_iter()
        .filter_map(|m| match m {
            ServerMsg::Msg { data, .. } => Some(data),
            _ => None,
        })
        .collect()
}

fn code(r: Result<(), Error>) -> &'static str {
    r.unwrap_err().code()
}

#[test]
fn factions_are_isolated_and_organizer_sees_all() {
    let h = hub();
    let room = new_room(&h, 10);
    let (_, org) = join(&h, &room, organizer());
    let (_, r1) = join(&h, &room, player("r1", Some("red")));
    let (_, r2) = join(&h, &room, player("r2", Some("red")));
    let (b1_id, b1) = join(&h, &room, player("b1", Some("blue")));
    let (_, wait) = join(&h, &room, player("w", None));

    // 藍方的成員資料不會出現在紅方與待分配的人那裡。
    for s in [&r1, &wait] {
        assert!(!s.outbox.drain().iter().any(|m| matches!(
            m, ServerMsg::Member { member } if member.id == b1_id)));
    }
    h.handle(&r1, mine("紅方位置")).unwrap();
    h.handle(&wait, mine("待分配位置")).unwrap();
    assert_eq!(data(&r2), ["紅方位置"]);
    assert!(data(&b1).is_empty());
    assert!(data(&wait).is_empty());
    assert!(data(&r1).is_empty());
    assert_eq!(data(&org), ["紅方位置", "待分配位置"]);
}

#[test]
fn players_cannot_address_other_factions() {
    let h = hub();
    let room = new_room(&h, 10);
    let (org_id, org) = join(&h, &room, organizer());
    let (_, r1) = join(&h, &room, player("r1", Some("red")));
    let (b1_id, b1) = join(&h, &room, player("b1", Some("blue")));
    let blue = || To::Faction {
        id: Some("blue".into()),
    };
    for to in [blue(), To::Room, To::Member { id: b1_id }] {
        assert_eq!(
            code(h.handle(&r1, send(1, to, None, 0, "x"))),
            codes::NOT_ALLOWED
        );
    }
    assert!(data(&b1).is_empty());
    // 主辦方可以對單一陣營、全房間說話；玩家可以私訊主辦方。
    h.handle(&org, send(1, blue(), None, 0, "只給藍方"))
        .unwrap();
    h.handle(&org, send(1, To::Room, None, 0, "全體")).unwrap();
    assert_eq!(data(&b1), ["只給藍方", "全體"]);
    assert_eq!(data(&r1), ["全體"]);
    h.handle(&r1, send(1, To::Member { id: org_id }, None, 0, "請求協助"))
        .unwrap();
    assert_eq!(data(&org), ["請求協助"]);
}

#[test]
fn direct_message_reaches_only_target_and_organizer() {
    let h = hub();
    let room = new_room(&h, 10);
    let (_, org) = join(&h, &room, organizer());
    let (_, r1) = join(&h, &room, player("r1", Some("red")));
    let (r2_id, r2) = join(&h, &room, player("r2", Some("red")));
    let (_, r3) = join(&h, &room, player("r3", Some("red")));
    h.handle(&r1, send(1, To::Member { id: r2_id }, None, 0, "私訊"))
        .unwrap();
    assert_eq!(data(&r2), ["私訊"]);
    assert!(data(&r3).is_empty());
    assert_eq!(data(&org), ["私訊"]);
}

#[test]
fn switching_faction_cuts_off_old_side_both_ways() {
    let h = hub();
    let room = new_room(&h, 10);
    let (_, org) = join(&h, &room, organizer());
    let (r1_id, r1) = join(&h, &room, player("r1", Some("red")));
    let (_, r2) = join(&h, &room, player("r2", Some("red")));
    let (_, b1) = join(&h, &room, player("b1", Some("blue")));
    let keep = |e, d: &str| send(e, To::Faction { id: None }, Some("k"), 60, d);
    h.handle(&r1, keep(1, "r1 紅方標記")).unwrap();
    h.handle(&b1, keep(1, "b1 藍方標記")).unwrap();
    for s in [&org, &r1, &r2, &b1] {
        s.outbox.drain();
    }
    // 已排隊但尚未送出的紅方內容也不可再送達。
    h.handle(&r2, mine("換邊前的紅方訊息")).unwrap();

    h.assign(
        &room,
        &[Assignment {
            member: r1_id.clone(),
            faction: Some("blue".into()),
        }],
    )
    .unwrap();
    h.handle(&r2, mine("換邊後的紅方訊息")).unwrap();

    let got = r1.outbox.drain();
    assert_eq!(
        got[0],
        ServerMsg::Faction {
            faction: Some("blue".into()),
            epoch: 2
        }
    );
    let text = format!("{got:?}");
    assert!(text.contains("b1 藍方標記"), "{text}");
    assert!(!text.contains("紅方"), "{text}");
    assert!(!text.contains("\"r2\""), "{text}");

    // 舊隊友收到離開；新隊友看到加入，但拿不到 r1 在紅方時留下的內容。
    assert_eq!(r2.outbox.drain(), [ServerMsg::Gone { id: r1_id.clone() }]);
    let b = b1.outbox.drain();
    assert!(matches!(&b[..], [ServerMsg::Member { member }] if member.id == r1_id));
    // 主辦方先清掉舊內容再看到新陣營。
    let o = org.outbox.drain();
    let gone = o
        .iter()
        .position(|m| *m == ServerMsg::Gone { id: r1_id.clone() });
    let back = o.iter().position(
        |m| matches!(m, ServerMsg::Member { member } if member.faction.as_deref() == Some("blue")),
    );
    assert!(gone.unwrap() < back.unwrap());

    // 換邊前打好、換邊後才到伺服器的內容不會洩漏給新陣營。
    assert_eq!(
        code(h.handle(&r1, mine("給紅方的話"))),
        codes::STALE_FACTION
    );
    assert!(data(&b1).is_empty());
    h.handle(&r1, keep(2, "r1 藍方標記")).unwrap();
    assert_eq!(data(&b1), ["r1 藍方標記"]);
    assert!(data(&r2).is_empty());
}

#[test]
fn swapping_two_players_at_once() {
    let h = hub();
    let room = new_room(&h, 10);
    let (r_id, r) = join(&h, &room, player("r", Some("red")));
    let (b_id, b) = join(&h, &room, player("b", Some("blue")));
    r.outbox.drain();
    b.outbox.drain();
    let to = |m: &str, f: &str| Assignment {
        member: m.into(),
        faction: Some(f.into()),
    };
    h.assign(&room, &[to(&r_id, "blue"), to(&b_id, "red")])
        .unwrap();
    for s in [&r, &b] {
        let got = s.outbox.drain();
        assert!(matches!(&got[..], [ServerMsg::Faction { .. }]), "{got:?}");
    }
    // 任何一筆無效就全部不變。
    let e = h.assign(&room, &[to(&r_id, "red"), to(&b_id, "green")]);
    assert_eq!(e.unwrap_err().code(), codes::FACTION_UNKNOWN);
    let m = h.members(&room).unwrap();
    assert_eq!(m[1].faction.as_deref(), Some("blue"));
}

#[test]
fn late_and_returning_players_get_retained_content() {
    let h = hub();
    let room = new_room(&h, 10);
    let active = RoomPatch {
        state: Some(RoomState::Active),
        ..Default::default()
    };
    h.update_room(&room, active).unwrap();
    let a = h.admit(&room, player("r1", Some("red"))).unwrap();
    let s = h.connect(&a.credential, 0).unwrap();
    let to = || To::Faction { id: None };
    h.handle(&s, send(1, to(), Some("pos"), 60, "位置1"))
        .unwrap();
    h.handle(&s, send(1, to(), Some("pos"), 60, "位置2"))
        .unwrap();
    h.handle(&s, send(1, to(), Some("m1"), 60, "標記")).unwrap();
    h.handle(&s, send(1, to(), Some("m1"), 0, "刪除標記"))
        .unwrap();
    h.handle(&s, mine("一般聊天")).unwrap();
    let (_, late) = join(&h, &room, player("r2", Some("red")));
    assert_eq!(data(&late), ["位置2"]);
    let (_, blue) = join(&h, &room, player("b", Some("blue")));
    assert!(data(&blue).is_empty());

    // 斷線後以同一資格直接回來，不必重新入場，人數不變。
    h.disconnect(&s);
    assert_eq!(h.room(&room).unwrap().players_online, 2);
    let again = h.connect(&a.credential, 0).unwrap();
    assert!(matches!(
        &again.outbox.drain()[0], ServerMsg::Hello { me, .. } if me.id == a.member.id));
    assert_eq!(h.room(&room).unwrap().players, 3);
}

#[test]
fn one_connection_per_credential() {
    let h = hub();
    let room = new_room(&h, 10);
    let a = h.admit(&room, player("r1", Some("red"))).unwrap();
    let first = h.connect(&a.credential, 0).unwrap();
    let second = h.connect(&a.credential, 0).unwrap();
    assert_eq!(
        first.outbox.drain(),
        [ServerMsg::Bye {
            code: codes::REPLACED.into()
        }]
    );
    assert_eq!(code(h.handle(&first, mine("x"))), codes::REPLACED);
    // 舊連線收尾不可把新連線標成離線。
    h.disconnect(&first);
    assert_eq!(h.room(&room).unwrap().players_online, 1);
    h.handle(&second, mine("y")).unwrap();
}

#[test]
fn capacity_holds_under_concurrent_admission() {
    let h = Arc::new(hub());
    let room = new_room(&h, 5);
    let threads: Vec<_> = (0..20)
        .map(|i| {
            let (h, room) = (h.clone(), room.clone());
            std::thread::spawn(move || h.admit(&room, player(&format!("p{i}"), None)).is_ok())
        })
        .collect();
    let ok = threads
        .into_iter()
        .map(|t| t.join().unwrap())
        .filter(|ok| *ok)
        .count();
    assert_eq!(ok, 5);
    assert_eq!(h.room(&room).unwrap().players, 5);
    // 主辦方不占名額。
    h.admit(&room, organizer()).unwrap();
}

#[test]
fn same_ref_reissues_instead_of_adding() {
    let h = hub();
    let room = new_room(&h, 1);
    let new = || NewMember {
        external_ref: Some("entry-1".into()),
        ..player("p", None)
    };
    let a = h.admit(&room, new()).unwrap();
    let s = h.connect(&a.credential, 0).unwrap();
    let b = h.admit(&room, new()).unwrap();
    assert_eq!(a.member.id, b.member.id);
    assert_eq!(h.room(&room).unwrap().players, 1);
    assert!(h.connect(&a.credential, 0).is_err());
    assert!(matches!(
        s.outbox.drain().last(),
        Some(ServerMsg::Bye { .. })
    ));
    h.connect(&b.credential, 0).unwrap();
}

#[test]
fn removed_member_and_ended_room_lose_access() {
    let h = hub();
    let room = new_room(&h, 10);
    let a = h.admit(&room, player("r1", Some("red"))).unwrap();
    let s1 = h.connect(&a.credential, 0).unwrap();
    let b = h.admit(&room, player("r2", Some("red"))).unwrap();
    let s2 = h.connect(&b.credential, 0).unwrap();
    s2.outbox.drain();
    h.remove_member(&room, &a.member.id).unwrap();
    assert_eq!(
        s1.outbox.drain(),
        [ServerMsg::Bye {
            code: codes::REMOVED.into()
        }]
    );
    assert_eq!(
        s2.outbox.drain(),
        [ServerMsg::Gone {
            id: a.member.id.clone()
        }]
    );
    let e = h.connect(&a.credential, 0).err().unwrap();
    assert_eq!(e.code(), codes::UNAUTHORIZED);

    let state = |s| RoomPatch {
        state: Some(s),
        ..Default::default()
    };
    h.update_room(&room, state(RoomState::Active)).unwrap();
    h.update_room(&room, state(RoomState::Ended)).unwrap();
    assert!(matches!(
        s2.outbox.drain().last(),
        Some(ServerMsg::Bye { .. })
    ));
    for code in [
        h.connect(&b.credential, 0).err().unwrap().code(),
        h.admit(&room, player("x", None)).unwrap_err().code(),
        h.update_room(&room, state(RoomState::Active))
            .unwrap_err()
            .code(),
    ] {
        assert_eq!(code, codes::ROOM_ENDED);
    }
    assert_eq!(h.purge_ended(Duration::from_secs(3600)).unwrap(), 0);
    assert_eq!(h.purge_ended(Duration::ZERO).unwrap(), 1);
    assert!(h.rooms().is_empty());
    let e = h.connect(&b.credential, 0).err().unwrap();
    assert_eq!(e.code(), codes::UNAUTHORIZED);
}

#[test]
fn flood_and_retention_are_limited() {
    let h = hub();
    let room = new_room(&h, 10);
    let (_, s) = join(&h, &room, player("r1", Some("red")));
    let big = "x".repeat(60_000);
    let mut results = HashSet::new();
    for i in 0..400 {
        let m = send(
            1,
            To::Faction { id: None },
            Some(&format!("k{i}")),
            60,
            &big,
        );
        if let Err(e) = h.handle(&s, m) {
            results.insert(e.code());
        }
    }
    assert_eq!(
        results,
        HashSet::from([codes::RETAIN_LIMIT, codes::RATE_LIMITED])
    );
}

#[test]
fn slow_receiver_is_dropped_but_positions_coalesce() {
    let slow = Outbox::default();
    let msg = |key: Option<String>| ServerMsg::Msg {
        from: "a".into(),
        to: To::Room,
        key,
        seq: None,
        data: "x".repeat(1000),
    };
    for _ in 0..10_000 {
        slow.push(&msg(Some("pos".into())));
    }
    assert_eq!(slow.drain().len(), 1);
    for _ in 0..10_000 {
        slow.push(&msg(None));
    }
    assert_eq!(
        slow.drain(),
        [ServerMsg::Bye {
            code: codes::TOO_SLOW.into()
        }]
    );
}

#[test]
fn rooms_members_and_credentials_survive_restart() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("t.sqlite");
    let open = || Hub::new(Store::open(&path).unwrap()).unwrap();
    let h = open();
    let room = new_room(&h, 10);
    let a = h.admit(&room, player("小明", Some("red"))).unwrap();
    let before = h.room(&room).unwrap();
    drop(h);
    // 資料庫檔內沒有資格原文。
    for f in std::fs::read_dir(dir.path()).unwrap() {
        let bytes = std::fs::read(f.unwrap().path()).unwrap();
        let needle = a.credential.as_bytes();
        assert!(!bytes.windows(needle.len()).any(|w| w == needle));
    }
    let h = open();
    assert_eq!(h.room(&room).unwrap(), before);
    let s = h.connect(&a.credential, 0).unwrap();
    assert!(matches!(
        &s.outbox.drain()[0],
        ServerMsg::Hello { me, .. } if me.name == "小明" && me.faction.as_deref() == Some("red")
    ));
}

fn session_hub(dir: Option<PathBuf>) -> Hub {
    let limits = Limits {
        max_sessions: 2,
        session_capacity: 3,
        blob_dir: dir,
        blob_bytes: 100,
        room_blob_bytes: 150,
        total_blob_bytes: 1_000,
    };
    Hub::with_limits(Store::in_memory().unwrap(), limits).unwrap()
}

fn device(n: u32) -> String {
    format!("{n:040}")
}

fn open(h: &Hub) -> Opened {
    h.open_session(NewSession {
        name: "c2VhbGVk".into(),
        callsign: "aG9zdA".into(),
        device: device(0),
    })
    .unwrap()
}

fn enter(h: &Hub, invite: &str, n: u32) -> Result<Admission, Error> {
    h.join_session(JoinSession {
        invite: invite.into(),
        callsign: format!("name{n}"),
        device: device(n),
    })
}

fn log(ack: &str, to: To, data: &str) -> ClientMsg {
    ClientMsg::Send {
        epoch: 1,
        to,
        key: None,
        ttl_s: 0,
        log: true,
        ack: Some(ack.into()),
        data: data.into(),
    }
}

const TEAM: To = To::Faction { id: None };

#[test]
fn sessions_are_off_by_default() {
    let r = hub().open_session(NewSession {
        name: "a".into(),
        callsign: "b".into(),
        device: device(0),
    });
    assert_eq!(r.unwrap_err().code(), codes::SESSIONS_OFF);
}

#[test]
fn anyone_with_the_invite_can_join_until_full() {
    let h = session_hub(None);
    let o = open(&h);
    assert_eq!(
        enter(&h, "wrong", 1).unwrap_err().code(),
        codes::CODE_INVALID
    );
    let a = enter(&h, &o.invite, 1).unwrap();
    assert!(!a.member.host);
    enter(&h, &o.invite, 2).unwrap();
    assert_eq!(
        enter(&h, &o.invite, 3).unwrap_err().code(),
        codes::ROOM_FULL
    );
    // 同一支手機重來不多占名額，舊資格失效。
    let again = h
        .join_session(JoinSession {
            invite: o.invite.clone(),
            callsign: "renamed".into(),
            device: device(1),
        })
        .unwrap();
    assert_eq!(
        (again.member.id, again.member.name.as_str()),
        (a.member.id, "renamed")
    );
    assert!(h.connect(&a.credential, 0).is_err());
    let s = h.connect(&again.credential, 0).unwrap();
    assert!(matches!(
        &s.outbox.drain()[0],
        ServerMsg::Hello {
            sealed: true,
            state: RoomState::Standby,
            ..
        }
    ));
    // 管理介面不能安插成員，也不能改密文名稱。
    let e = h.admit(&o.room, organizer()).unwrap_err();
    assert_eq!(e.code(), codes::NOT_ALLOWED);
    open(&h);
    let r = h.open_session(NewSession {
        name: "a".into(),
        callsign: "b".into(),
        device: device(0),
    });
    assert_eq!(r.unwrap_err().code(), codes::SERVER_BUSY);
}

#[test]
fn only_the_host_controls_a_session() {
    let h = session_hub(None);
    let o = open(&h);
    let a = enter(&h, &o.invite, 1).unwrap();
    let b = enter(&h, &o.invite, 2).unwrap();
    let hs = h.connect(&o.credential, 0).unwrap();
    let sa = h.connect(&a.credential, 0).unwrap();
    let state = |s| SessionPatch {
        state: Some(s),
        ..Default::default()
    };
    for r in [
        h.patch_session(&a.credential, state(RoomState::Active))
            .map(|_| ()),
        h.rotate_invite(&a.credential).map(|_| ()),
        h.kick(&a.credential, &b.member.id).map(|_| ()),
        h.hand_over(&a.credential, &a.member.id),
        h.listing_code(&a.credential).map(|_| ()),
        h.answer_request(&a.credential, "x", None),
    ] {
        assert_eq!(code(r), codes::NOT_ALLOWED);
    }
    // 開場者不是主辦方：看不到別人的私訊。
    let sb = h.connect(&b.credential, 0).unwrap();
    hs.outbox.drain();
    let to_b = To::Member {
        id: b.member.id.clone(),
    };
    h.handle(&sa, log("m1", to_b, "私訊")).unwrap();
    assert!(data(&hs).is_empty());
    assert_eq!(data(&sb), ["私訊"]);

    // 移除：不能再加入，舊邀請失效。
    let invite = h.kick(&o.credential, &a.member.id).unwrap();
    assert!(matches!(
        sa.outbox.drain().last(),
        Some(ServerMsg::Bye { code }) if code == codes::REMOVED
    ));
    assert_eq!(enter(&h, &invite, 1).unwrap_err().code(), codes::REMOVED);
    assert_eq!(
        enter(&h, &o.invite, 5).unwrap_err().code(),
        codes::CODE_INVALID
    );

    // 開場者離開，由剩下的人接手，並收到自己的新身分。
    sb.outbox.drain();
    h.leave_session(&o.credential).unwrap();
    assert!(sb.outbox.drain().iter().any(|m| matches!(
        m, ServerMsg::Member { member } if member.id == b.member.id && member.host)));
    h.patch_session(&b.credential, state(RoomState::Ended))
        .unwrap();
    let r = h.patch_session(&b.credential, state(RoomState::Active));
    assert_eq!(r.unwrap_err().code(), codes::ROOM_ENDED);
    // 最後一人離開即刪除。
    h.leave_session(&b.credential).unwrap();
    assert!(h.rooms().is_empty());
}

#[test]
fn missed_messages_are_replayed_once() {
    let h = session_hub(None);
    let o = open(&h);
    let a = enter(&h, &o.invite, 1).unwrap();
    let hs = h.connect(&o.credential, 0).unwrap();
    hs.outbox.drain();
    h.handle(&hs, log("m1", TEAM, "一")).unwrap();
    // 沒收到回覆而重送：再次回覆，但不重複。
    h.handle(&hs, log("m1", TEAM, "一")).unwrap();
    assert_eq!(
        hs.outbox.drain(),
        [
            ServerMsg::Ack { id: "m1".into() },
            ServerMsg::Ack { id: "m1".into() }
        ]
    );
    let sa = h.connect(&a.credential, 0).unwrap();
    let seq = sa
        .outbox
        .drain()
        .iter()
        .find_map(|m| match m {
            ServerMsg::Msg { seq, .. } => *seq,
            _ => None,
        })
        .unwrap();
    h.disconnect(&sa);
    h.handle(&hs, log("m2", TEAM, "二")).unwrap();
    let sa = h.connect(&a.credential, seq).unwrap();
    assert_eq!(data(&sa), ["二"]);
    // 晚加入的人看得到之前的紀錄。
    let b = enter(&h, &o.invite, 2).unwrap();
    assert_eq!(data(&h.connect(&b.credential, 0).unwrap()), ["一", "二"]);
}

#[test]
fn log_does_not_cross_factions() {
    let h = hub();
    let room = new_room(&h, 10);
    let (_, r1) = join(&h, &room, player("r1", Some("red")));
    let b = h.admit(&room, player("b1", Some("blue"))).unwrap();
    h.handle(&r1, log("m1", TEAM, "紅方")).unwrap();
    let to_red = [Assignment {
        member: b.member.id.clone(),
        faction: Some("red".into()),
    }];
    h.assign(&room, &to_red).unwrap();
    let s = h.connect(&b.credential, 0).unwrap();
    assert!(data(&s).is_empty(), "換邊前的對話不補送");
    h.disconnect(&s);
    h.handle(&r1, log("m2", TEAM, "換邊後")).unwrap();
    assert_eq!(data(&h.connect(&b.credential, 0).unwrap()), ["換邊後"]);
}

#[test]
fn standby_keeps_no_positions() {
    let h = session_hub(None);
    let o = open(&h);
    let a = enter(&h, &o.invite, 1).unwrap();
    let hs = h.connect(&o.credential, 0).unwrap();
    let pos = || send(1, TEAM, Some("pos"), 60, "位置");
    let seen = || {
        let s = h.connect(&a.credential, 0).unwrap();
        data(&s)
    };
    let set = |s| {
        let p = SessionPatch {
            state: Some(s),
            ..Default::default()
        };
        h.patch_session(&o.credential, p).unwrap();
    };
    h.handle(&hs, pos()).unwrap();
    assert!(seen().is_empty());
    set(RoomState::Active);
    h.handle(&hs, pos()).unwrap();
    assert_eq!(seen(), ["位置"]);
    set(RoomState::Standby);
    assert!(seen().is_empty());
}

#[test]
fn public_listing_and_join_requests() {
    let h = session_hub(None);
    let o = open(&h);
    let hs = h.connect(&o.credential, 0).unwrap();
    hs.outbox.drain();
    let key = "A".repeat(43);
    let ask = || h.request_join(&o.room, "小明", &key);
    assert_eq!(ask().unwrap_err().code(), codes::REQUEST_NOT_FOUND);
    let c = h.listing_code(&o.credential).unwrap();
    assert_eq!(
        h.publish(&c, "週末小場").unwrap().listing.as_deref(),
        Some("週末小場")
    );
    assert!(h.publish(&c, "再用一次").is_err());

    let ticket = ask().unwrap().token;
    let request = match &hs.outbox.drain()[..] {
        [ServerMsg::Request { request }] => request.clone(),
        other => panic!("{other:?}"),
    };
    assert_eq!((request.name.as_str(), &request.public_key), ("小明", &key));
    assert_eq!(h.poll_request(&o.room, &ticket).unwrap(), None);
    assert!(h.poll_request(&o.room, "other").is_err());
    h.answer_request(&o.credential, &request.id, Some("abc".into()))
        .unwrap();
    assert_eq!(
        h.poll_request(&o.room, &ticket).unwrap().as_deref(),
        Some("abc")
    );
    assert!(h.poll_request(&o.room, &ticket).is_err(), "只能取一次");

    // 取消公開後不再接受申請，等待中的也清掉。
    let ticket = ask().unwrap().token;
    let hide = SessionPatch {
        listed: Some(false),
        ..Default::default()
    };
    assert_eq!(h.patch_session(&o.credential, hide).unwrap().listing, None);
    assert!(h.poll_request(&o.room, &ticket).is_err());
    assert!(ask().is_err());
}

#[test]
fn blobs_follow_membership_and_quota() {
    let dir = tempfile::tempdir().unwrap();
    let h = session_hub(Some(dir.path().into()));
    let o = open(&h);
    let a = enter(&h, &o.invite, 1).unwrap();
    let place = h.reserve_blob(&o.credential, 100).unwrap();
    std::fs::create_dir_all(&place.dir).unwrap();
    std::fs::write(place.path(), b"x").unwrap();
    assert_eq!(h.blob(&a.credential, &place.id).unwrap(), place);
    let refused = |r: Result<BlobPlace, Error>| r.unwrap_err().code();
    assert_eq!(
        refused(h.reserve_blob(&o.credential, 101)),
        codes::TOO_LARGE
    );
    assert_eq!(
        refused(h.reserve_blob(&o.credential, 60)),
        codes::SERVER_BUSY
    );
    let other = open(&h);
    assert_eq!(
        refused(h.blob(&other.credential, &place.id)),
        codes::BLOB_NOT_FOUND
    );
    assert_eq!(refused(h.blob("nope", &place.id)), codes::UNAUTHORIZED);
    h.delete_room(&o.room).unwrap();
    assert!(!place.dir.exists());

    // 沒有主人的資料夾在啟動時清掉，其他檔案不動。
    let orphan = dir.path().join(token::new_id());
    let kept = dir.path().join("readme");
    std::fs::create_dir(&orphan).unwrap();
    std::fs::create_dir(&kept).unwrap();
    h.sweep_blobs().unwrap();
    assert!(!orphan.exists() && kept.exists());
}

#[test]
fn idle_sessions_expire_only_when_empty() {
    let h = session_hub(None);
    let o = open(&h);
    let s = h.connect(&o.credential, 0).unwrap();
    assert_eq!(h.purge_idle(Duration::ZERO).unwrap(), 0);
    h.disconnect(&s);
    assert_eq!(h.purge_idle(Duration::from_secs(3600)).unwrap(), 0);
    assert_eq!(h.purge_idle(Duration::ZERO).unwrap(), 1);
}

#[test]
fn version_one_database_is_upgraded() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("t.sqlite");
    let old = rusqlite::Connection::open(&path).unwrap();
    old.execute_batch(
        "CREATE TABLE room (id TEXT PRIMARY KEY, name TEXT NOT NULL, capacity INTEGER NOT NULL,
           state TEXT NOT NULL, factions TEXT NOT NULL, ended_at INTEGER);
         CREATE TABLE member (id TEXT PRIMARY KEY,
           room_id TEXT NOT NULL REFERENCES room(id) ON DELETE CASCADE,
           name TEXT NOT NULL, role TEXT NOT NULL, faction TEXT, external_ref TEXT,
           credential_hash BLOB NOT NULL UNIQUE, UNIQUE (room_id, external_ref));
         INSERT INTO room VALUES ('r', '舊房間', 5, 'standby', '[]', NULL);
         PRAGMA user_version = 1;",
    )
    .unwrap();
    drop(old);
    let h = Hub::new(Store::open(&path).unwrap()).unwrap();
    assert!(!h.room("r").unwrap().session);
}

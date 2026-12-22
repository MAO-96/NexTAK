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
    (a.member.id, h.connect(&a.credential).unwrap())
}

fn send(epoch: u64, to: To, key: Option<&str>, ttl_s: u32, data: &str) -> ClientMsg {
    ClientMsg::Send {
        epoch,
        to,
        key: key.map(Into::into),
        ttl_s,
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
    let a = h.admit(&room, player("r1", Some("red"))).unwrap();
    let s = h.connect(&a.credential).unwrap();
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
    let again = h.connect(&a.credential).unwrap();
    assert!(matches!(
        &again.outbox.drain()[0], ServerMsg::Hello { me, .. } if me.id == a.member.id));
    assert_eq!(h.room(&room).unwrap().players, 3);
}

#[test]
fn one_connection_per_credential() {
    let h = hub();
    let room = new_room(&h, 10);
    let a = h.admit(&room, player("r1", Some("red"))).unwrap();
    let first = h.connect(&a.credential).unwrap();
    let second = h.connect(&a.credential).unwrap();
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
    let s = h.connect(&a.credential).unwrap();
    let b = h.admit(&room, new()).unwrap();
    assert_eq!(a.member.id, b.member.id);
    assert_eq!(h.room(&room).unwrap().players, 1);
    assert!(h.connect(&a.credential).is_err());
    assert!(matches!(
        s.outbox.drain().last(),
        Some(ServerMsg::Bye { .. })
    ));
    h.connect(&b.credential).unwrap();
}

#[test]
fn removed_member_and_ended_room_lose_access() {
    let h = hub();
    let room = new_room(&h, 10);
    let a = h.admit(&room, player("r1", Some("red"))).unwrap();
    let s1 = h.connect(&a.credential).unwrap();
    let b = h.admit(&room, player("r2", Some("red"))).unwrap();
    let s2 = h.connect(&b.credential).unwrap();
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
    let e = h.connect(&a.credential).err().unwrap();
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
        h.connect(&b.credential).err().unwrap().code(),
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
    let e = h.connect(&b.credential).err().unwrap();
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
    let s = h.connect(&a.credential).unwrap();
    assert!(matches!(
        &s.outbox.drain()[0],
        ServerMsg::Hello { me, .. } if me.name == "小明" && me.faction.as_deref() == Some("red")
    ));
}

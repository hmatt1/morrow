// What is played, action by action. Each play is a few stages, and each stage says in one line what one is to see.
//
// Rules of the hand:
//   - Say it with all of the body first. Nobody here is sure to have a face, a leg or a mouth.
//   - Before it does something it looks there, and after it has done it there is a moment of nothing.
//   - Who is wary stops on the way and looks round, who is eager runs, who is tired takes the shortest way, who is new at it misses once.
import Foundation

extension Beast {
    mutating func play(_ c: inout Cue, _ st: inout [Stuff], _ ground: Ground) {
        switch c.p.action {
        // Things.
        case "Action_BringForComfort": if c.p.itself { bring(&c, &st) } else { receive(&c, &st) }
        case "Action_Eat": eat(&c, &st)
        case "Action_Push", "Action_ChaseTogether": push(&c, &st)
        case "Action_PlayCatch": fetch(&c, &st)
        case "Action_Investigate": investigate(&c, &st)
        case "Action_Hide": hide(&c, &st)
        case "Action_Climb": climb(&c, &st, ground)
        case "Action_Glide": glide(&c, &st, ground)
        case "Action_BuildNest": nest(&c, &st)
        case "Action_ChaseOff": stalk(&c, &st)
        // Your hand.
        case "Action_Cuddle": if c.p.declined { turnAway(&c) } else { cuddle(&c) }
        case "Action_HoldClose": holdClose(&c)
        case "Action_WrapUp": wrapUp(&c, &st)
        case "Action_PutOff": outOfIt(&c, st)
        case "Action_LookUp", "Action_LayDown": lookUp(&c, st)
        case "Action_TakeAway": robbed(&c, st)
        case "Action_Feed": if c.p.declined { refuse(&c, &st) } else { feed(&c, &st) }
        case "Action_SpoonFeed": spoon(&c)
        case "Action_GiveMedicine": medicine(&c)
        case "Action_BrushCoat": if c.p.declined { turnAway(&c) } else { brush(&c) }
        case "Action_DressWounds": dress(&c)
        case "Action_Praise": praised(&c)
        case "Action_RaiseHand": raisedHand(&c)
        // With others.
        case "Action_RunToMeet": if c.p.itself { meet(&c) } else { welcome(&c) }
        case "Action_Romp": romp(&c)
        case "Action_Quarrel": if c.p.won ?? c.p.itself { snapAt(&c) } else { giveWay(&c) }
        case "Action_SnuggleUp", "Action_PromiseEachOther": besides(&c, promise: c.p.action == "Action_PromiseEachOther")
        case "Action_PartWays": part(&c)
        case "Action_Race", "Action_CallRace": race(&c)
        case "Action_Tumble": if c.p.itself || tumblesToo(&c) { tumbling(&c) } else { watchTrick(&c) }
        // Alone.
        case "Action_Sleep": sleep(&c)
        case "Action_Bask": bask(&c)
        case "Action_SeekShelter": shelter(&c)
        case "CurlUp": c.s < 0.6 ? c.set([.crouch: 0.6, .flatten: 0.5]) : curlUp(&c, awake: 1)
        case "Action_Wander": wanderOff(&c)
        case "Action_Scramble": scramble(&c)
        case "Action_Hop": hopAbout(&c)
        case "Action_BatheInRain": bathe(&c)
        case "Action_Paddle": paddle(&c)
        case "Action_KeepWatch", "LookOut": lookOut(&c)
        case "Wait": waitFor(&c)
        case "Action_ComeWhenCalled", "Action_GoAlong", "Action_ComeAlong": come(&c)
        // Each of these is to have a play of its own. Until then it is what comes nearest (simulation/CHANGES.md, 19, says what one is to see).
        case "Action_LeanIn": cuddle(&c)
        case "Action_ShyAway": turnAway(&c)
        case "Action_GoAndSee": investigate(&c, &st)
        case "Action_Flinch": lookUp(&c, st)
        case "Action_TurnItsHead": turnHead(&c)
        case "Action_CallOut": callOut(&c, sky: false)
        case "Action_AnswerTheSky": callOut(&c, sky: true)
        case "Action_GreetTheGiant": bowToGiant(&c)
        case "Action_GoWithTheWind": withTheWind(&c)
        case "Action_Soar": soar(&c)
        case "Drink": drink(&c)
        case "Wake": wake(&c)
        // Between the great moments.
        case "Action_LookOut": lookOutFor(&c)
        case "Action_Nap": doze(&c)
        case "Action_LieAbout": lieAbout(&c)
        case "Action_KeepAway": if c.p.itself { keepAway(&c) } else { marvel(&c) }
        case "Action_GreetGuest": if c.p.itself { greetGuest(&c) } else { welcome(&c) }
        case "Action_LookOn": lookedAt(&c)
        // Whoever plays does something with the world, or calls.
        case "Action_Call", "Action_TapNose", "Action_TapCheek", "Action_TapCrown", "Action_TapEar", "Action_TapBack", "Action_TapBelly", "Action_TapTail", "Action_TapFoot", "Action_TapHorn": turnHead(&c)
        case "Action_OpenDoor", "Action_ShutDoor", "Action_WarmEgg", "Action_TapEgg", "Action_CallTheWind", "Action_CallAWave", "Action_CallTheLights", "Action_WakeTheEcho", "Action_StirTheSky", "Action_SendTheLight", "Action_WarmAStone", "Action_CallTheRain", "Action_CallTheCloud", "Action_TouchSounds", "Action_TouchFalls", "Action_TouchFlees": marvel(&c)
        default: performing.strange = true; marvel(&c)
        }
    }
    /// Which thing it is about.
    func thing(_ c: Cue, _ st: [Stuff]) -> Int? { st.firstIndex { $0.id == c.p.thing } }

    // ---- Things ----

    /// It fetches something soft, drags it to somebody, lays it down before them, and lies down on it.
    mutating func bring(_ c: inout Cue, _ st: inout [Stuff]) {
        guard let i = thing(c, st) else { marvel(&c); return }; let o = c.p.other ?? .init(at: performing.home + V3(0, 0, c.S), head: performing.home + V3(0, c.S, c.S), player: true)
        let m = c.m, S = c.S, me = rig.pos, wary = m.wary, rim = st[i].cloth.map { $0.p[$0.nearest(front, edge: true)] } ?? st[i].at, wide = st[i].cloth.map { $0.d * Double(Cloth.n - 1) * 0.5 } ?? st[i].size, near = rig.foremost + (o.player ? 0.14 * S : o.reach(toward: me) + 0.06 * S), place = o.at
        /// Low and quick from one stop to the next, if it is afraid. Then it stands quite still and looks round.
        let halt = wary > 0.45 && c.s.truncatingRemainder(dividingBy: 2.3) > 1.45, low = wary * 0.62; c.brave = 0.85; c.tremble = wary * 0.9
        func carried(_ c: inout Cue) { let up = mix(-0.15, 0.45, m.strong) * (1 - m.tired); c.set([.headUp: up * (1 - 0.7 * wary), .nod: 0.05, .crouch: low * 0.8, .flatten: wary, .raise: 0.5 * m.eager * (1 - wary), .wag: 0.6 * m.eager * (1 - wary), .droop: 0.2, .pitch: rig.P.one ? -0.4 : 0]); c.open = grip == .mouth ? 0.22 : 0; c.jab.y = 0.25 * performing.side }
        switch c.stage {
        case -1: // Whoever looks in later sees it on its way.
            take(i, &st); c.go(c.p.age > 25 ? 6 : 3)
        case 0: // It thinks of it: looks at somebody, and then to where its blanket is.
            c.see = c.s < 0.7 ? o.head : rim; c.set([.headUp: 0.55 - wary * 0.7, .tall: 0.4 * (1 - wary), .crouch: low, .flatten: wary * 0.8, .raise: 0.7 * (1 - wary)]); if c.s > 1.3 / c.k { c.go(1) }
        case 1: // It goes there.
            c.see = halt ? me + ahead * 3 + left * (3 * sin(c.s * 5)) + UP * 0.6 : rim; c.set([.headUp: 0.1 - wary * 0.3, .crouch: low * (halt ? 1.4 : 1), .flatten: wary]); if halt { rig.stop(); return }
            if walk(to: rim, before: rig.nosing * 0.95, speed: 1.1 * c.k) { c.go(2) }
        case 2: // It takes hold of an edge, and pulls. It comes loose the first time, if it isn't sure of that yet.
            c.down = c.s < 1.25 ? V3(rim.x, rim.y + 0.01, rim.z) : nil; c.see = rim; c.open = c.s < 0.75 ? 0.5 * smooth(0.3, 0.6, c.s) : 0.2; c.set([.crouch: 0.15 + low, .look: 0.2, .reach: 0.3, .flatten: wary]); let slips = m.sure < 0.55 && performing.tries == 0
            if c.s > 0.8 && performing.hold == nil && !slips { take(i, &st); performing.happened.append(.bite) }
            let tug = c.pulse(0.95, 1.08, 1.15, 1.35) + c.pulse(1.45, 1.58, 1.68, 1.9); c.thrust -= ahead * (tug * S * 0.16); c.jab.x = -0.25 * tug; c.add(.pitch, -0.3 * tug)
            if c.s > 2 { if slips { performing.tries = 1; c.go(7) } else { c.go(3) } }
        case 7: // It has nothing in its mouth, and looks at that.
            c.see = rim; c.set([.tilt: 0.3 * performing.side, .headUp: 0.3]); if c.s > 0.9 { c.go(2) }
        case 3: // With it to whom it is for. It walks a little aside, so as not to step on it.
            carried(&c); c.see = halt ? me + ahead * 2 + left * (3 * sin(c.s * 4)) + UP * 0.5 : o.head; if halt && !c.ends { rig.stop(); c.set([.crouch: 0.5]); return }
            if performing.tripping > 0.2 && m.sure < 0.5 && performing.tries < 2 && performing.hold != nil { performing.tries += 1; letGo(&st); c.go(7); return }
            if walk(to: place, before: near + 0.25 * S, speed: (0.62 + 0.3 * m.strong) * c.k * (c.ends ? 1.6 : 1)) { c.go(4) }
        case 4: // It lays it down before them.
            c.down = me + ahead * rig.nosing; c.see = o.head; c.set([.look: 0.3, .crouch: 0.2 + low, .flatten: wary]); c.open = 0.5; if grip != .mouth { let buck = c.pulse(0.45, 0.68, 0.72, 1); c.set([.pitch: 0.75 * buck, .crouch: 0.3, .wrap: grip == .tail ? c.pulse(0, 0.5, 0.75, 1.1) : 0]); c.thrust += ahead * (0.14 * S * buck) }
            if c.s > 0.7 && performing.hold != nil { let over = performing.hold?.grip != .mouth; letGo(&st); if over { st[i].cloth?.toss(to: me + ahead * max(rig.foremost * 0.5, rig.foremost + 0.3 * S - wide), high: 0.5 * S) } }; if c.s > 1.1 { c.go(5) }
        case 5: // It pushes it a little nearer with its nose, twice, and looks up each time.
            let u = c.s.truncatingRemainder(dividingBy: 1.1), push = smooth(0.1, 0.35, u) * (1 - smooth(0.5, 0.8, u)); c.down = push > 0.05 ? me + ahead * rig.nosing : nil; c.see = o.head; c.set([.headUp: 0.5 * (1 - push), .tilt: 0.25 * performing.side * (1 - push), .flatten: wary * 0.6]); c.thrust += ahead * (push * S * 0.22)
            if c.s > 2.2 { c.go(6) }
        default: // It lies down on it, close to them, and looks up. That is what it came for.
            let spot = o.at - way(me, o.at) * near, soft = st[i].cloth?.middle ?? spot, /* on that part of it that is nearest to them */ off = gap(soft, o.at), nest = off > near + 2 * wide + 1.5 * S ? spot : o.at - way(soft, o.at) * min(max(off, near), near + 0.9 * wide)
            if c.stage == 6 { if walk(onto: nest, facing: atan2(o.at.x - nest.x, o.at.z - nest.z), speed: 0.55, near: 0.08) || c.s > 6 { rig.stop(); c.go(8) }; c.see = o.head; c.set([.flatten: wary * 0.5, .crouch: low * 0.6]); return }
            face(o.at); let k = smooth(0, 1.2, c.s), up = smooth(-0.2, 0.5, sin(c.s * 0.9 + 1)), toward = normalize(V3(o.at.x - me.x, 0, o.at.z - me.z)); c.see = o.head; c.lean = toward * (S * 0.16 * k)
            c.set([.crouch: 0.95 * k, .tuck: 0.9 * k, .headUp: mix(-0.25, 0.55, up), .tilt: 0.28 * performing.side * up, .flatten: wary * 0.35 * (1 - up), .droop: 0.3, .wag: 0.35 * m.eager, .raise: 0.25 * up, .look: 1]); c.shut = mix(0.45, 0.05, up); c.smile = 0.35
        }
    }
}

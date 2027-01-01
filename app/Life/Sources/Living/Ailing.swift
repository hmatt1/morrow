// simulation/ailing.py: falling ill, getting well and dying. Sickening and Dying (section 13).

extension Rules {
    /// From when an ailment can kill, or nothing while it can't.
    func deadline(_ ailment: Ailment, isPet: Bool) -> Int? {
        let e = illness(ailment.illness)
        guard let after = e.fatalAfter, ailment.ended == nil else { return nil }
        let by = ailment.onset + floored(after * Double(hour) + 0.5)
        if !isPet { return by }
        return ailment.saw.map { max(by, $0 + floored(e.rescue * Double(hour) + 0.5)) }
    }
}

extension Stepper {
    func sickening(_ look: Look, _ end: Int) {
        for c in handed {
            if c.ailments.contains(where: { $0.ended != nil }) { c.ailments.removeAll { $0.ended != nil } }
            for e in rules.illnesses where e.during.holds(c.phase) {
                if let has = c.ailments.firstIndex(where: { $0.illness == e.def && $0.ended == nil }) {
                    if look.passes(e.clears, c.id) { c.ailments[has].ended = end }
                } else if look.passes(e.sets, c.id) { c.ailments.append(Ailment(serial: world.serial(), illness: e.def, onset: end)) }
            }
            if c.ailments.count > 1 { c.ailments.sort { ($0.illness, $0.onset) < ($1.illness, $1.onset) } }
        }
    }

    /// Whether something that relieves it is under way for somebody, or still at work.
    private func isHelped(_ c: Creature, _ illness: Def) -> Bool {
        let relief = rules.illness(illness).relief
        func helps(_ one: Activity, _ agent: EntityID) -> Bool { relief.contains(one.action) && (agent == c.id || world.isWith(one.roles, c.id)) }
        return world.afterEffects.contains { $0.receiver == c.id && relief.contains($0.action) }
            || world.living.contains { a in a.doing.map { helps($0, a.id) } ?? false }
            || world.caretakers.contains { a in (a.doing.map { helps($0, a.id) } ?? false) || a.emergencies.contains { helps($0, a.id) } }
    }

    func dying(_ look: Look, _ second: Int) {
        var died: [(Creature, DeathRecord)] = []
        for c in handed where (!c.ailments.isEmpty || c.near != nil) {
            let isPet = c.isPet != false
            var could: [(by: Int, serial: EntityID)] = []
            for one in c.ailments { if let by = rules.deadline(one, isPet: isPet), by <= second, !isHelped(c, one.illness) { could.append((by, one.serial)) } }
            let today = localDay(world.createdAt, world.offset, second)
            if let first = could.min(by: { ($0.by, $0.serial) < ($1.by, $1.serial) }) {
                died.append((c, DeathRecord(second: second, day: today, of: first.serial, ofOldAge: false)))
            } else if c.near != nil && isTime(look, c, second, isPet) { died.append((c, DeathRecord(second: second, day: today, of: nil, ofOldAge: true))) }
        }
        for (c, death) in died { world.setAside(c, death) }
    }

    /// Whether a long life ends now (section 13, When).
    private func isTime(_ look: Look, _ c: Creature, _ second: Int, _ isPet: Bool) -> Bool {
        guard let e = rules.species(c.kind).oldAge, let hatched = c.hatched else { return false }
        if isPet { guard let seen = c.nearSeen, Double(second) >= Double(seen) + e.goodbye * Double(day) else { return false } }
        if Double(second - hatched) < fullAge(look, c, e) * Double(day) { return false }
        if c.ailments.contains(where: { $0.ended == nil && rules.illness($0.illness).fatalAfter != nil }) { return false }
        if !look.passes(e.onlyWhen, c.id) { return false }
        // The exposures it goes by are those of the step before. So what it is doing it must have been doing all through that, and nobody may have
        // begun anything with it.
        if let doing = c.doing, doing.start >= second { return false }
        func isAbout(_ roles: Roles?) -> Bool { roles.map { world.isWith($0, c.id) } ?? false }
        for a in world.living where a !== c { if isAbout(a.doing?.roles) || isAbout(a.intent?.roles) { return false } }
        for a in world.caretakers { if isAbout(a.doing?.roles) || isAbout(a.intent?.roles) || a.emergencies.contains(where: { isAbout($0.roles) }) { return false } }
        return world.kept["Visits"]?["playing"].isNull ?? true
    }
}

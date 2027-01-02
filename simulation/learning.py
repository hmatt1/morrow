"""Learning: what a creature makes of what a step did to it and to those it noticed (section 9)."""

from __future__ import annotations

from typing import Any

from .acting import comes_to, too_old
from .numbers import DAY, HOUR, MINUTE, exp2
from .rules import Dimension, Look, Roles, Rules, date_of, local_day
from .world import Handle

HARDLY_A_CUSTOM = 0.01  # below that it is dropped
Credit = list[tuple[Any, float]]  # how much was good of it, or bad below 0, for each cue


class Learning:
    def __init__(self, h: Handle, rules: Rules, start: int, end: int) -> None:
        self.h, self.t, self.now, self.rules, self.book = h, h.t, h.now, rules, rules.book
        self.me, self.start, self.end, self.seconds = h.me, start, end, end - start
        self.look = Look(rules, h, start)
        self.temper = self.book[self.book[self.t["CreatureKind"][self.me]]["temper"]]
        self.exposures: list[dict[str, Any]] = self.t["Exposures"][self.me]
        self.here = h.place_of(self.me)
        visits = h.singleton("Visits")
        playing = visits["playing"]
        # Whoever comes to a call while it still lives through a visit does that, and the visit is done to it meanwhile.
        on_a_visit = playing if playing and playing["participants"]["doer"] == self.me else None
        self.doing = self.t["CurrentActivity"][self.me] or on_a_visit
        self.guests = [v for v in visits["visits"].values() if v["ourPet"] == self.me and v.get("endedSecond") is None]
        self.notices = 1.0 - (self.book[self.doing["action"]]["dullsNoticing"] if self.doing else 0.0)
        self.others = [c for c in h.world.alive("Creature") if c != self.me and h.place_of(c) == self.here] if self.notices > 0.0 else []

    def run(self) -> None:
        over = [one for one in self.just_ended() if one["participants"].get("doer") == self.me]
        self.grow_weary(over)
        self.get_into_the_way()
        self.see_things()
        self.get_to_know()
        self.traces: dict[tuple[str, int], dict[str, Any]] = dict(self.t["Traces"][self.me])
        self.leave_traces()
        self.impressions = self.t["Impressions"][self.me]
        for d in self.rules.dimensions.values():
            self.learn(d)
        self.close_traces()
        if self.traces != self.t["Traces"][self.me]:
            self.h.write("Traces", self.me, self.traces)
        self.forget()
        self.remember()
        self.keep_company()
        self.notice_who_comes()

    def just_ended(self) -> list[dict[str, Any]]:
        """What ended or was refused at the boundary this step began with."""
        found = []
        for one in reversed(self.h.singleton("Occurrences").values()):
            if one["second"] < self.start:
                break
            found.append(one)
        return found

    def what_reached(self, other: int) -> list[dict[str, Any]]:
        """What another one here was given, as far as anybody could notice it. Nobody does of a visit that isn't theirs (section 12)."""
        given, elsewhere = self.t["Exposures"][other], self.h.world.ids("Outsider")
        return [one for one in given if not self.was_on_a_visit(one)] if elsewhere else given

    def was_on_a_visit(self, exposure: dict[str, Any]) -> bool:
        roles, classes = exposure["participants"], self.h.world.classes
        with_a_guest = any(classes.get(roles.get(role)) == "Outsider" for role in ("doer", "other"))
        return with_a_guest and self.book[exposure["emitter"]]["@class"] == "ActionDefinition"

    # ---- Small things ----

    def grow_weary(self, over: list[dict[str, Any]]) -> None:
        # Only of what it does. A birthday has it for its doer too, and nobody gets weary of those.
        over = [one for one in over if one.get("startSecond") is not None and one["second"] == self.start]
        over = [one for one in over if self.book[one["event"]]["@class"] == "ActionDefinition"]
        if not over:
            return
        weary = self.t["Weariness"][self.me]
        levels, seconds = dict(weary["wearinessLevels"]), dict(weary["wearinessSeconds"])
        for one in sorted(over, key=lambda one: one["serial"]):
            action, level = one["event"], 0.0
            if action in levels:
                level = levels[action] * exp2((seconds[action] - self.start) / (self.temper["boredomHalfLifeHours"] * HOUR))
            levels[action], seconds[action] = level + (1.0 - level) * self.temper["boredomStep"], self.start
        self.h.write(
            "Weariness", self.me, {"wearinessLevels": dict(sorted(levels.items())), "wearinessSeconds": dict(sorted(seconds.items()))}
        )

    def get_into_the_way(self) -> None:
        """What it has just begun as the first thing after something is a little more of a custom then, and all else a little less."""
        doing = self.doing
        if not doing or doing["startSecond"] != self.start or not doing.get("firstAfter"):
            return
        customs, now = dict(self.t["Customs"][self.me]), (doing["firstAfter"], doing["action"])
        step = self.temper["customStep"]
        customs.setdefault(now, {"after": now[0], "action": now[1], "customLevel": 0.0})
        for key, one in list(customs.items()):
            if key[0] == now[0]:
                level = one["customLevel"] * (1.0 - step) + (step if key == now else 0.0)
                if level < HARDLY_A_CUSTOM:
                    del customs[key]
                else:
                    customs[key] = {**one, "customLevel": level}
        self.h.write("Customs", self.me, customs)

    def see_things(self) -> None:
        """Where it last noticed each thing and everybody. What it remembers to be here and sees is gone it no longer looks for."""
        if self.doing and self.book[self.doing["action"]]["dullsNoticing"] > 0.0:
            return
        before, world, here = self.t["Sightings"][self.me], self.h.world, self.here
        seen = {key: one for key, one in before.items() if key[0] is None or one["seenIn"] != here}
        there = [thing for thing in world.alive("Thing") if self.h.place_of(thing) == here]
        for thing in there:
            seen[thing, None] = {"seenThing": thing, "seenIn": here, "lastSecond": self.end}
        most = self.rules.world["sightingsKept"]
        if len(seen) > most:
            things = [one for key, one in seen.items() if key[0] is not None]
            for one in sorted(things, key=lambda one: (one["lastSecond"], one["seenThing"]))[: max(0, len(things) - most)]:
                del seen[one["seenThing"], None]
        for who in (*world.alive("Creature"), *world.ids("Caretaker")):
            at, last = self.h.place_of(who), seen.get((None, who))
            if who == self.me or at is None:
                continue
            if at == here:
                seen[None, who] = {"seenSomeone": who, "seenIn": here, "lastSecond": self.end}
            elif last is not None and last["lastSecond"] == self.start and last["seenIn"] != at:
                seen[None, who] = {**last, "seenIn": at}  # it has just gone, and was seen to
        for visit in self.guests:
            seen[None, visit["guest"]] = {"seenSomeone": visit["guest"], "seenIn": visit["happensIn"], "lastSecond": self.end}
        if seen != before:
            self.h.write("Sightings", self.me, seen)

    def get_to_know(self) -> None:
        """How well it knows whoever and whatever it has to do with, where it is, what it does, and what it sees others do (section 9)."""
        if self.notices <= 0.0:
            return
        had: dict[Any, float] = {}

        def meet(roles: Roles, event: str | None, share: float) -> None:
            cues = [roles.get(role) for role in ("doer", "other", "thing", "tool", "place")]
            for cue in (*cues, event, *(self.look.kind_of(c) for c in cues if c is not None)):
                if cue is not None and cue != self.me:
                    had[cue] = max(had.get(cue, 0.0), share)

        meet({"place": self.here}, None, 1.0)
        if self.doing:
            meet(self.doing["participants"], self.doing["action"], 1.0)
        for one in self.exposures:
            if self.book[one["emitter"]]["@class"] == "ActionDefinition" and one["participants"].get("other") == self.me:
                if not self.goes_on_after(one):
                    meet(one["participants"], one["emitter"], 1.0)
        for other in self.others:
            for one in self.what_reached(other):
                if self.book[one["emitter"]]["@class"] == "ActionDefinition" and one["participants"].get("doer") == other:
                    meet(one["participants"], one["emitter"], self.temper["watchedKnownShare"])
        known = dict(self.t["Familiarity"][self.me])
        half, lasts = self.temper["halfKnownAfterHours"] * HOUR, self.temper["newAgainHalfLifeDays"] * DAY
        for cue, share in had.items():
            one = known.get(cue)
            level = 0.0 if one is None else one["known"] * exp2((one["lastSecond"] - self.end) / lasts)
            left = (1.0 - level) * exp2(-share * self.notices * self.seconds / half)
            known[cue] = {"familiarWith": cue, "known": 1.0 - left, "lastSecond": self.end}
        most = self.rules.world["acquaintancesKept"]
        if len(known) > most:
            order = sorted(known.values(), key=lambda one: (one["known"], str(one["familiarWith"])))
            for one in order[: len(known) - most]:
                del known[one["familiarWith"]]
        self.h.write("Familiarity", self.me, known)

    def notice_who_comes(self) -> None:
        """When somebody it has had company of comes, it gets used to that hour (section 9, When they come)."""
        if self.doing and self.book[self.doing["action"]]["dullsNoticing"] > 0.0:
            return
        relations = self.h.buffer.get(("Relations", self.me), self.t["Relations"][self.me])
        for who in self.h.world.ids("Caretaker"):
            if self.t["Presence"][who] != self.start or who not in relations:
                continue
            hour, half = self.look.hour_of(self.start), self.temper["visitHalfLifeDays"] * DAY
            hours = {one["hour"]: one for one in relations[who].get("visitHours") or ()}
            one = hours.get(hour)
            level = 0.0 if one is None else one["awaited"] * exp2((one["lastSecond"] - self.end) / half)
            hours[hour] = {"hour": hour, "awaited": level + (1.0 - level) * self.temper["visitStep"], "lastSecond": self.end}
            relations = {**relations, who: {**relations[who], "visitHours": [hours[h] for h in sorted(hours)]}}
            self.h.write("Relations", self.me, relations)

    # ---- Traces ----

    def leave_traces(self) -> None:
        """Before anything is credited, what this step gave is added to the traces."""
        for d in self.rules.dimensions.values():
            if d.delay is None:
                continue
            if d.delay["signal"] is None:
                if self.doing and self.doing.get("sign"):
                    roles = self.doing["participants"]
                    answer = {key: self.doing[key] for key in ("action", "sign", "signer")}
                    self.trace(d, self.doing["serial"], float(self.seconds), [], {**answer, "partner": self.look.partner(self.me, roles)})
                continue
            for one in self.exposures:
                if one["signal"] == d.delay["signal"] and one["level"] > 0.0:
                    cues = self.cues(d, self.me, one, self.me)
                    if cues:
                        partner = self.look.partner(self.me, one["participants"])
                        self.trace(d, one["source"], one["level"] * self.seconds, cues, {"signal": one["signal"], "partner": partner})

    def trace(self, d: Dimension, source: int, dose: float, cues: list[Any], more: dict[str, Any]) -> None:
        one = self.traces.get((d.name, source))
        if one is None:
            one = {"dimension": d.name, "source": source, "cues": cues, "dose": 0.0, "firstSecond": self.start, "badOutcome": False, **more}
        self.traces[d.name, source] = {**one, "dose": one["dose"] + dose, "lastSecond": self.end}

    def back(self, d: Dimension, trace: dict[str, Any]) -> float:
        """How many seconds back it looks for a cause such as this."""
        return self.rules.pays_off(d, trace) * self.look.product(self.rules.factors(d.delay["scaledBy"]), self.me)

    def close_traces(self) -> None:
        """A trace whose hours have run out without anything bad was uneventful, and that speaks for what it was of."""
        for key, one in sorted(self.traces.items()):
            d = self.rules.dimensions[key[0]]
            if self.end < one["lastSecond"] + self.back(d, one):
                continue
            if d.delay["inVain"] and not one.get("cameOfIt") and one.get("sign"):
                # Nobody was glad of that answer.
                bad = -d.delay["inVain"] * self.look.product(d.scaled, self.me)
                for signer in (one["signer"], None):
                    self.add(d, one["action"], bad, "Lived", False, one["sign"], signer)
            if not one["badOutcome"] and d.delay["uneventful"] and one["cues"]:
                good = d.delay["uneventful"] * self.look.product(d.scaled, self.me)
                self.give(d, [(cue, good / len(one["cues"])) for cue in one["cues"]], "Lived", one.get("partner"))
            del self.traces[key]

    # ---- Credit ----

    def cues(self, d: Dimension, whose: int, exposure: dict[str, Any], learner: int) -> list[Any]:
        """Whom and what a dimension credits, of all that took part in something. Nobody ever credits itself."""
        found, roles = [], exposure["participants"]
        for name in d.credits:
            if name == "Answer":
                continue
            if name == "Action":
                sort = self.book[exposure["emitter"]]["@class"]
                cue: Any = exposure["emitter"] if sort in ("ActionDefinition", "HappeningDefinition") else None
            else:
                cue = self.look.seat(name, whose, roles)
            if cue is not None and cue != learner and cue not in found:
                found.append(cue)
        return found

    def learn(self, d: Dimension) -> None:
        mine = [push for push in self.now["PushEffects"][self.me] if push["state"] == d.state and push["source"] is not None]
        quick = self.look.product(d.scaled, self.me) if mine or (self.others and d.watching) else 0.0
        if mine and quick:
            self.credit(d, self.me, mine, self.exposures, self.traces, quick, "Lived")
        if not self.others or not d.watching or not quick or not self.book[d.state]["visible"]:
            return
        for other in self.others:
            pushes = [push for push in self.now["PushEffects"][other] if push["state"] == d.state and push["source"] is not None]
            given = self.what_reached(other)
            pushes = [push for push in pushes if any(self.is_of(push, one) for one in given)]
            if not pushes:
                continue
            went = (self.now["StateLevels"][other].get(d.state) or 0.0) - (self.t["StateLevels"][other].get(d.state) or 0.0)
            pushes = [push for push in pushes if went * push["amount"] > 0.0]
            for push in pushes:
                roles = next(one["participants"] for one in given if self.is_of(push, one))
                share = quick * d.watching * self.look.product(d.watched, self.me, roles) * self.notices
                if share:
                    self.credit(d, other, [push], given, self.t["Traces"][other], share, "Watched")

    def is_of(self, push: dict[str, Any], exposure: dict[str, Any]) -> bool:
        return exposure["source"] == push["source"] and exposure["signal"] == self.book[push["influence"]]["cause"]

    def credit(
        self, d: Dimension, whose: int, pushes: list[dict[str, Any]], exposures: list[Any], traces: Any, share: float, how: str
    ) -> None:
        for push in pushes:
            if any(self.rules.dimensions[used].state == d.state for used in push["dimensionsUsed"]):
                continue  # an expectation can't prove itself
            good = d.good * push["amount"] * share
            exposure = next(one for one in exposures if self.is_of(push, one))
            if d.delay is not None:
                self.credit_traces(d, whose, exposure, good, traces, how)
                continue
            cues = self.cues(d, whose, exposure, self.me)
            if whose != self.me and whose in cues:
                cues.remove(whose)
            if cues:
                partner = self.look.partner(self.me, exposure["participants"]) if how == "Lived" else None
                self.give(d, [(cue, good / len(cues)) for cue in cues], how, partner)

    def credit_traces(self, d: Dimension, whose: int, exposure: dict[str, Any], good: float, traces: Any, how: str) -> None:
        """What comes later goes to what was before it, more to what was stronger and less long ago."""
        answers = d.delay["signal"] is None
        found = [one for key, one in sorted(traces.items()) if key[0] == d.name and self.end - one["lastSecond"] <= self.back(d, one)]
        if answers:
            giver = exposure["participants"].get("doer")
            found = [one for one in found if giver is not None and giver != whose and giver in (one.get("partner"), one.get("signer"))]
        if how == "Watched":
            found = [one for one in found if self.was_there(whose, one)]
        half, total, weights = d.delay["creditHalfLifeHours"] * HOUR, 0.0, []
        for one in found:
            weights.append(one["dose"] * exp2((one["lastSecond"] - self.end) / half))
            total += weights[-1]
        if not total:
            return
        for one, weight in zip(found, weights):
            part = good * weight / total
            cues = [cue for cue in one["cues"] if cue != self.me]
            if answers:
                for signer in (one["signer"], None):
                    self.add(d, one["action"], part, how, False, one["sign"], signer)
            elif cues:
                self.give(d, [(cue, part / len(cues)) for cue in cues], how, one.get("partner") if how == "Lived" else None)
            key = (d.name, one["source"])
            if part < 0.0 and how == "Lived":
                self.traces[key] = {**self.traces[key], "badOutcome": True}
            if answers and how == "Lived":
                self.traces[key] = {**self.traces[key], "cameOfIt": True}

    def was_there(self, whose: int, trace: dict[str, Any]) -> bool:
        """Whether it has seen that very action of another, from when its trace began."""
        for one in self.t["Experiences"][self.me]["lateExperiences"].values():
            if one["how"] == "Watched" and one["event"] == trace.get("action") and one["participants"].get("doer") == whose:
                if one["startSecond"] <= trace["firstSecond"] and one["serial"] == trace["source"]:
                    return True
        return False

    def give(self, d: Dimension, credit: Credit, how: str, partner: int | None) -> None:
        """Adds evidence for each of these, and each one's share in full to its kind."""
        for cue, good in credit:
            self.add(d, cue, good, how, how == "Lived" and partner is not None and cue == partner)
            kind = self.look.kind_of(cue) if isinstance(cue, int) else None
            if kind is not None:
                self.add(d, kind, good, how, False)

    def add(
        self, d: Dimension, cue: Any, good: float, how: str, as_partner: bool, sign: str | None = None, signer: int | None = None
    ) -> None:
        if not good:
            return
        key = (cue, d.name, how, as_partner, sign, signer)
        one = self.impressions.get(key)
        fading = lasting = bad_fading = bad_lasting = 0.0
        if one is not None:
            left = exp2((one["lastSecond"] - self.end) / d.fades)
            fading, bad_fading = one["goodFading"] * left, one["badFading"] * left
            lasting, bad_lasting = one["goodLasting"], one["badLasting"]
        stays = d.lasting * self.openness(d.window) if d.lasting and d.window else 0.0
        if good > 0.0:
            fading, lasting = fading + good * (1.0 - stays), lasting + good * stays
        else:
            bad_fading, bad_lasting = bad_fading - good * (1.0 - stays), bad_lasting - good * stays
        self.impressions[key] = {
            "cue": cue,
            "dimension": d.name,
            "how": how,
            "asPartner": as_partner,
            "sign": sign,
            "signer": signer,
            "goodFading": fading,
            "goodLasting": lasting,
            "badFading": bad_fading,
            "badLasting": bad_lasting,
            "lastSecond": self.end,
        }

    def openness(self, window: str) -> float:
        e = self.book[window]
        began = self.look.age_start(self.me, e["countsFrom"])
        return 0.0 if began is None else self.rules.plasticity(e, self.start - began + self.seconds / 2.0)

    def forget(self) -> None:
        """Keeps what it knows from growing past what the world's rules allow. What it knows of anybody is never forgotten."""
        most, notes, key_of_it = self.rules.world["impressionsKept"], self.h.world.notes, ("knows", self.me)
        # Nothing is too much until there is one more than there was when that was last looked at.
        if len(self.impressions) <= most or notes.get(key_of_it) == len(self.impressions):
            self.h.write("Impressions", self.me, self.impressions)
            return
        someone, left = self.book.someone, []
        for key, one in self.impressions.items():
            if isinstance(key[0], int) and self.h.world.classes[key[0]] in someone:
                continue
            fades = exp2((one["lastSecond"] - self.end) / self.rules.dimensions[key[1]].fades)
            matters = (one["goodFading"] + one["badFading"]) * fades + one["goodLasting"] + one["badLasting"]
            left.append((matters, [(0, str(k)) if k is None else (1, str(k)) for k in key], key))
        for _, _, key in sorted(left)[: max(0, len(left) - most)]:
            del self.impressions[key]
        notes[key_of_it] = len(self.impressions)
        self.h.write("Impressions", self.me, self.impressions)

    # ---- What it has been through ----

    def remember(self) -> None:
        """Keeps what each action and happening did to it, or to somebody it watched (section 9, Experience)."""
        kept = self.t["Experiences"][self.me]
        late = kept["lateExperiences"]
        for key in too_old(late, "startSecond", self.end - self.rules.world["experiencesKeptHours"] * HOUR):
            del late[key]
        going_on = self.going_on()
        for serial, (event, roles, began, where) in going_on.items():
            lived = self.me in (roles.get("doer"), roles.get("other"), *(roles.get("rivals") or ())) or event in self.happenings
            one, first = late.get(serial), kept["firstExperiences"].get(event)
            if one is None and first is not None and first["serial"] == serial:
                one = late[serial] = first  # it looked away for a while, and goes on with what it has kept of it
            if one is None:
                one = self.begin_experience(kept, serial, event, roles, began, where, "Lived" if lived else "Watched")
            one["lastedSeconds"] = self.end - one["startSecond"]
            felt = self.now["PushEffects"][self.me] if lived else []
            watched = [] if lived else [(c, push) for c in self.others for push in self.now["PushEffects"][c]]
            for whose, push in [*((None, push) for push in felt), *watched]:
                if push["source"] == serial:
                    self.add_up(one["did"], push, whose)
        for done in self.just_ended():
            if done.get("standings") and done["serial"] in late:
                late[done["serial"]]["standings"] = done["standings"]
        # What was only watched can still teach it something while whoever did it has a trace of it. After that nobody asks for it.
        for serial in [key for key, one in late.items() if one["how"] == "Watched" and key not in going_on]:
            traces = self.t["Traces"].get(late[serial]["participants"].get("doer")) or {}
            if not any(source == serial for _, source in traces):
                del late[serial]
        self.h.write("Experiences", self.me, kept)

    def going_on(self) -> dict[int, tuple[str, Roles, int, int | None]]:
        """Each action and happening of this step that it has a part in or notices: what, with whom, since when and where."""
        found: dict[int, tuple[str, Roles, int, int | None]] = {}
        under_way = self.h.singleton("HappeningsUnderWay")
        self.happenings = {one["happening"] for one in under_way.values()}
        for one in self.exposures:
            if one["source"] in under_way:
                happening = under_way[one["source"]]
                found[one["source"]] = (one["emitter"], one["participants"], happening["startSecond"], happening.get("happensIn"))
        sources = [(self.me, self.exposures)] + [(c, self.what_reached(c)) for c in self.others]
        for _, exposures in sources:
            for one in exposures:
                if one["source"] not in found and self.book[one["emitter"]]["@class"] == "ActionDefinition" and not self.goes_on_after(one):
                    found[one["source"]] = (one["emitter"], one["participants"], self.start, self.here)
        if self.doing:  # what it does itself it goes through, also when that gives it nothing
            roles = {**self.doing["participants"], "place": self.doing["participants"].get("place") or self.here}
            found[self.doing["serial"]] = (self.doing["action"], roles, self.doing["startSecond"], self.here)
        return dict(sorted(found.items()))

    def goes_on_after(self, exposure: dict[str, Any]) -> bool:
        """Whether a signal comes from what an action left behind, and not from doing it. Learning isn't handed the after-effects, but the
        action says which of its signals those are."""
        if self.book[exposure["emitter"]]["@class"] != "ActionDefinition":
            return False
        return all(e["afterSeconds"] is not None for e in self.book[exposure["emitter"]]["emits"] if e["signal"] == exposure["signal"])

    def begin_experience(
        self, kept: dict[str, dict[Any, Any]], serial: int, event: str, roles: Roles, began: int, where: int | None, how: str
    ) -> dict[str, Any]:
        partner = self.look.partner(self.me, roles) if how == "Lived" else None
        one = {
            "serial": serial,
            "event": event,
            "how": how,
            "participants": roles,
            "partner": partner,
            "happensIn": where,
            "startSecond": began,
            "lastedSeconds": 0,
            "did": [],
        }
        kept["lateExperiences"][serial] = one
        rules = self.rules.world
        if event not in kept["firstExperiences"]:
            kept["firstExperiences"][event] = one
            drop_oldest(kept["firstExperiences"], rules["firstExperiencesKept"])
        if partner is not None:
            kept["sharedExperiences"][serial] = one
            drop_oldest(kept["sharedExperiences"], rules["sharedExperiencesKept"])
        return one

    def add_up(self, did: list[dict[str, Any]], push: dict[str, Any], whose: int | None) -> None:
        for one in did:
            if one["influence"] == push["influence"] and one.get("feltBy") == whose:
                one["amount"] += push["amount"]
                return
        did.append(
            {
                "state": push["state"],
                "influence": push["influence"],
                "amount": push["amount"],
                "dimensionsUsed": push["dimensionsUsed"],
                "feltBy": whose,
            }
        )

    # ---- Between two ----

    def keep_company(self) -> None:
        """Time with company in it is time together, and makes up for time apart bit by bit (section 9, Between two)."""
        relations, had = self.t["Relations"][self.me], {}
        for one in self.exposures:
            makes_up = self.rules.company.get(one["signal"])
            if makes_up and one["level"] > 0.0:
                who = self.look.partner(self.me, one["participants"])
                if who is not None and not self.goes_on_after(one):
                    had[who] = max(had.get(who, 0.0), one["level"] * makes_up)
        turned = []
        for one in self.just_ended():
            bond = self.book[one["event"]].get("bond")
            if bond and one["outcome"] == "Completed" and self.me in (one["participants"]["doer"], one["participants"]["other"]):
                other = one["participants"]["other"] if one["participants"]["doer"] == self.me else one["participants"]["doer"]
                turned.append((bond, other))
        # With somebody from elsewhere a bond comes to the turn that both homes agreed on, if that is news here.
        elsewhere = {(bond, other) for bond, other in turned if self.h.world.classes[other] == "Outsider"}
        agreed = sorted((self.agreed_on(bond, other), other) for bond, other in elsewhere)
        agreed = [(turns, who) for turns, who in agreed if turns > ((relations.get(who) or {}).get("bondTurns") or 0)]
        turned = [one for one in turned if one not in elsewhere]
        begun = {other for bond, other in turned if bond == "Begins"} | {who for turns, who in agreed if turns % 2}
        after = dict(relations)
        for who in sorted({*had, *begun}):
            two = after.get(who) or {"withWhom": who, "metSecond": self.end, "localDay": self.today(), "apartSecond": self.end}
            made_up = int(had.get(who, 0.0) * self.seconds / MINUTE * HOUR + 0.5)  # a whole number of seconds. FINDINGS:rounding
            after[who] = {**two, "togetherSecond": self.end, "apartSecond": min(self.end, two["apartSecond"] + made_up)}
        for bond, who in turned:
            turns = after[who].get("bondTurns") or 0
            if (bond == "Begins") != bool(turns % 2):
                after[who] = comes_to(after[who], turns + 1, self.start)
        for turns, who in agreed:
            first = {"withWhom": who, "localDay": self.today(), **dict.fromkeys(("metSecond", "togetherSecond", "apartSecond"), self.end)}
            after[who] = comes_to(after.get(who) or first, turns, self.start)
        for who, two in list(after.items()):
            # Two who have had no company of each other for long are no partners any more.
            if (two.get("bondTurns") or 0) % 2 and self.end - two["togetherSecond"] >= self.rules.world["bondsKeptDays"] * DAY:
                if not self.look.has_died(who):
                    after[who] = comes_to(two, two["bondTurns"] + 1, self.end)
        if after != relations:
            self.h.write("Relations", self.me, dict(sorted(after.items())))

    def agreed_on(self, bond: str, guest: int) -> int:
        """To which turn of theirs two have come by what they did on their visits so far."""
        visits, found = self.h.singleton("Visits"), 0
        now = visits["playing"] or {}
        for visit in visits["visits"].values():
            if visit["guest"] != guest or visit["ourPet"] != self.me:
                continue
            for one in visit["events"]:
                over = one["eventNumber"] <= visit["eventsPlayed"]
                over = over and (visit["visitKey"], one["eventNumber"]) != (now.get("visitKey"), now.get("eventNumber"))
                if over and one["outcome"] == "Completed" and self.book[one["played"]]["bond"] == bond:
                    found = max(found, one.get("bondTurns") or 0)
        return found

    def today(self) -> str:
        return date_of(local_day(self.h.singleton("Origin"), self.h.singleton("Clock")["localOffset"], self.end)).isoformat()


def drop_oldest(records: dict[Any, dict[str, Any]], most: int) -> None:
    while len(records) > most:
        del records[min(records, key=lambda key: (records[key]["startSecond"], records[key]["serial"]))]


def learning(h: Handle, rules: Rules, start: int, end: int) -> None:
    if rules.book[h.t["CreatureKind"][h.me]]["temper"] is not None:
        Learning(h, rules, start, end).run()

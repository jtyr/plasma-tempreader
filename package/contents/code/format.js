.pragma library

// Formatting helpers shared by the representations. They mirror the ones of
// the tempreader web app.

function ms(t) {
    return t ? Date.parse(t) : NaN;
}

function clock(t) {
    if (isNaN(t)) {
        return "–";
    }
    const d = new Date(t);
    return String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0");
}

function dur(s) {
    if (s < 60) {
        return Math.max(0, Math.round(s)) + " s";
    }
    const m = Math.round(s / 60);
    return m < 60 ? m + " min" : Math.floor(m / 60) + " h " + (m % 60) + " min";
}

function mmss(s) {
    s = Math.max(0, Math.round(s));
    const h = Math.floor(s / 3600);
    const m = Math.floor((s % 3600) / 60);
    const r = String(s % 60).padStart(2, "0");
    return h ? h + ":" + String(m).padStart(2, "0") + ":" + r : m + ":" + r;
}

function eta(s) {
    return s < 60 ? "under 1 min" : "~" + dur(s);
}

function temp(v) {
    return Number.isInteger(v) ? String(v) : String(+v.toFixed(2));
}

// Parses a Go duration string (e.g. 1h30m0s) into seconds.
function goDur(d) {
    if (typeof d === "number") {
        return d;
    }
    const units = { h: 3600, m: 60, s: 1, ms: 1e-3, us: 1e-6, "µs": 1e-6, ns: 1e-9 };
    const re = /([\d.]+)(h|ms|m|s|us|µs|ns)/g;
    let s = 0;
    let match;
    while ((match = re.exec(String(d || ""))) !== null) {
        s += Number(match[1]) * units[match[2]];
    }
    return s;
}

function summary(st) {
    if (st.type === "reach") {
        return "to " + temp(st.target) + " °C";
    }
    if (st.type === "hold") {
        return temp(st.min) + "–" + temp(st.max) + " °C for " + dur(goDur(st.duration));
    }
    return "for " + dur(goDur(st.duration));
}

function active(session) {
    return session !== null && (session.status === "running" || session.status === "waiting");
}

// The kind of the stage colour: heat, hold, cool or time.
function stageKind(session, i) {
    const st = session.profile.stages[i];
    if (st.type === "hold") {
        return "hold";
    }
    if (st.type === "timer") {
        return "time";
    }
    const rs = session.stages[i];
    if (rs.direction) {
        return rs.direction > 0 ? "heat" : "cool";
    }
    let from = session.temp !== undefined ? session.temp : st.target;
    for (let j = i - 1; j >= 0; j--) {
        const p = session.profile.stages[j];
        if (p.type === "reach") {
            from = p.target;
            break;
        }
        if (p.type === "hold") {
            from = (p.min + p.max) / 2;
            break;
        }
    }
    return st.target > from ? "heat" : "cool";
}

// Elapsed seconds of the current hold or timer stage, counted on from when
// the state was received.
function elapsed(session, receivedAt, now) {
    const st = session.profile.stages[session.stage];
    const rs = session.stages[session.stage];
    let e = rs.elapsed;
    const counting = session.status === "running" && (st.type === "timer"
        || (st.type === "hold" && rs.bandEntered && (rs.inBand || st.onExit === "continue")));
    if (counting) {
        e += (now - receivedAt) / 1000;
    }
    return Math.min(e, goDur(st.duration));
}

// The text of the stage focus: the countdown or the time estimate.
function focus(session, receivedAt, now) {
    if (session.status === "finished") {
        return "Done at " + clock(ms(session.ended));
    }
    if (session.status === "stopped") {
        return "Stopped at " + clock(ms(session.ended));
    }
    if (session.status === "waiting") {
        return "Waiting for the next stage";
    }
    const st = session.profile.stages[session.stage];
    if (st.type === "reach") {
        const end = ms((session.plan[session.stage] || {}).end);
        return isNaN(end) ? "To " + temp(st.target) + " °C, estimating…"
            : "To " + temp(st.target) + " °C in " + eta((end - now) / 1000) + " (" + clock(end) + ")";
    }
    const rs = session.stages[session.stage];
    if (st.type === "hold" && !rs.bandEntered) {
        return "Waiting for " + temp(st.min) + "–" + temp(st.max) + " °C";
    }
    const total = goDur(st.duration);
    return mmss(total - elapsed(session, receivedAt, now)) + " left of " + mmss(total);
}

// Progress of the current stage from 0 to 1.
function progress(session, receivedAt, now) {
    if (!active(session)) {
        return session.status === "finished" ? 1 : 0;
    }
    const st = session.profile.stages[session.stage];
    const rs = session.stages[session.stage];
    if (st.type === "reach") {
        const t0 = rs.startTemp !== undefined ? rs.startTemp : session.temp;
        if (session.temp === undefined || t0 === st.target) {
            return 0;
        }
        return Math.min(1, Math.max(0, (session.temp - t0) / (st.target - t0)));
    }
    return elapsed(session, receivedAt, now) / goDur(st.duration);
}

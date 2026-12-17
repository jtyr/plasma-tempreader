import QtQuick

import org.kde.kirigami as Kirigami

import "../code/format.js" as Fmt

// The session chart: the hold bands and targets, the measured temperature
// coloured by stage, the forecast dashed and the current temperature.
Canvas {
    id: chart

    property var session: null
    property var points: []
    property double now: Date.now()

    onSessionChanged: requestPaint()
    onPointsChanged: requestPaint()
    onNowChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const s = session;
        if (!s || width <= 0 || height <= 0) {
            return;
        }

        const active = Fmt.active(s);
        const t0 = Fmt.ms(s.started);
        const last = points.length ? points[points.length - 1][0] : t0;
        const fin = Fmt.ms(s.finish);
        const end = active ? Math.max(isNaN(fin) ? 0 : fin, now, t0 + 10 * 60000)
            : Math.max(Fmt.ms(s.ended) || 0, last);
        const xmax = end + (end - t0) * 0.03;

        const vals = points.map(p => p[1]).concat(s.forecast.map(p => p[1]));
        s.profile.stages.forEach(st => {
            if (st.type === "reach") {
                vals.push(st.target);
            } else if (st.type === "hold") {
                vals.push(st.min, st.max);
            }
        });
        if (s.temp !== undefined) {
            vals.push(s.temp);
        }
        let ymin = Math.floor((Math.min.apply(null, vals) - 3) / 10) * 10;
        let ymax = Math.ceil((Math.max.apply(null, vals) + 3) / 10) * 10;
        if (!isFinite(ymin) || ymin === ymax) {
            ymin = 0;
            ymax = 100;
        }

        const fontPx = Kirigami.Theme.smallFont.pixelSize > 0 ? Kirigami.Theme.smallFont.pixelSize : 11;
        const L = fontPx * 2.2, R = 4, T = 4, B = fontPx + 6;
        const pw = width - L - R, ph = height - T - B;
        const x = t => L + (t - t0) / (xmax - t0) * pw;
        const y = v => T + (1 - (v - ymin) / (ymax - ymin)) * ph;
        const text = Kirigami.Theme.textColor;
        const grid = Qt.rgba(text.r, text.g, text.b, 0.12);
        const mute = Qt.rgba(text.r, text.g, text.b, 0.6);

        // The grid with the temperature and time labels.
        ctx.font = fontPx + "px sans-serif";
        ctx.fillStyle = mute;
        ctx.strokeStyle = grid;
        ctx.lineWidth = 1;
        const ystep = ymax - ymin > 40 ? 20 : 10;
        ctx.textAlign = "right";
        for (let v = ymin; v <= ymax; v += ystep) {
            ctx.beginPath();
            ctx.moveTo(L, y(v));
            ctx.lineTo(width - R, y(v));
            ctx.stroke();
            ctx.fillText(v, L - 4, y(v) + fontPx / 3);
        }
        const span = (xmax - t0) / 60000;
        const step = [5, 10, 15, 30, 60, 120, 240].find(m => m / span * pw >= fontPx * 5) || 480;
        ctx.textAlign = "center";
        for (let t = Math.ceil(t0 / (step * 60000)) * step * 60000; t <= xmax; t += step * 60000) {
            ctx.fillText(Fmt.clock(t), x(t), height - 2);
        }

        // The stage spans with the hold bands and the targets.
        s.profile.stages.forEach((st, i) => {
            const plan = s.plan[i] || {};
            const a = Fmt.ms(plan.start);
            let b = Fmt.ms(plan.end);
            if (isNaN(a)) {
                return;
            }
            if (isNaN(b)) {
                b = i === s.stage && active ? now : a;
            }
            const c = root.kindColor(Fmt.stageKind(s, i));
            const future = isNaN(Fmt.ms(s.stages[i].started));
            ctx.globalAlpha = future ? 0.05 : 0.1;
            ctx.fillStyle = c;
            ctx.fillRect(x(a), T, x(b) - x(a), ph);
            ctx.globalAlpha = 1;
            if (st.type === "hold") {
                ctx.globalAlpha = future ? 0.2 : 0.35;
                ctx.fillRect(x(a), y(st.max), x(b) - x(a), y(st.min) - y(st.max));
                ctx.globalAlpha = 1;
            } else if (st.type === "reach") {
                ctx.strokeStyle = c;
                ctx.setLineDash([4, 3]);
                ctx.beginPath();
                ctx.moveTo(x(a), y(st.target));
                ctx.lineTo(x(b), y(st.target));
                ctx.stroke();
                ctx.setLineDash([]);
            }
        });

        // The measured temperature, a line per stage.
        ctx.lineWidth = 2;
        ctx.lineJoin = "round";
        let prev = null;
        for (const p of points) {
            if (prev) {
                ctx.strokeStyle = root.kindColor(Fmt.stageKind(s, p[2]));
                ctx.beginPath();
                ctx.moveTo(x(prev[0]), y(prev[1]));
                ctx.lineTo(x(p[0]), y(p[1]));
                ctx.stroke();
            }
            prev = p;
        }

        // The forecast.
        if (s.forecast.length > 1) {
            ctx.strokeStyle = mute;
            ctx.lineWidth = 1.5;
            ctx.setLineDash([2, 4]);
            ctx.beginPath();
            s.forecast.forEach((p, i) => i ? ctx.lineTo(x(p[0]), y(p[1])) : ctx.moveTo(x(p[0]), y(p[1])));
            ctx.stroke();
            ctx.setLineDash([]);
        }

        // The current temperature.
        if (s.temp !== undefined) {
            ctx.fillStyle = root.kindColor(root.stateKind);
            ctx.beginPath();
            ctx.arc(x(active ? now : last), y(s.temp), 4, 0, 2 * Math.PI);
            ctx.fill();
        }
    }
}

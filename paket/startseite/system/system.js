// Seite «System»: letzter Stand aus /system/stand.json (schreibt «eduksx takt» jede Minute).
const STUNDE = 3600000;
const ZUSTAND = { ok: ['läuft', 'gut'], degraded: ['läuft eingeschränkt', 'warnung'], fail: ['läuft nicht', 'fehler'] };
const zeit = (wert) => new Date(wert).toLocaleString('de-CH', { dateStyle: 'medium', timeStyle: 'short' });
const alter = (wert) => Date.now() - new Date(wert);

function zeile(titel, ...zellen) {
    const tr = document.createElement('tr');
    const th = document.createElement('th');
    th.scope = 'row';
    th.textContent = titel;
    tr.append(th);
    for (const zelle of zellen) {
        const [text, klasse] = [].concat(zelle);
        const td = document.createElement('td');
        td.textContent = text;
        if (klasse) td.className = klasse;
        tr.append(td);
    }
    return tr;
}

function vorgang(titel, stand, nochNie, hoechstalter) {
    if (!stand) return zeile(titel, '–', [nochNie, 'warnung']);
    const alt = hoechstalter && alter(stand.am) > hoechstalter;
    const text = stand.meldung + (stand.nach ? ` (${stand.von} auf ${stand.nach})` : '') + (alt ? ', zu lange her' : '');
    return zeile(titel, zeit(stand.am), [text, stand.ergebnis === 'ok' ? (alt ? 'warnung' : 'gut') : 'fehler']);
}

async function anzeigen() {
    const kopf = document.getElementById('kopfzeile');
    try {
        const antwort = await fetch('/system/stand.json', { cache: 'no-store' });
        if (!antwort.ok) throw new Error(antwort.status);
        const s = await antwort.json();
        const veraltet = alter(s.am) > STUNDE / 4;
        kopf.textContent = `EduKSX-Suite ${s.version}, Stand ${zeit(s.am)}` + (veraltet ? '. Der Stand wird nicht mehr nachgeführt, bitte den Server prüfen.' : '');
        kopf.classList.toggle('fehler', veraltet);
        document.getElementById('module').replaceChildren(
            ...s.module.map((m) => zeile(m.name, m.version || '–', ZUSTAND[m.zustand] ?? ZUSTAND.fail)));
        const update = s.update ? vorgang('Update', s.update)
            : zeile('Update', '–', s.updates === 'korrekturen' ? 'Korrekturen laufen automatisch, bisher keine' : 'Automatische Updates sind ausgeschaltet');
        document.getElementById('vorgaenge').replaceChildren(
            vorgang('Sicherung', s.sicherung, 'Noch keine Sicherung', 26 * STUNDE),
            vorgang('Wiederherstellungstest', s.test, 'Noch kein Test', 32 * 24 * STUNDE),
            update);
        const speicher = document.getElementById('speicher');
        speicher.textContent = `Freier Speicher: ${s.frei_gb} GB`;
        speicher.className = s.frei_gb < 5 ? 'fehler' : '';
        document.getElementById('inhalt').hidden = false;
    } catch {
        kopf.textContent = 'Der Stand lässt sich gerade nicht laden. Die Seite versucht es jede Minute erneut.';
        kopf.classList.add('fehler');
    }
}
anzeigen();
setInterval(() => document.hidden || anzeigen(), 60000);

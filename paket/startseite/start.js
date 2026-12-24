// Startseite: eingeschaltete Module aus /module.json, dazu je Modul, ob es gerade antwortet.
const liste = document.getElementById('module');
const meldung = document.getElementById('meldung');

function kachel(modul) {
    const eintrag = document.createElement('li');
    const link = document.createElement('a');
    link.href = `${location.protocol}//${modul.schluessel}.${location.host}/`;
    const bild = document.createElement('picture');
    const dunkel = document.createElement('source');
    dunkel.srcset = `/icons/eduksx-${modul.schluessel}-tile-dark.svg`;
    dunkel.media = '(prefers-color-scheme: dark)';
    const hell = document.createElement('img');
    hell.src = `/icons/eduksx-${modul.schluessel}-tile-light.svg`;
    hell.alt = '';
    hell.width = hell.height = 48;
    bild.append(dunkel, hell);
    const text = document.createElement('span');
    text.className = 'text';
    const name = document.createElement('strong');
    name.textContent = modul.name;
    const untertitel = document.createElement('span');
    untertitel.textContent = modul.untertitel;
    const zustand = document.createElement('span');
    zustand.className = 'hinweis';
    zustand.hidden = true;
    zustand.textContent = 'Zurzeit nicht erreichbar';
    text.append(name, untertitel, zustand);
    link.append(bild, text);
    eintrag.append(link);

    async function pruefen() {
        try {
            zustand.hidden = (await fetch(`/zustand/${modul.schluessel}`, { cache: 'no-store' })).ok;
        } catch {
            zustand.hidden = false;
        }
    }
    pruefen();
    setInterval(() => document.hidden || pruefen(), 30000);
    return eintrag;
}

try {
    const antwort = await fetch('/module.json', { cache: 'no-store' });
    if (!antwort.ok) throw new Error(antwort.status);
    liste.append(...(await antwort.json()).module.map(kachel));
    meldung.hidden = true;
} catch {
    meldung.textContent = 'Die Anwendungen lassen sich gerade nicht anzeigen. Bitte lade die Seite neu.';
}

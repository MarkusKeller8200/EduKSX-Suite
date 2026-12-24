import { Alert, Button, Card, CardContent, CardHeader, Checkbox, CodeBlock, Field, FieldError, FieldGroup, Input, RadioGroup, Stepper, Text } from '@eduksx/ui';
import { type FormEvent, type ReactNode, StrictMode, useEffect, useRef, useState } from 'react';
import { createRoot } from 'react-dom/client';
import './app.css';
import { Rahmen } from './rahmen';

/** Einrichtung der VM-Vorlage beim ersten Start; Gegenstück ist vm/einrichtung.py. */
type Stand = {
    zustand: 'offen' | 'laeuft' | 'blatt' | 'fertig';
    fehler: string;
    protokoll: string[];
    blatt: string;
    version: string;
    module: { schluessel: string; name: string; untertitel: string }[];
};
type Fehler = Record<string, string>;

const SCHRITTE = [
    { id: 'code', title: 'Code' },
    { id: 'angaben', title: 'Angaben' },
    { id: 'laeuft', title: 'Einrichten' },
    { id: 'blatt', title: 'Wiederherstellungsblatt' },
];

const senden = (pfad: string, daten: object = {}) =>
    fetch(pfad, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(daten) });

function Code({ weiter }: { weiter: () => void }) {
    const [fehler, setFehler] = useState('');
    const [laedt, setLaedt] = useState(false);
    async function pruefen(e: FormEvent<HTMLFormElement>) {
        e.preventDefault();
        const code = new FormData(e.currentTarget).get('code');
        setLaedt(true);
        try {
            const antwort = await senden('/api/anmelden', { code });
            if (antwort.ok) weiter();
            else setFehler('Der Code stimmt nicht. Nach fünf Versuchen zeigt die Konsole einen neuen.');
        } catch {
            setFehler('Der Server antwortet nicht. Bitte nochmals versuchen.');
        }
        setLaedt(false);
    }
    return (
        <Card>
            <CardHeader title="Einrichtungscode" description="Er steht auf der Konsole der virtuellen Maschine." />
            <CardContent>
                <form className="flex flex-col gap-6" onSubmit={pruefen}>
                    <Field label="Code" required error={fehler || undefined}>
                        <Input name="code" autoComplete="off" autoCapitalize="characters" spellCheck={false} autoFocus />
                    </Field>
                    <Button type="submit" className="self-start" loading={laedt}>Weiter</Button>
                </form>
            </CardContent>
        </Card>
    );
}

function Angaben({ stand, weiter }: { stand: Stand; weiter: () => void }) {
    const [module, setModule] = useState(stand.module.map((m) => m.schluessel));
    const [tls, setTls] = useState('intern');
    const [datenbank, setDatenbank] = useState('sqlite');
    const [ziel, setZiel] = useState('server');
    const [fehler, setFehler] = useState<Fehler>({});
    const [laedt, setLaedt] = useState(false);
    const formular = useRef<HTMLFormElement>(null);

    // Nach einer Ablehnung zum ersten falschen Feld springen
    useEffect(() => {
        if (Object.keys(fehler).length) formular.current?.querySelector<HTMLElement>('[aria-invalid="true"]')?.focus();
    }, [fehler]);

    async function pruefen(e: FormEvent<HTMLFormElement>) {
        e.preventDefault();
        const f = new FormData(e.currentTarget);
        const text = (name: string) => String(f.get(name) ?? '').trim();
        const datei = async (name: string) => {
            const d = f.get(name);
            return d instanceof File ? d.text() : '';
        };
        if (f.get('passwort') !== f.get('passwort2')) {
            setFehler({ passwort2: 'Die beiden Passwörter sind verschieden' });
            return;
        }
        setLaedt(true);
        try {
            const antwort = await senden('/api/einrichten', {
                domain: text('domain').toLowerCase(), email: text('email'), module, tls, datenbank,
                sicherung: ziel === 's3' ? text('sicherung') || 's3:' : '',
                s3_kennung: text('s3_kennung'), s3_schluessel: text('s3_schluessel'),
                zertifikat: await datei('zertifikat'), zertifikat_schluessel: await datei('zertifikat_schluessel'),
                passwort: f.get('passwort'),
            });
            if (antwort.ok) weiter();
            else setFehler((await antwort.json()).fehler ?? { allgemein: 'Bitte die Seite neu laden.' });
        } catch {
            setFehler({ allgemein: 'Der Server antwortet nicht. Bitte nochmals versuchen.' });
        }
        setLaedt(false);
    }

    return (
        <form ref={formular} className="flex flex-col gap-8" onSubmit={pruefen} noValidate>
            {stand.fehler && <Alert variant="destructive" title="Einrichtung fehlgeschlagen">{stand.fehler} Die Angaben prüfen und nochmals starten.</Alert>}
            <Card>
                <CardHeader title="Adresse" />
                <CardContent className="flex flex-col gap-6">
                    <Field label="Adresse der Suite" required error={fehler.domain}
                        hint="Zum Beispiel eduksx.schule.ch. Diese Adresse und *.eduksx.schule.ch müssen im DNS auf diesen Server zeigen.">
                        <Input name="domain" autoCapitalize="none" spellCheck={false} />
                    </Field>
                    <Field label="E-Mail der verantwortlichen Person" required error={fehler.email} hint="Für Meldungen des Servers und das erste Konto je Modul.">
                        <Input name="email" type="email" autoComplete="email" />
                    </Field>
                    <RadioGroup legend="Zertifikat" required value={tls} onChange={setTls} error={fehler.tls} options={[
                        { value: 'intern', label: 'Nur im Schulnetz', hint: 'Der Server stellt das Zertifikat selbst aus. Die Geräte müssen seiner Zertifizierungsstelle vertrauen.' },
                        { value: 'auto', label: 'Aus dem Internet erreichbar', hint: 'Zertifikat von Let’s Encrypt, erneuert sich selbst. Die Ports 80 und 443 müssen offen sein.' },
                        { value: 'eigen', label: 'Eigenes Zertifikat', hint: 'Gilt für die Adresse und *.Adresse.' },
                        { value: 'proxy', label: 'Hinter einem bestehenden Proxy', hint: 'Der Proxy der Schule übernimmt die Verschlüsselung.' },
                    ]} />
                    {tls === 'eigen' && (
                        <>
                            <Field label="Zertifikat mit Zwischenzertifikaten (PEM)" required error={fehler.zertifikat}>
                                <Input name="zertifikat" type="file" accept=".pem,.crt,.cer" />
                            </Field>
                            <Field label="Privater Schlüssel (PEM)" required error={fehler.zertifikat_schluessel}>
                                <Input name="zertifikat_schluessel" type="file" accept=".pem,.key" />
                            </Field>
                        </>
                    )}
                </CardContent>
            </Card>
            <Card>
                <CardHeader title="Module und Daten" />
                <CardContent className="flex flex-col gap-6">
                    <FieldGroup title="Module" description="Weitere lassen sich später dazuschalten.">
                        {stand.module.map((m) => (
                            <Checkbox key={m.schluessel} label={m.name} hint={m.untertitel} checked={module.includes(m.schluessel)}
                                aria-invalid={fehler.module ? true : undefined}
                                onChange={(e) => setModule(e.target.checked ? [...module, m.schluessel] : module.filter((s) => s !== m.schluessel))} />
                        ))}
                        {fehler.module && <FieldError>{fehler.module}</FieldError>}
                    </FieldGroup>
                    <RadioGroup legend="Datenbank" required value={datenbank} onChange={setDatenbank} error={fehler.datenbank}
                        hint="Lässt sich später nicht umstellen." options={[
                            { value: 'sqlite', label: 'SQLite', hint: 'Für eine Schule.' },
                            { value: 'postgres', label: 'PostgreSQL', hint: 'Für eine Schulgemeinde und bei besonders schützenswerten Personendaten.' },
                        ]} />
                    <RadioGroup legend="Sicherung" required value={ziel} onChange={setZiel} options={[
                        { value: 'server', label: 'Vorerst auf diesem Server', hint: 'Schützt nicht, wenn der Server ausfällt. Danach ein NAS einbinden.' },
                        { value: 's3', label: 'Speicher im Internet (S3)', hint: 'Verschlüsselt, bei einem Anbieter in der Schweiz.' },
                    ]} />
                    {ziel === 's3' && (
                        <>
                            <Field label="Adresse des Speichers" required error={fehler.sicherung} hint="Zum Beispiel s3:https://speicher.example/eduksx">
                                <Input name="sicherung" autoCapitalize="none" spellCheck={false} />
                            </Field>
                            <Field label="Zugriffskennung" required error={fehler.s3_kennung}>
                                <Input name="s3_kennung" autoComplete="off" spellCheck={false} />
                            </Field>
                            <Field label="Geheimer Schlüssel" required error={fehler.s3_schluessel}>
                                <Input name="s3_schluessel" type="password" autoComplete="off" />
                            </Field>
                        </>
                    )}
                </CardContent>
            </Card>
            <Card>
                <CardHeader title="Zugang zum Server" description="Für die Anmeldung an der Konsole mit dem Benutzer eduksx." />
                <CardContent className="flex flex-col gap-6">
                    <Field label="Passwort" required error={fehler.passwort} hint="Mindestens 12 Zeichen.">
                        <Input name="passwort" type="password" autoComplete="new-password" />
                    </Field>
                    <Field label="Passwort wiederholen" required error={fehler.passwort2}>
                        <Input name="passwort2" type="password" autoComplete="new-password" />
                    </Field>
                </CardContent>
            </Card>
            {fehler.allgemein && <Alert variant="destructive">{fehler.allgemein}</Alert>}
            <Button type="submit" size="lg" className="self-start" loading={laedt}>Einrichten</Button>
        </form>
    );
}

function Blatt({ text, weiter }: { text: string; weiter: () => void }) {
    const [abgelegt, setAbgelegt] = useState(false);
    return (
        <>
            <Alert variant="warning" title="Erscheint nur einmal" className="print:hidden">
                Ohne den Schlüssel der Sicherung lassen sich die Daten nicht wiederherstellen. Das Blatt ausdrucken oder in den Tresor für Passwörter legen.
            </Alert>
            <CodeBlock title="Wiederherstellungsblatt und erste Anmeldung" code={text} />
            <Button variant="secondary" className="self-start print:hidden" onClick={() => print()}>Drucken</Button>
            <div className="flex flex-col gap-4 print:hidden">
                <Checkbox label="Das Blatt ist sicher abgelegt" checked={abgelegt} onChange={(e) => setAbgelegt(e.target.checked)} />
                <Button size="lg" className="self-start" disabled={!abgelegt}
                    onClick={() => senden('/api/bestaetigen').then((a) => a.ok && weiter(), () => undefined)}>
                    Einrichtung abschliessen
                </Button>
            </div>
        </>
    );
}

function Seite() {
    const [stand, setStand] = useState<Stand | null | undefined>(undefined);
    const [fertig, setFertig] = useState(false);

    // null = noch nicht angemeldet, undefined = lädt
    async function laden() {
        const antwort = await fetch('/api/stand', { cache: 'no-store' }).catch(() => undefined);
        if (antwort?.ok) setStand(await antwort.json());
        else if (antwort?.status === 401) setStand(null);
    }
    useEffect(() => void laden(), []);
    const laeuft = stand?.zustand === 'laeuft';
    useEffect(() => {
        if (!laeuft) return;
        const uhr = setInterval(laden, 2000);
        return () => clearInterval(uhr);
    }, [laeuft]);

    let inhalt: ReactNode = null;
    let schritt = 0;
    if (fertig || stand?.zustand === 'fertig') {
        schritt = 4;
        inhalt = (
            <Alert variant="success" title="Die Suite läuft">
                Sie ist unter der gewählten Adresse erreichbar. Diese Seite ist ab jetzt ausgeschaltet.
            </Alert>
        );
    } else if (stand === null) {
        inhalt = <Code weiter={laden} />;
    } else if (stand?.zustand === 'offen' || stand?.zustand === 'laeuft') {
        schritt = laeuft ? 2 : 1;
        inhalt = (
            <>
                {laeuft && (
                    <>
                        <Text role="status">Die Module werden geladen und gestartet. Das dauert einige Minuten.</Text>
                        {stand.fehler && <Alert variant="destructive">{stand.fehler}</Alert>}
                        <CodeBlock variant="console" title="Fortschritt" code={stand.protokoll.join('\n') || 'Beginnt …'} />
                    </>
                )}
                {/* Nur verborgen, damit die Angaben nach einem Fehler noch da sind */}
                <div hidden={laeuft}><Angaben stand={stand} weiter={laden} /></div>
            </>
        );
    } else if (stand?.zustand === 'blatt') {
        schritt = 3;
        inhalt = <Blatt text={stand.blatt} weiter={() => setFertig(true)} />;
    }

    return (
        <Rahmen titel="EduKSX-Suite einrichten" text={stand ? `Version ${stand.version}` : 'Einmalig beim ersten Start.'}>
            <div className="print:hidden"><Stepper steps={SCHRITTE} current={schritt} label="Schritte der Einrichtung" /></div>
            {inhalt}
        </Rahmen>
    );
}

createRoot(document.getElementById('seite')!).render(<StrictMode><Seite /></StrictMode>);

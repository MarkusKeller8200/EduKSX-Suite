import { Alert, Badge, type BadgeVariant, Heading, InlineCode, Spinner, Table, TableBody, TableCell, TableHead, TableHeader, TableRow, Text } from '@eduksx/ui';
import { CircleAlert, CircleCheck, TriangleAlert } from '@eduksx/ui/lucide';
import { type ReactNode, StrictMode, useState } from 'react';
import { createRoot } from 'react-dom/client';
import './app.css';
import { Rahmen } from './rahmen';
import { holen, useSuite, useWiederholt } from './suite';

type Vorgang = { am: string; ergebnis: string; meldung: string; von: string; nach: string } | null;

/** /system/stand.json, geschrieben von «eduksx takt» jede Minute. */
type Stand = {
    am: string;
    version: string;
    frei_gb: number;
    updates: string;
    mail: boolean;
    module: { schluessel: string; name: string; version: string; zustand: string }[];
    sicherung: Vorgang;
    loeschregister: Vorgang;
    test: Vorgang;
    update: Vorgang;
    blatt: Vorgang;
};

const STUNDE = 3_600_000;
const zeit = (wert: string) => new Date(wert).toLocaleString('de-CH', { dateStyle: 'medium', timeStyle: 'short' });
const alter = (wert: string) => Date.now() - new Date(wert).getTime();

/** Zustand immer mit Symbol und Text, nie nur mit Farbe (GUIDELINE §2). */
function Zustand({ art, children }: { art: 'success' | 'warning' | 'destructive'; children: ReactNode }) {
    const Symbol = { success: CircleCheck, warning: TriangleAlert, destructive: CircleAlert }[art];
    return (
        <Badge variant={art satisfies BadgeVariant} className="whitespace-normal">
            <Symbol className="size-3.5 shrink-0" aria-hidden /> {children}
        </Badge>
    );
}

function ModulZustand({ zustand }: { zustand: string }) {
    if (zustand === 'ok') return <Zustand art="success">läuft</Zustand>;
    if (zustand === 'degraded') return <Zustand art="warning">läuft eingeschränkt</Zustand>;
    return <Zustand art="destructive">läuft nicht</Zustand>;
}

function VorgangZeile({ titel, vorgang, nochNie, hoechstalter }: { titel: string; vorgang: Vorgang; nochNie: ReactNode; hoechstalter?: number }) {
    const alt = vorgang !== null && hoechstalter !== undefined && alter(vorgang.am) > hoechstalter;
    return (
        <TableRow>
            <TableHead scope="row">{titel}</TableHead>
            <TableCell>{vorgang ? zeit(vorgang.am) : '–'}</TableCell>
            <TableCell>
                {vorgang ? (
                    <Zustand art={vorgang.ergebnis !== 'ok' ? 'destructive' : alt ? 'warning' : 'success'}>
                        {vorgang.meldung}
                        {vorgang.nach && ` (${vorgang.von} auf ${vorgang.nach})`}
                        {alt && ', zu lange her'}
                    </Zustand>
                ) : nochNie}
            </TableCell>
        </TableRow>
    );
}

function Tabelle({ titel, spalten, children }: { titel: string; spalten: string[]; children: ReactNode }) {
    return (
        <section className="flex flex-col gap-4">
            <Heading level={2}>{titel}</Heading>
            <Table scrollLabel={titel}>
                <TableHeader>
                    <TableRow>{spalten.map((s) => <TableHead key={s} scope="col">{s}</TableHead>)}</TableRow>
                </TableHeader>
                <TableBody>{children}</TableBody>
            </Table>
        </section>
    );
}

function Inhalt({ stand }: { stand: Stand }) {
    return (
        <>
            {alter(stand.am) > STUNDE / 4 && (
                <Alert variant="destructive" title="Stand veraltet">Der Stand wird nicht mehr nachgeführt. Bitte den Server prüfen.</Alert>
            )}
            {stand.frei_gb < 5 && (
                <Alert variant="warning" title="Wenig Speicher">Auf dem Server sind noch {stand.frei_gb} GB frei. Bitte Platz schaffen.</Alert>
            )}
            {!stand.mail && (
                <Alert variant="warning" title="Keine Meldung bei Fehlern">
                    Der E-Mail-Versand ist nicht eingerichtet. Schlägt eine Sicherung oder ein Update fehl, steht es nur auf dieser Seite.
                </Alert>
            )}
            <Tabelle titel="Module" spalten={['Modul', 'Version', 'Zustand']}>
                {stand.module.map((m) => (
                    <TableRow key={m.schluessel}>
                        <TableHead scope="row">{m.name}</TableHead>
                        <TableCell>{m.version || '–'}</TableCell>
                        <TableCell><ModulZustand zustand={m.zustand} /></TableCell>
                    </TableRow>
                ))}
            </Tabelle>
            <Tabelle titel="Betrieb" spalten={['Vorgang', 'Zuletzt', 'Ergebnis']}>
                <VorgangZeile titel="Sicherung" vorgang={stand.sicherung} hoechstalter={26 * STUNDE} nochNie={<Zustand art="warning">Noch keine Sicherung</Zustand>} />
                <VorgangZeile titel="Löschregister" vorgang={stand.loeschregister} nochNie="Bisher keine Löschung." />
                <VorgangZeile titel="Wiederherstellungstest" vorgang={stand.test} hoechstalter={32 * 24 * STUNDE} nochNie={<Zustand art="warning">Noch kein Test</Zustand>} />
                <VorgangZeile titel="Update" vorgang={stand.update} nochNie={stand.updates === 'korrekturen' ? 'Korrekturen laufen automatisch, bisher keine.' : 'Automatische Updates sind ausgeschaltet.'} />
                <VorgangZeile titel="Wiederherstellungsblatt" vorgang={stand.blatt} hoechstalter={365 * 24 * STUNDE} nochNie={<Zustand art="warning">Noch nicht gedruckt</Zustand>} />
            </Tabelle>
            <Text muted>
                Stand {zeit(stand.am)}, freier Speicher {stand.frei_gb} GB. Sichern, aktualisieren und wiederherstellen: auf dem Server mit{' '}
                <InlineCode>sudo eduksx hilfe</InlineCode>.
            </Text>
        </>
    );
}

function System() {
    const suite = useSuite();
    const [stand, setStand] = useState<Stand | null>(null);
    const [fehler, setFehler] = useState(false);
    useWiederholt(() => {
        holen<Stand>('/system/stand.json').then((s) => { setStand(s); setFehler(false); }, () => setFehler(true));
    }, 60);
    return (
        <Rahmen suite={suite} titel="System" text="Zustand der Anwendungen, Sicherung und Updates.">
            {fehler && <Alert variant="destructive" title="Stand nicht geladen" announce>Die Seite versucht es jede Minute erneut.</Alert>}
            {!stand && !fehler && <Spinner showLabel label="Stand wird geladen" />}
            {stand && <Inhalt stand={stand} />}
        </Rahmen>
    );
}

createRoot(document.getElementById('seite')!).render(<StrictMode><System /></StrictMode>);
